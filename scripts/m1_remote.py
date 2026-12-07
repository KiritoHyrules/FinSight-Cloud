"""Reproducible remote execution of the M1 pipeline in Snowflake, in the right order.

Stages are explicit and each one refuses to run without its preconditions:

    bootstrap -> register -> upload -> ingest -> build -> gate -> fit -> freeze -> holdout

The previous version built features from an empty stage because it ran the dataset DDL
before the upload. Here ``build`` is unreachable until ``ingest`` reports the manifest
row count, and ``fit`` is unreachable until the executable gate has passed.

Only objects inside EXAMEN_G9.DEV_I1 are touched. PC3 and PC4 are never written.

Requires the Snowflake CLI (``snow``) and a connection whose private-key passphrase is
already supplied out of band. No credential is read, printed or stored here.

Usage:
  python scripts/m1_remote.py --stage all --dataset-version m1-liab-v1 \\
      --file <path>/m1_liabilities_savings.csv.gz \\
      --sha256 81070218dbae0d14185456e6511b6e19f72748eba706de0885fb67f73c5756d1 \\
      --authorization "<I2 reference>" --protocol-variant ORDINAL_B
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SQL = ROOT / "sql" / "m1"

STAGES = ("bootstrap", "register", "upload", "ingest", "build", "gate",
          "fit", "freeze", "holdout")
BOOTSTRAP_FILES = ("00_bootstrap.sql", "20_dataset.sql", "30_gate.sql",
                   "40_fit.sql", "41_freeze.sql", "50_holdout.sql")

MIN_AUTHORIZATION = 8


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def snow_executable() -> str:
    """Windows CreateProcess does not search PATHEXT for a bare name; resolve it once."""
    override = os.environ.get("SNOW_CLI_PATH")
    if override:
        return override
    found = shutil.which("snow")
    if not found:
        raise StepFailed("The Snowflake CLI (snow) is not on PATH.")
    return found


def cli_env() -> dict:
    """Environment for the Snowflake CLI when its output is captured, not shown.

    The CLI renders failures with prompt_toolkit, which needs a real console. Under a
    pipe with TERM=xterm-256color it raises NoConsoleScreenBufferError and the SQL
    error we actually need is replaced by a terminal complaint.
    """
    env = dict(os.environ)
    if not sys.stdout.isatty():
        env["TERM"] = "dumb"
        env["NO_COLOR"] = "1"
    return env


def snow_sql(connection: str, statement: str | None = None, *, file: Path | None = None):
    """Run one statement or one script. Returns (stdout, parsed blocks).

    The CLI executes only the first line of a ``-q`` argument and rejects one that
    begins with whitespace (it reads the blank prefix as an interactive editor request
    and dies with NoConsoleScreenBufferError when output is captured). Statements are
    therefore folded onto one line, touching only whitespace adjacent to a newline so
    that string literals keep whatever spacing they were given.
    """
    command = [snow_executable(), "sql", "-c", connection, "--format", "json"]
    if file:
        command += ["-f", str(file)]
    else:
        text = re.sub(r"\s*\n\s*", " ", statement or "").strip()
        if not text:
            raise StepFailed("Refusing to run an empty statement.")
        command += ["-q", text]
    completed = subprocess.run(command, capture_output=True, text=True, env=cli_env())
    if completed.returncode != 0:
        target = str(file) if file else (statement or "")
        raise StepFailed(
            "snow sql failed ({}) running: {}\n{}".format(
                completed.returncode, target.strip().replace("\n", " ")[:300],
                (completed.stderr.strip() or completed.stdout.strip())[-2000:])
        )
    return completed.stdout, _blocks(completed.stdout)


class StepFailed(RuntimeError):
    pass


def _blocks(stdout: str) -> list:
    """Snowflake CLI emits one JSON document per statement; tolerate plain text."""
    decoder = json.JSONDecoder()
    text = stdout.strip()
    found: list = []
    index = 0
    while index < len(text):
        candidates = [p for p in (text.find("[", index), text.find("{", index)) if p != -1]
        if not candidates:
            break
        start = min(candidates)
        try:
            document, end = decoder.raw_decode(text, start)
        except json.JSONDecodeError:
            index = start + 1
            continue
        found.append(document if isinstance(document, list) else [document])
        index = end
    return found


def parse_list_bytes(stdout: str) -> int:
    sizes = [int(value) for value in re.findall(r'"size"\s*:\s*(\d+)', stdout)]
    if not sizes:
        raise StepFailed("Could not read the staged file size from LIST; "
                         "the gate cannot verify the load without it.")
    return sum(sizes)


def put_uri(path: Path) -> str:
    """Snowflake PUT wants a file:// URI; Windows paths use forward slashes."""
    return "file://" + str(path.resolve()).replace("\\", "/")


