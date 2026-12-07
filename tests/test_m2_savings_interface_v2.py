"""Exercise the reserved-cohort V2 views with synthetic inputs, without Snowflake."""

import re
import sqlite3
import unittest
from pathlib import Path

SQL = Path(__file__).resolve().parents[1] / "sql" / "m2" / "30_savings_interface_v2.sql"
AUDIT = SQL.with_name("31_verify_savings_interface_v2.sql")
V1 = SQL.with_name("10_savings_interface.sql")
SOURCE_SHA = "81070218dbae0d14185456e6511b6e19f72748eba706de0885fb67f73c5756d1"

OR_REPLACE = re.compile(r"CREATE OR REPLACE SECURE VIEW ([\w.]+)(?: COPY GRANTS)? AS")


def sqlite_script(sql):
    translated = OR_REPLACE.sub(r"DROP VIEW IF EXISTS \1;\nCREATE VIEW \1 AS", sql)
    return translated.replace("EXAMEN_G9.DEV_I1.", "")


class ReservedInterfaceTests(unittest.TestCase):
    def setUp(self):
        self.db = sqlite3.connect(":memory:")
        self.addCleanup(self.db.close)
        self.db.executescript("""
            CREATE TABLE M1_MANIFEST (DATASET_VERSION TEXT, SHA256 TEXT);
            CREATE TABLE M1_STG_SAVINGS (ID TEXT, PERIOD TEXT, MONTH INTEGER, SAVINGS_INDEX REAL);
        """)
        self.db.execute("INSERT INTO M1_MANIFEST VALUES (?, ?)", ("m1-liab-v1", SOURCE_SHA))
        self.release_sql = SQL.read_text(encoding="utf-8")

    def deploy(self):
        self.db.executescript(sqlite_script(self.release_sql))

    def scope_violations(self):
        text = AUDIT.read_text(encoding="utf-8")
        statement = text.rstrip().rsplit(";", 2)[-2]
        query = statement[statement.index("SELECT"):].replace("EXAMEN_G9.DEV_I1.", "")
        return self.db.execute(query).fetchone()[0]

    def test_v2_is_independent_from_v1(self):
        v1 = V1.read_text(encoding="utf-8")
        self.assertNotIn("V_M2_SAVINGS_INPUT_V1", self.release_sql)
        self.assertNotIn("V_M2_SAVINGS_METADATA_V1", self.release_sql)
        self.assertIn("V_M2_SAVINGS_INPUT_V1", v1)
        self.assertNotIn("V_M2_SAVINGS_INPUT_V2", v1)

    def test_release_always_replaces_and_never_uses_if_not_exists(self):
        self.assertNotIn("IF NOT EXISTS", self.release_sql.upper())
        self.assertEqual(self.release_sql.count("OR REPLACE SECURE VIEW"), 2)

    def test_the_file_never_grants(self):
        code = "\n".join(line for line in self.release_sql.splitlines()
                         if not line.strip().startswith("--")).upper()
        for forbidden in ("GRANT ", "CREATE ROLE", "ALTER ROLE"):
            self.assertNotIn(forbidden, code)

    def test_only_the_reserved_cohort_and_window_are_exposed(self):
        self.deploy()
        self.db.executemany("INSERT INTO M1_STG_SAVINGS VALUES (?, ?, ?, ?)", [
            ("a", "period_9", 9, 0), ("a", "period_9", 10, 1), ("a", "period_9", 11, 2),
            ("a", "period_9", 12, 3), ("b", "period_9", 8, 1),
            ("c", "period_8", 10, 1), ("d", "period_1", 10, 1),
        ])
        rows = self.db.execute("SELECT * FROM V_M2_SAVINGS_INPUT_V2 ORDER BY 1, 3")
        self.assertEqual([c[0].lower() for c in rows.description],
                         ["entity_key", "cohort_id", "relative_month", "savings_index"])
        self.assertEqual(rows.fetchall(), [("a", 9, 9, 0), ("a", 9, 10, 1), ("a", 9, 11, 2)])
        self.assertEqual(self.scope_violations(), 0)

    def test_metadata_is_versioned_and_expects_the_reserved_population(self):
        self.deploy()
        rows = self.db.execute("""
            SELECT dataset_version, input_cut, cohort_id, authorized_phase,
                   expected_cohort_entities, expected_source_rows, expected_visible_rows
            FROM V_M2_SAVINGS_METADATA_V2
        """).fetchall()
        self.assertEqual(rows, [("m1-liab-v1", "m2-savings-ordinal-v2", 9,
                                 "RESERVED_FINAL_EVALUATION", 89361, 1016010, 263939)])

    def test_mismatched_manifest_fails_closed(self):
        self.deploy()
        self.db.execute("UPDATE M1_MANIFEST SET SHA256 = 'different'")
        self.assertEqual(self.db.execute("SELECT * FROM V_M2_SAVINGS_METADATA_V2").fetchall(), [])
        self.assertEqual(self.db.execute("SELECT * FROM V_M2_SAVINGS_INPUT_V2").fetchall(), [])

    def test_scope_audit_counts_month_twelve_and_other_cohorts(self):
        self.deploy()
        self.db.execute("DROP VIEW V_M2_SAVINGS_INPUT_V2")
        self.db.execute("CREATE TABLE V_M2_SAVINGS_INPUT_V2 (COHORT_ID INTEGER, RELATIVE_MONTH INTEGER)")
        self.db.executemany("INSERT INTO V_M2_SAVINGS_INPUT_V2 VALUES (?, ?)",
                            [(9, 9), (9, 11), (9, 12), (7, 10), (None, 10), (9, None)])
        self.assertEqual(self.scope_violations(), 4)


if __name__ == "__main__":
    unittest.main()
