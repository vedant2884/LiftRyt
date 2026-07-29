"""The analytics engine — every number and every sentence in the Insights
tab and the Exercise Detail "intelligence" section is computed here, on
request, from `workouts`/`workout_exercises`/`workout_sets`. Nothing is
stored or pre-aggregated: at this data scale (one user's own workout
history) a handful of indexed SQL queries is both simpler and faster than
maintaining a materialized cache that could drift out of sync.

Two presentation surfaces share these primitives on purpose — that sharing
is what makes Exercise Intelligence "grow out of" Analytics rather than
exist as a second, disconnected system. `build_insights_summary()` backs
`GET /insights`; `build_exercise_intelligence()` backs the `intelligence`
field of `GET /exercises/{id}`.
"""

from collections import defaultdict
from datetime import UTC, date, datetime, timedelta

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.exercise import MUSCLE_GROUPS, Exercise
from app.models.workout import Workout
from app.models.workout_exercise import WorkoutExercise
from app.models.workout_set import WorkoutSet
from app.repositories.workout_repository import WorkoutRepository
from app.schemas.analytics import (
    ConsistencySummary,
    InsightItem,
    InsightsSummary,
    MoverExercise,
    Movers,
    MuscleBalanceEntry,
    PlateauedExercise,
    RecentPr,
    VolumeSummary,
    WeeklySessionPoint,
    WeeklyVolumePoint,
)
from app.schemas.exercise import ExerciseIntelligence, ExerciseStats, PersonalBest, ProgressPoint
from app.services import analytics_config as cfg
from app.services.workout_service import estimate_one_rm


def _utc_now() -> datetime:
    """A naive UTC timestamp, matching every `DateTime` column in this
    schema (none are `timezone=True`) — `datetime.utcnow()` is deprecated
    as of Python 3.12, but its timezone-aware replacement can't be
    compared directly against the naive datetimes SQLAlchemy returns.
    """
    return datetime.now(UTC).replace(tzinfo=None)


# --------------------------------------------------------------------------
# Shared building block
# --------------------------------------------------------------------------


async def session_timeseries_for_exercise(
    session: AsyncSession, user_id: int, exercise_id: int
) -> list[ProgressPoint]:
    """Every completed session that included this exercise, chronological —
    one point per session (grouping multiple sets down to that session's
    best set + total volume), not one point per set. The single query every
    other per-exercise calculation in this module builds on.
    """
    result = await session.execute(
        select(Workout.id, Workout.completed_at, WorkoutSet.weight_kg, WorkoutSet.reps)
        .join(WorkoutExercise, WorkoutSet.workout_exercise_id == WorkoutExercise.id)
        .join(Workout, WorkoutExercise.workout_id == Workout.id)
        .where(
            Workout.user_id == user_id,
            Workout.completed_at.is_not(None),
            WorkoutExercise.exercise_id == exercise_id,
        )
        .order_by(Workout.completed_at)
    )
    rows = result.all()

    sets_by_workout: dict[int, list] = defaultdict(list)
    order: list[int] = []
    for row in rows:
        if row.id not in sets_by_workout:
            order.append(row.id)
        sets_by_workout[row.id].append(row)

    points: list[ProgressPoint] = []
    for workout_id in order:
        workout_rows = sets_by_workout[workout_id]
        best = max(workout_rows, key=lambda r: estimate_one_rm(r.weight_kg, r.reps))
        volume = sum(r.weight_kg * r.reps for r in workout_rows)
        points.append(
            ProgressPoint(
                performed_at=workout_rows[0].completed_at,
                workout_id=workout_id,
                best_weight_kg=best.weight_kg,
                best_reps=best.reps,
                estimated_one_rm_kg=round(estimate_one_rm(best.weight_kg, best.reps), 1),
                session_volume_kg=round(volume, 1),
            )
        )
    return points


# --------------------------------------------------------------------------
# Exercise Detail — "intelligence"
# --------------------------------------------------------------------------


