from datetime import timedelta

from app.models.exercise import Exercise
from app.models.workout import Workout
from app.models.workout_exercise import WorkoutExercise
from app.models.workout_set import WorkoutSet
from app.services.analytics_service import _utc_now
from tests.conftest import AUTH_HEADERS


async def _create_user_id(authed) -> int:
    response = await authed.get("/api/v1/auth/me", headers=AUTH_HEADERS)
    return response.json()["id"]


async def _seed_exercise(db_session, name: str = "Bench Press", muscle: str = "Chest") -> int:
    async with db_session() as session:
        exercise = Exercise(
            name=name, primary_muscle=muscle, equipment="Barbell", movement_type="Compound"
        )
        session.add(exercise)
        await session.commit()
        await session.refresh(exercise)
        return exercise.id


async def _seed_session(db_session, user_id, exercise_id, completed_at, weight_kg=60, reps=8):
    async with db_session() as session:
        workout = Workout(
            user_id=user_id,
            name="Push Day",
            performed_at=completed_at - timedelta(minutes=30),
            completed_at=completed_at,
        )
        we = WorkoutExercise(exercise_id=exercise_id, order_index=0)
        we.sets.append(WorkoutSet(set_number=1, weight_kg=weight_kg, reps=reps))
        workout.exercises.append(we)
        session.add(workout)
        await session.commit()


async def test_insights_requires_authentication(client):
    response = await client.get("/api/v1/insights")
    assert response.status_code == 401


async def test_insights_reports_not_enough_data_for_a_new_user(authed, db_session):
    user_id = await _create_user_id(authed)
    exercise_id = await _seed_exercise(db_session)
    await _seed_session(db_session, user_id, exercise_id, _utc_now())

    response = await authed.get("/api/v1/insights", headers=AUTH_HEADERS)

    assert response.status_code == 200
    body = response.json()
    assert body["has_enough_data"] is False
    assert body["story"] == []
    assert body["consistency"] is None
    assert body["movers"] == {"improving": [], "plateaued": []}


async def test_insights_returns_a_full_summary_once_there_is_history(authed, db_session):
    user_id = await _create_user_id(authed)
    exercise_id = await _seed_exercise(db_session)
    now = _utc_now()
    await _seed_session(db_session, user_id, exercise_id, now - timedelta(weeks=1), weight_kg=60)
    await _seed_session(db_session, user_id, exercise_id, now, weight_kg=65)

    response = await authed.get("/api/v1/insights", headers=AUTH_HEADERS)

    assert response.status_code == 200
    body = response.json()
    assert body["has_enough_data"] is True
    assert body["consistency"]["last_4_weeks_sessions"] == 2
    assert len(body["muscle_balance"]) == 7
    assert len(body["recent_prs"]) == 2
    assert len(body["story"]) >= 1
