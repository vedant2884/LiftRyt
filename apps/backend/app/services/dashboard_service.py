from datetime import date, timedelta

from sqlalchemy.ext.asyncio import AsyncSession

from app.models.workout import Workout
from app.repositories.weight_entry_repository import WeightEntryRepository
from app.repositories.workout_repository import WorkoutRepository
from app.schemas.dashboard import DashboardResponse, RecentPr, TodayWorkout, WeeklyProgressDay
from app.services import analytics_service

_STREAK_LOOKBACK_DAYS = 60
_WEEKLY_PROGRESS_DAYS = 7


def _compute_streak(workout_dates: set[date], today: date) -> int:
    """Consecutive days up to and including today that have a workout. If
    today has no workout yet, the streak is still "alive" through
    yesterday — a user hasn't broken their streak just because the day
    isn't over.
    """
    cursor = today if today in workout_dates else today - timedelta(days=1)
    streak = 0
    while cursor in workout_dates:
        streak += 1
        cursor -= timedelta(days=1)
    return streak


def _to_today_workout(workout: Workout | None) -> TodayWorkout | None:
    if workout is None:
        return None
    return TodayWorkout.model_validate(workout)


async def _find_recent_pr(session: AsyncSession, user_id: int) -> RecentPr | None:
    """The Dashboard's single most-recent PR — built on
    `analytics_service.recent_prs()`, the same PR-scanning logic the
    Insights feed uses, just asking for one result instead of five.
    """
    timeseries = await analytics_service.build_exercise_timeseries_map(session, user_id)
    prs = analytics_service.recent_prs(timeseries, limit=1)
    if not prs:
        return None
    pr = prs[0]
    return RecentPr(
        exercise_name=pr.exercise_name,
        weight_kg=pr.weight_kg,
        reps=pr.reps,
        estimated_one_rm_kg=pr.estimated_one_rm_kg,
        achieved_at=pr.achieved_at.date(),
    )


async def build_dashboard(user_id: int, session: AsyncSession) -> DashboardResponse:
    workout_repo = WorkoutRepository(session)
    weight_repo = WeightEntryRepository(session)

    today = date.today()
    lookback_start = today - timedelta(days=_STREAK_LOOKBACK_DAYS)
    recent_dates = set(await workout_repo.get_dates_since(user_id, lookback_start))

    today_workout = await workout_repo.get_for_date(user_id, today)
    streak_days = _compute_streak(recent_dates, today)
    latest_weight = await weight_repo.get_latest(user_id)
    recent_pr = await _find_recent_pr(session, user_id)

    weekly_progress = [
        WeeklyProgressDay(date=day, completed=day in recent_dates)
        for day in (
            today - timedelta(days=offset) for offset in range(_WEEKLY_PROGRESS_DAYS - 1, -1, -1)
        )
    ]

    return DashboardResponse(
        today_workout=_to_today_workout(today_workout),
        streak_days=streak_days,
        current_weight_kg=latest_weight.weight_kg if latest_weight else None,
        current_weight_logged_at=latest_weight.logged_at if latest_weight else None,
        recent_pr=recent_pr,
        weekly_progress=weekly_progress,
    )
