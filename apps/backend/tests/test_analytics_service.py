from datetime import datetime, timedelta

from app.models.exercise import Exercise
from app.models.user import User
from app.models.workout import Workout
from app.models.workout_exercise import WorkoutExercise
from app.models.workout_set import WorkoutSet
from app.schemas.analytics import ConsistencySummary, Movers, VolumeSummary
from app.services import analytics_config as cfg
from app.services import analytics_service
from app.services.analytics_service import _utc_now


async def _seed_user(db_session) -> int:
    async with db_session() as session:
        user = User(firebase_uid="analytics-test-uid", email="analytics@example.com")
        session.add(user)
        await session.commit()
        await session.refresh(user)
        return user.id


async def _seed_exercise(db_session, name: str = "Bench Press", muscle: str = "Chest") -> int:
    async with db_session() as session:
        exercise = Exercise(
            name=name, primary_muscle=muscle, equipment="Barbell", movement_type="Compound"
        )
        session.add(exercise)
        await session.commit()
        await session.refresh(exercise)
        return exercise.id


async def _seed_session(
    db_session,
    user_id: int,
    exercise_id: int,
    completed_at: datetime,
    sets: list[tuple[float, int]],
) -> int:
    async with db_session() as session:
        workout = Workout(
            user_id=user_id,
            name="Push Day",
            performed_at=completed_at - timedelta(minutes=30),
            completed_at=completed_at,
        )
        we = WorkoutExercise(exercise_id=exercise_id, order_index=0)
        for i, (weight_kg, reps) in enumerate(sets, start=1):
            we.sets.append(WorkoutSet(set_number=i, weight_kg=weight_kg, reps=reps))
        workout.exercises.append(we)
        session.add(workout)
        await session.commit()
        await session.refresh(workout)
        return workout.id


class TestSessionTimeseries:
    async def test_groups_multiple_sets_into_one_session_point(self, db_session):
        user_id = await _seed_user(db_session)
        exercise_id = await _seed_exercise(db_session)
        # Epley(60, 8) = 76.0; Epley(80, 5) = 93.3 — unambiguously the best
        # set of the session by estimated 1RM.
        await _seed_session(db_session, user_id, exercise_id, _utc_now(), [(60, 8), (80, 5)])

        async with db_session() as session:
            points = await analytics_service.session_timeseries_for_exercise(
                session, user_id, exercise_id
            )

        assert len(points) == 1
        assert points[0].best_weight_kg == 80
        assert points[0].session_volume_kg == 60 * 8 + 80 * 5

    async def test_empty_for_an_exercise_never_performed(self, db_session):
        user_id = await _seed_user(db_session)
        exercise_id = await _seed_exercise(db_session)

        async with db_session() as session:
            points = await analytics_service.session_timeseries_for_exercise(
                session, user_id, exercise_id
            )

        assert points == []


class TestExerciseStats:
    async def test_never_performed_is_an_honest_zero(self, db_session):
        user_id = await _seed_user(db_session)
        exercise_id = await _seed_exercise(db_session)

        async with db_session() as session:
            stats = await analytics_service.exercise_stats(session, user_id, exercise_id)

        assert stats.times_performed == 0
        assert stats.personal_best is None


