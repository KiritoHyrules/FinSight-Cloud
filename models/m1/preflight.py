"""Local checks for a proposed M1 plan; this module never trains a model."""

from collections.abc import Mapping, Sequence
from dataclasses import dataclass
from datetime import datetime, timedelta


@dataclass(frozen=True)
class Window:
    phase: str
    first_step: int
    last_step: int
    first_prediction_at: datetime
    last_prediction_at: datetime
    label_as_of: datetime


def validate_windows(windows: Sequence[Window]) -> None:
    """Check ordered business steps separately from verified UTC clock times."""
    if tuple(window.phase for window in windows) != ("TRAIN", "VALIDATION", "TEST"):
        raise ValueError("Expected TRAIN, VALIDATION and TEST in that order.")

    for window in windows:
        clocks = (window.first_prediction_at, window.last_prediction_at, window.label_as_of)
        if any(clock.utcoffset() != timedelta(0) for clock in clocks):
            raise ValueError(f"{window.phase}: expected evidenced UTC timestamps.")
        if window.first_step > window.last_step or not (
            window.first_prediction_at <= window.last_prediction_at < window.label_as_of
        ):
            raise ValueError(f"{window.phase}: invalid business range or label cutoff.")

    for earlier, later in zip(windows, windows[1:]):
        if earlier.last_step >= later.first_step or earlier.label_as_of > later.first_prediction_at:
            raise ValueError("Windows overlap in business order or use labels after the next phase starts.")


def feature_vector(row: Mapping[str, object], columns: Sequence[str]) -> tuple[object, ...]:
    """Use only the separately approved feature projection, in manifest order."""
    if not columns or len(set(columns)) != len(columns) or set(row) != set(columns):
        raise ValueError("Scoring input must match the feature manifest exactly.")
    return tuple(row[column] for column in columns)
