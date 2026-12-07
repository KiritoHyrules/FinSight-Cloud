"""Regression tests for the remote orchestrator's ordering and path handling."""

import contextlib
import hashlib
import io
import json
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
        code, out = run_main(self.base("--stage", "all", "--freeze-by", "ADOLFO_CANALES",
                                       "--dry-run"))
        self.assertEqual(code, 0)
        report = json.loads(out)
        order = [entry["action"] for entry in report["log"]]
        self.assertLess(order.index("PUT"), order.index("M1_BUILD_DATASET"))
        self.assertIn("COPY INTO", order)
        self.assertLess(order.index("COPY INTO"), order.index("M1_BUILD_DATASET"))
        self.assertLess(order.index("M1_BUILD_DATASET"), order.index("M1_QUALITY_GATE"))
        self.assertLess(order.index("M1_QUALITY_GATE"), order.index("fitted"))
        self.assertLess(order.index("fitted"), order.index("frozen"))
        self.assertNotIn("scored", order)

    def test_reserved_evaluation_is_never_part_of_all(self):
        code, out = run_main(self.base("--stage", "all", "--freeze-by", "ADOLFO_CANALES",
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


if __name__ == "__main__":
    unittest.main()
