from datetime import datetime, timedelta

from app.models.exercise import Exercise
from tests.conftest import AUTH_HEADERS


async def _seed_exercise(db_session, name: str = "Bench Press", muscle: str = "Chest") -> int:
    async with db_session() as session:
        exercise = Exercise(
            name=name, primary_muscle=muscle, equipment="Barbell", movement_type="Compound"
        )
        session.add(exercise)
        await session.commit()
        await session.refresh(exercise)
        return exercise.id


def _workout_payload(
    exercise_id: int,
    name: str = "Push Day",
    started_at: datetime | None = None,
    completed_at: datetime | None = None,
    sets: list[dict] | None = None,
) -> dict:
    started_at = started_at or datetime(2026, 1, 1, 10, 0, 0)
    sets = (
        sets if sets is not None else [{"weight_kg": 60, "reps": 8}, {"weight_kg": 60, "reps": 8}]
    )
    payload: dict = {
        "name": name,
        "started_at": started_at.isoformat(),
        "exercises": [{"exercise_id": exercise_id, "sets": sets}],
    }
    if completed_at is not None:
        payload["completed_at"] = completed_at.isoformat()
    return payload


async def test_create_workout_without_completion_has_no_summary(authed, db_session):
    exercise_id = await _seed_exercise(db_session)
    payload = _workout_payload(exercise_id)

    response = await authed.post("/api/v1/workouts", json=payload, headers=AUTH_HEADERS)

    assert response.status_code == 201
    body = response.json()
    assert body["completion_summary"] is None
    assert body["workout"]["completed_at"] is None
    assert body["workout"]["exercises"][0]["exercise_name"] == "Bench Press"


async def test_finishing_a_workout_returns_a_completion_summary(authed, db_session):
    exercise_id = await _seed_exercise(db_session)
    started = datetime(2026, 1, 1, 10, 0, 0)
    completed = started + timedelta(minutes=42)
    payload = _workout_payload(exercise_id, started_at=started, completed_at=completed)

    response = await authed.post("/api/v1/workouts", json=payload, headers=AUTH_HEADERS)

    assert response.status_code == 201
    summary = response.json()["completion_summary"]
    assert summary["duration_seconds"] == 42 * 60
    assert summary["total_exercises"] == 1
    assert summary["total_sets"] == 2
    assert summary["total_volume_kg"] == 60 * 8 * 2
    assert len(summary["personal_records"]) == 1
    record = summary["personal_records"][0]
    assert record["exercise_name"] == "Bench Press"
    assert record["previous_best_kg"] is None


async def test_beating_a_previous_best_is_flagged_as_a_new_pr(authed, db_session):
    exercise_id = await _seed_exercise(db_session)
    started = datetime(2026, 1, 1, 10, 0, 0)

    first = _workout_payload(
        exercise_id,
        started_at=started,
        completed_at=started + timedelta(minutes=30),
        sets=[{"weight_kg": 60, "reps": 8}],
    )
    await authed.post("/api/v1/workouts", json=first, headers=AUTH_HEADERS)

    second_started = started + timedelta(days=2)
    second = _workout_payload(
        exercise_id,
        started_at=second_started,
        completed_at=second_started + timedelta(minutes=30),
        sets=[{"weight_kg": 70, "reps": 8}],
    )
    response = await authed.post("/api/v1/workouts", json=second, headers=AUTH_HEADERS)

    summary = response.json()["completion_summary"]
    assert len(summary["personal_records"]) == 1
    record = summary["personal_records"][0]
    assert record["weight_kg"] == 70
    assert record["previous_best_kg"] is not None


