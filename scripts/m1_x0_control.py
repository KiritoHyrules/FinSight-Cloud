"""X0 control scoring: one synthetic candidate through the ratified interface.

This is the control case from ``contracts/COMMON.md``, not a real prediction. It exists
to prove the M1 artifact projects onto the agreed output shape without redefining it,
and it runs offline: no warehouse, no dataset, no credentials.

The ordinal instant of an M1 prediction is *not* converted into a calendar date here.
``prediction_at`` is the synthetic control timestamp the contract already specifies; the
M1 pipeline never invents one for real rows.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

from models.m1.pipeline import score_candidate  # noqa: E402

CONTROL_FIELDS = (
    "run_id", "operation_id", "model_task", "model_version", "entity_key",
    "prediction_at", "horizon", "input_cut", "dataset_version", "generated_at",
    "result_kind", "result_num", "result_label", "score", "status", "use_status",
    "input_hash",
)

SYNTHETIC_ARTIFACT = {
    "model_task": "M1",
    "model_version": "m1-ols-demo-v1-control",
    "feature_columns": ["SAVINGS_LAG0"],
    "slope": 1.0,
    "intercept": 0.0,
    "use_status": "EXPERIMENTAL",
}


def build_control() -> dict:
    """Return the X0 row exactly as the consumer view would receive it."""
    return score_candidate(
        SYNTHETIC_ARTIFACT,
        {"SAVINGS_LAG0": 2.5},
        entity_key="TEST-001",
        prediction_at="2026-01-01T00:00:00Z",
        horizon="P1M",
        input_cut="TEST-C1",
        dataset_version="demo-v1",
        run_id="x0-control-run",
        generated_at="2026-01-01T00:00:00Z",
        operation_id="x0-control-op",
        input_hash="synthetic",
    )


def verify(row: dict) -> list[str]:
    problems = []
    if tuple(row) != CONTROL_FIELDS:
        problems.append(f"field set/order differs from COMMON: {list(row)}")
    if row.get("result_kind") != "QUANTITATIVE":
        problems.append("result_kind must be QUANTITATIVE")
    if row.get("result_num") != 2.5:
        problems.append("result_num must be the synthetic 2.5")
    if row.get("result_label") is not None or row.get("score") is not None:
        problems.append("result_label and score must be NULL for a quantitative control")
    if row.get("status") != "CANDIDATE":
        problems.append("status must be CANDIDATE: nothing is published from a control")
    if row.get("use_status") != "EXPERIMENTAL":
        problems.append("use_status must be EXPERIMENTAL under the ordinal regime")
    return problems


def main() -> int:
    row = build_control()
    problems = verify(row)
    print(json.dumps({"control": "X0", "synthetic": True, "row": row,
                      "problems": problems}, indent=2, sort_keys=True))
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
