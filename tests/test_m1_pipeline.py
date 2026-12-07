from datetime import datetime, timezone
import unittest

from models.m1.pipeline import fit_and_evaluate, score_candidate
from models.m1.preflight import Window


def clock(day):
    return datetime(2026, 1, day, tzinfo=timezone.utc)


def rows():
    return [
        {"entity": e, "step": step, "prediction_at": clock(day), "feature_ready_at": clock(day),
         "ready_at": clock(day + 1),
         "features": {"last_savings": x}, "target": y, "segment": "fixture"}
        for e, step, day, x, y in (
            ("a", 1, 1, 1, 3), ("b", 1, 1, 2, 5), ("c", 1, 1, 3, 7),
            ("a", 2, 3, 4, 9), ("a", 3, 5, 5, 100), ("b", 3, 5, None, 12),
        )
    ]


class M1PipelineTests(unittest.TestCase):
    def test_same_population_train_only_and_versioned_scoring(self):
        windows = tuple(
            Window(phase, step, step, clock(day), clock(day), clock(day + 1))
            for phase, step, day in (("TRAIN", 1, 1), ("VALIDATION", 2, 3), ("TEST", 3, 5))
        )
        result = fit_and_evaluate(rows(), windows, "fixture-v1", "last_savings")
        self.assertEqual(result["artifact"]["slope"], 2)
        self.assertEqual(result["artifact"]["intercept"], 1)
        self.assertEqual(result["metrics"]["TEST"]["overall"]["eligible"], 1)
        self.assertEqual(result["metrics"]["TEST"]["overall"]["candidates"], 2)
        self.assertEqual(result["metrics"]["TEST"]["overall"]["model_mae"], 89)
        self.assertEqual(result["metrics"]["TEST"]["by_segment"]["fixture"]["persistence_mae"], 95)
        output = score_candidate(
            result["artifact"], {"last_savings": 5}, entity_key="a", prediction_at=clock(5),
            horizon="P1M", input_cut="fixture-cut", dataset_version="fixture-v2", run_id="run",
            generated_at=clock(6), operation_id="a" * 64, input_hash="b" * 64,
        )
        self.assertEqual((output["result_num"], output["status"], output["use_status"]), (11, "CANDIDATE", "EXPERIMENTAL"))
        self.assertIsNone(output["result_label"])
        self.assertEqual(output["model_version"], result["artifact"]["model_version"])

    def test_no_metrics_in_experimental_mode_and_mature_labels_required(self):
        train = Window("TRAIN", 1, 1, clock(1), clock(1), clock(2))
        experiment = fit_and_evaluate(rows()[:3], (train,), "fixture-v1", "last_savings", experimental=True)
        self.assertEqual(experiment["metrics"], {})
        data = rows()[:3]
        data[0]["ready_at"] = clock(4)
        data[1]["ready_at"] = None
        with self.assertRaises(ValueError):
            fit_and_evaluate(data, (train,), "fixture-v1", "last_savings", experimental=True)
