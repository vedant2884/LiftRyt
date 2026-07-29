from contextlib import contextmanager
from datetime import datetime, timedelta
from unittest.mock import patch

from app.core import security
from app.models.exercise import Exercise
from tests.conftest import AUTH_HEADERS

_OTHER_USER_TOKEN = {
    "uid": "firebase-uid-other",
    "email": "other@example.com",
    "name": "Other Athlete",
    "picture": None,
}


@contextmanager
def _as_other_user():
    """Swaps the mocked Firebase verification to a second, distinct user —
    for asserting one user's custom exercises are invisible to another.
    """
    with patch.object(security.firebase_auth, "verify_id_token", return_value=_OTHER_USER_TOKEN):
        yield


async def _seed_exercise(
    db_session,
    name: str = "Bench Press",
    muscle: str = "Chest",
    equipment: str = "Barbell",
    movement_type: str = "Compound",
) -> int:
    async with db_session() as session:
        exercise = Exercise(
            name=name, primary_muscle=muscle, equipment=equipment, movement_type=movement_type
        )
        session.add(exercise)
        await session.commit()
        await session.refresh(exercise)
        return exercise.id


async def _seed_exercises(db_session) -> None:
    async with db_session() as session:
        session.add_all(
            [
                Exercise(
                    name="Bench Press",
                    primary_muscle="Chest",
                    equipment="Barbell",
                    movement_type="Compound",
                ),
                Exercise(
                    name="Incline Bench Press",
                    primary_muscle="Chest",
                    equipment="Barbell",
                    movement_type="Compound",
                ),
                Exercise(
                    name="Squat",
                    primary_muscle="Legs",
                    equipment="Barbell",
                    movement_type="Compound",
                ),
                Exercise(
                    name="Lateral Raise",
                    primary_muscle="Shoulders",
                    equipment="Dumbbell",
                    movement_type="Isolation",
                ),
            ]
        )
        await session.commit()


def _custom_exercise_payload(name: str = "My Cable Curl") -> dict:
    return {
        "name": name,
        "primary_muscle": "Biceps",
        "equipment": "Cable",
        "movement_type": "Isolation",
    }


def _workout_payload(exercise_id: int, completed: bool = True) -> dict:
    started = datetime(2026, 1, 1, 10, 0, 0)
    payload: dict = {
        "name": "Push Day",
        "started_at": started.isoformat(),
        "exercises": [{"exercise_id": exercise_id, "sets": [{"weight_kg": 60, "reps": 8}]}],
    }
    if completed:
        payload["completed_at"] = (started + timedelta(minutes=30)).isoformat()
    return payload


async def test_list_exercises_requires_authentication(client):
    response = await client.get("/api/v1/exercises")
    assert response.status_code == 401


async def test_search_exercises_by_name(authed, db_session):
    await _seed_exercises(db_session)

    response = await authed.get(
        "/api/v1/exercises", params={"search": "bench"}, headers=AUTH_HEADERS
    )

    assert response.status_code == 200
    names = {exercise["name"] for exercise in response.json()}
    assert names == {"Bench Press", "Incline Bench Press"}


async def test_filter_exercises_by_muscle(authed, db_session):
    await _seed_exercises(db_session)

    response = await authed.get(
        "/api/v1/exercises", params={"muscle": "Legs"}, headers=AUTH_HEADERS
    )

    assert response.status_code == 200
    names = {exercise["name"] for exercise in response.json()}
    assert names == {"Squat"}


async def test_filter_exercises_by_equipment(authed, db_session):
    await _seed_exercises(db_session)

    response = await authed.get(
        "/api/v1/exercises", params={"equipment": "Dumbbell"}, headers=AUTH_HEADERS
    )

    assert response.status_code == 200
    names = {exercise["name"] for exercise in response.json()}
    assert names == {"Lateral Raise"}


async def test_filter_exercises_by_movement_type(authed, db_session):
    await _seed_exercises(db_session)

    response = await authed.get(
        "/api/v1/exercises", params={"movement_type": "Isolation"}, headers=AUTH_HEADERS
    )

    assert response.status_code == 200
    names = {exercise["name"] for exercise in response.json()}
    assert names == {"Lateral Raise"}


