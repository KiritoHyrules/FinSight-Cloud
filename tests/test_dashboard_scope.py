"""Regression checks for dashboard scope and selection exports."""

import csv
import importlib.util
import io
import sys
import unittest
from pathlib import Path
from unittest.mock import MagicMock, Mock, call, patch


class DashboardScopeTest(unittest.TestCase):
    def setUp(self):
        app_dir = Path(__file__).resolve().parents[1] / "app"
        spec = importlib.util.spec_from_file_location(
            "dashboard_under_test", app_dir / "finsight_dashboard.py"
        )
        self.app = importlib.util.module_from_spec(spec)
        self.ui = Mock()
        self.ui.user.user_name = "VISITOR"
        self.ui.checkbox.return_value = False
        context = Mock()
        self.session = context.get_active_session.return_value
        with patch.dict(sys.modules, {
            "streamlit": self.ui,
            "snowflake.snowpark.context": context,
            "x0_consumer": Mock(),
        }):
            spec.loader.exec_module(self.app)

    def test_restricted_selection_queries_only_its_segment_and_exports_its_kpis(self):
        self.ui.selectbox.return_value = "C1"
        self.ui.columns.return_value = [Mock(), Mock()]
        self.session.sql.return_value.collect.return_value = [{"K03": 0.123456789, "K04": -0.05}]
        config = '{"viewers":{"VISITOR":{"scope":"segment","auth_segment_id":"V"}}}'
        with patch.object(self.app.Path, "read_text", return_value=config):
            self.app.main()
        self.session.sql.assert_called_once_with(
            self.app.SEGMENT_KPI_QUERY, params=["C1", "period_1", "V", "V"]
        )
        row = next(csv.DictReader(io.StringIO(self.ui.download_button.call_args.args[1])))
        self.assertEqual(row, {
            "cut_id": "C1", "period": "period_1", "scope": "segment",
            "K03": "0.123456789", "K04": "-0.05",
            "auth_segment_id": "V", "savings_month_from": "11", "savings_month_to": "12",
        })

    def test_restricted_drilldown_uses_the_same_scope_and_selected_month(self):
        self.ui.selectbox.side_effect = ["C2", 12]
        self.ui.columns.return_value = [Mock(), Mock()]
        self.ui.checkbox.return_value = True
        self.session.sql.return_value.collect.side_effect = [
            [{"K03": 0.4, "K04": 0.2}],
            [{"PRODUCT_CODE": "P1", "SAVINGS_ROWS": 3, "SAVINGS_SUM": 12}],
        ]
        config = '{"viewers":{"VISITOR":{"scope":"segment","auth_segment_id":"U"}}}'
        with patch.object(self.app.Path, "read_text", return_value=config):
            self.app.main()

        self.assertEqual(self.session.sql.call_args_list, [
            call(self.app.SEGMENT_KPI_QUERY, params=["C2", "period_1", "U", "U"]),
            call(self.app.SAVINGS_DETAIL_QUERY, params=["C2", "period_1", "U", "U", 12]),
        ])
        self.ui.table.assert_called_once_with(
            [{"Producto": "P1", "Filas de ahorro": 3, "Suma del índice de ahorro": 12}]
        )

    def test_unknown_visitor_stops_before_query_or_export(self):
        self.ui.stop.side_effect = SystemExit
        config = '{"authorized_user":"VISITOR","viewers":{"OTHER":{"scope":"full"}}}'
        with patch.object(self.app.Path, "read_text", return_value=config):
            with self.assertRaises(SystemExit):
                self.app.main()
        self.session.sql.assert_not_called()
        self.ui.download_button.assert_not_called()

    def test_full_viewer_requires_two_distinct_governed_keys(self):
        for config in (
            '{"authorized_user":"VISITOR"}',
            '{"viewers":{"VISITOR":{"scope":"full"}}}',
            '{"viewers":{"VISITOR":{"scope":"full","auth_segment_ids":["U","U"]}}}',
        ):
            with self.subTest(config=config), patch.object(self.app.Path, "read_text", return_value=config):
                self.assertIsNone(self.app.viewer_scope())

    def test_full_export_preserves_cut_and_model_selection(self):
        for cut in ("C1", "C2"):
            with self.subTest(cut=cut):
                selection = self.app.selection_csv(
                    cut, 11, ("full", ("U", "V")), {"K03": 0.6},
                    {"M1": {"mean_num": 0.7}, "M2": {"index_low": 4}},
                )
                row = next(csv.DictReader(io.StringIO(selection)))
                self.assertEqual(row["cut_id"], cut)
                self.assertEqual(row["prediction_cohort"], "7")
                self.assertEqual(row["prediction_month"], "11")
                self.assertEqual(row["M1_mean_num"], "0.7")
                self.assertEqual(row["M2_index_low"], "4")
                self.assertNotIn("auth_segment_id", row)

    def test_incompatible_month_keeps_cut_and_shows_existing_alert(self):
        self.ui.selectbox.side_effect = ["C2", 10]
        self.ui.columns.side_effect = [[Mock() for _ in range(3)] for _ in range(2)] + [
            [MagicMock(), MagicMock()]
        ]
        kpis = {key: 0.5 for key in self.app.KPIS}
        self.session.sql.return_value.collect.side_effect = [
            [kpis],
            [],
            [{"PUBLISHED_AT": "2026-12-07 08:24:38.466", "ROW_COUNT": 170736,
              "AGE_MIN_PST": 7991, "AGE_MIN_UTC": 8471,
              "SESSION_TS": "2026-12-12 21:35:21 -08:00"}],
            [{"OBSERVED": 1500, "THRESHOLD": 1440, "ACTION": "Revisar publicación",
              "RESPONSIBLE": "I2", "CHECKED_AT": "2026-12-07"}],
        ]
        config = '{"viewers":{"VISITOR":{"scope":"full","auth_segment_ids":["U","V"]}}}'
        with patch.object(self.app.Path, "read_text", return_value=config):
            self.app.main()

        self.session.sql.assert_any_call(self.app.KPI_QUERY, params=["C2", "period_1", "U", "V"])
        self.assertEqual(self.ui.info.call_count, 2)
        self.ui.info.assert_called_with("Predicción no disponible")
        self.ui.warning.assert_any_call("Frescura real · 7991 min observados · umbral 1440 min")
        self.ui.warning.assert_any_call("Frescura · 1500 min observados · umbral 1440 min")
        self.ui.write.assert_any_call("Revisar publicación")
        row = next(csv.DictReader(io.StringIO(self.ui.download_button.call_args.args[1])))
        self.assertEqual(row["cut_id"], "C2")
        self.assertEqual(row["K03"], "0.5")
        self.assertEqual(row["M1_status"], "UNAVAILABLE")
        self.assertEqual(row["M2_status"], "UNAVAILABLE")