async def exercise_stats(session: AsyncSession, user_id: int, exercise_id: int) -> ExerciseStats:
    """The quick-glance stats already shown on Exercise Detail since Phase
    4 — moved here from `workout_service` now that its natural home,
    `session_timeseries_for_exercise`, exists, so the two don't run
    near-duplicate queries against the same tables.
    """
    points = await session_timeseries_for_exercise(session, user_id, exercise_id)
    if not points:
        return ExerciseStats(times_performed=0, last_performed_at=None, personal_best=None)

    best = max(points, key=lambda p: p.estimated_one_rm_kg)
    return ExerciseStats(
        times_performed=len(points),
        last_performed_at=points[-1].performed_at,
        personal_best=PersonalBest(
            weight_kg=best.best_weight_kg,
            reps=best.best_reps,
            estimated_one_rm_kg=best.estimated_one_rm_kg,
        ),
    )


def _strength_change_pct(points: list[ProgressPoint]) -> float | None:
    """`None` if there isn't a meaningful earlier baseline to compare
    against."""
    if len(points) < cfg.IMPROVING_MIN_SESSIONS:
        return None
    latest = points[-1]
    cutoff = latest.performed_at - timedelta(weeks=cfg.STRENGTH_CHANGE_LOOKBACK_WEEKS)
    baseline_candidates = [p for p in points[:-1] if p.performed_at <= cutoff]
    baseline = baseline_candidates[-1] if baseline_candidates else points[0]
    if baseline is latest or baseline.estimated_one_rm_kg <= 0:
        return None
    gain = latest.estimated_one_rm_kg - baseline.estimated_one_rm_kg
    return gain / baseline.estimated_one_rm_kg * 100