def call_json(blocks: list) -> dict:
    for row in iter_rows(blocks):
        for key in ("M1_FIT", "M1_QUALITY_GATE", "M1_FIT$1",
                    "M1_QUALITY_GATE$1", "M1_FREEZE_CONFIG", "M1_FREEZE_CONFIG$1",
                    "M1_EVALUATE_HOLDOUT$1", "M1_EVALUATE_HOLDOUT",
                    "M1_BUILD_DATASET"):
            if key in row:
                return json.loads(row[key])
        for value in row.values():
            if isinstance(value, str) and value.startswith("{"):
                try:
                    return json.loads(value)
                except json.JSONDecodeError:
                    continue
    raise StepFailed(f"Expected a JSON result from the procedure; got {blocks!r}"[:2000])


def iter_rows(blocks: list):
    """Yield dict rows, flattening the extra array level the CLI nests some results in."""
    for block in blocks:
        for item in block:
            for row in (item if isinstance(item, list) else [item]):
                if isinstance(row, dict):
                    yield row


def find_row(blocks: list, key: str, value):
    for row in iter_rows(blocks):
        if row.get(key) == value:
            return row
    return None


def row_with_key(blocks: list, key: str):
    for row in iter_rows(blocks):
        if key in row:
            return row
    return None


def sql_literal(value) -> str:
    """Quote a value for the small, fully-qualified evidence inserts."""
    if value is None:
        return "NULL"
    return "'" + str(value).replace("\\", "\\\\").replace("'", "''") + "'"


def call_tagged(connection: str, tag: str, statement: str):
    """Run a CALL with a real query tag and capture the CALL's own query id.

    A stored procedure can neither tag its own session nor see the id of its own
    CALL. Both facts live in the caller's session, so the caller sets the tag,
    issues the CALL, and reads LAST_QUERY_ID() in the same invocation, where it
    returns the id of the statement executed just before it: the CALL.
    """
    _, blocks = snow_sql(
        connection,
        f"ALTER SESSION SET QUERY_TAG = {sql_literal(tag)}; {statement}; "
        "SELECT LAST_QUERY_ID() AS CALL_QUERY_ID",
    )
    result = call_json(blocks)
    query_id_row = row_with_key(blocks, "CALL_QUERY_ID")
    if not query_id_row or not query_id_row["CALL_QUERY_ID"]:
        raise StepFailed("The CALL's query id could not be captured; evidence would be "
                         "incomplete and the run is not recorded.")
    return result, query_id_row["CALL_QUERY_ID"]


def record_call(connection: str, stage: str, tag: str,
                run_id: str, query_id: str, session_id=None) -> None:
    snow_sql(
        connection,
        """
        INSERT INTO EXAMEN_G9.DEV_I1.M1_CALL_EVIDENCE
          (RUN_ID, STAGE, QUERY_TAG, CALL_QUERY_ID, SESSION_ID)
        VALUES ({}, {}, {}, {}, {})
        """.format(sql_literal(run_id), sql_literal(stage), sql_literal(tag),
                   sql_literal(query_id),
                   sql_literal(session_id) if session_id else "NULL"),
    )


