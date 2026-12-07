"""M1 pipeline prototype: train-only transforms, versioned artifact and common scoring.

Nothing here trains on import. Fitting happens in Snowflake once the temporal
protocol is ratified; this module is the reference implementation and its tests.

Design guards, all non-optional:

* The protocol is explicit. ``ORDINAL_EXPERIMENTAL`` never claims wall-clock time;
  ``DATE_VERIFIED`` additionally demands evidenced UTC instants. There is no switch
  that turns the maturity check off.
* The holdout is not reachable from a fit. ``fit`` stops at VALIDATION and returns a
  configuration hash; only ``evaluate_holdout`` reads TEST, and only with that hash.
  That is the freeze the card asks for: the metric, the population rule and the
  estimator are fixed before the reserved partition is touched.
* A second *selection* pass over TEST is refused. An identified audit reproduction is
  allowed through ``reproduce_holdout`` and is marked as such; it cannot feed back
  into fitting.
* Model and persistence baseline always score the *same* eligible rows, so the
  comparison is like-for-like.
* Absence is skipped, never imputed and never turned into zero.

The estimator is a deliberately simple, interpretable univariate ordinary least
squares model over the approved feature projection, with a persistence baseline.
"""

from __future__ import annotations

import hashlib
import math
from collections import defaultdict
from collections.abc import Mapping, Sequence
from datetime import datetime

from .preflight import (
    PROTOCOL_DATED,
    PROTOCOL_ORDINAL,
    PROTOCOLS,
    PHASES,
    Window,
    feature_vector,
    ordinal_separation,
    validate_ordinal_windows,
    validate_windows,
)

MODEL_TASK = "M1"
PRIMARY_METRIC = "MAE"
_USE_STATUS = {PROTOCOL_ORDINAL: "EXPERIMENTAL", PROTOCOL_DATED: "CANDIDATE"}
_ROW_FIELDS = ("entity", "step", "target_step", "features", "target", "segment")

# Declared before any holdout access, and frozen into the config hash.
ACCEPTANCE = {
    "phase": "VALIDATION",
    "primary_metric": "MAE",
    "comparison": "model_mae_strictly_below_persistence_mae",
    "population": "identical eligible rows for model and baseline",
    "if_met": "EXPERIMENTAL_ADOPTED",
    "if_missed": "EXPERIMENTAL_BASELINE_PREFERRED",
}


class RowRejected(ValueError):
    """A row cannot enter the eligible population; the reason is recorded."""


def _code_version() -> str:
    with open(__file__, "rb") as handle:
        return hashlib.sha256(handle.read()).hexdigest()[:16]


def _canonical(value) -> str:
    return repr(value)


def _iso(value):
    return None if value is None else value.isoformat()


def build_config(dataset_version, feature_column, protocol, windows,
                 variant=None) -> dict:
    """The exact configuration that gets frozen. Order matters, so build it once."""
    if protocol not in PROTOCOLS:
        raise ValueError(f"Unknown protocol {protocol!r}; expected one of {PROTOCOLS}.")
    if not feature_column:
        raise ValueError("A single approved feature column is required.")
    return {
        "model_task": MODEL_TASK,
        "protocol": protocol,
        "protocol_variant": variant,
        "dataset_version": dataset_version,
        "feature_columns": [feature_column],
        "primary_metric": PRIMARY_METRIC,
        "estimator": "univariate_ols_with_persistence_baseline",
        "acceptance": dict(ACCEPTANCE),
        "windows": [
            {
                "phase": window.phase,
                "first_step": window.first_step,
                "last_step": window.last_step,
                "periods": list(window.periods) if window.periods else None,
                "months": list(window.months) if window.months else None,
                "first_prediction_at": _iso(window.first_prediction_at),
                "last_prediction_at": _iso(window.last_prediction_at),
                "label_as_of": _iso(window.label_as_of),
            }
            for window in windows
        ],
        "code_version": _code_version(),
    }


def config_hash(config: Mapping) -> str:
    """Stable digest of the frozen configuration."""
    payload = ";".join(
        [
            _canonical(config["model_task"]),
            _canonical(config["protocol"]),
            _canonical(config.get("protocol_variant")),
            _canonical(config["dataset_version"]),
            _canonical(tuple(config["feature_columns"])),
            _canonical(config["primary_metric"]),
            _canonical(config["estimator"]),
            _canonical(config["acceptance"]),
            _canonical(config["code_version"]),
            _canonical(
                tuple(
                    (
                        window["phase"],
                        window["first_step"],
                        window["last_step"],
                        tuple(window["periods"]) if window["periods"] else None,
                        tuple(window["months"]) if window["months"] else None,
                        window["first_prediction_at"],
                        window["last_prediction_at"],
                        window["label_as_of"],
                    )
                    for window in config["windows"]
                )
            ),
        ]
    )
    return hashlib.sha256(payload.encode("utf-8")).hexdigest()