async def test_not_beating_a_previous_best_is_not_a_pr(authed, db_session):
    exercise_id = await _seed_exercise(db_session)
    started = datetime(2026, 1, 1, 10, 0, 0)

    first = _workout_payload(
        exercise_id,
        started_at=started,
        completed_at=started + timedelta(minutes=30),
        sets=[{"weight_kg": 70, "reps": 8}],
    )
    await authed.post("/api/v1/workouts", json=first, headers=AUTH_HEADERS)

    second_started = started + timedelta(days=2)
    second = _workout_payload(
        exercise_id,
        started_at=second_started,
        completed_at=second_started + timedelta(minutes=30),
        sets=[{"weight_kg": 60, "reps": 8}],
    )
    response = await authed.post("/api/v1/workouts", json=second, headers=AUTH_HEADERS)

    assert response.json()["completion_summary"]["personal_records"] == []


async def test_volume_delta_compares_against_last_workout_with_same_name(authed, db_session):
    exercise_id = await _seed_exercise(db_session)
    started = datetime(2026, 1, 1, 10, 0, 0)

    first = _workout_payload(
        exercise_id,
        started_at=started,
        completed_at=started + timedelta(minutes=30),
        sets=[{"weight_kg": 60, "reps": 8}],
    )
    await authed.post("/api/v1/workouts", json=first, headers=AUTH_HEADERS)

    second_started = started + timedelta(days=2)
    second = _workout_payload(
        exercise_id,
        started_at=second_started,
        completed_at=second_started + timedelta(minutes=30),
        sets=[{"weight_kg": 60, "reps": 10}],
    )
    response = await authed.post("/api/v1/workouts", json=second, headers=AUTH_HEADERS)

    assert response.json()["completion_summary"]["volume_delta_vs_last_kg"] == 600 - 480


async def test_get_list_update_delete_workout_lifecycle(authed, db_session):
    exercise_id = await _seed_exercise(db_session)
    payload = _workout_payload(exercise_id)

    create_response = await authed.post("/api/v1/workouts", json=payload, headers=AUTH_HEADERS)
    workout_id = create_response.json()["workout"]["id"]

    get_response = await authed.get(f"/api/v1/workouts/{workout_id}", headers=AUTH_HEADERS)
    assert get_response.status_code == 200

    list_response = await authed.get("/api/v1/workouts", headers=AUTH_HEADERS)
    assert list_response.status_code == 200
    assert any(w["id"] == workout_id for w in list_response.json())

    updated_payload = _workout_payload(exercise_id, sets=[{"weight_kg": 65, "reps": 5}])
    patch_response = await authed.patch(
        f"/api/v1/workouts/{workout_id}", json=updated_payload, headers=AUTH_HEADERS
    )
    assert patch_response.status_code == 200
    assert patch_response.json()["exercises"][0]["sets"][0]["weight_kg"] == 65

    delete_response = await authed.delete(f"/api/v1/workouts/{workout_id}", headers=AUTH_HEADERS)
    assert delete_response.status_code == 204

    missing_response = await authed.get(f"/api/v1/workouts/{workout_id}", headers=AUTH_HEADERS)
    assert missing_response.status_code == 404


async def test_get_latest_workout_by_name_supports_copy_last_workout(authed, db_session):
    exercise_id = await _seed_exercise(db_session)
    started = datetime(2026, 1, 1, 10, 0, 0)
    payload = _workout_payload(
        exercise_id, started_at=started, completed_at=started + timedelta(minutes=30)
    )
    await authed.post("/api/v1/workouts", json=payload, headers=AUTH_HEADERS)

    response = await authed.get(
        "/api/v1/workouts/latest", params={"name": "Push Day"}, headers=AUTH_HEADERS
    )
    assert response.status_code == 200
    assert response.json()["name"] == "Push Day"

    missing_response = await authed.get(
        "/api/v1/workouts/latest", params={"name": "Leg Day"}, headers=AUTH_HEADERS
    )
    assert missing_response.status_code == 404


async def test_create_workout_with_unknown_exercise_id_returns_400(authed):
    payload = _workout_payload(exercise_id=999999)

    response = await authed.post("/api/v1/workouts", json=payload, headers=AUTH_HEADERS)

    assert response.status_code == 400


async def test_workout_routes_require_authentication(client):
    response = await client.get("/api/v1/workouts")
    assert response.status_code == 401
