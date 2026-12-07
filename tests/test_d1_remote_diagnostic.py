import sqlite3
import unittest
from pathlib import Path


SQL = Path(__file__).resolve().parents[1] / "sql/datasets/diagnostics/d1_preflight.sql"


class D1DiagnosticTests(unittest.TestCase):
    def setUp(self):
        self.db = sqlite3.connect(":memory:")
        self.addCleanup(self.db.close)
        self.db.executescript("""
            CREATE TABLE D1_INPUT_PREDICTIONS (
                prediction_id, entity_key, prediction_at, target_period, horizon);
            CREATE TABLE D1_INPUT_REQUIREMENTS (prediction_id, source_key, feature_period);
            CREATE TABLE D1_INPUT_FEATURES (
                source_key, entity_key, feature_period, available_at, cut_access_at, feature_value);
            CREATE TABLE D1_INPUT_LABELS (
                entity_key, target_period, horizon, available_at, cut_access_at, mature_at, label_value);
            CREATE TABLE D1_INPUT_WINDOWS (phase, starts_at, ends_before, label_as_of);
            INSERT INTO D1_INPUT_WINDOWS VALUES
                ('TRAIN','01','03','03'), ('VALIDATION','03','05','05'), ('TEST','05','07','08');
            INSERT INTO D1_INPUT_PREDICTIONS VALUES
                ('a','e','02','p1','h'), ('b','e','04','p2','h'),
                ('c','e','06','p3','h'), ('d','f','06','p3','h'), ('e','g','06','p3','h');
            INSERT INTO D1_INPUT_REQUIREMENTS VALUES
                ('a','s','m'), ('b','s','m'), ('c','s','m'), ('d','s','m'), ('e','s','m');
            INSERT INTO D1_INPUT_FEATURES VALUES
                ('s','e','m','01','01',0), ('s','e','m','02','03',-1),
                ('s','e','m','05','05',8), ('s','e','m','05','05',9),
                ('s','f','m','07','07',1), ('s','g','m','01','01',NULL),
                ('s','g','m',NULL,'01',5);
            INSERT INTO D1_INPUT_LABELS VALUES
                ('e','p1','h','03','03','03',2), ('e','p2','h','05','05','06',3),
                ('e','p3','h','07','07','08',4), ('e','p3','other','07','07','08',9),
                ('f','p3','h','07','09','08',5), ('g','p3','h','07','07','08',6);
        """)

    def metrics(self):
        return {
            (section, primary, secondary, metric): count
            for section, primary, secondary, metric, count in self.db.execute(
                SQL.read_text(encoding="utf-8")
            )
        }

    def test_reconstructibility_labels_and_join_counts(self):
        rows = self.metrics()
        for key, expected in {
            ("SOURCE", "s", "m", "OBSERVED_ROWS"): 7,
            ("SOURCE", "s", "m", "UNKNOWN_AVAILABILITY_ROWS"): 1,
            ("SOURCE_AVAILABLE_AT", "s", "m", "03"): 1,
            ("PREDICTION", "02", "h", "FEATURE_ZERO"): 1,
            ("PREDICTION", "04", "h", "FEATURE_NEGATIVE"): 1,
            ("PREDICTION", "02", "h", "FEATURE_LATER_ROWS"): 3,
            ("PREDICTION", "06", "h", "FEATURE_TIE"): 1,
            ("PREDICTION", "06", "h", "FEATURE_NO_ELIGIBLE_VERSION"): 1,
            ("PREDICTION", "06", "h", "FEATURE_EXPLICIT_NULL"): 1,
            ("LABEL", "02", "h", "EXACT_KEY_ROWS"): 1,
            ("LABEL", "02", "h", "OTHER_PERIOD_OR_HORIZON_ROWS"): 3,
            ("WINDOW", "TRAIN", "", "ELIGIBLE"): 1,
            ("WINDOW", "VALIDATION", "", "IMMATURE_LABEL"): 1,
            ("WINDOW", "TEST", "", "LABEL_NOT_AVAILABLE"): 1,
            ("WINDOW", "TEST", "", "ELIGIBLE"): 0,
        }.items():
            self.assertEqual(rows[key], expected, key)

    def test_bad_splits_and_ambiguous_prediction_grain_cannot_be_feasible(self):
        self.db.execute("UPDATE D1_INPUT_WINDOWS SET starts_at = '02' WHERE phase = 'VALIDATION'")
        rows = self.metrics()
        self.assertEqual(rows["PREFLIGHT", "", "", "VALID_WINDOW_PLAN"], 0)
        self.assertEqual(rows["WINDOW", "TRAIN", "", "ELIGIBLE"], 0)
        self.db.execute("UPDATE D1_INPUT_WINDOWS SET starts_at = '03' WHERE phase = 'VALIDATION'")
        self.db.execute("INSERT INTO D1_INPUT_PREDICTIONS VALUES ('z','e','02','p1','h')")
        rows = self.metrics()
        self.assertEqual(rows["PREFLIGHT", "", "", "AMBIGUOUS_PREDICTION_ROWS"], 2)
        self.assertEqual(rows["WINDOW", "TRAIN", "", "ELIGIBLE"], 0)

    def test_absence_is_distinct_from_late_or_unverifiable_rows(self):
        self.db.executescript("""
            INSERT INTO D1_INPUT_PREDICTIONS VALUES ('f0','absent','06','p3','h');
            INSERT INTO D1_INPUT_REQUIREMENTS VALUES ('f0','s','m');
            INSERT INTO D1_INPUT_PREDICTIONS VALUES ('g0','unknown','06','p3','h');
            INSERT INTO D1_INPUT_REQUIREMENTS VALUES ('g0','s','m');
            INSERT INTO D1_INPUT_FEATURES VALUES ('s','unknown','m','01',NULL,3);
        """)
        rows = self.metrics()
        self.assertEqual(rows["PREDICTION", "06", "h", "FEATURE_NO_SOURCE_ROW"], 1)
        self.assertEqual(rows["PREDICTION", "06", "h", "FEATURE_NO_ELIGIBLE_VERSION"], 2)
        self.assertEqual(rows["PREDICTION", "06", "h", "FEATURE_LATER_ROWS"], 1)
        self.assertEqual(rows["PREDICTION", "06", "h", "FEATURE_EXPLICIT_NULL"], 1)
