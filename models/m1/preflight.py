"""Local checks for a proposed M1 plan; this module never trains a model.

Two evaluation regimes are kept apart on purpose:

``ORDINAL_EXPERIMENTAL``
    Cohorts ordered by business step only. No verified calendar dates exist, so this
    proves an out-of-sample *population* split and nothing about wall-clock time.

``DATE_VERIFIED``
    The same check plus evidenced UTC instants for prediction and label availability.
    Only this regime may back a temporal-generalization claim.

Neither regime is allowed to skip the maturity check. There is no flag to disable it.
"""

from collections.abc import Mapping, Sequence
from dataclasses import dataclass
from datetime import datetime, timedelta

PROTOCOL_ORDINAL = "ORDINAL_EXPERIMENTAL"
PROTOCOL_DATED = "DATE_VERIFIED"
PROTOCOLS = (PROTOCOL_ORDINAL, PROTOCOL_DATED)


@dataclass(frozen=True)
class Window:
    phase: str
    first_step: int
    last_step: int
    first_prediction_at: datetime | None = None
    last_prediction_at: datetime | None = None
    label_as_of: datetime | None = None


def validate_ordinal_windows(windows: Sequence[Window]) -> None:
    """Check the ordered phases and business steps only; no clock is claimed."""
    if tuple(window.phase for window in windows) != ("TRAIN", "VALIDATION", "TEST"):
        raise ValueError("Expected TRAIN, VALIDATION and TEST in that order.")

    for window in windows:
        if window.first_step > window.last_step:
            raise ValueError(f"{window.phase}: invalid business range.")

    for earlier, later in zip(windows, windows[1:]):
        if earlier.last_step >= later.first_step:
            raise ValueError("Windows overlap in business order.")


def validate_windows(windows: Sequence[Window]) -> None:
    """Check ordered business steps separately from verified UTC clock times.

    Requires evidenced UTC instants. A window without them belongs to the ordinal
    experimental regime and must be validated with ``validate_ordinal_windows``.
    """
    if tuple(window.phase for window in windows) != ("TRAIN", "VALIDATION", "TEST"):
        raise ValueError("Expected TRAIN, VALIDATION and TEST in that order.")

    for window in windows:
        clocks = (window.first_prediction_at, window.last_prediction_at, window.label_as_of)
        if any(clock is None for clock in clocks):
            raise ValueError(
                f"{window.phase}: DATE_VERIFIED requires evidenced UTC timestamps; "
                "use the ORDINAL_EXPERIMENTAL protocol instead."
            )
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
