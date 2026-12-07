"""Offline regressions for Snowflake procedure entry guards."""

import hashlib
import json
import unittest
from pathlib import Path


SQL = Path(__file__).resolve().parents[1] / "sql" / "m1"


def handler(name):
    namespace = {}
    exec(compile((SQL / name).read_text(encoding="utf-8").split("$$")[1],
                 name, "exec"), namespace)
    return namespace["run"]


def routine(name, symbol):
    return handler(name).__globals__[symbol]


class Row(dict):
    def as_dict(self):
        return self


class FitWithoutGate:
    def sql(self, text, params=None):
        self.result = []
        if "FROM EXAMEN_G9.DEV_I1.M1_MANIFEST" in text:
            self.result = [Row(SHA256="source-hash")]
        elif "M1_FIT_INPUT_IDENTITY" in text:
            self.result = [Row(INPUT_HASH="current-input")]
        elif "M1_GATE_PASSES" not in text:
            raise AssertionError(f"Fit reached an unguarded statement: {text}")
        return self

    def collect(self):
        return self.result


class FitGateTests(unittest.TestCase):
    def test_no_successful_gate_refuses_before_loading_training_rows(self):
        with self.assertRaisesRegex(ValueError, "quality gate"):
            handler("40_fit.sql")(FitWithoutGate(), "dataset", "ORDINAL_B", "SAVINGS_LAG0")


class FitSession:
    """Minimal session that lets the fit run reach its recorded evidence."""

    def __init__(self, input_hash):
        self.input_hash = input_hash
        self.result = []

    def sql(self, text, params=None):
        query = " ".join(str(text).split())
        self.result = []
        if query.startswith("SELECT SHA256 FROM EXAMEN_G9.DEV_I1.M1_MANIFEST"):
            self.result = [Row(SHA256="source-hash")]
        elif query.startswith("SELECT INPUT_HASH FROM EXAMEN_G9.DEV_I1.M1_FIT_INPUT_IDENTITY"):
            self.result = [Row(INPUT_HASH=self.input_hash)]
        elif query.startswith("SELECT 1 FROM EXAMEN_G9.DEV_I1.M1_GATE_PASSES"):
            self.result = [[1]]
        elif "FROM EXAMEN_G9.DEV_I1.M1_PHASES" in query:
            self.result = [Row(PHASE="TRAIN", PERIODS="1,2,3,4,5"),
                           Row(PHASE="VALIDATION", PERIODS="7"),
                           Row(PHASE="TEST", PERIODS="9")]
        elif "CROSS JOIN m" in query:
            self.result = [Row(N=7, AX=1.0, AY=2.0, SXY=3.0, SXX=4.0)]
        elif query.startswith("SELECT SEGMENT, N, MODEL_MAE, PERSISTENCE_MAE"):
            self.result = [Row(SEGMENT=None, N=3, MODEL_MAE=1.0, PERSISTENCE_MAE=2.0),
                           Row(SEGMENT="POSITIVE_SAVINGS", N=3, MODEL_MAE=1.0,
                               PERSISTENCE_MAE=2.0)]
        elif query.startswith("SELECT UUID_STRING()"):
            self.result = [["run-id"]]
        elif query.startswith("SELECT CURRENT_SESSION()"):
            self.result = [["session-id"]]
        elif query.startswith("SELECT CURRENT_QUERY_TAG()"):
            self.result = [["tag"]]
        elif query.startswith("SELECT LAST_QUERY_ID()"):
            self.result = [["insert-query-id"]]
        return self

    def collect(self):
        return self.result


class FitDigestTests(unittest.TestCase):
    """The frozen hash must pin the effective input, not only the dataset."""

    def fit(self, input_hash):
        return json.loads(handler("40_fit.sql")(
            FitSession(input_hash), "dataset", "ORDINAL_B", "SAVINGS_LAG0"))

    def test_a_different_effective_input_yields_a_different_config_hash(self):
        self.assertNotEqual(self.fit("input-a")["config_hash"],
                            self.fit("input-b")["config_hash"])

    def test_the_same_effective_input_yields_the_same_config_hash(self):
        self.assertEqual(self.fit("input-a")["config_hash"],
                         self.fit("input-a")["config_hash"])



class WrongExecutor:
    def sql(self, text, params=None):
        if text == "SELECT CURRENT_USER()":
            self.result = [["NOT_I1"]]
        elif text.startswith("SELECT EXECUTOR"):
            self.result = [["I1"]]
        else:
            raise AssertionError("Unauthorized caller reached internal evidence or data")
        return self

    def collect(self):
        return self.result


