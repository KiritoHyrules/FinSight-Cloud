"""Selecciona una publicación compatible entre filas ya autorizadas en Snowflake."""

from collections.abc import Iterable, Mapping
from dataclasses import dataclass
from datetime import datetime
from math import isfinite


@dataclass(frozen=True)
class Publication:
    model_task: str
    model_version: str
    dataset_version: str
    input_cut: str
    prediction_at: datetime
    horizon: str


@dataclass(frozen=True)
class Prediction:
    result_kind: str
    result: int | float | str
    use_status: str


def matches_publication(row: Mapping[str, object], expected: Mapping[str, object]) -> bool:
    """Check the published status and all dimensions of the requested slice."""
    return row["status"] == "PUBLISHED" and all(row[key] == value for key, value in expected.items())


def select_predictions(
    authorized_rows: Iterable[Mapping[str, object]], publication: Publication
) -> list[Prediction]:
    """Devuelve valores para mostrar. Una lista vacía indica predicción no disponible.

    La consulta consumidora aplica el ACL antes de devolver filas y proporciona
    nombres lógicos en minúsculas. La publicación solicitada viene del puntero
    vigente y debe corresponder al corte y horizonte de la selección de BI.
    """
    expected = vars(publication)
    predictions = {}
    reference = None
    for row in authorized_rows:
        if not matches_publication(row, expected):
            continue

        kind = row["result_kind"]
        number = row["result_num"]
        label = row["result_label"]
        use_status = row["use_status"]
        if publication.model_task == "M1" and kind == "QUANTITATIVE":
            if not isinstance(number, (int, float)) or isinstance(number, bool):
                return []
            if not isfinite(number) or label is not None:
                return []
            value = number
        elif publication.model_task == "M2" and kind in ("CLASS", "SEGMENT"):
            if number is not None or not isinstance(label, str) or not label.strip():
                return []
            value = label
        else:
            return []

        marker = (kind, use_status)
        entity = row["entity_key"]
        if not entity or entity in predictions or use_status not in ("OPERATIVE", "EXPERIMENTAL"):
            return []
        if reference is not None and reference != marker:
            return []

        reference = marker
        predictions[entity] = Prediction(kind, value, use_status)

    return list(predictions.values())