def first_row(blocks: list) -> dict:
    for row in reversed(list(iter_rows(blocks))):
        return row
    raise StepFailed(f"Expected a single row; got {blocks!r}"[:2000])


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--dataset-version", required=True)
    parser.add_argument("--file", required=True, type=Path)
    parser.add_argument("--sha256", required=True)
    parser.add_argument("--authorization", required=True,
                        help="I2 authorization reference; placeholder refuses to run")
    parser.add_argument("--protocol-variant", default="ORDINAL_B",
                        choices=("ORDINAL_A", "ORDINAL_B"))
    parser.add_argument("--connection", default="finsight_i1_rsa")
    parser.add_argument("--stage", default="all", choices=STAGES + ("all",),
                        help="all stops after VALIDATION; freeze and holdout are separate")
    parser.add_argument("--freeze-by", default=None,
                         help="responsible identity; required by the freeze stage")
    parser.add_argument("--freeze-config", help="exact configuration SHA-256 to freeze")
    parser.add_argument("--freeze-run-id", help="run ID of the previously fitted artifact")
    parser.add_argument("--freeze-artifact-version", help="model version of the selected artifact")
    parser.add_argument("--holdout-freeze", default=None,
                        help="config hash to open the reserved partition with")
    parser.add_argument("--audit-id", default=None,
                        help="identifier for an audit reproduction instead of a selection")
    parser.add_argument("--dry-run", action="store_true")
    return parser