async def test_create_custom_exercise_appears_in_search_marked_as_custom(authed):
    response = await authed.post(
        "/api/v1/exercises", json=_custom_exercise_payload(), headers=AUTH_HEADERS
    )

    assert response.status_code == 201
    body = response.json()
    assert body["is_custom"] is True
    assert body["is_favorite"] is False

    listed = await authed.get(
        "/api/v1/exercises", params={"search": "My Cable Curl"}, headers=AUTH_HEADERS
    )
    assert [e["name"] for e in listed.json()] == ["My Cable Curl"]


async def test_creating_a_duplicate_custom_exercise_name_conflicts(authed):
    await authed.post("/api/v1/exercises", json=_custom_exercise_payload(), headers=AUTH_HEADERS)

    response = await authed.post(
        "/api/v1/exercises", json=_custom_exercise_payload(), headers=AUTH_HEADERS
    )

    assert response.status_code == 409


async def test_custom_exercise_name_may_match_a_global_exercises_name(authed, db_session):
    await _seed_exercise(db_session, name="Bench Press")

    response = await authed.post(
        "/api/v1/exercises",
        json=_custom_exercise_payload(name="Bench Press"),
        headers=AUTH_HEADERS,
    )

    assert response.status_code == 201


async def test_custom_exercise_is_not_visible_to_other_users(authed):
    created = await authed.post(
        "/api/v1/exercises", json=_custom_exercise_payload(), headers=AUTH_HEADERS
    )
    exercise_id = created.json()["id"]

    with _as_other_user():
        listed = await authed.get("/api/v1/exercises", headers=AUTH_HEADERS)
        detail = await authed.get(f"/api/v1/exercises/{exercise_id}", headers=AUTH_HEADERS)

    assert exercise_id not in {e["id"] for e in listed.json()}
    assert detail.status_code == 404


async def test_update_custom_exercise(authed):
    created = await authed.post(
        "/api/v1/exercises", json=_custom_exercise_payload(), headers=AUTH_HEADERS
    )
    exercise_id = created.json()["id"]

    response = await authed.patch(
        f"/api/v1/exercises/{exercise_id}",
        json=_custom_exercise_payload(name="My Renamed Curl"),
        headers=AUTH_HEADERS,
    )

    assert response.status_code == 200
    assert response.json()["name"] == "My Renamed Curl"


async def test_cannot_update_a_global_exercise(authed, db_session):
    exercise_id = await _seed_exercise(db_session)

    response = await authed.patch(
        f"/api/v1/exercises/{exercise_id}",
        json=_custom_exercise_payload(),
        headers=AUTH_HEADERS,
    )

    assert response.status_code == 404


async def test_cannot_update_another_users_custom_exercise(authed):
    created = await authed.post(
        "/api/v1/exercises", json=_custom_exercise_payload(), headers=AUTH_HEADERS
    )
    exercise_id = created.json()["id"]

    with _as_other_user():
        response = await authed.patch(
            f"/api/v1/exercises/{exercise_id}",
            json=_custom_exercise_payload(name="Hijacked"),
            headers=AUTH_HEADERS,
        )

    assert response.status_code == 404


async def test_archiving_a_custom_exercise_hides_it_but_preserves_workout_history(authed):
    created = await authed.post(
        "/api/v1/exercises", json=_custom_exercise_payload(), headers=AUTH_HEADERS
    )
    exercise_id = created.json()["id"]
    workout = await authed.post(
        "/api/v1/workouts", json=_workout_payload(exercise_id), headers=AUTH_HEADERS
    )
    workout_id = workout.json()["workout"]["id"]

    archive_response = await authed.delete(f"/api/v1/exercises/{exercise_id}", headers=AUTH_HEADERS)
    assert archive_response.status_code == 204

    listed = await authed.get("/api/v1/exercises", headers=AUTH_HEADERS)
    assert exercise_id not in {e["id"] for e in listed.json()}

    workout_detail = await authed.get(f"/api/v1/workouts/{workout_id}", headers=AUTH_HEADERS)
    assert workout_detail.json()["exercises"][0]["exercise_name"] == "My Cable Curl"


