"""The two candidate temporal protocols, as data rather than prose.

Only cohort ordering is documented (the challenge split was chronological). The
*spacing* between cohorts is an inference: nothing states that the nine extraction
vintages are consecutive calendar months. Every number below is therefore labelled
"documented" or "inferred" by the function that produces it.

Ordinal instant of a prediction made from cohort ``period`` and relative ``month``:

    index = period + month - 13

With consecutive vintages and cohort 1's own month as the origin, cohort 1 month 12 is
index 0 and cohort 9 month 12 is index 8. The label of such a pair sits at ``index + 1``.
None of this is a calendar date and none of it may be rendered as one.

Note the aliasing that makes instant-only selection unsafe: cohort 2 month 11 and
cohort 1 month 12 both land on index 0. The protocols below therefore select by
(period, month), never by instant alone.
"""

from __future__ import annotations

from dataclasses import dataclass

from .preflight import PREDICTOR_MONTHS, Window, ordinal_index, ordinal_separation

PERIODS = tuple(range(1, 10))


@dataclass(frozen=True)
class PhaseSpec:
    periods: tuple[int, ...]
    months: tuple[int, ...] = PREDICTOR_MONTHS

    def instants(self) -> list[int]:
        return [ordinal_index(period, month) for period in self.periods
                for month in self.months]


@dataclass(frozen=True)
class Protocol:
    name: str
    rationale: str
    phases: dict[str, PhaseSpec]

    def windows(self) -> tuple[Window, ...]:
        """Ordinal windows over the cohort grid; no clock is supplied."""
        built = []
        for phase in ("TRAIN", "VALIDATION", "TEST"):
            spec = self.phases[phase]
            instants = spec.instants()
            built.append(
                Window(
                    phase=phase,
                    first_step=min(instants),
                    last_step=max(instants),
                    periods=spec.periods,
                    months=spec.months,
                )
            )
        return tuple(built)

    def excluded_periods(self) -> tuple[int, ...]:
        used = {period for spec in self.phases.values() for period in spec.periods}
        return tuple(period for period in PERIODS if period not in used)

    def separation(self) -> dict[str, object]:
        """Forward distance between phases, inferred from the vintage assumption."""
        return {"protocol": self.name, **ordinal_separation(self.windows())}

    def documented_properties(self) -> dict[str, object]:
        """Only what a source states. Safe to quote as fact."""
        train = max(self.phases["TRAIN"].periods)
        validation = self.phases["VALIDATION"].periods
        test = self.phases["TEST"].periods
        return {
            "protocol": self.name,
            "cohort_order_forward": train < min(validation) and max(validation) < min(test),
            "cohorts_disjoint": len(
                {p for spec in self.phases.values() for p in spec.periods}
            ) == sum(len(spec.periods) for spec in self.phases.values()),
            "train_cohorts": list(self.phases["TRAIN"].periods),
            "validation_cohorts": list(validation),
            "test_cohorts": list(test),
            "excluded_cohorts": list(self.excluded_periods()),
        }

    def validate(self) -> None:
        from .preflight import validate_ordinal_windows

        if tuple(self.phases) != ("TRAIN", "VALIDATION", "TEST"):
            raise ValueError(f"{self.name}: phases must be TRAIN, VALIDATION, TEST in order.")
        for phase, spec in self.phases.items():
            if not spec.periods:
                raise ValueError(f"{self.name}: {phase} needs at least one cohort.")
            for period in spec.periods:
                if period not in PERIODS:
                    raise ValueError(f"{self.name}: unknown period {period}.")
            for month in spec.months:
                if month not in PREDICTOR_MONTHS:
                    raise ValueError(
                        f"{self.name}: {phase} month {month} has no observable label."
                    )
        validate_ordinal_windows(self.windows())


PROTOCOL_A = Protocol(
    name="ORDINAL_A",
    rationale=(
        "Wide sample: every adjacent month pair in periods 1..6, 7..8 and 9. Attractive "
        "for sample size, but most validation instants are not forward of training."
    ),
    phases={
        "TRAIN": PhaseSpec(periods=(1, 2, 3, 4, 5, 6)),
        "VALIDATION": PhaseSpec(periods=(7, 8)),
        "TEST": PhaseSpec(periods=(9,)),
    },
)

PROTOCOL_B = Protocol(
    name="ORDINAL_B",
    rationale=(
        "Separated cohorts: train on 1..5, validate on cohort 7's last observable step, "
        "test on cohort 9's last observable step. Periods 6 and 8 are deliberately "
        "excluded so that each phase starts strictly after the previous phase's labels."
    ),
    phases={
        "TRAIN": PhaseSpec(periods=(1, 2, 3, 4, 5)),
        "VALIDATION": PhaseSpec(periods=(7,), months=(11,)),
        "TEST": PhaseSpec(periods=(9,), months=(11,)),
    },
)

PROTOCOLS = {protocol.name: protocol for protocol in (PROTOCOL_A, PROTOCOL_B)}


def get(name: str) -> Protocol:
    if name not in PROTOCOLS:
        raise ValueError(f"Unknown protocol {name!r}; expected one of {sorted(PROTOCOLS)}.")
    return PROTOCOLS[name]
