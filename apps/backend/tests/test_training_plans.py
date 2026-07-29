from contextlib import contextmanager
from datetime import datetime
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
    with patch.object(security.firebase_auth, "verify_id_token", return_value=_OTHER_USER_TOKEN):
        yield


async def _seed_exercise(db_session, name: str = "Bench Press") -> int:
    async with db_session() as session:
        exercise = Exercise(
            name=name, primary_muscle="Chest", equipment="Barbell", movement_type="Compound"
        )
        session.add(exercise)
        await session.commit()
        await session.refresh(exercise)
        return exercise.id


async def _create_plan(authed, name: str = "My PPL") -> dict:
    response = await authed.post(
        "/api/v1/training-plans", json={"name": name}, headers=AUTH_HEADERS
    )
    assert response.status_code == 201
    return response.json()


async def _create_template(
    authed, plan_id: int, exercise_ids: list[int], name: str = "Push Day"
) -> dict:
    response = await authed.post(
        f"/api/v1/training-plans/{plan_id}/templates",
        json={"name": name, "exercises": [{"exercise_id": eid} for eid in exercise_ids]},
        headers=AUTH_HEADERS,
    )
    assert response.status_code == 201
    return response.json()


async def test_create_plan_starts_with_seven_rest_days_and_no_templates(authed, db_session):
    plan = await _create_plan(authed)

    detail = await authed.get(f"/api/v1/training-plans/{plan['id']}", headers=AUTH_HEADERS)
    body = detail.json()

    assert len(body["days"]) == 7
    assert {d["day_of_week"] for d in body["days"]} == {
        "monday",
        "tuesday",
        "wednesday",
        "thursday",
        "friday",
        "saturday",
        "sunday",
    }
    assert all(d["workout_template"] is None for d in body["days"])
    assert body["templates"] == []
    assert body["is_active"] is False


async def test_list_plans_shows_created_plan(authed, db_session):
    plan = await _create_plan(authed)

    response = await authed.get("/api/v1/training-plans", headers=AUTH_HEADERS)

    assert response.status_code == 200
    assert any(p["id"] == plan["id"] and p["name"] == "My PPL" for p in response.json())


async def test_create_template_and_assign_to_a_day(authed, db_session):
    exercise_id = await _seed_exercise(db_session)
    plan = await _create_plan(authed)
    template = await _create_template(authed, plan["id"], [exercise_id], name="Push Day")

    assert template["name"] == "Push Day"
    assert template["exercises"] == [
        {
            "exercise_id": exercise_id,
            "exercise_name": "Bench Press",
            "primary_muscle": "Chest",
            "order_index": 0,
        }
    ]

    assign = await authed.put(
        f"/api/v1/training-plans/{plan['id']}/days/monday",
        json={"workout_template_id": template["id"]},
        headers=AUTH_HEADERS,
    )
    assert assign.status_code == 200
    assert assign.json()["workout_template"]["id"] == template["id"]

    detail = (await authed.get(f"/api/v1/training-plans/{plan['id']}", headers=AUTH_HEADERS)).json()
    monday = next(d for d in detail["days"] if d["day_of_week"] == "monday")
    assert monday["workout_template"]["name"] == "Push Day"


async def test_clearing_a_day_back_to_rest(authed, db_session):
    exercise_id = await _seed_exercise(db_session)
    plan = await _create_plan(authed)
    template = await _create_template(authed, plan["id"], [exercise_id])
    await authed.put(
        f"/api/v1/training-plans/{plan['id']}/days/monday",
        json={"workout_template_id": template["id"]},
        headers=AUTH_HEADERS,
    )

    cleared = await authed.put(
        f"/api/v1/training-plans/{plan['id']}/days/monday",
        json={"workout_template_id": None},
        headers=AUTH_HEADERS,
    )

    assert cleared.status_code == 200
    assert cleared.json()["workout_template"] is None


async def test_assigning_a_template_from_another_plan_is_rejected(authed, db_session):
    exercise_id = await _seed_exercise(db_session)
    plan_a = await _create_plan(authed, name="Plan A")
    plan_b = await _create_plan(authed, name="Plan B")
    template_b = await _create_template(authed, plan_b["id"], [exercise_id])

    response = await authed.put(
        f"/api/v1/training-plans/{plan_a['id']}/days/monday",
        json={"workout_template_id": template_b["id"]},
        headers=AUTH_HEADERS,
    )

    assert response.status_code == 400


async def test_update_template_replaces_the_exercise_list(authed, db_session):
    bench_id = await _seed_exercise(db_session, "Bench Press")
    squat_id = await _seed_exercise(db_session, "Squat")
    plan = await _create_plan(authed)
    template = await _create_template(authed, plan["id"], [bench_id])

    response = await authed.patch(
        f"/api/v1/training-plans/{plan['id']}/templates/{template['id']}",
        json={"name": "Leg Day", "exercises": [{"exercise_id": squat_id}]},
        headers=AUTH_HEADERS,
    )

    assert response.status_code == 200
    body = response.json()
    assert body["name"] == "Leg Day"
    assert [e["exercise_id"] for e in body["exercises"]] == [squat_id]