def _plateau_weeks(points: list[ProgressPoint], now: datetime) -> int | None:
    """`None` unless the exercise both has enough history to judge and is
    still being actively trained (see `PLATEAU_ACTIVE_WINDOW_WEEKS`)."""
    if len(points) < cfg.PLATEAU_MIN_SESSIONS:
        return None
    latest = points[-1]
    if (now - latest.performed_at).days > cfg.PLATEAU_ACTIVE_WINDOW_WEEKS * 7:
        return None

    cutoff = latest.performed_at - timedelta(weeks=cfg.PLATEAU_MIN_WEEKS)
    older = [p for p in points if p.performed_at <= cutoff]
    recent = [p for p in points if p.performed_at > cutoff]
    if not older or not recent:
        return None

    best_older = max(p.estimated_one_rm_kg for p in older)
    best_recent = max(p.estimated_one_rm_kg for p in recent)
    if best_older <= 0:
        return None
    if best_recent > best_older * (1 + cfg.PLATEAU_TOLERANCE_PCT / 100):
        return None

    since_best_older = next(p for p in older if p.estimated_one_rm_kg == best_older)
    return max(cfg.PLATEAU_MIN_WEEKS, (now - since_best_older.performed_at).days // 7)


def detect_insights(points: list[ProgressPoint], now: datetime | None = None) -> list[InsightItem]:
    """The per-exercise insight sentences shown on Exercise Detail —
    strength change, plateau, and "new estimated 1RM" — each gated by its
    own minimum-sample threshold (`analytics_config.py`) so a claim is
    never made from too little data.
    """
    now = now or _utc_now()
    insights: list[InsightItem] = []
    if not points:
        return insights

    change_pct = _strength_change_pct(points)
    if change_pct is not None and change_pct >= cfg.IMPROVING_THRESHOLD_PCT:
        insights.append(
            InsightItem(
                type="positive",
                message=(
                    f"Estimated 1RM increased {round(change_pct)}% over the last "
                    f"{cfg.STRENGTH_CHANGE_LOOKBACK_WEEKS} weeks"
                ),
            )
        )
    elif change_pct is not None and change_pct <= -cfg.IMPROVING_THRESHOLD_PCT:
        insights.append(
            InsightItem(
                type="warning",
                message=(
                    f"Estimated 1RM is down {round(abs(change_pct))}% over the last "
                    f"{cfg.STRENGTH_CHANGE_LOOKBACK_WEEKS} weeks"
                ),
            )
        )

    weeks_plateaued = _plateau_weeks(points, now)
    if weeks_plateaued is not None:
        insights.append(
            InsightItem(type="warning", message=f"Volume has plateaued for {weeks_plateaued} weeks")
        )

    if len(points) >= 2:
        latest, previous_best = points[-1], max(p.estimated_one_rm_kg for p in points[:-1])
        if latest.estimated_one_rm_kg > previous_best:
            insights.append(InsightItem(type="positive", message="New estimated 1RM achieved"))

    return insights


async def build_exercise_intelligence(
    session: AsyncSession, user_id: int, exercise_id: int
) -> ExerciseIntelligence | None:
    points = await session_timeseries_for_exercise(session, user_id, exercise_id)
    if not points:
        return None

    all_sets_result = await session.execute(
        select(WorkoutSet.weight_kg, WorkoutSet.reps)
        .join(WorkoutExercise, WorkoutSet.workout_exercise_id == WorkoutExercise.id)
        .join(Workout, WorkoutExercise.workout_id == Workout.id)
        .where(
            Workout.user_id == user_id,
            Workout.completed_at.is_not(None),
            WorkoutExercise.exercise_id == exercise_id,
        )
    )
    all_sets = all_sets_result.all()
    total_sets = len(all_sets)
    lifetime_volume = sum(s.weight_kg * s.reps for s in all_sets)

    recent_cutoff = _utc_now() - timedelta(weeks=cfg.COMPARISON_WINDOW_WEEKS)
    recent_sessions = len([p for p in points if p.performed_at >= recent_cutoff])

    return ExerciseIntelligence(
        lifetime_volume_kg=round(lifetime_volume, 1),
        average_weight_kg=round(sum(s.weight_kg for s in all_sets) / total_sets, 1),
        average_reps=round(sum(s.reps for s in all_sets) / total_sets, 1),
        average_sets_per_session=round(total_sets / len(points), 1),
        training_frequency_per_week=round(recent_sessions / cfg.COMPARISON_WINDOW_WEEKS, 1),
        first_performed_at=points[0].performed_at,
        progress_timeline=points[-cfg.PROGRESS_TIMELINE_LIMIT :],
        insights=detect_insights(points),
    )


# --------------------------------------------------------------------------
# Insights tab — account-wide aggregates
# --------------------------------------------------------------------------


def _week_start(dt: datetime) -> date:
    d = dt.date() if isinstance(dt, datetime) else dt
    return d - timedelta(days=d.weekday())


def _week_range(weeks: int) -> list[date]:
    current = _week_start(_utc_now())
    return [current - timedelta(weeks=i) for i in range(weeks - 1, -1, -1)]


async def _weekly_activity(
    session: AsyncSession, user_id: int
) -> tuple[list[WeeklySessionPoint], list[WeeklyVolumePoint]]:
    since = _utc_now() - timedelta(weeks=cfg.TREND_WEEKS)
    result = await session.execute(
        select(Workout.id, Workout.completed_at, WorkoutSet.weight_kg, WorkoutSet.reps)
        .join(WorkoutExercise, WorkoutExercise.workout_id == Workout.id)
        .join(WorkoutSet, WorkoutSet.workout_exercise_id == WorkoutExercise.id)
        .where(
            Workout.user_id == user_id,
            Workout.completed_at.is_not(None),
            Workout.completed_at >= since,
        )
    )
    rows = result.all()

    sessions_by_week: dict[date, set[int]] = defaultdict(set)
    volume_by_week: dict[date, float] = defaultdict(float)
    for row in rows:
        week = _week_start(row.completed_at)
        sessions_by_week[week].add(row.id)
        volume_by_week[week] += row.weight_kg * row.reps

    weeks = _week_range(cfg.TREND_WEEKS)
    session_points = [
        WeeklySessionPoint(week_start=w, session_count=len(sessions_by_week.get(w, set())))
        for w in weeks
    ]
    volume_points = [
        WeeklyVolumePoint(week_start=w, volume_kg=round(volume_by_week.get(w, 0.0), 1))
        for w in weeks
    ]
    return session_points, volume_points


def _delta_pct(current: float, prior: float) -> float | None:
    if prior <= 0:
        return None
    return round((current - prior) / prior * 100, 1)


async def build_consistency(
    session: AsyncSession, user_id: int, weekly_sessions: list[WeeklySessionPoint]
) -> ConsistencySummary:
    workout_repo = WorkoutRepository(session)
    lookback_start = date.today() - timedelta(days=60)
    workout_dates = set(await workout_repo.get_dates_since(user_id, lookback_start))
    streak = _current_streak(workout_dates, date.today())

    last_4 = sum(p.session_count for p in weekly_sessions[-cfg.COMPARISON_WINDOW_WEEKS :])
    prior_4 = sum(
        p.session_count
        for p in weekly_sessions[-2 * cfg.COMPARISON_WINDOW_WEEKS : -cfg.COMPARISON_WINDOW_WEEKS]
    )
    return ConsistencySummary(
        weekly_sessions=weekly_sessions,
        current_streak_days=streak,
        last_4_weeks_sessions=last_4,
        prior_4_weeks_sessions=prior_4,
        delta_pct=_delta_pct(last_4, prior_4),
    )


def _current_streak(workout_dates: set[date], today: date) -> int:
    cursor = today if today in workout_dates else today - timedelta(days=1)
    streak = 0
    while cursor in workout_dates:
        streak += 1
        cursor -= timedelta(days=1)
    return streak


def build_volume(weekly_volume: list[WeeklyVolumePoint]) -> VolumeSummary:
    last_4 = sum(p.volume_kg for p in weekly_volume[-cfg.COMPARISON_WINDOW_WEEKS :])
    prior_4 = sum(
        p.volume_kg
        for p in weekly_volume[-2 * cfg.COMPARISON_WINDOW_WEEKS : -cfg.COMPARISON_WINDOW_WEEKS]
    )
    return VolumeSummary(
        weekly_volume_kg=weekly_volume,
        last_4_weeks_volume_kg=round(last_4, 1),
        prior_4_weeks_volume_kg=round(prior_4, 1),
        delta_pct=_delta_pct(last_4, prior_4),
    )


async def build_muscle_balance(
    session: AsyncSession, user_id: int
) -> tuple[list[MuscleBalanceEntry], str | None]:
    since_prior = _utc_now() - timedelta(weeks=cfg.COMPARISON_WINDOW_WEEKS * 2)
    since_recent = _utc_now() - timedelta(weeks=cfg.COMPARISON_WINDOW_WEEKS)
    result = await session.execute(
        select(
            Exercise.primary_muscle,
            Workout.id,
            Workout.completed_at,
            WorkoutSet.weight_kg,
            WorkoutSet.reps,
        )
        .join(WorkoutExercise, WorkoutExercise.exercise_id == Exercise.id)
        .join(Workout, WorkoutExercise.workout_id == Workout.id)
        .join(WorkoutSet, WorkoutSet.workout_exercise_id == WorkoutExercise.id)
        .where(
            Workout.user_id == user_id,
            Workout.completed_at.is_not(None),
            Workout.completed_at >= since_prior,
        )
    )
    rows = result.all()

    recent_volume: dict[str, float] = defaultdict(float)
    recent_sessions: dict[str, set[int]] = defaultdict(set)
    prior_volume: dict[str, float] = defaultdict(float)
    for row in rows:
        volume = row.weight_kg * row.reps
        if row.completed_at >= since_recent:
            recent_volume[row.primary_muscle] += volume
            recent_sessions[row.primary_muscle].add(row.id)
        else:
            prior_volume[row.primary_muscle] += volume

    total = sum(recent_volume.values())
    entries = [
        MuscleBalanceEntry(
            muscle=muscle,
            volume_kg=round(recent_volume.get(muscle, 0.0), 1),
            session_count=len(recent_sessions.get(muscle, set())),
            share_pct=round(recent_volume.get(muscle, 0.0) / total * 100, 1) if total > 0 else 0.0,
        )
        for muscle in MUSCLE_GROUPS
    ]
    entries.sort(key=lambda e: e.volume_kg, reverse=True)

    insight = None
    if total > 0:
        lowest = min(entries, key=lambda e: e.volume_kg)
        prior_for_lowest = prior_volume.get(lowest.muscle, 0.0)
        if prior_for_lowest > 0:
            drop_pct = (prior_for_lowest - lowest.volume_kg) / prior_for_lowest * 100
            if drop_pct >= cfg.FREQUENCY_DROP_THRESHOLD_PCT:
                insight = (
                    f"{lowest.muscle} training frequency has dropped {round(drop_pct)}% vs. "
                    f"the previous {cfg.COMPARISON_WINDOW_WEEKS} weeks"
                )
    return entries, insight


async def _trained_exercises(session: AsyncSession, user_id: int) -> list[tuple[int, str]]:
    """Every non-archived exercise this user has logged in a completed
    workout — the shared exercise universe for both movers and PR
    scanning, each of which then walks per-exercise timeseries.
    """
    result = await session.execute(
        select(WorkoutExercise.exercise_id, Exercise.name)
        .join(Workout, WorkoutExercise.workout_id == Workout.id)
        .join(Exercise, Exercise.id == WorkoutExercise.exercise_id)
        .where(
            Workout.user_id == user_id,
            Workout.completed_at.is_not(None),
            Exercise.is_archived.is_(False),
        )
        .distinct()
    )
    return [(row.exercise_id, row.name) for row in result]


ExerciseTimeseries = dict[int, tuple[str, list[ProgressPoint]]]
"""exercise_id -> (exercise_name, chronological timeseries)."""


async def build_exercise_timeseries_map(session: AsyncSession, user_id: int) -> ExerciseTimeseries:
    """Fetches every trained exercise's full timeseries exactly once.
    `classify_movers` and `recent_prs` both need "every exercise's
    history" — calling this once and passing the result to both avoids
    running `session_timeseries_for_exercise` twice per exercise on
    every `GET /insights` request (previously N exercises meant 2N
    timeseries queries; now it's N).
    """
    exercises = await _trained_exercises(session, user_id)
    return {
        exercise_id: (
            exercise_name,
            await session_timeseries_for_exercise(session, user_id, exercise_id),
        )
        for exercise_id, exercise_name in exercises
    }


def classify_movers(timeseries: ExerciseTimeseries) -> Movers:
    now = _utc_now()
    improving: list[MoverExercise] = []
    plateaued: list[PlateauedExercise] = []
    for exercise_id, (exercise_name, points) in timeseries.items():
        change_pct = _strength_change_pct(points)
        if change_pct is not None and change_pct >= cfg.IMPROVING_THRESHOLD_PCT:
            improving.append(
                MoverExercise(
                    exercise_id=exercise_id,
                    exercise_name=exercise_name,
                    change_pct=round(change_pct, 1),
                    current_one_rm_kg=points[-1].estimated_one_rm_kg,
                )
            )
            continue
        weeks_plateaued = _plateau_weeks(points, now)
        if weeks_plateaued is not None:
            plateaued.append(
                PlateauedExercise(
                    exercise_id=exercise_id,
                    exercise_name=exercise_name,
                    weeks_plateaued=weeks_plateaued,
                )
            )

    improving.sort(key=lambda m: m.change_pct, reverse=True)
    plateaued.sort(key=lambda p: p.weeks_plateaued, reverse=True)
    return Movers(improving=improving[: cfg.MOVERS_LIMIT], plateaued=plateaued[: cfg.MOVERS_LIMIT])


def recent_prs(timeseries: ExerciseTimeseries, limit: int = cfg.RECENT_PRS_LIMIT) -> list[RecentPr]:
    """Walks each exercise's timeseries chronologically, flagging every
    session whose best set exceeded the running best-so-far — including
    the very first session ever logged for an exercise, an honest "first
    record." Deliberately *not* built on `best_one_rm_before` (which
    compares against every *other* workout regardless of when it
    happened): scanning retroactively across full history means an older
    workout must only be judged against what came before it, not against
    a workout that hadn't happened yet.
    """
    found: list[RecentPr] = []
    for exercise_id, (exercise_name, points) in timeseries.items():
        running_best: float | None = None
        for point in points:
            if running_best is None or point.estimated_one_rm_kg > running_best:
                found.append(
                    RecentPr(
                        exercise_id=exercise_id,
                        exercise_name=exercise_name,
                        achieved_at=point.performed_at,
                        estimated_one_rm_kg=point.estimated_one_rm_kg,
                        weight_kg=point.best_weight_kg,
                        reps=point.best_reps,
                    )
                )
                running_best = point.estimated_one_rm_kg

    found.sort(key=lambda pr: pr.achieved_at, reverse=True)
    return found[:limit]


def build_story(
    consistency: ConsistencySummary,
    volume: VolumeSummary,
    muscle_balance_insight: str | None,
    movers: Movers,
    prs: list[RecentPr],
) -> list[InsightItem]:
    """The headline synthesis at the top of Insights — what improved, what
    regressed, what deserves attention, in that priority order. Concrete
    evidence (PRs, the single biggest gain) comes first; softer trend
    deltas come last. Capped at `STORY_INSIGHTS_LIMIT` so the "story" stays
    a story, not a second copy of every section below it.
    """
    story: list[InsightItem] = []
    since_recent = _utc_now() - timedelta(weeks=cfg.COMPARISON_WINDOW_WEEKS)

    for pr in prs:
        if pr.achieved_at < since_recent or len(story) >= 2:
            break
        story.append(
            InsightItem(
                type="positive",
                message=f"New estimated 1RM on {pr.exercise_name} — {pr.estimated_one_rm_kg} kg",
            )
        )

    if movers.improving:
        top = movers.improving[0]
        story.append(
            InsightItem(
                type="positive",
                message=f"{top.exercise_name} is up {round(top.change_pct)}% — "
                "your best gain right now",
            )
        )

    if muscle_balance_insight:
        story.append(InsightItem(type="warning", message=muscle_balance_insight))

    if movers.plateaued and len(story) < cfg.STORY_INSIGHTS_LIMIT:
        top = movers.plateaued[0]
        story.append(
            InsightItem(
                type="warning",
                message=f"{top.exercise_name} has plateaued for {top.weeks_plateaued} weeks",
            )
        )

    if volume.delta_pct is not None and len(story) < cfg.STORY_INSIGHTS_LIMIT:
        if volume.delta_pct >= 15:
            story.append(
                InsightItem(
                    type="positive",
                    message=f"Training volume is up {round(volume.delta_pct)}% vs. the previous "
                    f"{cfg.COMPARISON_WINDOW_WEEKS} weeks",
                )
            )
        elif volume.delta_pct <= -15:
            story.append(
                InsightItem(
                    type="warning",
                    message=f"Training volume is down {round(abs(volume.delta_pct))}% vs. "
                    f"the previous {cfg.COMPARISON_WINDOW_WEEKS} weeks",
                )
            )

    if (
        consistency.delta_pct is not None
        and consistency.delta_pct >= 20
        and len(story) < cfg.STORY_INSIGHTS_LIMIT
    ):
        story.append(
            InsightItem(
                type="positive",
                message=f"{consistency.last_4_weeks_sessions} sessions in the last "
                f"{cfg.COMPARISON_WINDOW_WEEKS} weeks — your most consistent stretch recently",
            )
        )

    if not story:
        story.append(
            InsightItem(
                type="neutral", message="Steady training the last few weeks — nothing new to flag"
            )
        )

    return story[: cfg.STORY_INSIGHTS_LIMIT]


async def _completed_workout_count(session: AsyncSession, user_id: int, *, cap: int) -> int:
    result = await session.execute(
        select(func.count(Workout.id)).where(
            Workout.user_id == user_id, Workout.completed_at.is_not(None)
        )
    )
    return min(result.scalar_one() or 0, cap)


async def build_insights_summary(session: AsyncSession, user_id: int) -> InsightsSummary:
    completed_count = await _completed_workout_count(session, user_id, cap=2)
    if completed_count < 2:
        return InsightsSummary(
            has_enough_data=False,
            story=[],
            consistency=None,
            volume=None,
            muscle_balance=[],
            muscle_balance_insight=None,
            movers=Movers(improving=[], plateaued=[]),
            recent_prs=[],
        )

    weekly_sessions, weekly_volume = await _weekly_activity(session, user_id)
    consistency = await build_consistency(session, user_id, weekly_sessions)
    volume = build_volume(weekly_volume)
    muscle_balance, muscle_balance_insight = await build_muscle_balance(session, user_id)
    timeseries = await build_exercise_timeseries_map(session, user_id)
    movers = classify_movers(timeseries)
    prs = recent_prs(timeseries)
    story = build_story(consistency, volume, muscle_balance_insight, movers, prs)

    return InsightsSummary(
        has_enough_data=True,
        story=story,
        consistency=consistency,
        volume=volume,
        muscle_balance=muscle_balance,
        muscle_balance_insight=muscle_balance_insight,
        movers=movers,
        recent_prs=prs,
    )
