"""Regression tests for the temporal protocol choice and cohort-based selection.

These are the failures the review asked us to detect:

* a protocol whose validation instants are not forward of training;
* pooled cohorts hidden behind aliased ordinal instants;
* a month-12 row slipping into a predictor population;
* a holdout opened twice, or an audit run that alters the frozen artifact.
"""

import unittest

from models.m1.pipeline import (
    evaluate_holdout,
    fit,
    reproduce_holdout,
)
from models.m1.preflight import (
    PROTOCOL_ORDINAL,
    Window,
    ordinal_separation,
    validate_ordinal_windows,
)
from models.m1.protocols import PROTOCOL_A, PROTOCOL_B, get

COLUMN = "last_savings"


def cohort_row(entity, period, month, x, y, segment="fixture"):
    return {
        "entity": entity,
        "period": period,
        "month": month,
        "step": period + month - 13,
        "target_step": period + month - 12,
        "features": {COLUMN: x},
        "target": y,
        "segment": segment,
    }


class ProtocolChoiceTests(unittest.TestCase):
    def test_both_protocols_validate_and_keep_cohorts_disjoint(self):
        for protocol in (PROTOCOL_A, PROTOCOL_B):
            with self.subTest(protocol=protocol.name):
                protocol.validate()
                documented = protocol.documented_properties()
                self.assertTrue(documented["cohort_order_forward"])
                self.assertTrue(documented["cohorts_disjoint"])
                self.assertFalse(
                    set(documented["train_cohorts"]) & set(documented["test_cohorts"])
                )

    def test_protocol_b_is_strictly_forward_on_every_boundary(self):
        separation = PROTOCOL_B.separation()
        self.assertEqual(separation["validation_minus_train_last_label"], 1)
        self.assertEqual(separation["test_minus_validation_last_label"], 1)
        self.assertEqual(separation["validation_instants_at_or_before_train_last"], 0)
        self.assertEqual(separation["test_instants_at_or_before_validation_last"], 0)

    def test_protocol_a_admits_that_most_validation_instants_are_not_forward(self):
        separation = PROTOCOL_A.separation()
        self.assertEqual(separation["protocol"], "ORDINAL_A")
        self.assertGreater(separation["validation_instants_at_or_before_train_last"], 0)
        self.assertGreater(separation["test_instants_at_or_before_validation_last"], 0)
        # And the backward distance proves it, not just the count.
        self.assertLess(separation["test_minus_validation_last_label"], 0)

    def test_protocol_b_excludes_periods_6_and_8_by_name(self):
        self.assertEqual(PROTOCOL_B.excluded_periods(), (6, 8))
        self.assertEqual(PROTOCOL_A.excluded_periods(), ())

    def test_overlapping_cohorts_are_refused(self):
        windows = (
            Window("TRAIN", 0, 0, periods=(1, 2), months=(11,)),
            Window("VALIDATION", 0, 0, periods=(2,), months=(11,)),
            Window("TEST", 0, 0, periods=(3,), months=(11,)),
        )
        with self.assertRaisesRegex(ValueError, "must not be shared"):
            validate_ordinal_windows(windows)

    def test_month_twelve_cannot_be_a_predictor(self):
        windows = (
            Window("TRAIN", 0, 0, periods=(1,), months=(11,)),
            Window("VALIDATION", 0, 0, periods=(2,), months=(12,)),
            Window("TEST", 0, 0, periods=(3,), months=(11,)),
        )
        with self.assertRaisesRegex(ValueError, "no observable"):
            validate_ordinal_windows(windows)

    def test_declared_step_range_must_match_the_cohort_grid(self):
        windows = (
            Window("TRAIN", -11, 3, periods=(1, 2, 3, 4, 5)),
            Window("VALIDATION", 5, 5, periods=(7,), months=(11,)),
            Window("TEST", 7, 7, periods=(9,), months=(11,)),
        )
        validate_ordinal_windows(windows)
        lied = (windows[0], Window("VALIDATION", 4, 5, periods=(7,), months=(11,)), windows[2])
        with self.assertRaisesRegex(ValueError, "declared step range"):
            validate_ordinal_windows(lied)

    def test_separation_is_reported_not_assumed(self):
        separation = ordinal_separation(PROTOCOL_B.windows())
        self.assertEqual(separation["validation_prediction_range"], [5, 5])
        self.assertEqual(separation["test_prediction_range"], [7, 7])


