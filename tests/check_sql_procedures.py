"""Static check for the M1 stored procedures.

Two failure modes cannot be caught locally by running the SQL:

1. A Python procedure body with a syntax error is only found when Snowflake
   compiles it.
2. ``ALTER SESSION``, ``USE`` and ``CREATE`` are valid at script level but are
   rejected as statement types *inside* a Python stored procedure, at run time.

This walks each procedure block, and only for ``LANGUAGE PYTHON`` ones compiles
the body and rejects those statement types. SQL-scripting procedures are skipped
because their bodies are not Python.
"""

import pathlib
import re
import sys

PROCEDURE_FILES = (
    "20_dataset.sql", "30_gate.sql", "40_fit.sql", "41_freeze.sql", "50_holdout.sql",
)
BLOCK = re.compile(
    r"CREATE\s+OR\s+REPLACE\s+PROCEDURE\s+(?P<name>[\w.]+)(?P<head>.*?)\bAS\s*\$\$(?P<body>.*?)\$\$",
    re.IGNORECASE | re.DOTALL,
)
FORBIDDEN = re.compile(r"session\.sql\(\s*['\"](?:ALTER|USE|CREATE|GRANT)", re.IGNORECASE)


def main() -> int:
    failures = 0
    checked = 0
    for name in PROCEDURE_FILES:
        text = pathlib.Path("sql/m1", name).read_text(encoding="utf-8")
        for block in BLOCK.finditer(text):
            if "LANGUAGE PYTHON" not in block.group("head").upper():
                continue
            checked += 1
            body = block.group("body")
            try:
                compile(body, f"{name}:{block.group('name')}", "exec")
            except SyntaxError as error:
                print(f"FAIL {name} {block.group('name')}: Python {error}")
                failures += 1
                continue
            for match in FORBIDDEN.finditer(body):
                line = body[: match.start()].count("\n") + 1
                print(f"FAIL {name} {block.group('name')} body line {line}: "
                      f"unsupported statement type inside a procedure")
                failures += 1
    if not failures:
        print(f"OK {checked} Python procedure bodies: compile, no unsupported statements")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
