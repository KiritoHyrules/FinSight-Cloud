"""Regression tests for the remote orchestrator's ordering and path handling."""

import contextlib
import hashlib
import io
import json
import sys
import tempfile
import unittest
from pathlib import Path

from scripts import m1_remote


def temp_extract() -> tuple[Path, str]:
    handle = tempfile.NamedTemporaryFile("wb", suffix=".csv.gz", delete=False)
    handle.write(b"period,month,id,savings_index\nperiod_1,1,abc,2.5\n")
    handle.close()
    path = Path(handle.name)
    return path, hashlib.sha256(path.read_bytes()).hexdigest()


def run_main(argv):
    out = io.StringIO()
    with contextlib.redirect_stdout(out), contextlib.redirect_stderr(io.StringIO()):
        try:
            code = m1_remote.main(argv)
        except SystemExit as exit_signal:
            code = exit_signal.code
            return (code if isinstance(code, int) else 1), out.getvalue()
    return code, out.getvalue()


class OrchestrationTests(unittest.TestCase):
    def setUp(self):
        self.path, self.digest = temp_extract()
        self.addCleanup(self.path.unlink)

    def base(self, *extra):
        return ["--dataset-version", "m1-liab-v1", "--file", str(self.path),
                "--sha256", self.digest, "--authorization", "I2-REF-TEST", *extra]

    def test_put_uri_uses_forward_slashes_and_a_file_scheme(self):
        uri = m1_remote.put_uri(self.path)
        self.assertTrue(uri.startswith("file://"))
        self.assertNotIn("\\", uri)
        self.assertIn("/", uri)

    def test_blocks_parse_nested_json_without_splitting(self):
        stdout = '[{"A": [1, 2]}, {"B": {"C": [3]}}]\n[{"D": 4}]'
        blocks = m1_remote._blocks(stdout)
        self.assertEqual(blocks[0][0]["A"], [1, 2])
        self.assertEqual(blocks[1][0]["D"], 4)

    def test_staged_size_parser_reads_list_output(self):
        stdout = '[{"name":"a.gz","size":78768778,"md5":"x"},{"name":"b","size":2}]'
        self.assertEqual(m1_remote.parse_list_bytes(stdout), 78768780)

    def test_stage_order_puts_the_upload_before_the_build(self):
        code, out = run_main(self.base("--stage", "all",
                                       "--dry-run"))
        self.assertEqual(code, 0)
        report = json.loads(out)
        order = [entry["action"] for entry in report["log"]]
        self.assertLess(order.index("PUT"), order.index("M1_BUILD_DATASET"))
        self.assertIn("COPY INTO", order)
        self.assertLess(order.index("COPY INTO"), order.index("M1_BUILD_DATASET"))
        self.assertLess(order.index("M1_BUILD_DATASET"), order.index("M1_QUALITY_GATE"))
        self.assertLess(order.index("M1_QUALITY_GATE"), order.index("fitted"))
        self.assertNotIn("frozen", order)
        self.assertNotIn("scored", order)

    def test_reserved_evaluation_is_never_part_of_all(self):
        code, out = run_main(self.base("--stage", "all",
                                       "--dry-run"))
        self.assertEqual(code, 0)
        self.assertNotIn("holdout", json.loads(out)["stages"])

    def test_placeholders_and_missing_preconditions_are_refused(self):
        code, _ = run_main(["--dataset-version", "v", "--file", str(self.path),
                            "--sha256", self.digest, "--authorization", "pending"])
        self.assertEqual(code, 1)

        code, _ = run_main(self.base("--stage", "freeze", "--dry-run"))
        self.assertEqual(code, 1)

        code, _ = run_main(self.base("--stage", "holdout", "--dry-run"))
        self.assertEqual(code, 1)

    def test_hash_mismatch_is_refused_before_any_statement(self):
        code, _ = run_main(["--dataset-version", "v", "--file", str(self.path),
                            "--sha256", "deadbeef", "--authorization", "I2-REF-TEST"])
        self.assertEqual(code, 1)

    def test_bootstrap_installs_all_procedures_before_any_call(self):
        from unittest.mock import patch

        with patch.object(m1_remote, "snow_sql", return_value=("", [])) as snow:
            code, out = run_main(self.base("--stage", "bootstrap"))
        self.assertEqual(code, 0, out)
        self.assertEqual(
            [call.kwargs["file"].name for call in snow.call_args_list],
            ["00_bootstrap.sql", "20_dataset.sql", "30_gate.sql", "40_fit.sql",
             "41_freeze.sql", "50_holdout.sql"],
        )
        self.assertTrue(all(len(call.args) == 1 for call in snow.call_args_list))

    def test_freeze_requires_an_explicit_artifact_identity(self):
        from unittest.mock import patch

        with patch.object(m1_remote, "snow_sql") as snow:
            code, _ = run_main(self.base("--stage", "freeze", "--freeze-by", "REVIEWER"))
        self.assertEqual(code, 1)
        snow.assert_not_called()

    def test_all_refuses_a_standalone_freeze_run_id(self):
        from unittest.mock import patch

        with patch.object(m1_remote, "snow_sql") as snow:
            code, _ = run_main(self.base("--stage", "all", "--freeze-run-id", "run"))
        self.assertNotEqual(code, 0)
        snow.assert_not_called()

    def test_blank_audit_id_cannot_open_selection(self):
        from unittest.mock import patch

        for audit_id in ("", " \t"):
            with self.subTest(audit_id=audit_id), patch.object(
                m1_remote, "snow_sql"
            ) as snow, patch.object(m1_remote, "call_tagged") as call:
                call.return_value = ({"run_id": "unexpected"}, "qid")
                code, _ = run_main(self.base(
                    "--stage", "holdout", "--holdout-freeze", "a" * 64,
                    "--audit-id", audit_id,
                ))
                self.assertNotEqual(code, 0)
                snow.assert_not_called()
                call.assert_not_called()

    def test_standalone_freeze_sends_exact_config_run_and_artifact(self):
        from unittest.mock import patch

        frozen = {"frozen": True}
        blocks = [[{"M1_FREEZE_CONFIG": json.dumps(frozen)}], [{"CALL_QUERY_ID": "qid"}]]
        with patch.object(m1_remote, "snow_sql", return_value=("", blocks)) as snow:
            code, out = run_main(self.base(
                "--stage", "freeze", "--freeze-by", "REVIEWER",
                "--freeze-config", "a" * 64,
                "--freeze-run-id", "11111111-2222-3333-4444-555555555555",
                "--freeze-artifact-version", "m1-ols-v1",
            ))
        self.assertEqual(code, 0, out)
        statement = snow.call_args_list[1].args[1]
        for value in ("a" * 64, "11111111-2222-3333-4444-555555555555", "m1-ols-v1", self.digest):
            self.assertIn(value, statement)
        self.assertEqual(json.loads(out)["log"][-1]["action"], "frozen")

    # --- holdout discipline -------------------------------------------------

    def _stub(self, acceptance):
        size = self.path.stat().st_size

        def fake_snow(connection, statement=None, *, file=None):
            text = statement or ""
            if text.startswith("LIST @"):
                return ('[{"name": "a.gz", "size": %d}]' % size, [])
            if "M1_BUILD_DATASET" in text:
                return ("", [[{"M1_BUILD_DATASET": "BUILT: 1 feature rows, 1 label rows."}]])
            if "M1_QUALITY_GATE" in text:
                return ("", [[{"M1_QUALITY_GATE": json.dumps(
                    {"passed": True, "checks": [], "failures": []})}]])
            if "M1_FREEZE_CONFIG" in text:
                return ("", [[{"M1_FREEZE_CONFIG": json.dumps(
                    {"frozen": True, "config_hash": "hash-1"})}]])
            if file is not None and Path(file).name == "10_ingest.sql":
                return ("", [[{"CHECK_NAME": "ROWS", "OBSERVED": 1, "EXPECTED": 1}]])
            return ("", [])

        def fake_call(connection, tag, statement):
            return ({"run_id": "run-1", "config_hash": "hash-1",
                     "model_version": "m1-x", "use_status": "EXPERIMENTAL",
                     "holdout_read": False, "n_train": 10, "n_validation": 5,
                     "validation": {"acceptance": acceptance,
                                    "model_mae": 2.0, "persistence_mae": 1.0}},
                    "qid-1")

        return fake_snow, fake_call

    def _run_all(self, acceptance):
        fake_snow, fake_call = self._stub(acceptance)
        original = (m1_remote.snow_sql, m1_remote.call_tagged)
        m1_remote.snow_sql, m1_remote.call_tagged = fake_snow, fake_call
        try:
            code, out = run_main(self.base("--stage", "all"))
        finally:
            m1_remote.snow_sql, m1_remote.call_tagged = original
        self.assertEqual(code, 0, out)
        report = json.loads(out)
        return [entry["action"] for entry in report["log"]], report

    def test_missing_the_criterion_keeps_the_reserved_partition_sealed(self):
        actions, report = self._run_all("EXPERIMENTAL_BASELINE_PREFERRED")
        self.assertNotIn("frozen", actions)
        self.assertNotIn("scored", actions)
        self.assertNotIn("holdout", report["stages"])

    def test_passing_the_criterion_stops_after_validation(self):
        actions, report = self._run_all("EXPERIMENTAL_ADOPTED")
        self.assertNotIn("frozen", actions)
        self.assertNotIn("scored", actions)
        self.assertEqual(report["stages"], ["bootstrap", "register", "upload", "ingest",
                                           "build", "gate", "fit"])

    def test_a_multiline_statement_is_folded_onto_one_line(self):
        seen = {}

        class Completed:
            returncode = 0
            stdout = "[]"
            stderr = ""

        def fake_run(command, **kwargs):
            seen["command"] = command
            return Completed()

        original = (m1_remote.subprocess.run, m1_remote.snow_executable)
        m1_remote.subprocess.run = fake_run
        m1_remote.snow_executable = lambda: "snow"
        try:
            m1_remote.snow_sql("conn", "\n        INSERT INTO T (A, B)\n        VALUES (1, 2)\n        ")
        finally:
            m1_remote.subprocess.run, m1_remote.snow_executable = original
        # Only the first line of a -q argument is executed, so the whole statement has
        # to arrive on one line.
        self.assertEqual(seen["command"][-1], "INSERT INTO T (A, B) VALUES (1, 2)")
        self.assertNotIn("\n", seen["command"][-1])

    def test_the_cli_is_kept_non_interactive_when_output_is_captured(self):
        env = m1_remote.cli_env()
        if not sys.stdout.isatty():
            self.assertEqual(env["TERM"], "dumb")
            self.assertEqual(env["NO_COLOR"], "1")

    def test_the_call_query_id_is_persisted_as_evidence(self):
        fake_snow, fake_call = self._stub("EXPERIMENTAL_ADOPTED")
        statements = []

        def recording_snow(connection, statement=None, *, file=None):
            statements.append(statement or "")
            return fake_snow(connection, statement=statement, file=file)

        original = (m1_remote.snow_sql, m1_remote.call_tagged)
        m1_remote.snow_sql, m1_remote.call_tagged = recording_snow, fake_call
        try:
            run_main(self.base("--stage", "fit"))
        finally:
            m1_remote.snow_sql, m1_remote.call_tagged = original
        inserts = [s for s in statements if "M1_CALL_EVIDENCE" in s]
        self.assertEqual(len(inserts), 1)
        self.assertIn("qid-1", inserts[0])
        self.assertIn("FINSIGHT_I1_M1_FIT_RUN", inserts[0])


if __name__ == "__main__":
    unittest.main()