class HoldoutEntryTests(unittest.TestCase):
    def test_only_the_assigned_executor_can_open_the_holdout(self):
        with self.assertRaisesRegex(ValueError, "assigned executor"):
            handler("50_holdout.sql")(WrongExecutor(), "dataset", "config", None)


class ReservationSession:
    def __init__(self, *, prior=(), updated=1, report=False):
        self.prior, self.updated, self.report = list(prior), updated, report
        self.statements = []

    def sql(self, text, params=None):
        statement = " ".join(text.split())
        self.statements.append((statement, params))
        self.result = []
        if statement.startswith("UPDATE "):
            self.result = [[self.updated]]
        elif statement.startswith("SELECT e.RUN_ID"):
            self.result = self.prior
        elif "FROM EXAMEN_G9.DEV_I1.M1_HOLDOUT_REPORTS" in statement and self.report:
            self.result = [[1]]
        return self

    def collect(self):
        return self.result


class ReservationTests(unittest.TestCase):
    reserve = staticmethod(routine("50_holdout.sql", "reserve"))

    def test_selection_locks_then_commits_the_claim_before_returning(self):
        session = ReservationSession()
        self.reserve(session, "data", "hash", "ORDINAL_B", "SELECTION", "SELECTION", "run")
        texts = [text for text, _ in session.statements]
        self.assertEqual(texts[0], "BEGIN TRANSACTION")
        self.assertTrue(texts[1].startswith("UPDATE EXAMEN_G9.DEV_I1.M1_RESERVATION_LOCK"))
        self.assertTrue(texts[-2].startswith("INSERT INTO EXAMEN_G9.DEV_I1.M1_HOLDOUT_EVALS"))
        self.assertEqual(session.statements[-2][1], ["hash", "SELECTION", "SELECTION", "run"])
        self.assertEqual(texts[-1], "COMMIT")

    def test_prior_claim_refuses_selection_even_with_a_different_config(self):
        session = ReservationSession(prior=[["old-run", "old-config", "SELECTION", "SELECTION"]])
        with self.assertRaisesRegex(ValueError, "already reserved"):
            self.reserve(session, "data", "hash", "ORDINAL_B", "SELECTION", "SELECTION", "run")
        self.assertEqual(session.statements[-1][0], "ROLLBACK")
        self.assertFalse(any(text.startswith("INSERT") for text, _ in session.statements))

    def test_audit_needs_an_evidenced_report_and_a_fresh_audit_id(self):
        selection = ["original-run", "hash", "SELECTION", "SELECTION"]
        for report, prior, message in [
            (False, [selection], "completed"),
            (True, [selection, ["audit-run", "hash", "AUDIT_REPRODUCTION", "audit-1"]], "already been used"),
        ]:
            with self.subTest(message=message):
                session = ReservationSession(prior=prior, report=report)
                with self.assertRaisesRegex(ValueError, message):
                    self.reserve(session, "data", "hash", "ORDINAL_B",
                                 "AUDIT_REPRODUCTION", "audit-1", "new-run")
                self.assertEqual(session.statements[-1][0], "ROLLBACK")


class HoldoutCoverageTests(unittest.TestCase):
    def test_unlabeled_segment_keeps_zero_coverage_and_null_mae(self):
        snapshot = dict(
            schema="m1-freeze-snapshot/v1", config_hash="cfg",
            artifact_version="model", fit_run_id="fit",
            config=dict(dataset_version="data", dataset_hash="sha",
                        protocol_variant="ORDINAL_B", procedure_version="m1-fit-2"),
            slope=1, intercept=0, grid=[[9, "TEST", 11, 11]],
            fit_input_hash="fit-hash", test_input_hash="test-hash",
            validation_decision="EXPERIMENTAL_BASELINE_PREFERRED",
        )
        notes = json.dumps(dict(snapshot=snapshot, sha256=hashlib.sha256(
            json.dumps(snapshot, sort_keys=True).encode()).hexdigest()))

        class Session(ReservationSession):
            def sql(self, text, params=None):
                super().sql(text, params)
                q = self.statements[-1][0]
                if q == "SELECT CURRENT_USER()" or q.startswith("SELECT EXECUTOR"):
                    self.result = [["I1"]]
                elif q.startswith("SELECT * FROM"):
                    self.result = [Row(NOTES=notes, DATASET_VERSION="data", DATASET_HASH="sha",
                                       CODE_VERSION="m1-fit-2", ARTIFACT_VERSION="model",
                                       PROTOCOL_VARIANT="ORDINAL_B", PROTOCOL="ORDINAL_EXPERIMENTAL")]
                elif q.startswith("SELECT 1 FROM EXAMEN_G9.DEV_I1.M1_MANIFEST"):
                    self.result = [[1]]
                elif q.startswith(("SELECT UUID_STRING()", "SELECT CURRENT_SESSION()",
                                   "SELECT CURRENT_QUERY_TAG()")):
                    self.result = [["id"]]
                elif "GROUPING SETS" in q:
                    assert any(statement == "COMMIT" for statement, _ in self.statements)
                    self.result = [Row(SEGMENT=segment, CANDIDATES=candidates, N=n,
                                       INPUT_HASH="test-hash", MODEL_MAE=mae, PERSISTENCE_MAE=mae,
                                       OLS_LOSS_EXAMPLE="{}", PERSISTENCE_LOSS_EXAMPLE="{}")
                                   for segment, candidates, n, mae in (
                                       (None, 4, 3, 1.5), ("POSITIVE_SAVINGS", 3, 3, 1.5),
                                       ("ZERO_SAVINGS", 1, 0, None))]
                return self

        session = Session()
        report = json.loads(handler("50_holdout.sql")(session, "data", "cfg", None))
        segment = next(r for r in report["test"]["by_segment"] if r["SEGMENT"] == "ZERO_SAVINGS")
        self.assertEqual(segment["coverage"], 0)
        self.assertIsNone(segment["MODEL_MAE"])
        self.assertIsNone(segment["PERSISTENCE_MAE"])
        self.assertTrue(any(q.startswith("INSERT INTO EXAMEN_G9.DEV_I1.M1_HOLDOUT_REPORTS")
                            for q, _ in session.statements))


