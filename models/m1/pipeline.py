"""M1 pipeline prototype: train-only transforms, versioned artifact and common scoring.

Nothing here trains on import. ``fit_and_evaluate`` runs locally or in the cloud only
after D1 ratifies the temporal protocol; until then every artifact is EXPERIMENTAL and
its metrics are not a valid temporal evaluation.

The estimator is a deliberately simple, interpretable univariate ordinary least squares
model over the approved feature projection, with a persistence baseline. That keeps the
comparison honest and reproducible before any nonlinear alternative is justified.
"""

from __future__ import annotations

from collections import defaultdict

from .preflight import feature_vector, validate_windows

MODEL_TASK = "M1"
_USE_STATUS = "EXPERIMENTAL"


def _mae(pairs):
    if not pairs:
        return None
    return sum(abs(pred - actual) for pred, actual in pairs) / len(pairs)


def _select(rows, window):
    return [row for row in rows if window.first_step <= row["step"] <= window.last_step]


def _require_mature(rows, window):
    """Reject any row whose label is not provably available by the phase cutoff."""
    for row in rows:
        ready_at = row.get("ready_at")
        if ready_at is None or ready_at > window.label_as_of:
            raise ValueError(
                f"{window.phase}: label not mature for entity {row.get('entity')!r} "
                f"at step {row.get('step')!r}."
            )


def _feature_usable(row, column):
    """A feature is usable only if present and known at prediction time."""
    value = row.get("features", {}).get(column)
    if value is None:
        return False
    ready_at = row.get("feature_ready_at")
    prediction_at = row.get("prediction_at")
    return ready_at is not None and prediction_at is not None and ready_at <= prediction_at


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
    intercept = mean_y - slope * mean_x
    return slope, intercept


def fit_and_evaluate(rows, windows, dataset_version, feature_column, experimental=False):
    """Fit on TRAIN only, then evaluate on later mature windows.

    Returns ``{"artifact": ..., "metrics": ...}``. When ``experimental`` is true the
    metrics are deliberately empty: transforms may be exercised but no temporal
    evaluation is claimed.
    """
    if not windows:
        raise ValueError("At least one window is required.")
    if not experimental:
        validate_windows(windows)

    by_phase = {window.phase: window for window in windows}
    train = by_phase.get("TRAIN")
    if train is None:
        raise ValueError("A TRAIN window is required.")

    train_rows = _select(rows, train)
    if not train_rows:
        raise ValueError("No rows fall in the TRAIN window.")
    _require_mature(train_rows, train)

    pairs = [
        (row["features"][feature_column], row["target"])
        for row in train_rows
        if _feature_usable(row, feature_column)
    ]
    slope, intercept = _fit_ols(pairs)

    artifact = {
        "model_task": MODEL_TASK,
        "model_version": f"m1-ols-{dataset_version}",
        "dataset_version": dataset_version,
        "feature_columns": [feature_column],
        "slope": slope,
        "intercept": intercept,
        "use_status": _USE_STATUS,
    }

    if experimental:
        return {"artifact": artifact, "metrics": {}}

    metrics = {}
    for phase in ("VALIDATION", "TEST"):
        window = by_phase.get(phase)
        if window is None:
            continue
        window_rows = _select(rows, window)
        _require_mature(window_rows, window)
        eligible = [row for row in window_rows if _feature_usable(row, feature_column)]

        model_pairs = [(slope * row["features"][feature_column] + intercept, row["target"]) for row in eligible]
        persist_pairs = [(row["features"][feature_column], row["target"]) for row in eligible]
        overall = {
            "candidates": len(window_rows),
            "eligible": len(eligible),
            "model_mae": _mae(model_pairs),
            "persistence_mae": _mae(persist_pairs),
        }

        segments = defaultdict(list)
        for row in eligible:
            segments[row.get("segment")].append(row)
        by_segment = {
            segment: {
                "eligible": len(seg_rows),
                "model_mae": _mae([(slope * row["features"][feature_column] + intercept, row["target"]) for row in seg_rows]),
                "persistence_mae": _mae([(row["features"][feature_column], row["target"]) for row in seg_rows]),
            }
            for segment, seg_rows in segments.items()
        }
        metrics[phase] = {"overall": overall, "by_segment": by_segment}

    return {"artifact": artifact, "metrics": metrics}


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
