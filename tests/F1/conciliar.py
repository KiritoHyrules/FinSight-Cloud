"""Compara extractos privados de una selección F1 sin imprimir valores."""

import argparse
import csv
from decimal import Decimal, InvalidOperation
from itertools import combinations
from pathlib import Path


TOLERANCE = Decimal("0.000001")
KPIS = ("k03", "k04")


def read_selection(path, selection, *, allow_other_selections=False):
    with path.open(encoding="utf-8-sig", newline="") as source:
        reader = csv.reader(source, strict=True)
        header = next(reader, [])
        columns = [column.strip().lower() for column in header]
        required = {*selection, *KPIS}
        if len(columns) != len(set(columns)) or not required.issubset(columns):
            raise ValueError("Columnas faltantes o ambiguas.")

        matches = []
        for fields in reader:
            if len(fields) != len(columns):
                raise ValueError("Una fila tiene un número incorrecto de columnas.")
            row = dict(zip(columns, fields))
            same_segment = row.get("segment", "") == selection.get("segment", "")
            if same_segment and all(row[key] == value for key, value in selection.items()):
                matches.append(row)
            elif not allow_other_selections:
                raise ValueError("Hay una fila de otra selección.")

    if len(matches) != 1:
        raise ValueError("Se esperaba una única fila para la selección.")

    values = {kpi: Decimal(matches[0][kpi]) for kpi in KPIS}
    if not all(value.is_finite() for value in values.values()):
        raise ValueError("Hay un KPI no finito.")
    return values


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cut", choices=("C1", "C2"), required=True)
    parser.add_argument("--segment", help="Código autorizado. Omítelo para el ámbito completo.")
    parser.add_argument("oracle", type=Path)
    parser.add_argument("sql", type=Path)
    parser.add_argument("screen", type=Path)
    parser.add_argument("download", type=Path)
    args = parser.parse_args()

    selection = {"cut_id": args.cut, "period": "period_1"}
    if args.segment is not None:
        selection["segment"] = args.segment
    inputs = {
        "oráculo": args.oracle,
        "SQL": args.sql,
        "pantalla": args.screen,
        "CSV": args.download,
    }

    results = {}
    for name, path in inputs.items():
        try:
            results[name] = read_selection(path, selection, allow_other_selections=name == "oráculo")
        except (OSError, UnicodeError, csv.Error, InvalidOperation, ValueError):
            parser.exit(2, f"{name}: no se pudo verificar una fila válida para la selección.\n")

    mismatches = []
    for left, right in combinations(results, 2):
        for kpi in KPIS:
            if abs(results[left][kpi] - results[right][kpi]) > TOLERANCE:
                mismatches.append(f"{kpi.upper()} · {left} / {right}")

    if mismatches:
        parser.exit(1, "Fuera de tolerancia: " + ", ".join(mismatches) + "\n")
    print("K03 y K04 concilian entre oráculo, SQL, pantalla y CSV.")


if __name__ == "__main__":
    main()
