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
      --authorization "<I2 reference>" --protocol-variant ORDINAL_B \\
      --freeze-by ADOLFO_CANALES
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SQL = ROOT / "sql" / "m1"

STAGES = ("bootstrap", "register", "upload", "ingest", "build", "gate",
          "fit", "freeze", "holdout")

MIN_AUTHORIZATION = 8


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def snow_sql(connection: str, statement: str | None = None, *, file: Path | None = None):
    """Run one statement or one script. Returns (stdout, parsed blocks)."""
    command = ["snow", "sql", "-c", connection, "--format", "json"]
    command += ["-f", str(file)] if file else ["-q", statement]
    completed = subprocess.run(command, capture_output=True, text=True)
    if completed.returncode != 0:
        raise StepFailed(
            f"snow sql failed ({completed.returncode}): "
            f"{completed.stderr.strip() or completed.stdout.strip()}"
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
    for block in reversed(blocks):
        for row in block:
            if isinstance(row, dict):
                for key in ("M1_FIT", "M1_QUALITY_GATE", "M1_FIT$1",
                            "M1_QUALITY_GATE$1", "M1_FREEZE_CONFIG$1",
                            "M1_EVALUATE_HOLDOUT$1", "M1_EVALUATE_HOLDOUT"):
                    if key in row:
                        return json.loads(row[key])
                # Snowflake returns an unnamed column for a scalar return.
                values = [v for k, v in row.items() if isinstance(v, str)]
                for value in values:
                    if value.startswith("{"):
                        try:
                            return json.loads(value)
                        except json.JSONDecodeError:
                            continue
    raise StepFailed(f"Expected a JSON result from the procedure; got {blocks!r}"[:2000])


def first_row(blocks: list) -> dict:
    for block in reversed(blocks):
        if block and isinstance(block[0], dict):
            return block[0]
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
    parser.add_argument("--stage", default="all", choices=STAGES + ("all",))
    parser.add_argument("--freeze-by", default=None,
                        help="responsible identity; required by the freeze stage")
    parser.add_argument("--holdout-freeze", default=None,
                        help="config hash to open the reserved partition with")
    parser.add_argument("--audit-id", default=None,
                        help="identifier for an audit reproduction instead of a selection")
    parser.add_argument("--dry-run", action="store_true")
    return parser


def main(argv=None) -> int:
    args = build_parser().parse_args(argv)

    if len(args.authorization.strip()) < MIN_AUTHORIZATION:
        raise SystemExit("Refusing: a real I2 authorization reference is required.")
    if not args.file.is_file():
        raise SystemExit(f"Refusing: extraction file not found: {args.file}")

    actual = sha256(args.file)
    if actual != args.sha256:
        raise SystemExit(f"Refusing: hash mismatch. expected {args.sha256}, got {actual}")

    # "all" is everything up to the freeze. The reserved evaluation is never part of it:
    # it is a separate operation that needs an explicit frozen hash.
    if args.stage == "all":
        wanted = {"bootstrap", "register", "upload", "ingest", "build", "gate",
                  "fit", "freeze"}
        if not (args.freeze_by or "").strip():
            raise SystemExit("Refusing: the freeze stage needs --freeze-by.")
    else:
        wanted = {args.stage}
    if args.stage == "freeze" and not (args.freeze_by or "").strip():
        raise SystemExit("Refusing: the freeze stage needs --freeze-by.")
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
            record("bootstrap", "ddl", file=str(SQL / "00_bootstrap.sql"))
            if not args.dry_run:
                snow_sql(args.connection, file=SQL / "00_bootstrap.sql")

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
                    f"PUT {uri} @EXAMEN_G9.DEV_I1.M1_STG_SAVINGS_STAGE "
                    "AUTO_COMPRESS=FALSE OVERWRITE=FALSE",
                )
                stdout, _ = snow_sql(args.connection,
                                     "LIST @EXAMEN_G9.DEV_I1.M1_STG_SAVINGS_STAGE")
                staged = parse_list_bytes(stdout)
                record("upload", "staged_bytes", bytes=staged)
                if staged != args.file.stat().st_size:
                    raise StepFailed(
                        f"Staged size {staged} differs from local "
                        f"{args.file.stat().st_size}; refusing to ingest a different file."
                    )

        if "ingest" in wanted:
            record("ingest", "COPY INTO", file=str(SQL / "10_ingest.sql"))
            if not args.dry_run:
                _, blocks = snow_sql(args.connection, file=SQL / "10_ingest.sql")
                loaded = next((b for b in blocks
                               if b and b[0].get("CHECK_NAME") == "ROWS"), None)
                if not loaded:
                    raise StepFailed("The load verification did not report a row count.")
                record("ingest", "rows_loaded",
                       observed=loaded[0]["OBSERVED"], expected=loaded[0]["EXPECTED"])
                if int(loaded[0]["OBSERVED"]) != int(loaded[0]["EXPECTED"]):
                    raise StepFailed(
                        f"Loaded {loaded[0]['OBSERVED']} rows, manifest expects "
                        f"{loaded[0]['EXPECTED']}. Not building features from this load."
                    )

        if "build" in wanted:
            record("build", "M1_BUILD_DATASET")
            if not args.dry_run:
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
                _, blocks = snow_sql(
                    args.connection,
                    "CALL EXAMEN_G9.DEV_I1.M1_QUALITY_GATE('{}', '{}', {})".format(
                        args.dataset_version, args.protocol_variant, stage_bytes),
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
                _, blocks = snow_sql(
                    args.connection,
                    "CALL EXAMEN_G9.DEV_I1.M1_FIT('{}', '{}', 'SAVINGS_LAG0')".format(
                        args.dataset_version, args.protocol_variant),
                )
                result = call_json(blocks)
                config_hash = result["config_hash"]
                record("fit", "fitted", config_hash=config_hash,
                       model_version=result["model_version"],
                       validation=result.get("validation"))

        if "freeze" in wanted:
            if args.dry_run:
                record("freeze", "frozen", dry_run=True)
            else:
                if not config_hash:
                    raise StepFailed("The freeze stage needs the config hash produced by fit.")
                snow_sql(args.connection, file=SQL / "41_freeze.sql")
                _, blocks = snow_sql(
                    args.connection,
                    "CALL EXAMEN_G9.DEV_I1.M1_FREEZE_CONFIG('{}', '{}', '{}', '{}')".format(
                        args.dataset_version, config_hash,
                        args.freeze_by.replace("'", "''"),
                        "Frozen before opening the reserved partition.".replace("'", "''")),
                )
                record("freeze", "frozen", **call_json(blocks))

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
                _, blocks = snow_sql(
                    args.connection,
                    "CALL EXAMEN_G9.DEV_I1.M1_EVALUATE_HOLDOUT('{}', '{}', {})".format(
                        args.dataset_version, freeze_hash,
                        "NULL" if not args.audit_id else "'" + args.audit_id.replace("'", "''") + "'"),
                )
                record("holdout", "scored", **call_json(blocks))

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