async def test_favorite_and_unfavorite_exercise(authed, db_session):
    exercise_id = await _seed_exercise(db_session)

    favorite_response = await authed.post(
        f"/api/v1/exercises/{exercise_id}/favorite", headers=AUTH_HEADERS
    )
    assert favorite_response.status_code == 204

    listed = await authed.get("/api/v1/exercises", headers=AUTH_HEADERS)
    assert listed.json()[0]["is_favorite"] is True

    unfavorite_response = await authed.delete(
        f"/api/v1/exercises/{exercise_id}/favorite", headers=AUTH_HEADERS
    )
    assert unfavorite_response.status_code == 204

    listed_again = await authed.get("/api/v1/exercises", headers=AUTH_HEADERS)
    assert listed_again.json()[0]["is_favorite"] is False


async def test_favoriting_twice_is_idempotent(authed, db_session):
    exercise_id = await _seed_exercise(db_session)

    first = await authed.post(f"/api/v1/exercises/{exercise_id}/favorite", headers=AUTH_HEADERS)
    second = await authed.post(f"/api/v1/exercises/{exercise_id}/favorite", headers=AUTH_HEADERS)

    assert first.status_code == 204
    assert second.status_code == 204


async def test_favorites_only_filter(authed, db_session):
    await _seed_exercises(db_session)
    listed = (await authed.get("/api/v1/exercises", headers=AUTH_HEADERS)).json()
    bench_id = next(e["id"] for e in listed if e["name"] == "Bench Press")
    await authed.post(f"/api/v1/exercises/{bench_id}/favorite", headers=AUTH_HEADERS)

    response = await authed.get(
        "/api/v1/exercises", params={"favorites_only": True}, headers=AUTH_HEADERS
    )

    names = {exercise["name"] for exercise in response.json()}
    assert names == {"Bench Press"}


async def test_recent_exercises_reflects_logged_workouts_most_recent_first(authed, db_session):
    squat_id = await _seed_exercise(db_session, name="Squat", muscle="Legs")
    bench_id = await _seed_exercise(db_session, name="Bench Press", muscle="Chest")

    older = _workout_payload(squat_id)
    older["started_at"] = datetime(2026, 1, 1, 10, 0).isoformat()
    older["completed_at"] = datetime(2026, 1, 1, 10, 30).isoformat()
    newer = _workout_payload(bench_id)
    newer["started_at"] = datetime(2026, 1, 2, 10, 0).isoformat()
    newer["completed_at"] = datetime(2026, 1, 2, 10, 30).isoformat()

    await authed.post("/api/v1/workouts", json=older, headers=AUTH_HEADERS)
    await authed.post("/api/v1/workouts", json=newer, headers=AUTH_HEADERS)

    response = await authed.get("/api/v1/exercises/recent", headers=AUTH_HEADERS)

    assert [e["name"] for e in response.json()] == ["Bench Press", "Squat"]


async def test_exercise_detail_stats_before_ever_performed(authed, db_session):
    exercise_id = await _seed_exercise(db_session)

    response = await authed.get(f"/api/v1/exercises/{exercise_id}", headers=AUTH_HEADERS)

    stats = response.json()["stats"]
    assert stats == {"times_performed": 0, "last_performed_at": None, "personal_best": None}


async def test_exercise_detail_stats_after_performing(authed, db_session):
    exercise_id = await _seed_exercise(db_session)
    await authed.post("/api/v1/workouts", json=_workout_payload(exercise_id), headers=AUTH_HEADERS)

    response = await authed.get(f"/api/v1/exercises/{exercise_id}", headers=AUTH_HEADERS)

    stats = response.json()["stats"]
    assert stats["times_performed"] == 1
    assert stats["last_performed_at"] is not None
    assert stats["personal_best"] == {
        "weight_kg": 60.0,
        "reps": 8,
        "estimated_one_rm_kg": 76.0,
    }


