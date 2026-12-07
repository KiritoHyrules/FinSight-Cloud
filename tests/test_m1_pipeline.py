from datetime import datetime, timezone
import unittest

from models.m1.pipeline import (
    config_hash,
    evaluate_holdout,
    fit,
    fit_and_evaluate,
    score_candidate,
)
from models.m1.preflight import (
    PROTOCOL_DATED,
    PROTOCOL_ORDINAL,
    Window,
    validate_ordinal_windows,
    validate_windows,
)

COLUMN = "last_savings"


def clock(day):
    return datetime(2026, 1, day, tzinfo=timezone.utc)


def row(entity, step, x, y, segment="fixture"):
    return {
        "entity": entity,
        "step": step,
        "target_step": step + 1,
        "features": {COLUMN: x},
        "target": y,
        "segment": segment,
    }


def fixtures():
    """Perfectly linear TRAIN so a correct fit gives zero model error."""
    return [
        row("a", 1, 1, 3), row("b", 1, 2, 5), row("c", 1, 3, 7),
        row("d", 2, 4, 9), row("e", 2, 5, 11),
        row("f", 3, 6, 13),
    ]


def ordinal_windows():
    return (
        Window("TRAIN", 1, 1),
        Window("VALIDATION", 2, 2),
        Window("TEST", 3, 3),
    )


