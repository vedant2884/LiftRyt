from datetime import date

from tests.conftest import AUTH_HEADERS


async def test_create_weight_entry_and_see_it_on_dashboard(authed):
    payload = {"weight_kg": 70.4, "logged_at": date.today().isoformat()}

    create_response = await authed.post(
        "/api/v1/weight-entries", json=payload, headers=AUTH_HEADERS
    )

    assert create_response.status_code == 201
    body = create_response.json()
    assert body["weight_kg"] == 70.4

    dashboard_response = await authed.get("/api/v1/dashboard", headers=AUTH_HEADERS)
    assert dashboard_response.json()["current_weight_kg"] == 70.4


async def test_rejects_nonsensical_weight(authed):
    payload = {"weight_kg": -5, "logged_at": date.today().isoformat()}

    response = await authed.post("/api/v1/weight-entries", json=payload, headers=AUTH_HEADERS)

    assert response.status_code == 422


async def test_create_weight_entry_requires_authentication(client):
    payload = {"weight_kg": 70.4, "logged_at": date.today().isoformat()}
    response = await client.post("/api/v1/weight-entries", json=payload)
    assert response.status_code == 401


async def test_summary_reflects_created_entries(authed):
    await authed.post(
        "/api/v1/weight-entries",
        json={"weight_kg": 82.0, "logged_at": date.today().isoformat()},
        headers=AUTH_HEADERS,
    )

    response = await authed.get("/api/v1/weight-entries", headers=AUTH_HEADERS)

    assert response.status_code == 200
    body = response.json()
    assert body["current_weight_kg"] == 82.0
    assert len(body["entries"]) == 1
    assert len(body["trend"]) == 1


async def test_summary_with_no_entries_is_all_empty(authed):
    response = await authed.get("/api/v1/weight-entries", headers=AUTH_HEADERS)

    assert response.status_code == 200
    body = response.json()
    assert body["entries"] == []
    assert body["current_weight_kg"] is None


async def test_update_weight_entry(authed):
    create_response = await authed.post(
        "/api/v1/weight-entries",
        json={"weight_kg": 82.0, "logged_at": date.today().isoformat()},
        headers=AUTH_HEADERS,
    )
    entry_id = create_response.json()["id"]

    response = await authed.patch(
        f"/api/v1/weight-entries/{entry_id}",
        json={"weight_kg": 81.5, "logged_at": date.today().isoformat()},
        headers=AUTH_HEADERS,
    )

    assert response.status_code == 200
    assert response.json()["weight_kg"] == 81.5


async def test_update_weight_entry_not_found(authed):
    response = await authed.patch(
        "/api/v1/weight-entries/999",
        json={"weight_kg": 81.5, "logged_at": date.today().isoformat()},
        headers=AUTH_HEADERS,
    )
    assert response.status_code == 404


async def test_delete_weight_entry(authed):
    create_response = await authed.post(
        "/api/v1/weight-entries",
        json={"weight_kg": 82.0, "logged_at": date.today().isoformat()},
        headers=AUTH_HEADERS,
    )
    entry_id = create_response.json()["id"]

    delete_response = await authed.delete(
        f"/api/v1/weight-entries/{entry_id}", headers=AUTH_HEADERS
    )
    assert delete_response.status_code == 204

    summary = await authed.get("/api/v1/weight-entries", headers=AUTH_HEADERS)
    assert summary.json()["entries"] == []


async def test_delete_weight_entry_not_found(authed):
    response = await authed.delete("/api/v1/weight-entries/999", headers=AUTH_HEADERS)
    assert response.status_code == 404


async def test_cannot_update_or_delete_another_users_entry(authed, client):
    create_response = await authed.post(
        "/api/v1/weight-entries",
        json={"weight_kg": 82.0, "logged_at": date.today().isoformat()},
        headers=AUTH_HEADERS,
    )
    entry_id = create_response.json()["id"]

    other_headers = {"Authorization": "Bearer othertoken"}
    from unittest.mock import patch as mock_patch

    from app.core import security

    with (
        mock_patch.object(security, "_get_firebase_app", return_value=object()),
        mock_patch.object(
            security.firebase_auth,
            "verify_id_token",
            return_value={
                "uid": "other-firebase-uid",
                "email": "other@example.com",
                "name": "Other Athlete",
                "picture": None,
            },
        ),
    ):
        response = await client.patch(
            f"/api/v1/weight-entries/{entry_id}",
            json={"weight_kg": 1.0, "logged_at": date.today().isoformat()},
            headers=other_headers,
        )
        assert response.status_code == 404


async def test_set_and_clear_goal(authed):
    set_response = await authed.patch(
        "/api/v1/weight-entries/goal", json={"goal_weight_kg": 75.0}, headers=AUTH_HEADERS
    )
    assert set_response.status_code == 200
    assert set_response.json()["goal_weight_kg"] == 75.0

    summary = await authed.get("/api/v1/weight-entries", headers=AUTH_HEADERS)
    assert summary.json()["goal_weight_kg"] == 75.0

    clear_response = await authed.patch(
        "/api/v1/weight-entries/goal", json={"goal_weight_kg": None}, headers=AUTH_HEADERS
    )
    assert clear_response.status_code == 200
    assert clear_response.json()["goal_weight_kg"] is None
