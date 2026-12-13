import pathlib
import unittest


APP_PATH = pathlib.Path("app/finsight_dashboard.py")


class DashboardFreshnessTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.app = APP_PATH.read_text(encoding="utf-8")

    def test_real_freshness_uses_evidenced_zone_and_alternative(self):
        self.assertIn("REAL_FRESHNESS_QUERY", self.app)
        self.assertIn("CONVERT_TIMEZONE('America/Los_Angeles', 'UTC'", self.app)
        self.assertIn("AGE_MIN_PST", self.app)
        self.assertIn("AGE_MIN_UTC", self.app)
        self.assertIn("threshold = 1440", self.app)
        self.assertIn("show_real_freshness(session)", self.app)
        self.assertIn("no se modificó el timestamp ni se republicó", self.app)

    def test_real_alert_is_separate_from_controlled_f7_alert(self):
        main_start = self.app.index("def main():")
        real = self.app.index("show_real_freshness(session)", main_start)
        controlled = self.app.index("show_alert(session)", main_start)
        self.assertLess(real, controlled)
        self.assertIn("Escenario controlado F7", self.app)


if __name__ == "__main__":
    unittest.main()
