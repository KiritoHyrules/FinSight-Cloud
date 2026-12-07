"""Local checks for a proposed M1 plan; this module never trains a model.

Two evaluation regimes are kept apart on purpose:

``ORDINAL_EXPERIMENTAL``
    Cohorts ordered by business step only. No verified calendar dates exist, so this
    proves an out-of-sample *population* split and nothing about wall-clock time.

``DATE_VERIFIED``
    The same check plus evidenced UTC instants for prediction and label availability.
    Only this regime may back a temporal-generalization claim.

Neither regime is allowed to skip the maturity check. There is no flag to disable it.

A window may be described two ways, and both are checked:

* by business ``step`` range, when rows already carry an ordinal instant;
* by explicit ``period``/``month`` grid, which is what the cohort protocols use.

The second form exists because ordinal instants alias: with consecutive vintages,
cohort 2 month 11 and cohort 1 month 12 share an instant. Selecting by instant alone
would silently pool cohorts, so the cohort protocols select by period and month.
"""

from collections.abc import Mapping, Sequence
from dataclasses import dataclass
from datetime import datetime, timedelta

PROTOCOL_ORDINAL = "ORDINAL_EXPERIMENTAL"
PROTOCOL_DATED = "DATE_VERIFIED"
PROTOCOLS = (PROTOCOL_ORDINAL, PROTOCOL_DATED)

PHASES = ("TRAIN", "VALIDATION", "TEST")

# Month 12 of a cohort cannot originate a pair: its label month would be 13.
PREDICTOR_MONTHS = tuple(range(1, 12))


@dataclass(frozen=True)
class Window:
    phase: str
    first_step: int
    last_step: int
    first_prediction_at: datetime | None = None
    last_prediction_at: datetime | None = None
    label_as_of: datetime | None = None
    periods: tuple[int, ...] | None = None
    months: tuple[int, ...] | None = None

    def __post_init__(self):
        # A cohort window without an explicit month set means "every valid predictor
        # month". Month 12 is never valid, so it is not in the default.
        if self.periods is not None and self.months is None:
            object.__setattr__(self, "months", PREDICTOR_MONTHS)

    def uses_cohorts(self) -> bool:
        return self.periods is not None

    def contains(self, row: Mapping) -> bool:
        """Membership test. Cohort windows never fall back to the instant range."""
        if not self.uses_cohorts():
            return self.first_step <= row["step"] <= self.last_step
        period = row.get("period")
        month = row.get("month")
        if period is None or month is None:
            raise ValueError(
                f"{self.phase}: rows must carry period and month for a cohort window."
            )
        return period in self.periods and month in self.months

    def describe(self) -> str:
        if self.uses_cohorts():
            return (
                f"{self.phase}: periods={list(self.periods)} months={list(self.months)} "
                f"instants={self.first_step}..{self.last_step}"
            )
        return f"{self.phase}: steps={self.first_step}..{self.last_step}"


def ordinal_index(period: int, month: int) -> int:
    """Business ordinal instant of a prediction made from (cohort, relative month).

    Index = period + month - 13, so cohort 1 month 12 is 0 and cohort 9 month 12 is 8.
    This is *not* a calendar date. It rests on the inference that vintages are one
    month apart; only the cohort ORDER is documented.
    """
    return period + month - 13


def _check_phase_order(windows: Sequence[Window]) -> None:
    if tuple(window.phase for window in windows) != PHASES:
        raise ValueError("Expected TRAIN, VALIDATION and TEST in that order.")


def _check_cohort_windows(windows: Sequence[Window]) -> None:
    kinds = {window.uses_cohorts() for window in windows}
    if len(kinds) != 1:
        raise ValueError("Either all windows use periods/months or none do.")

    seen: dict[int, str] = {}
    for window in windows:
        if not window.periods or not window.months:
            raise ValueError(f"{window.phase}: a cohort window needs periods and months.")
        for month in window.months:
            if month not in PREDICTOR_MONTHS:
                raise ValueError(
                    f"{window.phase}: month {month} has no observable next-month label "
                    "inside its own cohort."
                )
        for period in window.periods:
            if period in seen:
                raise ValueError(
                    f"period_{period} appears in {seen[period]} and {window.phase}; "
                    "cohorts must not be shared between phases."
                )
            seen[period] = window.phase

    # Documented property: the challenge split was chronological, so every validation
    # cohort is after every train cohort and every test cohort after every validation.
    train_last = max(windows[0].periods)
    validation = windows[1].periods
    test = windows[2].periods
    if not (train_last < min(validation) and max(validation) < min(test)):
        raise ValueError("Cohort order is not forward across TRAIN, VALIDATION and TEST.")

    for window in windows:
        instants = [
            ordinal_index(period, month)
            for period in window.periods
            for month in window.months
        ]
        if (window.first_step, window.last_step) != (min(instants), max(instants)):
            raise ValueError(
                f"{window.phase}: declared step range does not match the cohort grid."
            )


def validate_ordinal_windows(windows: Sequence[Window]) -> None:
    """Check the ordered phases and business steps only; no clock is claimed.

    Enforces only what is documented: phase order, non-overlapping business steps,
    cohort disjointness and forward cohort order. The inferred ordinal separation is
    *reported* by :func:`ordinal_separation`, never silently asserted as a fact.
    """
    _check_phase_order(windows)

    for window in windows:
        if window.first_step > window.last_step:
            raise ValueError(f"{window.phase}: invalid business range.")

    if windows[0].uses_cohorts():
        _check_cohort_windows(windows)
        return

    for earlier, later in zip(windows, windows[1:]):
        if earlier.last_step >= later.first_step:
            raise ValueError("Windows overlap in business order.")


def ordinal_separation(windows: Sequence[Window]) -> dict[str, object]:
    """Report the forward distance between phases and how much they overlap.

    The distances are inferred from the consecutive-vintage assumption; the overlap
    counts are facts about the proposed grid. Both matter: a window can be
    entity-disjoint and still fail to be forward in ordinal time.
    """
    train, validation, test = windows
    train_instants = {
        ordinal_index(p, m) for p in train.periods or () for m in train.months or ()
    }
    validation_instants = {
        ordinal_index(p, m) for p in validation.periods or () for m in validation.months or ()
    }
    test_instants = {
        ordinal_index(p, m) for p in test.periods or () for m in test.months or ()
    }
    train_labels = {instant + 1 for instant in train_instants}
    validation_labels = {instant + 1 for instant in validation_instants}

    return {
        "train_prediction_range": [min(train_instants), max(train_instants)],
        "validation_prediction_range": [min(validation_instants), max(validation_instants)],
        "test_prediction_range": [min(test_instants), max(test_instants)],
        "validation_minus_train_last_label": min(validation_instants) - max(train_labels),
        "test_minus_validation_last_label": min(test_instants) - max(validation_labels),
        "validation_instants_at_or_before_train_last": len(
            [i for i in validation_instants if i <= max(train_instants)]
        ),
        "validation_instants_total": len(validation_instants),
        "test_instants_at_or_before_validation_last": len(
            [i for i in test_instants if i <= max(validation_instants)]
        ),
        "test_instants_total": len(test_instants),
    }


def validate_windows(windows: Sequence[Window]) -> None:
    """Check ordered business steps separately from verified UTC clock times.

    Requires evidenced UTC instants. A window without them belongs to the ordinal
    experimental regime and must be validated with ``validate_ordinal_windows``.
    """
    _check_phase_order(windows)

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
