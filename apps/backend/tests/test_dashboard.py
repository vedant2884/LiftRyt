from datetime import date, datetime, timedelta

from app.models.exercise import Exercise
from app.models.weight_entry import WeightEntry
from app.models.workout import Workout
from tests.conftest import AUTH_HEADERS


async def _create_user_id(authed) -> int:
    response = await authed.get("/api/v1/auth/me", headers=AUTH_HEADERS)
    return response.json()["id"]


async def test_dashboard_is_honestly_empty_for_a_new_user(authed):
    response = await authed.get("/api/v1/dashboard", headers=AUTH_HEADERS)

    assert response.status_code == 200
    body = response.json()
    assert body["today_workout"] is None
    assert body["streak_days"] == 0
    assert body["current_weight_kg"] is None
    assert body["recent_pr"] is None
    assert len(body["weekly_progress"]) == 7
    assert all(day["completed"] is False for day in body["weekly_progress"])


async def test_dashboard_shows_todays_workout(authed, db_session):
    user_id = await _create_user_id(authed)

    async with db_session() as session:
        session.add(Workout(user_id=user_id, name="Push Day", performed_at=datetime.now()))
        await session.commit()

    response = await authed.get("/api/v1/dashboard", headers=AUTH_HEADERS)

    body = response.json()
    assert body["today_workout"]["name"] == "Push Day"
    today_str = date.today().isoformat()
    assert any(day["date"] == today_str and day["completed"] for day in body["weekly_progress"])


async def test_streak_counts_consecutive_days_ending_today(authed, db_session):
    user_id = await _create_user_id(authed)
    today = datetime.now()

    async with db_session() as session:
        for offset in range(3):
            session.add(
                Workout(
                    user_id=user_id,
                    name="Workout",
                    performed_at=today - timedelta(days=offset),
                )
            )
        await session.commit()

    response = await authed.get("/api/v1/dashboard", headers=AUTH_HEADERS)

    assert response.json()["streak_days"] == 3


async def test_streak_resets_after_a_gap(authed, db_session):
    user_id = await _create_user_id(authed)
    today = datetime.now()

    async with db_session() as session:
        # Yesterday is missing, breaking the streak before today.
        session.add(Workout(user_id=user_id, name="Workout", performed_at=today))
        session.add(
            Workout(user_id=user_id, name="Workout", performed_at=today - timedelta(days=2))
        )
        await session.commit()

    response = await authed.get("/api/v1/dashboard", headers=AUTH_HEADERS)

    assert response.json()["streak_days"] == 1


async def test_dashboard_shows_latest_weight_entry(authed, db_session):
    user_id = await _create_user_id(authed)
    today = date.today()

    async with db_session() as session:
        session.add(
            WeightEntry(user_id=user_id, weight_kg=71.0, logged_at=today - timedelta(days=3))
        )
        session.add(WeightEntry(user_id=user_id, weight_kg=70.4, logged_at=today))
        await session.commit()

    response = await authed.get("/api/v1/dashboard", headers=AUTH_HEADERS)

    body = response.json()
    assert body["current_weight_kg"] == 70.4
    assert body["current_weight_logged_at"] == today.isoformat()


async def test_dashboard_requires_authentication(client):
    response = await client.get("/api/v1/dashboard")
    assert response.status_code == 401


async def test_dashboard_shows_a_real_personal_record_once_one_exists(authed, db_session):
    async with db_session() as session:
        exercise = Exercise(
            name="Bench Press",
            primary_muscle="Chest",
            equipment="Barbell",
            movement_type="Compound",
        )
        session.add(exercise)
        await session.commit()
        await session.refresh(exercise)

    started = datetime.now() - timedelta(minutes=30)
    payload = {
        "name": "Push Day",
        "started_at": started.isoformat(),
        "completed_at": datetime.now().isoformat(),
        "exercises": [{"exercise_id": exercise.id, "sets": [{"weight_kg": 60, "reps": 8}]}],
    }
    await authed.post("/api/v1/workouts", json=payload, headers=AUTH_HEADERS)

    response = await authed.get("/api/v1/dashboard", headers=AUTH_HEADERS)

    recent_pr = response.json()["recent_pr"]
    assert recent_pr is not None
    assert recent_pr["exercise_name"] == "Bench Press"
    assert recent_pr["weight_kg"] == 60
