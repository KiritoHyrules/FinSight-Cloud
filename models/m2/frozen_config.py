"""Print a reproducible fingerprint or render the reserved evaluation SQL."""
import argparse
import hashlib
import json
import re
import sys
from pathlib import Path
from string import Template

ROOT = Path(__file__).resolve().parent
CONFIG_FIELDS = (
    "model_task", "model_version", "dataset_version", "input_cut", "result_kind",
    "use_status", "horizon", "anchor_month", "window", "eligibility",
    "reference", "candidate", "scale", "cuts", "metric", "selection_criterion",
)


def canonical_bytes(artifact):
    config = {name: artifact[name] for name in CONFIG_FIELDS}
    return json.dumps(
        config, sort_keys=True, separators=(",", ":"), ensure_ascii=False, allow_nan=False
    ).encode("utf-8")


def fingerprint(artifact):
    return hashlib.sha256(canonical_bytes(artifact)).hexdigest()


def reserved_sql(artifact, digest):
    parameters = artifact["scale"] | artifact["cuts"]
    if not all(isinstance(value, str) and re.fullmatch(r"-?\d+\.\d+", value)
               for value in parameters.values()):
        raise ValueError("Frozen coefficients must be decimal strings")
    query = Template((ROOT / "frozen_test_v2.sql").read_text(encoding="utf-8"))
    return query.substitute(parameters, config_hash=digest)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--canonical-json", action="store_true")
    mode.add_argument("--reserved-sql", action="store_true")
    args = parser.parse_args()

    artifact_path = ROOT / "frozen_artifact_v1.json"
    manifest = json.loads((ROOT / "frozen_config_manifest_v1.json").read_text(encoding="utf-8"))
    artifact = json.loads(artifact_path.read_text(encoding="utf-8"))
    # Git may check out the same tracked JSON using CRLF on Windows.
    artifact_sha256 = hashlib.sha256(artifact_path.read_text(encoding="utf-8").encode()).hexdigest()
    digest = fingerprint(artifact)
    if (artifact_sha256 != manifest["artifact_sha256_lf"]
            or digest != manifest["config_hash"]
            or digest != artifact["config_hash"]):
        parser.error("Frozen artifact does not match the integrity manifest")

    if args.reserved_sql:
        print(reserved_sql(artifact, digest), end="")
    elif args.canonical_json:
        sys.stdout.buffer.write(canonical_bytes(artifact))
    else:
        print(digest)


if __name__ == "__main__":
    main()