class CohortSelectionTests(unittest.TestCase):
    def fixtures(self):
        return [
            cohort_row("a", 1, 1, 1, 3),
            cohort_row("b", 1, 2, 2, 5),
            cohort_row("c", 2, 1, 3, 7),
            cohort_row("v", 7, 11, 4, 9),
            # Aliased instant: period 6 month 12 also lands on index 5, exactly where
            # the validation instant sits. Instant-based selection would pool it in.
            cohort_row("alias", 6, 12, 999, 0),
            # Same cohort as validation but the wrong month.
            cohort_row("wrongmonth", 7, 10, 777, 0),
            cohort_row("t", 9, 11, 4, 9),
        ]

    def test_validation_selects_one_cohort_and_one_month_only(self):
        pipeline = fit(
            self.fixtures(), PROTOCOL_B.windows(), "fixture-v1", COLUMN,
            extraction_last_step=8, variant=PROTOCOL_B.name,
        )
        self.assertEqual(pipeline["train"]["n"], 3)
        self.assertEqual(pipeline["validation"]["metrics"]["n"], 1)
        self.assertAlmostEqual(pipeline["validation"]["metrics"]["model_mae"], 0.0)
        self.assertEqual(pipeline["artifact"]["protocol_variant"], "ORDINAL_B")

    def test_instant_only_windows_would_have_pooled_the_alias(self):
        instant_windows = (
            Window("TRAIN", -11, -10),
            Window("VALIDATION", 5, 5),
            Window("TEST", 7, 7),
        )
        pooled = fit(
            self.fixtures(), instant_windows, "fixture-v1", COLUMN, extraction_last_step=8
        )
        self.assertEqual(pooled["validation"]["metrics"]["n"], 2)

    def test_missing_label_is_a_counted_exclusion_not_a_failure(self):
        rows = self.fixtures() + [
            {"entity": "nolabel", "period": 7, "month": 11, "step": 5,
             "target_step": 6, "features": {COLUMN: 4}, "target": None,
             "segment": "fixture"},
        ]
        pipeline = fit(
            rows, PROTOCOL_B.windows(), "fixture-v1", COLUMN,
            extraction_last_step=8, variant=PROTOCOL_B.name,
        )
        coverage = pipeline["validation"]["coverage"]
        self.assertEqual(coverage["candidates"], 2)
        self.assertEqual(coverage["eligible"], 1)
        self.assertEqual(coverage["rejected"]["label_missing"], 1)


class HoldoutDisciplineTests(unittest.TestCase):
    def pipeline(self):
        rows = [
            cohort_row("a", 1, 1, 1, 3),
            cohort_row("b", 1, 2, 2, 5),
            cohort_row("c", 2, 1, 3, 7),
            cohort_row("v", 7, 11, 4, 9),
            cohort_row("t", 9, 11, 4, 9),
        ]
        return rows, fit(
            rows, PROTOCOL_B.windows(), "fixture-v1", COLUMN,
            extraction_last_step=8, variant=PROTOCOL_B.name,
        )

    def test_holdout_is_scored_once_then_auditable_by_identifier(self):
        rows, pipeline = self.pipeline()
        digest = pipeline["config_hash"]

        selection = evaluate_holdout(pipeline, rows, digest, extraction_last_step=8)
        self.assertEqual(selection["purpose"], "SELECTION")
        self.assertIsNone(selection["audit_id"])

        with self.assertRaisesRegex(ValueError, "already evaluated"):
            evaluate_holdout(pipeline, rows, digest, extraction_last_step=8)

        artifact_before = dict(pipeline["artifact"])
        audit = reproduce_holdout(
            pipeline, rows, digest, "audit-2026-12-06", extraction_last_step=8
        )
        self.assertEqual(audit["purpose"], "AUDIT_REPRODUCTION")
        self.assertEqual(audit["audit_id"], "audit-2026-12-06")
        self.assertEqual(audit["metrics"], selection["metrics"])
        self.assertEqual(pipeline["artifact"]["slope"], artifact_before["slope"])
        self.assertEqual(pipeline["artifact"]["model_version"], artifact_before["model_version"])

    def test_audit_needs_an_identifier_and_a_prior_selection(self):
        rows, pipeline = self.pipeline()
        digest = pipeline["config_hash"]
        with self.assertRaisesRegex(ValueError, "selection pass"):
            reproduce_holdout(pipeline, rows, digest, "audit-1", extraction_last_step=8)
        evaluate_holdout(pipeline, rows, digest, extraction_last_step=8)
        with self.assertRaisesRegex(ValueError, "non-empty audit"):
            reproduce_holdout(pipeline, rows, digest, "   ", extraction_last_step=8)

    def test_freeze_hash_covers_the_protocol_variant(self):
        rows = [cohort_row("a", 1, 1, 1, 3), cohort_row("b", 1, 2, 2, 5)]
        windows = PROTOCOL_B.windows()
        plain = fit(rows, windows, "fixture-v1", COLUMN, extraction_last_step=8)
        named = fit(rows, windows, "fixture-v1", COLUMN, extraction_last_step=8,
                    variant="ORDINAL_B")
        self.assertNotEqual(plain["config_hash"], named["config_hash"])

    def test_unknown_protocol_variant_is_not_invented(self):
        with self.assertRaises(ValueError):
            get("ORDINAL_C")

    def test_regime_stays_experimental(self):
        _, pipeline = self.pipeline()
        self.assertEqual(pipeline["artifact"]["protocol"], PROTOCOL_ORDINAL)
        self.assertEqual(pipeline["artifact"]["use_status"], "EXPERIMENTAL")


if __name__ == "__main__":
    unittest.main()
