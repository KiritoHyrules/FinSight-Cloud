"""Structural guards for the M1 scoring boundary.

These do not execute Snowflake SQL. They pin the shape that makes the boundary
safe, because the risk here is a future edit that reopens it: a direct grant on
the feature table, a reserved cohort reaching the whitelist, or a coefficient
view that resolves by config hash alone.
"""

import unittest
from pathlib import Path

SQL = Path(__file__).resolve().parents[1] / "sql" / "m1" / "60_scoring_interface.sql"


class ScoringInterfaceTests(unittest.TestCase):
    def setUp(self):
        self.text = SQL.read_text(encoding="utf-8")
        self.code = "\n".join(
            line for line in self.text.splitlines() if not line.strip().startswith("--")
        )

    def test_both_views_are_secure(self):
        self.assertEqual(self.code.count("CREATE OR REPLACE SECURE VIEW"), 2)

    def test_the_file_never_grants(self):
        for forbidden in ("GRANT ", "CREATE ROLE", "ALTER ROLE"):
            self.assertNotIn(forbidden, self.code,
                             msg=f"the scoring interface file issues {forbidden.strip()}")

    def test_the_reserved_cohort_is_absent_by_construction(self):
        self.assertNotIn("period_9", self.code)
        self.assertIn("'period_7'", self.code)

    def test_labels_and_evidence_are_unreachable(self):
        for forbidden in ("M1_LABELS", "M1_EVAL", "M1_HOLDOUT", "M1_QUALITY",
                          "M1_CALL_EVIDENCE WHERE"):
            self.assertNotIn(forbidden, self.code,
                             msg=f"scoring input reaches {forbidden}")

    def test_features_come_through_the_view_not_the_table_grant(self):
        self.assertIn("FROM EXAMEN_G9.DEV_I1.M1_FEATURES f", self.code)
        self.assertIn("JOIN authorized a", self.code)

    def test_coefficients_select_the_frozen_artifact_unambiguously(self):
        self.assertIn("a.MODEL_VERSION = fz.ARTIFACT_VERSION", self.code)
        self.assertIn("a.CODE_VERSION = fz.CODE_VERSION", self.code)
        self.assertIn("a.DATASET_HASH = fz.DATASET_HASH", self.code)
        self.assertIn("e.STAGE = 'fit'", self.code)
        self.assertIn("QUALIFY COUNT(*) OVER () = 1", self.code)

    def test_the_manifest_gate_fails_closed(self):
        self.assertIn("HAVING COUNT(*) = 1", self.code)
        self.assertIn("81070218dbae0d14185456e6511b6e19f72748eba706de0885fb67f73c5756d1",
                      self.code)


if __name__ == "__main__":
    unittest.main()