class M1PipelineTests(unittest.TestCase):
    def test_ordinal_protocol_needs_no_dates_and_reports_its_regime(self):
        pipeline = fit(fixtures(), ordinal_windows(), "fixture-v1", COLUMN)
        artifact = pipeline["artifact"]
        self.assertEqual(artifact["protocol"], PROTOCOL_ORDINAL)
        self.assertEqual(artifact["use_status"], "EXPERIMENTAL")
        self.assertFalse(artifact["holdout_evaluated"])
        self.assertIsNone(pipeline.get("holdout"))
        self.assertAlmostEqual(artifact["slope"], 2.0)
        self.assertAlmostEqual(artifact["intercept"], 1.0)

    def test_holdout_stays_closed_until_the_freeze_is_supplied(self):
        pipeline = fit(fixtures(), ordinal_windows(), "fixture-v1", COLUMN)
        digest = pipeline["config_hash"]

        with self.assertRaises(ValueError):
            evaluate_holdout(pipeline, fixtures(), "not-the-digest")

        holdout = evaluate_holdout(pipeline, fixtures(), digest)
        self.assertEqual(holdout["metrics"]["n"], 1)
        self.assertAlmostEqual(holdout["metrics"]["model_mae"], 0.0)
        self.assertTrue(pipeline["artifact"]["holdout_evaluated"])

        with self.assertRaises(ValueError):
            evaluate_holdout(pipeline, fixtures(), digest)

    def test_fit_and_evaluate_without_freeze_never_scores_the_holdout(self):
        pipeline = fit_and_evaluate(fixtures(), ordinal_windows(), "fixture-v1", COLUMN)
        self.assertIsNone(pipeline["holdout"])

    def test_model_and_persistence_use_the_same_population(self):
        pipeline = fit(fixtures(), ordinal_windows(), "fixture-v1", COLUMN)
        validation = pipeline["validation"]["metrics"]
        self.assertTrue(validation["same_population"])
        self.assertEqual(validation["n"], 2)
        self.assertAlmostEqual(validation["model_mae"], 0.0)
        self.assertAlmostEqual(validation["persistence_mae"], 5.5)
        self.assertIn("fixture", validation["by_segment"])

    def test_coverage_and_rejection_reasons_are_counted(self):
        rows = fixtures() + [
            {"entity": "g", "step": 1, "target_step": 2,
             "features": {COLUMN: None}, "target": 9, "segment": "fixture"},
            {"entity": "h", "step": 1, "target_step": 2,
             "features": {COLUMN: 4}, "target": None, "segment": "fixture"},
        ]
        pipeline = fit(rows, ordinal_windows(), "fixture-v1", COLUMN)
        coverage = pipeline["train"]["coverage"]
        self.assertEqual(coverage["candidates"], 5)
        self.assertEqual(coverage["eligible"], 3)
        self.assertEqual(coverage["rejected"]["feature_missing"], 1)
        self.assertEqual(coverage["rejected"]["label_missing"], 1)

    def test_maturity_guard_cannot_be_bypassed(self):
        # Label is not strictly after the prediction instant.
        rows = fixtures() + [
            {"entity": "x", "step": 1, "target_step": 1,
             "features": {COLUMN: 4}, "target": 4, "segment": "fixture"},
            # Label falls outside the extraction window.
            {"entity": "y", "step": 1, "target_step": 13,
             "features": {COLUMN: 4}, "target": 4, "segment": "fixture"},
        ]
        pipeline = fit(rows, ordinal_windows(), "fixture-v1", COLUMN)
        rejected = pipeline["train"]["coverage"]["rejected"]
        self.assertEqual(rejected["label_not_after_prediction"], 1)
        self.assertEqual(rejected["label_outside_extraction"], 1)
        self.assertEqual(pipeline["train"]["n"], 3)

    def test_duplicate_keys_are_rejected(self):
        rows = fixtures() + [row("a", 1, 1, 3)]
        with self.assertRaisesRegex(ValueError, "duplicate key"):
            fit(rows, ordinal_windows(), "fixture-v1", COLUMN)

    def test_non_finite_values_are_rejected_not_imputed(self):
        rows = fixtures() + [
            {"entity": "n", "step": 1, "target_step": 2,
             "features": {COLUMN: float("nan")}, "target": 5, "segment": "fixture"},
            {"entity": "o", "step": 1, "target_step": 2,
             "features": {COLUMN: 5}, "target": float("inf"), "segment": "fixture"},
        ]
        pipeline = fit(rows, ordinal_windows(), "fixture-v1", COLUMN)
        rejected = pipeline["train"]["coverage"]["rejected"]
        self.assertEqual(rejected["feature_not_finite"], 1)
        self.assertEqual(rejected["label_not_finite"], 1)

    def test_freeze_changes_with_dataset_feature_and_protocol(self):
        base = fit(fixtures(), ordinal_windows(), "fixture-v1", COLUMN)["config_hash"]
        other_dataset = fit(fixtures(), ordinal_windows(), "fixture-v2", COLUMN)["config_hash"]
        self.assertNotEqual(base, other_dataset)

        with self.assertRaises(ValueError):
            fit(fixtures(), ordinal_windows(), "fixture-v1", COLUMN, protocol="INVENTED")

    def test_artifact_links_dataset_config_and_code(self):
        pipeline = fit(fixtures(), ordinal_windows(), "fixture-v1", COLUMN)
        artifact = pipeline["artifact"]
        self.assertIn("fixture-v1", artifact["model_version"])
        self.assertIn(pipeline["config_hash"][:12], artifact["model_version"])
        self.assertIn(pipeline["config"]["code_version"], artifact["model_version"])

    def test_dated_protocol_requires_evidenced_instants(self):
        windows = (
            Window("TRAIN", 1, 1, clock(1), clock(1), clock(2)),
            Window("VALIDATION", 2, 2, clock(3), clock(3), clock(4)),
            Window("TEST", 3, 3, clock(5), clock(5), clock(6)),
        )
        validate_windows(windows)

        rows = []
        for item in fixtures():
            rows.append({
                **item,
                "prediction_at": clock(item["step"] * 2 - 1),
                "feature_ready_at": clock(item["step"] * 2 - 1),
                "ready_at": clock(item["step"] * 2),
            })
        pipeline = fit(rows, windows, "fixture-v1", COLUMN, protocol=PROTOCOL_DATED)
        self.assertEqual(pipeline["artifact"]["protocol"], PROTOCOL_DATED)
        self.assertEqual(pipeline["artifact"]["use_status"], "CANDIDATE")

    def test_dated_protocol_refuses_missing_clocks(self):
        with self.assertRaisesRegex(ValueError, "ORDINAL_EXPERIMENTAL"):
            validate_windows(ordinal_windows())

    def test_ordinal_windows_must_not_overlap_in_business_order(self):
        with self.assertRaises(ValueError):
            validate_ordinal_windows((
                Window("TRAIN", 1, 3),
                Window("VALIDATION", 3, 4),
                Window("TEST", 5, 6),
            ))

    def test_scoring_uses_the_frozen_projection(self):
        pipeline = fit(fixtures(), ordinal_windows(), "fixture-v1", COLUMN)
        candidate = score_candidate(
            pipeline["artifact"], {COLUMN: 10},
            entity_key="entity-1", prediction_at=clock(7), horizon=1,
            input_cut="A1+7", dataset_version="fixture-v1", run_id="run-1",
            generated_at=clock(8), operation_id="op-1", input_hash="abc",
        )
        self.assertAlmostEqual(candidate["result_num"], 21.0)
        self.assertEqual(candidate["status"], "CANDIDATE")
        self.assertEqual(candidate["use_status"], "EXPERIMENTAL")
        self.assertEqual(candidate["model_version"], pipeline["artifact"]["model_version"])


if __name__ == "__main__":
    unittest.main()