async def test_duplicate_template(authed, db_session):
    exercise_id = await _seed_exercise(db_session)
    plan = await _create_plan(authed)
    template = await _create_template(authed, plan["id"], [exercise_id], name="Push Day")

    response = await authed.post(
        f"/api/v1/training-plans/{plan['id']}/templates/{template['id']}/duplicate",
        headers=AUTH_HEADERS,
    )

    assert response.status_code == 201
    copy = response.json()
    assert copy["id"] != template["id"]
    assert copy["name"] == "Push Day Copy"
    assert [e["exercise_id"] for e in copy["exercises"]] == [exercise_id]


async def test_reorder_templates(authed, db_session):
    exercise_id = await _seed_exercise(db_session)
    plan = await _create_plan(authed)
    first = await _create_template(authed, plan["id"], [exercise_id], name="Push")
    second = await _create_template(authed, plan["id"], [exercise_id], name="Pull")

    response = await authed.patch(
        f"/api/v1/training-plans/{plan['id']}/templates/reorder",
        json={"template_ids": [second["id"], first["id"]]},
        headers=AUTH_HEADERS,
    )

    assert response.status_code == 200
    ordered_names = [t["name"] for t in response.json()]
    assert ordered_names == ["Pull", "Push"]


async def test_reorder_templates_rejects_a_mismatched_id_set(authed, db_session):
    exercise_id = await _seed_exercise(db_session)
    plan = await _create_plan(authed)
    template = await _create_template(authed, plan["id"], [exercise_id])

    response = await authed.patch(
        f"/api/v1/training-plans/{plan['id']}/templates/reorder",
        json={"template_ids": [template["id"], 999999]},
        headers=AUTH_HEADERS,
    )

    assert response.status_code == 400


async def test_deleting_a_template_clears_the_day_it_was_assigned_to_instead_of_deleting_the_day(
    authed, db_session
):
    exercise_id = await _seed_exercise(db_session)
    plan = await _create_plan(authed)
    template = await _create_template(authed, plan["id"], [exercise_id])
    await authed.put(
        f"/api/v1/training-plans/{plan['id']}/days/monday",
        json={"workout_template_id": template["id"]},
        headers=AUTH_HEADERS,
    )

    delete_response = await authed.delete(
        f"/api/v1/training-plans/{plan['id']}/templates/{template['id']}", headers=AUTH_HEADERS
    )
    assert delete_response.status_code == 204

    detail = (await authed.get(f"/api/v1/training-plans/{plan['id']}", headers=AUTH_HEADERS)).json()
    monday = next(d for d in detail["days"] if d["day_of_week"] == "monday")
    assert monday["workout_template"] is None
    assert detail["templates"] == []


async def test_delete_plan_cascades(authed, db_session):
    exercise_id = await _seed_exercise(db_session)
    plan = await _create_plan(authed)
    await _create_template(authed, plan["id"], [exercise_id])

    delete_response = await authed.delete(
        f"/api/v1/training-plans/{plan['id']}", headers=AUTH_HEADERS
    )
    assert delete_response.status_code == 204

    missing = await authed.get(f"/api/v1/training-plans/{plan['id']}", headers=AUTH_HEADERS)
    assert missing.status_code == 404


async def test_activating_a_plan_deactivates_the_previous_one(authed, db_session):
    plan_a = await _create_plan(authed, name="Plan A")
    plan_b = await _create_plan(authed, name="Plan B")

    await authed.patch(
        f"/api/v1/training-plans/{plan_a['id']}", json={"is_active": True}, headers=AUTH_HEADERS
    )
    await authed.patch(
        f"/api/v1/training-plans/{plan_b['id']}", json={"is_active": True}, headers=AUTH_HEADERS
    )

    plans = (await authed.get("/api/v1/training-plans", headers=AUTH_HEADERS)).json()
    active = [p for p in plans if p["is_active"]]
    assert [p["id"] for p in active] == [plan_b["id"]]


async def test_another_users_plan_is_not_visible(authed, db_session):
    plan = await _create_plan(authed)

    with _as_other_user():
        response = await authed.get(f"/api/v1/training-plans/{plan['id']}", headers=AUTH_HEADERS)

    assert response.status_code == 404


async def test_another_users_template_operations_404(authed, db_session):
    exercise_id = await _seed_exercise(db_session)
    plan = await _create_plan(authed)
    template = await _create_template(authed, plan["id"], [exercise_id])

    with _as_other_user():
        response = await authed.patch(
            f"/api/v1/training-plans/{plan['id']}/templates/{template['id']}",
            json={"name": "Hijacked", "exercises": []},
            headers=AUTH_HEADERS,
        )

    assert response.status_code == 404


