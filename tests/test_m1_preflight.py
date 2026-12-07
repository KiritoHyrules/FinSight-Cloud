from datetime import datetime, timezone
import unittest

from models.m1.preflight import Window, feature_vector, validate_windows


def utc(day):
    return datetime(2026, 1, day, tzinfo=timezone.utc)


class M1PreflightTests(unittest.TestCase):
    def setUp(self):
        self.windows = (
            Window("TRAIN", 1, 2, utc(1), utc(2), utc(3)),
            Window("VALIDATION", 3, 3, utc(4), utc(4), utc(5)),
            Window("TEST", 4, 4, utc(6), utc(6), utc(7)),
        )

    def test_window_gates_use_business_order_and_utc_cutoffs(self):
        validate_windows(self.windows)
        for invalid in (
            self.windows[:2],
            (self.windows[0], Window("VALIDATION", 2, 3, utc(4), utc(4), utc(5)), self.windows[2]),
            (Window("TRAIN", 1, 2, utc(1), utc(2), utc(5)), *self.windows[1:]),
            (Window("TRAIN", 1, 2, utc(1), utc(2), utc(3).replace(tzinfo=None)), *self.windows[1:]),
        ):
            with self.subTest(invalid=invalid), self.assertRaises(ValueError):
                validate_windows(invalid)

    def test_scoring_requires_an_exact_ordered_feature_projection(self):
        self.assertEqual(feature_vector({"b": None, "a": 0}, ("a", "b")), (0, None))
        for row, columns in (
            ({"a": 0, "target": 1}, ("a",)),
            ({"a": 0}, ("a", "b")),
            ({"a": 0}, ("a", "a")),
            ({}, ()),
        ):
            with self.subTest(row=row, columns=columns), self.assertRaises(ValueError):
                feature_vector(row, columns)