def main(argv=None) -> int:
    args = build_parser().parse_args(argv)

    if args.stage != "freeze" and any(value is not None for value in
                                      (args.freeze_by, args.freeze_config, args.freeze_run_id,
                                       args.freeze_artifact_version)):
        raise SystemExit("Refusing: freeze options are valid only with --stage freeze.")
    if args.audit_id is not None and (args.stage != "holdout" or not args.audit_id.strip()):
        raise SystemExit("Refusing: --audit-id needs a non-empty identifier and --stage holdout.")

    if len(args.authorization.strip()) < MIN_AUTHORIZATION:
        raise SystemExit("Refusing: a real I2 authorization reference is required.")
    if not args.file.is_file():
        raise SystemExit(f"Refusing: extraction file not found: {args.file}")

    actual = sha256(args.file)
    if actual != args.sha256:
        raise SystemExit(f"Refusing: hash mismatch. expected {args.sha256}, got {actual}")

    # Neither validation outcome authorizes a freeze or a reserved evaluation.
    if args.stage == "all":
        wanted = {"bootstrap", "register", "upload", "ingest", "build", "gate",
                  "fit"}
    else:
        wanted = {args.stage}
    if args.stage == "freeze":
        if not all((value or "").strip() for value in
                   (args.freeze_by, args.freeze_config, args.freeze_run_id,
                    args.freeze_artifact_version)):
            raise SystemExit("Refusing: freeze needs --freeze-by, --freeze-config, "
                             "--freeze-run-id and --freeze-artifact-version.")
        if not re.fullmatch(r"[a-f0-9]{64}", args.freeze_config):
            raise SystemExit("Refusing: --freeze-config must be a lowercase SHA-256.")
    if args.stage == "holdout" and not args.holdout_freeze:
        raise SystemExit("Refusing: the holdout stage needs --holdout-freeze.")
    log: list[dict] = []
    config_hash = None

    def record(stage, action, **extra):
        entry = {"stage": stage, "action": action, **extra}
        log.append(entry)
        if not args.dry_run:
            print(json.dumps(entry, sort_keys=True), file=sys.stderr)

    try:
        if "bootstrap" in wanted:
            for name in BOOTSTRAP_FILES:
                record("bootstrap", "ddl", file=str(SQL / name))
                if not args.dry_run:
                    snow_sql(args.connection, file=SQL / name)

        if "register" in wanted:
            record("register", "manifest+phases", file=str(SQL / "01_manifest.sql"))
            if not args.dry_run:
                snow_sql(args.connection, file=SQL / "01_manifest.sql")

        if "upload" in wanted:
            uri = put_uri(args.file)
            record("upload", "PUT", uri=uri)
            if not args.dry_run:
                snow_sql(
                    args.connection,
                    f"PUT {sql_literal(uri)} @EXAMEN_G9.DEV_I1.M1_STG_SAVINGS_STAGE "
                    "AUTO_COMPRESS=FALSE OVERWRITE=FALSE",
                )
                stdout, _ = snow_sql(args.connection,
                                     "LIST @EXAMEN_G9.DEV_I1.M1_STG_SAVINGS_STAGE")
                staged = parse_list_bytes(stdout)
                local_bytes = args.file.stat().st_size
                record("upload", "staged_bytes", bytes=staged,
                       local_bytes=local_bytes, delta=staged - local_bytes)
                # Byte size is not identity: PUT re-packages the gzip. Only an
                # implausible difference is a stop; content identity is proven by the
                # fingerprint gate after COPY INTO.
                if staged <= 0 or abs(staged - local_bytes) > max(4096, local_bytes // 100):
                    raise StepFailed(
                        f"Staged size {staged} is implausible against local "
                        f"{local_bytes}; refusing to ingest."
                    )

        if "ingest" in wanted:
            record("ingest", "COPY INTO", file=str(SQL / "10_ingest.sql"))
            if not args.dry_run:
                _, blocks = snow_sql(args.connection, file=SQL / "10_ingest.sql")
                loaded = find_row(blocks, "CHECK_NAME", "ROWS")
                if not loaded:
                    raise StepFailed("The load verification did not report a row count.")
                record("ingest", "rows_loaded",
                       observed=loaded["OBSERVED"], expected=loaded["EXPECTED"])
                if int(loaded["OBSERVED"]) != int(loaded["EXPECTED"]):
                    raise StepFailed(
                        f"Loaded {loaded['OBSERVED']} rows, manifest expects "
                        f"{loaded['EXPECTED']}. Not building features from this load."
                    )

        if "build" in wanted:
            record("build", "ddl", file=str(SQL / "20_dataset.sql"))
            record("build", "M1_BUILD_DATASET")
            if not args.dry_run:
                snow_sql(args.connection, file=SQL / "20_dataset.sql")
                _, blocks = snow_sql(
                    args.connection,
                    "CALL EXAMEN_G9.DEV_I1.M1_BUILD_DATASET()",
                )
                outcome = list(first_row(blocks).values())[0]
                record("build", "result", result=str(outcome))
                if str(outcome).startswith("REFUSED"):
                    raise StepFailed(str(outcome))

        if "gate" in wanted:
            stdout, _ = (None, None) if args.dry_run else snow_sql(
                args.connection, "LIST @EXAMEN_G9.DEV_I1.M1_STG_SAVINGS_STAGE")
            stage_bytes = args.file.stat().st_size if args.dry_run else parse_list_bytes(stdout)
            record("gate", "M1_QUALITY_GATE", stage_bytes=stage_bytes)
            if not args.dry_run:
                snow_sql(args.connection, file=SQL / "30_gate.sql")
                _, blocks = snow_sql(
                    args.connection,
                    "CALL EXAMEN_G9.DEV_I1.M1_QUALITY_GATE({}, {}, {})".format(
                        sql_literal(args.dataset_version), sql_literal(args.protocol_variant), stage_bytes),
                )
                report = call_json(blocks)
                record("gate", "passed", failures=report.get("failures", []))
                if report.get("failures"):
                    raise StepFailed("Quality gate failed: " + ", ".join(report["failures"]))

        if "fit" in wanted:
            if args.dry_run:
                record("fit", "ddl", file=str(SQL / "40_fit.sql"))
                record("fit", "fitted", dry_run=True)
            else:
                record("fit", "ddl", file=str(SQL / "40_fit.sql"))
                snow_sql(args.connection, file=SQL / "40_fit.sql")
                statement = "CALL EXAMEN_G9.DEV_I1.M1_FIT({}, {}, 'SAVINGS_LAG0')".format(
                    sql_literal(args.dataset_version), sql_literal(args.protocol_variant))
                result, query_id = call_tagged(
                    args.connection, "FINSIGHT_I1_M1_FIT_RUN", statement)
                config_hash = result["config_hash"]
                record_call(args.connection, "fit",
                            "FINSIGHT_I1_M1_FIT_RUN", result["run_id"], query_id)
                acceptance = result.get("validation", {}).get("acceptance")
                record("fit", "fitted", config_hash=config_hash,
                       run_id=result["run_id"],
                       model_version=result["model_version"],
                       query_id=query_id,
                       use_status=result.get("use_status"),
                       holdout_read=result.get("holdout_read"),
                       n_train=result.get("n_train"),
                       n_validation=result.get("n_validation"),
                       acceptance=acceptance,
                       validation=result.get("validation"))

        if "freeze" in wanted:
            selection = {
                "config_hash": args.freeze_config,
                "run_id": args.freeze_run_id,
                "model_version": args.freeze_artifact_version,
                "dataset_hash": actual,
                "protocol_variant": args.protocol_variant,
            }
            if args.dry_run:
                record("freeze", "planned", dry_run=True, **selection)
            else:
                snow_sql(args.connection, file=SQL / "41_freeze.sql")
                values = (args.dataset_version, json.dumps(selection, sort_keys=True),
                          args.freeze_by, "Frozen before the reserved evaluation.")
                statement = "CALL EXAMEN_G9.DEV_I1.M1_FREEZE_CONFIG({})".format(
                    ", ".join(map(sql_literal, values)))
                result, query_id = call_tagged(args.connection, "FINSIGHT_I1_M1_FREEZE", statement)
                record_call(args.connection, "freeze",
                            "FINSIGHT_I1_M1_FREEZE", args.freeze_run_id, query_id)
                record("freeze", "frozen", query_id=query_id, **result)

        if "holdout" in wanted:
            if args.dry_run:
                record("holdout", "scored", dry_run=True)
            else:
                freeze_hash = args.holdout_freeze
                if not freeze_hash:
                    raise StepFailed("The holdout stage needs --holdout-freeze.")
                if config_hash and freeze_hash != config_hash:
                    raise StepFailed(
                        "The supplied freeze hash does not match the artifact just fitted.")
                snow_sql(args.connection, file=SQL / "50_holdout.sql")
                tag = "FINSIGHT_I1_M1_HOLDOUT_" + ("AUDIT" if args.audit_id else "SELECTION")
                statement = "CALL EXAMEN_G9.DEV_I1.M1_EVALUATE_HOLDOUT({}, {}, {})".format(
                    sql_literal(args.dataset_version), sql_literal(freeze_hash),
                    "NULL" if not args.audit_id
                    else sql_literal(args.audit_id))
                result, query_id = call_tagged(args.connection, tag, statement)
                record_call(args.connection, "holdout", tag,
                            result["run_id"], query_id)
                record("holdout", "scored", query_id=query_id, **result)

    except StepFailed as failure:
        print(json.dumps({"stage_failed": str(failure), "log": log}, indent=2,
                         sort_keys=True))
        return 1

    print(json.dumps({
        "dataset_version": args.dataset_version,
        "protocol_variant": args.protocol_variant,
        "authorization": args.authorization,
        "dry_run": args.dry_run,
        "stages": sorted(wanted, key=STAGES.index),
        "log": log,
    }, indent=2, sort_keys=True))
    return 0


if __name__ == "__main__":
    sys.exit(main())
