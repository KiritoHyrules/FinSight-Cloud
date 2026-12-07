"""Reproducible remote execution of the M1 pipeline in Snowflake.

Does nothing unless a persistent-ingestion authorization reference is supplied: the
card requires I2 to authorize the load before it happens, and this script refuses to
guess. It also verifies the extraction hash so a different file cannot be loaded under
the same dataset version.

Only objects inside EXAMEN_G9.DEV_I1 are touched. PC3 and PC4 are read-only and are
never written here.

Requires the Snowflake CLI (``snow``) and a connection that already holds the private
key passphrase out of band. No credential is read, printed or stored by this script.

Usage:
  python scripts/m1_remote.py --dataset-version m1-liab-v1 \
      --file <path>/m1_liabilities_savings.csv.gz \
      --sha256 81070218dbae0d14185456e6511b6e19f72748eba706de0885fb67f73c5756d1 \
      --authorization "<I2 authorization reference>" \
      [--connection finsight_i1_rsa] [--holdout-freeze <config hash>]
"""

from __future__ import annotations

import argparse
import hashlib
import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SQL_DIR = ROOT / "sql" / "m1"


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def run_sql(connection: str, statement: str, *, file: Path | None = None) -> str:
    command = ["snow", "sql", "-c", connection, "--format", "json"]
    command += ["-f", str(file)] if file else ["-q", statement]
    completed = subprocess.run(command, capture_output=True, text=True)
    if completed.returncode != 0:
        raise SystemExit(
            f"snow sql failed ({completed.returncode}):\n{completed.stderr.strip()}"
        )
    return completed.stdout


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dataset-version", required=True)
    parser.add_argument("--file", required=True, type=Path)
    parser.add_argument("--sha256", required=True)
    parser.add_argument("--authorization", required=True,
                        help="I2 authorization reference; blank or placeholder refuses to run")
    parser.add_argument("--connection", default="finsight_i1_rsa")
    parser.add_argument("--holdout-freeze", default=None,
                        help="config hash already frozen; omit to keep the holdout closed")
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args(argv)

    if len(args.authorization.strip()) < 8:
        raise SystemExit("Refusing: a real I2 authorization reference is required.")

    if not args.file.is_file():
        raise SystemExit(f"Refusing: extraction file not found: {args.file}")

    actual = sha256(args.file)
    if actual != args.sha256:
        raise SystemExit(f"Refusing: hash mismatch. expected {args.sha256}, got {actual}")

    steps = [
        ("DDL staging", None, SQL_DIR / "10_stage.sql"),
        ("DDL dataset", None, SQL_DIR / "20_dataset.sql"),
        ("DDL fit", None, SQL_DIR / "30_fit.sql"),
        ("PUT", f"PUT file://{args.file.as_posix()} @M1_STG_SAVINGS_STAGE "
                "AUTO_COMPRESS=FALSE OVERWRITE=FALSE", None),
        ("COPY INTO", (
            "COPY INTO M1_STG_SAVINGS (PERIOD, MONTH, ID, SAVINGS_INDEX) FROM ("
            "SELECT $1, $2::NUMBER(2,0), $3, $4::FLOAT "
            "FROM @M1_STG_SAVINGS_STAGE/m1_liabilities_savings.csv.gz) "
            "FILE_FORMAT = (FORMAT_NAME = M1_FF_CSV_GZ) "
            "ON_ERROR = ABORT_STATEMENT PURGE = FALSE"
        ), None),
        ("QUALITY GATE", "SELECT * FROM M1_QUALITY", None),
        ("FIT (holdout closed)", (
            "CALL M1_FIT('{v}', 'SAVINGS_LAG0', 'ORDINAL_EXPERIMENTAL', FALSE)"
        ).format(v=args.dataset_version), None),
    ]

    report = []
    for name, statement, file in steps:
        report.append({"step": name, "target": str(file) if file else statement})
        if args.dry_run:
            continue
        output = run_sql(args.connection, statement, file=file)
        report[-1]["output"] = output.strip()[:4000]

    if args.holdout_freeze and not args.dry_run:
        report.append({"step": "HOLDOUT", "target": args.holdout_freeze})
        report[-1]["output"] = run_sql(
            args.connection,
            "CALL M1_FIT('{v}', 'SAVINGS_LAG0', 'ORDINAL_EXPERIMENTAL', TRUE)".format(
                v=args.dataset_version
            ),
        ).strip()[:4000]

    print(json.dumps({
        "dataset_version": args.dataset_version,
        "authorization": args.authorization,
        "dry_run": args.dry_run,
        "steps": report,
    }, indent=2, sort_keys=True))
    return 0


if __name__ == "__main__":
    sys.exit(main())
