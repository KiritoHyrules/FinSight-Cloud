import pathlib
import unittest


SQL_PATH = pathlib.Path("sql/publicacion/04_procedimiento_publicacion.sql")


class PublishGuardTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.sql = SQL_PATH.read_text(encoding="utf-8")
        batch = cls.sql.index(
            "CREATE OR REPLACE PROCEDURE EXAMEN_G9.DEV_I2.O2_PUBLISH_PUBLICATION("
        )
        start = cls.sql.index("R4/T1 · guarda previa a la promoción", batch)
        end = cls.sql.index("V_PUBLICATION_ID := UUID_STRING();", start)
        cls.batch = batch
        cls.guard = cls.sql[start:end]

    def test_guard_recomputes_with_candidate_semantics(self):
        self.assertIn("O2_CANONICAL_PAYLOAD_HASH_ORDINAL", self.guard)
        self.assertGreaterEqual(self.guard.count("'CANDIDATE', 'EXPERIMENTAL'"), 2)
        self.assertNotIn("'PUBLISHED', 'EXPERIMENTAL'", self.guard)
        self.assertNotIn("'CANDIDATE', 'PUBLISHED'", self.guard)

    def test_guard_rejects_null_or_mismatched_hashes(self):
        self.assertIn("payload_hash IS NULL", self.guard)
        self.assertIn("IS DISTINCT FROM", self.guard)
        self.assertIn("V_BAD_PAYLOAD_HASH > 0", self.guard)
        self.assertIn("RETURN 'VALIDATION_BLOCKED'", self.guard)
        self.assertIn("publication and pointer untouched", self.guard)

    def test_guard_runs_before_publication_and_pointer_update(self):
        guard_index = self.sql.index(
            "R4/T1 · guarda previa a la promoción", self.batch
        )
        insert_index = self.sql.index(
            "INSERT INTO EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED", guard_index
        )
        pointer_index = self.sql.index(
            "UPDATE EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER", guard_index
        )
        self.assertLess(guard_index, insert_index)
        self.assertLess(guard_index, pointer_index)


if __name__ == "__main__":
    unittest.main()
