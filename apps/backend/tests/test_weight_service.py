from datetime import date, timedelta

from app.models.user import User
from app.models.weight_entry import WeightEntry
from app.services import weight_service


async def _seed_user(db_session) -> int:
    async with db_session() as session:
        user = User(firebase_uid="weight-test-uid", email="weight@example.com")
        session.add(user)
        await session.commit()
        await session.refresh(user)
        return user.id


async def _seed_entries(db_session, user_id: int, readings: list[tuple[date, float]]) -> None:
    async with db_session() as session:
        for logged_at, weight_kg in readings:
            session.add(WeightEntry(user_id=user_id, weight_kg=weight_kg, logged_at=logged_at))
        await session.commit()


class TestBuildWeightSummary:
    async def test_empty_history_returns_all_nones(self, db_session):
        user_id = await _seed_user(db_session)

        async with db_session() as session:
            summary = await weight_service.build_weight_summary(session, user_id)

        assert summary.entries == []
        assert summary.trend == []
        assert summary.current_weight_kg is None
        assert summary.change_kg is None
        assert summary.goal_weight_kg is None

    async def test_single_entry_has_no_change(self, db_session):
        user_id = await _seed_user(db_session)
        today = date.today()
        await _seed_entries(db_session, user_id, [(today, 80.0)])

        async with db_session() as session:
            summary = await weight_service.build_weight_summary(session, user_id)

        assert summary.current_weight_kg == 80.0
        assert summary.starting_weight_kg == 80.0
        assert summary.change_kg is None
        assert len(summary.trend) == 1

    async def test_change_is_current_minus_starting(self, db_session):
        user_id = await _seed_user(db_session)
        today = date.today()
        await _seed_entries(
            db_session,
            user_id,
            [(today - timedelta(days=10), 82.0), (today, 79.0)],
        )

        async with db_session() as session:
            summary = await weight_service.build_weight_summary(session, user_id)

        assert summary.current_weight_kg == 79.0
        assert summary.starting_weight_kg == 82.0
        assert summary.change_kg == -3.0

    async def test_same_day_duplicate_readings_are_averaged_into_one_trend_point(self, db_session):
        user_id = await _seed_user(db_session)
        today = date.today()
        await _seed_entries(db_session, user_id, [(today, 80.0), (today, 82.0)])

        async with db_session() as session:
            summary = await weight_service.build_weight_summary(session, user_id)

        assert len(summary.trend) == 1
        assert summary.trend[0].weight_kg == 81.0

    async def test_trend_smooths_over_a_trailing_window(self, db_session):
        user_id = await _seed_user(db_session)
        today = date.today()
        # Ten distinct days, alternating 80/82 — a raw jagged signal.
        readings = [
            (today - timedelta(days=9 - i), 80.0 if i % 2 == 0 else 82.0) for i in range(10)
        ]
        await _seed_entries(db_session, user_id, readings)

        async with db_session() as session:
            summary = await weight_service.build_weight_summary(session, user_id)

        assert len(summary.trend) == 10
        # The last point averages the trailing 7-day window, not just the
        # single (noisy) final reading.
        last = summary.trend[-1].weight_kg
        assert last != readings[-1][1]
        assert 80.0 < last < 82.0

    async def test_remaining_to_goal_uses_current_weight(self, db_session):
        user_id = await _seed_user(db_session)
        await _seed_entries(db_session, user_id, [(date.today(), 85.0)])

        async with db_session() as session:
            await weight_service.WeightEntryRepository(session).set_goal(user_id, 80.0)
            summary = await weight_service.build_weight_summary(session, user_id)

        assert summary.goal_weight_kg == 80.0
        assert summary.remaining_to_goal_kg == 5.0

    async def test_clearing_goal_removes_it_from_summary(self, db_session):
        user_id = await _seed_user(db_session)
        await _seed_entries(db_session, user_id, [(date.today(), 85.0)])

        async with db_session() as session:
            repo = weight_service.WeightEntryRepository(session)
            await repo.set_goal(user_id, 80.0)
            await repo.set_goal(user_id, None)
            summary = await weight_service.build_weight_summary(session, user_id)

        assert summary.goal_weight_kg is None
        assert summary.remaining_to_goal_kg is None