class TestDetectInsights:
    async def test_flags_a_strength_increase_past_the_threshold(self, db_session):
        user_id = await _seed_user(db_session)
        exercise_id = await _seed_exercise(db_session)
        now = _utc_now()
        baseline = now - timedelta(weeks=cfg.STRENGTH_CHANGE_LOOKBACK_WEEKS + 1)
        await _seed_session(db_session, user_id, exercise_id, baseline, [(60, 8)])
        await _seed_session(
            db_session, user_id, exercise_id, baseline + timedelta(weeks=2), [(65, 8)]
        )
        await _seed_session(db_session, user_id, exercise_id, now, [(75, 8)])  # well past +5%

        async with db_session() as session:
            points = await analytics_service.session_timeseries_for_exercise(
                session, user_id, exercise_id
            )
        insights = analytics_service.detect_insights(points, now=now)

        assert any(i.type == "positive" and "increased" in i.message for i in insights)

    async def test_a_change_just_under_the_threshold_stays_quiet(self, db_session):
        user_id = await _seed_user(db_session)
        exercise_id = await _seed_exercise(db_session)
        now = _utc_now()
        baseline = now - timedelta(weeks=cfg.STRENGTH_CHANGE_LOOKBACK_WEEKS + 1)
        # Epley 1RM at 100x1 = 100; at 102x1 = 102 -> 2% gain, under the 5% bar.
        await _seed_session(db_session, user_id, exercise_id, baseline, [(100, 1)])
        await _seed_session(
            db_session, user_id, exercise_id, baseline + timedelta(weeks=2), [(101, 1)]
        )
        await _seed_session(db_session, user_id, exercise_id, now, [(102, 1)])

        async with db_session() as session:
            points = await analytics_service.session_timeseries_for_exercise(
                session, user_id, exercise_id
            )
        insights = analytics_service.detect_insights(points, now=now)

        assert not any("increased" in i.message for i in insights)

    async def test_flags_a_plateau_when_recent_best_does_not_clear_the_older_best(self, db_session):
        user_id = await _seed_user(db_session)
        exercise_id = await _seed_exercise(db_session)
        now = _utc_now()
        await _seed_session(db_session, user_id, exercise_id, now - timedelta(weeks=8), [(80, 5)])
        await _seed_session(db_session, user_id, exercise_id, now - timedelta(weeks=5), [(80, 5)])
        await _seed_session(db_session, user_id, exercise_id, now - timedelta(weeks=2), [(80, 5)])
        await _seed_session(db_session, user_id, exercise_id, now, [(80, 5)])

        async with db_session() as session:
            points = await analytics_service.session_timeseries_for_exercise(
                session, user_id, exercise_id
            )
        insights = analytics_service.detect_insights(points, now=now)

        assert any(i.type == "warning" and "plateaued" in i.message for i in insights)

    async def test_does_not_flag_a_plateau_when_no_longer_actively_trained(self, db_session):
        user_id = await _seed_user(db_session)
        exercise_id = await _seed_exercise(db_session)
        now = _utc_now()
        # Same flat history as above, but the last session was 6 weeks ago —
        # abandoned, not plateaued.
        for weeks_ago in (12, 10, 8, 6):
            await _seed_session(
                db_session, user_id, exercise_id, now - timedelta(weeks=weeks_ago), [(80, 5)]
            )

        async with db_session() as session:
            points = await analytics_service.session_timeseries_for_exercise(
                session, user_id, exercise_id
            )
        insights = analytics_service.detect_insights(points, now=now)

        assert not any("plateaued" in i.message for i in insights)

    async def test_flags_a_new_estimated_one_rm(self, db_session):
        user_id = await _seed_user(db_session)
        exercise_id = await _seed_exercise(db_session)
        now = _utc_now()
        await _seed_session(db_session, user_id, exercise_id, now - timedelta(weeks=2), [(60, 5)])
        await _seed_session(db_session, user_id, exercise_id, now, [(90, 5)])

        async with db_session() as session:
            points = await analytics_service.session_timeseries_for_exercise(
                session, user_id, exercise_id
            )
        insights = analytics_service.detect_insights(points, now=now)

        assert any("New estimated 1RM" in i.message for i in insights)


class TestClassifyMovers:
    async def test_separates_improving_from_plateaued_exercises(self, db_session):
        user_id = await _seed_user(db_session)
        improving_id = await _seed_exercise(db_session, name="Bench Press", muscle="Chest")
        plateaued_id = await _seed_exercise(db_session, name="Squat", muscle="Legs")
        now = _utc_now()

        baseline = now - timedelta(weeks=cfg.STRENGTH_CHANGE_LOOKBACK_WEEKS + 1)
        await _seed_session(db_session, user_id, improving_id, baseline, [(60, 5)])
        await _seed_session(
            db_session, user_id, improving_id, baseline + timedelta(weeks=2), [(65, 5)]
        )
        await _seed_session(db_session, user_id, improving_id, now, [(90, 5)])

        for weeks_ago in (8, 5, 2, 0):
            await _seed_session(
                db_session,
                user_id,
                plateaued_id,
                now - timedelta(weeks=weeks_ago),
                [(100, 5)],
            )

        async with db_session() as session:
            timeseries = await analytics_service.build_exercise_timeseries_map(session, user_id)
            movers = analytics_service.classify_movers(timeseries)

        assert {m.exercise_id for m in movers.improving} == {improving_id}
        assert {p.exercise_id for p in movers.plateaued} == {plateaued_id}

    async def test_archived_exercises_are_excluded(self, db_session):
        user_id = await _seed_user(db_session)
        exercise_id = await _seed_exercise(db_session)
        now = _utc_now()
        for weeks_ago in (8, 5, 2, 0):
            await _seed_session(
                db_session, user_id, exercise_id, now - timedelta(weeks=weeks_ago), [(80, 5)]
            )

        async with db_session() as session:
            exercise = await session.get(Exercise, exercise_id)
            exercise.is_archived = True
            await session.commit()

        async with db_session() as session:
            timeseries = await analytics_service.build_exercise_timeseries_map(session, user_id)
            movers = analytics_service.classify_movers(timeseries)

        assert not any(p.exercise_id == exercise_id for p in movers.plateaued)