def _mae(pairs) -> float | None:
    if not pairs:
        return None
    return sum(abs(pred - actual) for pred, actual in pairs) / len(pairs)


def _require_row_shape(row: Mapping) -> None:
    missing = [field for field in _ROW_FIELDS if field not in row]
    if missing:
        raise ValueError(f"Row is missing required fields: {missing}.")


def _eligible(row, feature_column, window, protocol, extraction_last_step, reason) -> bool:
    """Gate one row, recording every rejection reason instead of hiding it."""
    _require_row_shape(row)

    step = row["step"]
    target_step = row["target_step"]
    if not isinstance(step, int) or not isinstance(target_step, int):
        raise ValueError("step and target_step must be integers (business order).")
    if target_step <= step:
        reason["label_not_after_prediction"] += 1
        return False
    if target_step > extraction_last_step:
        reason["label_outside_extraction"] += 1
        return False

    if protocol == PROTOCOL_DATED:
        prediction_at = row.get("prediction_at")
        ready_at = row.get("ready_at")
        feature_ready_at = row.get("feature_ready_at")
        if prediction_at is None or ready_at is None or feature_ready_at is None:
            raise ValueError("DATE_VERIFIED rows require prediction, feature and label instants.")
        if not window.first_prediction_at <= prediction_at <= window.last_prediction_at:
            reason["prediction_outside_window"] += 1
            return False
        if ready_at > window.label_as_of:
            reason["label_not_mature"] += 1
            return False
        if feature_ready_at > prediction_at:
            reason["feature_not_available"] += 1
            return False

    target = row["target"]
    if target is None:
        reason["label_missing"] += 1
        return False
    if not isinstance(target, (int, float)) or not math.isfinite(target):
        reason["label_not_finite"] += 1
        return False

    value = row["features"].get(feature_column)
    if value is None:
        reason["feature_missing"] += 1
        return False
    if not isinstance(value, (int, float)) or not math.isfinite(value):
        reason["feature_not_finite"] += 1
        return False
    return True


def _population(rows, window, feature_column, protocol, extraction_last_step):
    """Same population for the model and the baseline: one filtered list.

    Candidates are every row in the phase; eligible are the candidates that also pass
    the maturity, availability and finiteness gates. A missing label is therefore a
    counted exclusion, not an integrity failure.
    """
    for row in rows:
        _require_row_shape(row)

    if protocol == PROTOCOL_DATED and not window.uses_cohorts():
        selected = [
            row
            for row in rows
            if window.first_step <= row["step"] <= window.last_step
            and window.first_prediction_at <= row["prediction_at"] <= window.last_prediction_at
        ]
    else:
        selected = [row for row in rows if window.contains(row)]

    reason = defaultdict(int)
    eligible = [
        row
        for row in selected
        if _eligible(row, feature_column, window, protocol, extraction_last_step, reason)
    ]

    seen = set()
    for row in eligible:
        key = (row["entity"], row["step"], row["target_step"])
        if key in seen:
            raise ValueError(f"{window.phase}: duplicate key {key!r}.")
        seen.add(key)

    return eligible, {
        "candidates": len(selected),
        "eligible": len(eligible),
        "coverage": None if not selected else len(eligible) / len(selected),
        "rejected": dict(sorted(reason.items())),
    }


def _fit_ols(pairs):
    if len(pairs) < 2:
        raise ValueError("Need at least two eligible TRAIN rows to fit the model.")
    n = len(pairs)
    mean_x = sum(x for x, _ in pairs) / n
    mean_y = sum(y for _, y in pairs) / n
    sxx = sum((x - mean_x) ** 2 for x, _ in pairs)
    if sxx == 0:
        raise ValueError("TRAIN feature has no variance; the fit is undefined.")
    sxy = sum((x - mean_x) * (y - mean_y) for x, y in pairs)
    slope = sxy / sxx
    return slope, mean_y - slope * mean_x


