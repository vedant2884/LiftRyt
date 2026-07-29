from unittest.mock import patch

from app.core import security

FAKE_DECODED_TOKEN = {
    "uid": "firebase-uid-123",
    "email": "athlete@example.com",
    "name": "Test Athlete",
    "picture": "https://example.com/avatar.png",
}


def _mock_verify_id_token(token, app=None):
    return FAKE_DECODED_TOKEN


async def test_me_creates_user_on_first_sign_in(client):
    with (
        patch.object(security, "_get_firebase_app", return_value=object()),
        patch.object(security.firebase_auth, "verify_id_token", side_effect=_mock_verify_id_token),
    ):
        response = await client.get(
            "/api/v1/auth/me", headers={"Authorization": "Bearer faketoken"}
        )

    assert response.status_code == 200
    body = response.json()
    assert body["email"] == "athlete@example.com"
    assert body["display_name"] == "Test Athlete"
    assert body["avatar_url"] == "https://example.com/avatar.png"


async def test_me_returns_same_user_on_repeat_sign_in(client):
    with (
        patch.object(security, "_get_firebase_app", return_value=object()),
        patch.object(security.firebase_auth, "verify_id_token", side_effect=_mock_verify_id_token),
    ):
        first = await client.get("/api/v1/auth/me", headers={"Authorization": "Bearer faketoken"})
        second = await client.get("/api/v1/auth/me", headers={"Authorization": "Bearer faketoken"})

    assert first.json()["id"] == second.json()["id"]


async def test_me_syncs_profile_changes_from_google(client):
    with (
        patch.object(security, "_get_firebase_app", return_value=object()),
        patch.object(security.firebase_auth, "verify_id_token", side_effect=_mock_verify_id_token),
    ):
        await client.get("/api/v1/auth/me", headers={"Authorization": "Bearer faketoken"})

        updated_token = {**FAKE_DECODED_TOKEN, "name": "Updated Name"}
        with patch.object(security.firebase_auth, "verify_id_token", return_value=updated_token):
            response = await client.get(
                "/api/v1/auth/me", headers={"Authorization": "Bearer faketoken"}
            )

    assert response.json()["display_name"] == "Updated Name"


async def test_me_rejects_missing_token(client):
    response = await client.get("/api/v1/auth/me")
    assert response.status_code == 401


async def test_me_rejects_invalid_token(client):
    with (
        patch.object(security, "_get_firebase_app", return_value=object()),
        patch.object(
            security.firebase_auth, "verify_id_token", side_effect=ValueError("bad token")
        ),
    ):
        response = await client.get("/api/v1/auth/me", headers={"Authorization": "Bearer garbage"})

    assert response.status_code == 401


async def test_me_reports_unconfigured_firebase(client):
    response = await client.get("/api/v1/auth/me", headers={"Authorization": "Bearer faketoken"})
    assert response.status_code == 503