class TestMuscleBalance:
    async def test_ranks_muscles_by_recent_volume_and_flags_a_real_drop(self, db_session):
        user_id = await _seed_user(db_session)
        chest_id = await _seed_exercise(db_session, name="Bench Press", muscle="Chest")
        legs_id = await _seed_exercise(db_session, name="Squat", muscle="Legs")
        now = _utc_now()

        # Chest: heavily trained 4-8 weeks ago, absent in the last 4 weeks —
        # a real, flaggable drop.
        await _seed_session(db_session, user_id, chest_id, now - timedelta(weeks=6), [(80, 10)])
        await _seed_session(db_session, user_id, chest_id, now - timedelta(weeks=5), [(80, 10)])
        # Legs: trained recently.
        await _seed_session(db_session, user_id, legs_id, now - timedelta(weeks=1), [(100, 8)])

        async with db_session() as session:
            entries, insight = await analytics_service.build_muscle_balance(session, user_id)

        legs_entry = next(e for e in entries if e.muscle == "Legs")
        assert legs_entry.volume_kg == 800
        assert insight is not None
        assert "Chest" in insight


class TestRecentPrs:
    async def test_orders_most_recent_first(self, db_session):
        user_id = await _seed_user(db_session)
        exercise_id = await _seed_exercise(db_session)
        now = _utc_now()
        await _seed_session(db_session, user_id, exercise_id, now - timedelta(weeks=2), [(60, 5)])
        await _seed_session(db_session, user_id, exercise_id, now, [(90, 5)])

        async with db_session() as session:
            timeseries = await analytics_service.build_exercise_timeseries_map(session, user_id)
            prs = analytics_service.recent_prs(timeseries)

        # Both sessions are PRs (each beats everything before it).
        assert len(prs) == 2
        assert prs[0].achieved_at > prs[1].achieved_at


class TestBuildStory:
    def test_leads_with_a_recent_pr_over_softer_trend_deltas(self):
        consistency = ConsistencySummary(
            weekly_sessions=[],
            current_streak_days=1,
            last_4_weeks_sessions=5,
            prior_4_weeks_sessions=5,
            delta_pct=0.0,
        )
        volume = VolumeSummary(
            weekly_volume_kg=[],
            last_4_weeks_volume_kg=100,
            prior_4_weeks_volume_kg=100,
            delta_pct=0.0,
        )
        from app.schemas.analytics import RecentPr

        prs = [
            RecentPr(
                exercise_id=1,
                exercise_name="Bench Press",
                achieved_at=_utc_now(),
                estimated_one_rm_kg=100.0,
                weight_kg=90,
                reps=3,
            )
        ]

        story = analytics_service.build_story(
            consistency, volume, None, Movers(improving=[], plateaued=[]), prs
        )

        assert story[0].type == "positive"
        assert "Bench Press" in story[0].message

    def test_falls_back_to_a_neutral_line_when_nothing_is_notable(self):
        consistency = ConsistencySummary(
            weekly_sessions=[],
            current_streak_days=0,
            last_4_weeks_sessions=4,
            prior_4_weeks_sessions=4,
            delta_pct=0.0,
        )
        volume = VolumeSummary(
            weekly_volume_kg=[],
            last_4_weeks_volume_kg=100,
            prior_4_weeks_volume_kg=100,
            delta_pct=0.0,
        )

        story = analytics_service.build_story(
            consistency, volume, None, Movers(improving=[], plateaued=[]), []
        )

        assert len(story) == 1
        assert story[0].type == "neutral"


class TestBuildInsightsSummary:
    async def test_reports_not_enough_data_with_fewer_than_two_completed_workouts(self, db_session):
        user_id = await _seed_user(db_session)
        exercise_id = await _seed_exercise(db_session)
        await _seed_session(db_session, user_id, exercise_id, _utc_now(), [(60, 8)])

        async with db_session() as session:
            summary = await analytics_service.build_insights_summary(session, user_id)

        assert summary.has_enough_data is False
        assert summary.story == []

    async def test_builds_a_full_summary_once_there_is_enough_history(self, db_session):
        user_id = await _seed_user(db_session)
        exercise_id = await _seed_exercise(db_session)
        now = _utc_now()
        await _seed_session(db_session, user_id, exercise_id, now - timedelta(weeks=1), [(60, 8)])
        await _seed_session(db_session, user_id, exercise_id, now, [(65, 8)])

        async with db_session() as session:
            summary = await analytics_service.build_insights_summary(session, user_id)

        assert summary.has_enough_data is True
        assert summary.consistency is not None
        assert summary.volume is not None
        assert len(summary.muscle_balance) == 7