async def test_get_exercise_detail_404_for_invisible_exercise(authed):
    with _as_other_user():
        created = await authed.post(
            "/api/v1/exercises", json=_custom_exercise_payload(), headers=AUTH_HEADERS
        )
    exercise_id = created.json()["id"]

    response = await authed.get(f"/api/v1/exercises/{exercise_id}", headers=AUTH_HEADERS)

    assert response.status_code == 404


async def test_exercise_intelligence_is_null_before_ever_performed(authed, db_session):
    exercise_id = await _seed_exercise(db_session)

    response = await authed.get(f"/api/v1/exercises/{exercise_id}", headers=AUTH_HEADERS)

    body = response.json()
    assert body["intelligence"] is None
    assert body["notes"] is None


async def test_exercise_intelligence_after_performing(authed, db_session):
    exercise_id = await _seed_exercise(db_session)
    await authed.post("/api/v1/workouts", json=_workout_payload(exercise_id), headers=AUTH_HEADERS)

    response = await authed.get(f"/api/v1/exercises/{exercise_id}", headers=AUTH_HEADERS)

    intelligence = response.json()["intelligence"]
    assert intelligence is not None
    assert intelligence["lifetime_volume_kg"] == 60.0 * 8
    assert intelligence["average_weight_kg"] == 60.0
    assert intelligence["average_reps"] == 8.0
    assert intelligence["average_sets_per_session"] == 1.0
    assert len(intelligence["progress_timeline"]) == 1


async def test_setting_and_reading_a_note(authed, db_session):
    exercise_id = await _seed_exercise(db_session)

    set_response = await authed.patch(
        f"/api/v1/exercises/{exercise_id}/notes",
        json={"notes": "Elbows tucked, pause at the chest"},
        headers=AUTH_HEADERS,
    )
    assert set_response.status_code == 200
    assert set_response.json() == {"notes": "Elbows tucked, pause at the chest"}

    detail_response = await authed.get(f"/api/v1/exercises/{exercise_id}", headers=AUTH_HEADERS)
    assert detail_response.json()["notes"] == "Elbows tucked, pause at the chest"


async def test_a_note_can_be_set_before_the_exercise_is_ever_performed(authed, db_session):
    exercise_id = await _seed_exercise(db_session)

    await authed.patch(
        f"/api/v1/exercises/{exercise_id}/notes",
        json={"notes": "Try this next time"},
        headers=AUTH_HEADERS,
    )

    response = await authed.get(f"/api/v1/exercises/{exercise_id}", headers=AUTH_HEADERS)
    assert response.json()["notes"] == "Try this next time"
    assert response.json()["intelligence"] is None


async def test_clearing_a_note_removes_it_rather_than_storing_blank_text(authed, db_session):
    exercise_id = await _seed_exercise(db_session)
    await authed.patch(
        f"/api/v1/exercises/{exercise_id}/notes",
        json={"notes": "A note"},
        headers=AUTH_HEADERS,
    )

    clear_response = await authed.patch(
        f"/api/v1/exercises/{exercise_id}/notes", json={"notes": None}, headers=AUTH_HEADERS
    )

    assert clear_response.json() == {"notes": None}
    detail = await authed.get(f"/api/v1/exercises/{exercise_id}", headers=AUTH_HEADERS)
    assert detail.json()["notes"] is None


async def test_notes_require_authentication(client):
    response = await client.patch("/api/v1/exercises/1/notes", json={"notes": "x"})
    assert response.status_code == 401


async def test_notes_404_for_invisible_exercise(authed):
    with _as_other_user():
        created = await authed.post(
            "/api/v1/exercises", json=_custom_exercise_payload(), headers=AUTH_HEADERS
        )
    exercise_id = created.json()["id"]

    response = await authed.patch(
        f"/api/v1/exercises/{exercise_id}/notes", json={"notes": "x"}, headers=AUTH_HEADERS
    )

    assert response.status_code == 404