class FreezeArtifactConfigTests(unittest.TestCase):
    """A historic digest is only reconcilable with the shape that produced it."""

    config_fn = staticmethod(routine("41_freeze.sql", "artifact_config"))
    acceptance = routine("41_freeze.sql", "ACCEPTANCE")
    phases = {"TRAIN": "1,2,3,4,5", "VALIDATION": "7", "TEST": "9"}
    body = {"protocol": "ORDINAL_EXPERIMENTAL", "protocol_variant": "ORDINAL_B",
            "dataset_hash": "source-hash", "feature_columns": ["SAVINGS_LAG0"]}

    def legacy_config(self, code_version="m1-fit-2"):
        return {
            "model_task": "M1", "protocol": "ORDINAL_EXPERIMENTAL",
            "protocol_variant": "ORDINAL_B", "dataset_version": "m1-liab-v1",
            "dataset_hash": "source-hash", "feature_columns": ["SAVINGS_LAG0"],
            "primary_metric": "MAE",
            "estimator": "univariate_ols_with_persistence_baseline",
            "acceptance": self.acceptance, "windows": self.phases,
            "procedure_version": code_version,
        }

    def digest(self, config):
        return hashlib.sha256(
            json.dumps(config, sort_keys=True).encode("utf-8")).hexdigest()

    def reconcile(self, body, code_version, config):
        requested = {"config_hash": self.digest(config), "dataset_hash": "source-hash"}
        return self.config_fn(dict(body), "m1-liab-v1", "ORDINAL_B",
                              {"CODE_VERSION": code_version}, requested, dict(self.phases))

    def test_a_legacy_artifact_reconciles_and_says_its_input_was_verified_later(self):
        config, provenance = self.reconcile(self.body, "m1-fit-2",
                                            self.legacy_config("m1-fit-2"))
        self.assertEqual(provenance, "VERIFIED_AT_FREEZE_ONLY")
        self.assertNotIn("fit_input_hash", config)

    def test_a_legacy_artifact_cannot_claim_input_provenance(self):
        body = dict(self.body, config={"fit_input_hash": "fit-hash"})
        with self.assertRaisesRegex(ValueError, "legacy artifact"):
            self.reconcile(body, "m1-fit-2", self.legacy_config("m1-fit-2"))

    def test_a_current_artifact_without_a_recorded_input_is_refused(self):
        with self.assertRaisesRegex(ValueError, "did not record"):
            self.reconcile(self.body, "m1-fit-3", self.legacy_config("m1-fit-3"))

    def test_a_current_artifact_hashes_its_recorded_input(self):
        body = dict(self.body, config={"fit_input_hash": "fit-hash"})
        config = dict(self.legacy_config("m1-fit-3"), fit_input_hash="fit-hash")
        reconciled, provenance = self.reconcile(body, "m1-fit-3", config)
        self.assertEqual(provenance, "RECORDED_AT_FIT_TIME")
        self.assertEqual(reconciled["fit_input_hash"], "fit-hash")
        self.assertNotEqual(self.digest(config), self.digest(self.legacy_config("m1-fit-3")))