async def test_editing_a_template_never_changes_a_previously_completed_workout(authed, db_session):
    """The core product guarantee: Workout Templates are blueprints,
    completed Workouts are historical records. A workout "based on" a
    template never stores a reference to it — it's just an ordinary
    `POST /workouts` call using the same exercise ids — so editing the
    template afterwards must leave every already-completed workout intact.
    """
    bench_id = await _seed_exercise(db_session, "Bench Press")
    incline_id = await _seed_exercise(db_session, "Incline Press")
    machine_press_id = await _seed_exercise(db_session, "Machine Press")

    plan = await _create_plan(authed)
    template = await _create_template(authed, plan["id"], [bench_id, incline_id], name="Push Day")

    # January: log and complete a workout using the template's exercises —
    # via the ordinary workout-logging endpoint, exactly like the mobile
    # app does when starting a session "from" a template.
    started = datetime(2026, 1, 15, 9, 0, 0)
    completed = datetime(2026, 1, 15, 10, 0, 0)
    workout_response = await authed.post(
        "/api/v1/workouts",
        json={
            "name": "Push Day",
            "started_at": started.isoformat(),
            "completed_at": completed.isoformat(),
            "exercises": [
                {"exercise_id": bench_id, "sets": [{"weight_kg": 80, "reps": 5}]},
                {"exercise_id": incline_id, "sets": [{"weight_kg": 60, "reps": 8}]},
            ],
        },
        headers=AUTH_HEADERS,
    )
    assert workout_response.status_code == 201
    workout_id = workout_response.json()["workout"]["id"]

    # July: the user overhauls the template — Fly is gone, Machine Press
    # and Cable Fly are added instead.
    update_response = await authed.patch(
        f"/api/v1/training-plans/{plan['id']}/templates/{template['id']}",
        json={
            "name": "Push Day",
            "exercises": [
                {"exercise_id": bench_id},
                {"exercise_id": incline_id},
                {"exercise_id": machine_press_id},
            ],
        },
        headers=AUTH_HEADERS,
    )
    assert update_response.status_code == 200
    assert len(update_response.json()["exercises"]) == 3

    # January's completed workout must still show exactly what was logged
    # then — two exercises, not three, and no trace of the template edit.
    workout_after = await authed.get(f"/api/v1/workouts/{workout_id}", headers=AUTH_HEADERS)
    exercises = workout_after.json()["exercises"]
    assert [e["exercise_name"] for e in exercises] == ["Bench Press", "Incline Press"]


async def test_duplicate_plan_clones_templates_and_day_assignments(authed, db_session):
    exercise_id = await _seed_exercise(db_session)
    plan = await _create_plan(authed, name="My PPL")
    template = await _create_template(authed, plan["id"], [exercise_id], name="Push Day")
    await authed.put(
        f"/api/v1/training-plans/{plan['id']}/days/monday",
        json={"workout_template_id": template["id"]},
        headers=AUTH_HEADERS,
    )
    # Activate the source plan to prove the clone doesn't inherit that.
    await authed.patch(
        f"/api/v1/training-plans/{plan['id']}", json={"is_active": True}, headers=AUTH_HEADERS
    )

    response = await authed.post(
        f"/api/v1/training-plans/{plan['id']}/duplicate", headers=AUTH_HEADERS
    )

    assert response.status_code == 201
    clone = response.json()
    assert clone["id"] != plan["id"]
    assert clone["name"] == "My PPL Copy"
    assert clone["is_active"] is False

    assert len(clone["templates"]) == 1
    cloned_template = clone["templates"][0]
    assert cloned_template["name"] == "Push Day"
    assert cloned_template["id"] != template["id"]
    assert [e["exercise_id"] for e in cloned_template["exercises"]] == [exercise_id]

    monday = next(d for d in clone["days"] if d["day_of_week"] == "monday")
    # Points at the *clone's* template, never the original.
    assert monday["workout_template"]["id"] == cloned_template["id"]
    tuesday = next(d for d in clone["days"] if d["day_of_week"] == "tuesday")
    assert tuesday["workout_template"] is None

    # The original plan and its own template are completely untouched.
    original = (
        await authed.get(f"/api/v1/training-plans/{plan['id']}", headers=AUTH_HEADERS)
    ).json()
    assert original["is_active"] is True
    assert len(original["templates"]) == 1
    assert original["templates"][0]["id"] == template["id"]


async def test_duplicate_another_users_plan_404s(authed, db_session):
    plan = await _create_plan(authed)

    with _as_other_user():
        response = await authed.post(
            f"/api/v1/training-plans/{plan['id']}/duplicate", headers=AUTH_HEADERS
        )

    assert response.status_code == 404