def _score(rows, feature_column, slope, intercept):
    """Model and persistence on the identical row list."""
    model, baseline = [], []
    for row in rows:
        value = row["features"][feature_column]
        model.append((slope * value + intercept, row["target"]))
        baseline.append((value, row["target"]))
    return model, baseline


def _metrics(rows, feature_column, slope, intercept):
    model, baseline = _score(rows, feature_column, slope, intercept)
    segments = defaultdict(list)
    for row in rows:
        segments[row.get("segment")].append(row)
    return {
        "n": len(rows),
        "model_mae": _mae(model),
        "persistence_mae": _mae(baseline),
        "same_population": len(model) == len(baseline),
        "by_segment": {
            str(segment): {
                "n": len(group),
                "model_mae": _mae(_score(group, feature_column, slope, intercept)[0]),
                "persistence_mae": _mae(_score(group, feature_column, slope, intercept)[1]),
            }
            for segment, group in sorted(segments.items(), key=lambda item: str(item[0]))
        },
    }


def acceptance_result(metrics: Mapping) -> str:
    """Apply the criterion that was frozen before the holdout was touched."""
    model, baseline = metrics.get("model_mae"), metrics.get("persistence_mae")
    if model is None or baseline is None:
        return "NOT_EVALUABLE"
    if not metrics.get("same_population"):
        return "NOT_EVALUABLE"
    return ACCEPTANCE["if_met"] if model < baseline else ACCEPTANCE["if_missed"]


def fit(rows, windows, dataset_version, feature_column,
        protocol=PROTOCOL_ORDINAL, extraction_last_step=12, variant=None):
    """Fit on TRAIN, evaluate VALIDATION, and stop there.

    TEST is never read: the returned ``config_hash`` is the freeze token that
    ``evaluate_holdout`` requires. Metrics carry the regime that produced them.
    """
    if not windows:
        raise ValueError("At least one window is required.")
    if protocol == PROTOCOL_DATED:
        validate_windows(windows)
    elif protocol == PROTOCOL_ORDINAL:
        validate_ordinal_windows(windows)
    else:
        raise ValueError(f"Unknown protocol {protocol!r}.")
    if tuple(window.phase for window in windows) != PHASES:
        raise ValueError("Expected TRAIN, VALIDATION and TEST.")

    by_phase = {window.phase: window for window in windows}
    train = by_phase["TRAIN"]

    train_rows, train_coverage = _population(
        rows, train, feature_column, protocol, extraction_last_step
    )
    if not train_rows:
        raise ValueError("No eligible rows fall in the TRAIN window.")
    slope, intercept = _fit_ols(
        [(row["features"][feature_column], row["target"]) for row in train_rows]
    )

    config = build_config(dataset_version, feature_column, protocol, windows, variant)
    digest = config_hash(config)

    validation = {}
    window = by_phase.get("VALIDATION")
    if window is not None:
        validation_rows, coverage = _population(
            rows, window, feature_column, protocol, extraction_last_step
        )
        metrics = _metrics(validation_rows, feature_column, slope, intercept)
        validation = {
            "coverage": coverage,
            "metrics": metrics,
            "acceptance": acceptance_result(metrics),
        }

    artifact = {
        "model_task": MODEL_TASK,
        "model_version": f"m1-ols-{dataset_version}-{digest[:12]}-{config['code_version']}",
        "dataset_version": dataset_version,
        "feature_columns": [feature_column],
        "slope": slope,
        "intercept": intercept,
        "config_hash": digest,
        "protocol": protocol,
        "protocol_variant": variant,
        "use_status": _USE_STATUS[protocol],
        "acceptance": dict(ACCEPTANCE),
        "holdout_evaluated": False,
        "holdout_audits": 0,
    }

    return {
        "artifact": artifact,
        "config": config,
        "config_hash": digest,
        "train": {"n": len(train_rows), "coverage": train_coverage},
        "validation": validation,
        "separation": (
            ordinal_separation(list(windows)) if windows[0].uses_cohorts() else None
        ),
    }


def evaluate_holdout(pipeline, rows, freeze_hash, extraction_last_step=12):
    """Score TEST exactly once, against the frozen configuration.

    Refuses a mismatched hash, a re-used freeze, or a pipeline that already saw the
    holdout. Use :func:`reproduce_holdout` for an identified audit re-run.
    """
    artifact = pipeline["artifact"]
    if artifact.get("holdout_evaluated"):
        raise ValueError("This pipeline already evaluated the holdout; do not re-score it.")
    if freeze_hash != pipeline["config_hash"]:
        raise ValueError("Freeze hash does not match the fitted configuration.")

    result = _score_phase(pipeline, rows, "TEST", extraction_last_step)
    artifact["holdout_evaluated"] = True
    return {**result, "purpose": "SELECTION", "audit_id": None}


