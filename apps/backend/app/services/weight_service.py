"""Weight-tracking computation: the daily-average grouping and moving-
average smoothing behind the trend chart, plus the goal-progress math.
Kept out of the repository (pure data access) and out of the route
(HTTP concerns only), mirroring the split `analytics_service.py`
established for the Insights/Exercise-Intelligence engine.
"""

from collections.abc import Sequence
from datetime import date

from sqlalchemy.ext.asyncio import AsyncSession

from app.models.weight_entry import WeightEntry
from app.repositories.weight_entry_repository import WeightEntryRepository
from app.schemas.weight_entry import WeightEntryRead, WeightSummary, WeightTrendPoint

TREND_SMOOTHING_WINDOW = 7
"""How many of the most recent daily averages the trend line's moving
average spans. A trailing window over recent *measurements*, not a strict
calendar week — body weight readings are sparse enough (not everyone logs
daily) that anchoring to calendar days would leave the chart mostly flat
between infrequent entries.
"""


def _daily_averages(entries: Sequence[WeightEntry]) -> list[tuple[date, float]]:
    """Collapses same-day duplicate readings to one point (their mean) and
    returns them oldest-first — raw daily noise the moving average then
    smooths.
    """
    by_day: dict[date, list[float]] = {}
    for entry in entries:
        by_day.setdefault(entry.logged_at, []).append(entry.weight_kg)
    days = sorted(by_day)
    return [(day, sum(by_day[day]) / len(by_day[day])) for day in days]


def _trend_points(daily: list[tuple[date, float]]) -> list[WeightTrendPoint]:
    points: list[WeightTrendPoint] = []
    for i in range(len(daily)):
        window = daily[max(0, i - TREND_SMOOTHING_WINDOW + 1) : i + 1]
        average = sum(value for _, value in window) / len(window)
        points.append(WeightTrendPoint(date=daily[i][0], weight_kg=round(average, 1)))
    return points


async def build_weight_summary(session: AsyncSession, user_id: int) -> WeightSummary:
    repo = WeightEntryRepository(session)
    entries = await repo.list_for_user(user_id)
    goal = await repo.get_goal(user_id)

    if not entries:
        return WeightSummary(
            entries=[],
            trend=[],
            current_weight_kg=None,
            starting_weight_kg=None,
            change_kg=None,
            goal_weight_kg=goal.goal_weight_kg if goal else None,
            remaining_to_goal_kg=None,
        )

    daily = _daily_averages(entries)
    current_weight_kg = entries[0].weight_kg
    starting_weight_kg = daily[0][1]
    change_kg = round(current_weight_kg - starting_weight_kg, 1) if len(daily) > 1 else None
    remaining_to_goal_kg = (
        round(current_weight_kg - goal.goal_weight_kg, 1) if goal is not None else None
    )

    return WeightSummary(
        entries=[WeightEntryRead.model_validate(entry) for entry in entries],
        trend=_trend_points(daily),
        current_weight_kg=current_weight_kg,
        starting_weight_kg=starting_weight_kg,
        change_kg=change_kg,
        goal_weight_kg=goal.goal_weight_kg if goal else None,
        remaining_to_goal_kg=remaining_to_goal_kg,
    )
