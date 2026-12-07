"""Exercise the actual view filters with synthetic inputs, without Snowflake."""

import re
import sqlite3
import unittest
from pathlib import Path


SQL = Path(__file__).resolve().parents[1] / "sql" / "m2" / "10_savings_interface.sql"
AUDIT = SQL.with_name("20_verify_savings_interface.sql")
SOURCE_SHA = "81070218dbae0d14185456e6511b6e19f72748eba706de0885fb67f73c5756d1"

OR_REPLACE = re.compile(r"CREATE OR REPLACE SECURE VIEW ([\w.]+)(?: COPY GRANTS)? AS")


def sqlite_script(sql):
    """Emulate Snowflake OR REPLACE (atomic drop+create) and drop qualification."""
    translated = OR_REPLACE.sub(r"DROP VIEW IF EXISTS \1;\nCREATE VIEW \1 AS", sql)
    return translated.replace("EXAMEN_G9.DEV_I1.", "")


class SavingsInterfaceTests(unittest.TestCase):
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

    def test_release_always_replaces_and_never_uses_if_not_exists(self):
        self.assertNotIn("IF NOT EXISTS", self.release_sql.upper())
        self.assertIn("OR REPLACE SECURE VIEW", self.release_sql)

    def test_the_release_never_grants_privileges(self):
        for path in SQL.parent.glob("*.sql"):
            code = "\n".join(line for line in path.read_text(encoding="utf-8").splitlines()
                             if not line.strip().startswith("--")).upper()
            for forbidden in ("GRANT ", "CREATE ROLE", "ALTER ROLE", "CREATE USER",
                              "DROP ROLE"):
                self.assertNotIn(forbidden, code,
                                 msg=f"{path.name} issues {forbidden.strip()}")

    def test_exact_grain_scope_and_observed_zero(self):
        self.deploy()
        self.db.executemany("INSERT INTO M1_STG_SAVINGS VALUES (?, ?, ?, ?)", [
            ("a", "period_1", 1, 0), ("a", "period_1", 2, None), ("a", "period_1", 12, 1),
            ("b", "period_7", 8, 1), ("b", "period_7", 9, 1), ("b", "period_7", 11, 2),
            ("b", "period_7", 12, 1), ("t", "period_9", 10, 1),
            ("x", "period_6", 10, 1), ("y", "period_8", 10, 1),
        ])
        rows = self.db.execute("SELECT * FROM V_M2_SAVINGS_INPUT_V1 ORDER BY 1, 3")
        self.assertEqual([c[0].lower() for c in rows.description],
                         ["entity_key", "cohort_id", "relative_month", "savings_index"])
        self.assertEqual(rows.fetchall(), [("a", 1, 1, 0), ("a", 1, 2, None),
                                          ("b", 7, 9, 1), ("b", 7, 11, 2)])
        self.assertEqual(self.scope_violations(), 0)

    def test_mismatched_manifest_fails_closed(self):
        self.deploy()
        self.db.execute("UPDATE M1_MANIFEST SET SHA256 = 'different'")
        self.assertEqual(self.db.execute("SELECT * FROM V_M2_SAVINGS_METADATA_V1").fetchall(), [])
        self.assertEqual(self.db.execute("SELECT * FROM V_M2_SAVINGS_INPUT_V1").fetchall(), [])

    def test_metadata_has_only_authorized_phases_and_expected_populations(self):
        self.deploy()
        rows = self.db.execute("""
            SELECT dataset_version, input_cut, cohort_id, authorized_phase,
                   expected_cohort_entities, expected_visible_rows
            FROM V_M2_SAVINGS_METADATA_V1 ORDER BY cohort_id
        """).fetchall()
        self.assertEqual([r[2] for r in rows], [1, 2, 3, 4, 5, 7])
        self.assertEqual({(r[0], r[1]) for r in rows}, {("m1-liab-v1", "m2-savings-ordinal-v1")})
        self.assertEqual({r[3] for r in rows[:-1]}, {"BUILD"})
        self.assertEqual(rows[-1][3:], ("VALIDATION", 88113, 257193))

    def test_release_replaces_a_stale_permissive_view(self):
        self.db.executescript("""
            CREATE VIEW V_M2_SAVINGS_INPUT_V1 AS
            SELECT ID AS ENTITY_KEY, PERIOD AS COHORT_ID, MONTH AS RELATIVE_MONTH,
                   SAVINGS_INDEX
            FROM M1_STG_SAVINGS;
        """)
        self.db.executemany("INSERT INTO M1_STG_SAVINGS VALUES (?, ?, ?, ?)", [
            ("a", "period_1", 1, 0), ("t", "period_9", 10, 1), ("r", "period_6", 4, None),
        ])
        self.assertEqual(self.scope_violations(), 3)
        self.deploy()
        self.assertEqual(self.scope_violations(), 0)
        self.assertEqual(self.db.execute(
            "SELECT ENTITY_KEY, COHORT_ID, RELATIVE_MONTH, SAVINGS_INDEX "
            "FROM V_M2_SAVINGS_INPUT_V1 ORDER BY 1").fetchall(), [("a", 1, 1, 0)])

    def test_release_is_idempotent(self):
        rows = [("a", "period_1", 1, 0), ("b", "period_7", 9, 2)]
        self.deploy()
        self.db.executemany("INSERT INTO M1_STG_SAVINGS VALUES (?, ?, ?, ?)", rows)
        first = self.db.execute("SELECT * FROM V_M2_SAVINGS_INPUT_V1 ORDER BY 1, 3").fetchall()
        self.deploy()
        second = self.db.execute("SELECT * FROM V_M2_SAVINGS_INPUT_V1 ORDER BY 1, 3").fetchall()
        self.assertEqual(first, second)
        self.assertEqual(self.scope_violations(), 0)

    def test_scope_audit_counts_null_and_reserved_keys_as_violations(self):
        self.deploy()
        self.db.execute("DROP VIEW V_M2_SAVINGS_INPUT_V1")
        self.db.execute("CREATE TABLE V_M2_SAVINGS_INPUT_V1 "
                        "(COHORT_ID INTEGER, RELATIVE_MONTH INTEGER)")
        self.db.executemany("INSERT INTO V_M2_SAVINGS_INPUT_V1 VALUES (?, ?)",
                            [(1, 1), (7, 9), (7, 11), (9, 10), (None, 10), (7, None), (None, None)])
        self.assertEqual(self.scope_violations(), 4)


if __name__ == "__main__":
    unittest.main()