def reproduce_holdout(pipeline, rows, freeze_hash, audit_id, extraction_last_step=12):
    """Re-run an *orthogonal* scoring of the frozen artifact, without refitting.

    Only permitted after the single selection pass, only with a non-empty audit id,
    and never allowed to alter the artifact or feed back into the configuration.
    """
    artifact = pipeline["artifact"]
    if not artifact.get("holdout_evaluated"):
        raise ValueError("No selection pass exists yet; use evaluate_holdout first.")
    if not audit_id or not str(audit_id).strip():
        raise ValueError("An audit reproduction needs a non-empty audit identifier.")
    if freeze_hash != pipeline["config_hash"]:
        raise ValueError("Freeze hash does not match the fitted configuration.")

    result = _score_phase(pipeline, rows, "TEST", extraction_last_step)
    artifact["holdout_audits"] = int(artifact.get("holdout_audits", 0)) + 1
    return {**result, "purpose": "AUDIT_REPRODUCTION", "audit_id": str(audit_id)}


def _score_phase(pipeline, rows, phase, extraction_last_step):
    artifact = pipeline["artifact"]
    config = pipeline["config"]
    protocol = config["protocol"]
    feature_column = config["feature_columns"][0]
    window = next((w for w in _windows_from(config) if w.phase == phase), None)
    if window is None:
        raise ValueError(f"The frozen configuration has no {phase} window.")

    phase_rows, coverage = _population(
        rows, window, feature_column, protocol, extraction_last_step
    )
    metrics = _metrics(phase_rows, feature_column, artifact["slope"], artifact["intercept"])
    return {
        "coverage": coverage,
        "metrics": metrics,
        "protocol": protocol,
        "acceptance": acceptance_result(metrics),
    }


def _windows_from(config) -> tuple[Window, ...]:
    """Rebuild the frozen windows so the holdout phase matches the freeze exactly."""
    return tuple(
        Window(
            item["phase"],
            item["first_step"],
            item["last_step"],
            _parse(item["first_prediction_at"]),
            _parse(item["last_prediction_at"]),
            _parse(item["label_as_of"]),
            tuple(item["periods"]) if item.get("periods") else None,
            tuple(item["months"]) if item.get("months") else None,
        )
        for item in config["windows"]
    )


def _parse(value):
    return None if value is None else datetime.fromisoformat(value)


def fit_and_evaluate(rows, windows, dataset_version, feature_column,
                     protocol=PROTOCOL_ORDINAL, extraction_last_step=12,
                     freeze_hash=None, variant=None):
    """Convenience: fit, then optionally open the holdout with an explicit freeze.

    Without ``freeze_hash`` the holdout stays closed and ``holdout`` is ``None``.
    """
    pipeline = fit(
        rows, windows, dataset_version, feature_column,
        protocol=protocol, extraction_last_step=extraction_last_step, variant=variant,
    )
    pipeline["holdout"] = None
    if freeze_hash is not None:
        pipeline["holdout"] = evaluate_holdout(
            pipeline, rows, freeze_hash, extraction_last_step=extraction_last_step
        )
    return pipeline


def score_candidate(artifact, features, *, entity_key, prediction_at, horizon,
                    input_cut, dataset_version, run_id, generated_at,
                    operation_id, input_hash):
    """Project one approved feature row to the ratified scoring interface (COMMON.md)."""
    columns = artifact["feature_columns"]
    vector = feature_vector(features, columns)
    value = artifact["slope"] * vector[0] + artifact["intercept"]
    return {
        "run_id": run_id,
        "operation_id": operation_id,
        "model_task": artifact["model_task"],
        "model_version": artifact["model_version"],
        "entity_key": entity_key,
        "prediction_at": prediction_at,
        "horizon": horizon,
        "input_cut": input_cut,
        "dataset_version": dataset_version,
        "generated_at": generated_at,
        "result_kind": "QUANTITATIVE",
        "result_num": value,
        "result_label": None,
        "score": None,
        "status": "CANDIDATE",
        "use_status": artifact["use_status"],
        "input_hash": input_hash,
    }
