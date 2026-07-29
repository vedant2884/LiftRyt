from unittest.mock import patch

import pytest

from app.core import security
from app.core.config import settings
from tests.conftest import AUTH_HEADERS

_TINY_PNG = bytes.fromhex(
    "89504e470d0a1a0a0000000d4948445200000001000000010802000000907"
    "7"
    "53de0000000c4944415478da6360000002000155a3bcee0000000049454e44ae426082"
)


@pytest.fixture(autouse=True)
def _uploads_dir(tmp_path, monkeypatch):
    """Every avatar test writes real files — pointed at a throwaway
    directory instead of the repo checkout, and cleaned up automatically
    by pytest's `tmp_path`.
    """
    monkeypatch.setattr(settings, "uploads_dir", str(tmp_path))


async def test_update_preferences(authed):
    response = await authed.patch(
        "/api/v1/users/me/preferences", json={"unit_preference": "lb"}, headers=AUTH_HEADERS
    )
    assert response.status_code == 200
    assert response.json()["unit_preference"] == "lb"


async def test_update_preferences_rejects_invalid_unit(authed):
    response = await authed.patch(
        "/api/v1/users/me/preferences", json={"unit_preference": "stone"}, headers=AUTH_HEADERS
    )
    assert response.status_code == 422


async def test_update_preferences_requires_auth(client):
    response = await client.patch("/api/v1/users/me/preferences", json={"unit_preference": "lb"})
    assert response.status_code == 401


async def test_upload_avatar_saves_file_and_updates_url(authed, tmp_path):
    response = await authed.post(
        "/api/v1/users/me/avatar",
        files={"file": ("me.png", _TINY_PNG, "image/png")},
        headers=AUTH_HEADERS,
    )

    assert response.status_code == 200
    body = response.json()
    assert body["avatar_url"].startswith("/uploads/avatars/")
    assert body["avatar_url"].endswith(".png")
    saved = tmp_path / body["avatar_url"].removeprefix("/uploads/")
    assert saved.exists()


async def test_upload_avatar_rejects_unsupported_type(authed):
    response = await authed.post(
        "/api/v1/users/me/avatar",
        files={"file": ("me.gif", b"not-a-real-gif", "image/gif")},
        headers=AUTH_HEADERS,
    )
    assert response.status_code == 415


async def test_upload_avatar_ignores_a_spoofed_content_type(authed):
    """The `Content-Type` header is client-supplied and trivially forged —
    validation must key off the actual file bytes, not the claim.
    """
    response = await authed.post(
        "/api/v1/users/me/avatar",
        files={"file": ("me.png", b"<script>alert(1)</script>", "image/png")},
        headers=AUTH_HEADERS,
    )
    assert response.status_code == 415


async def test_upload_avatar_rejects_oversized_file(authed):
    oversized = b"0" * (5 * 1024 * 1024 + 1)
    response = await authed.post(
        "/api/v1/users/me/avatar",
        files={"file": ("me.png", oversized, "image/png")},
        headers=AUTH_HEADERS,
    )
    assert response.status_code == 413


async def test_delete_avatar_reverts_to_google_photo(authed):
    await authed.post(
        "/api/v1/users/me/avatar",
        files={"file": ("me.png", _TINY_PNG, "image/png")},
        headers=AUTH_HEADERS,
    )

    response = await authed.delete("/api/v1/users/me/avatar", headers=AUTH_HEADERS)

    # `authed`'s fake token has no `picture`, so reverting the override
    # falls back to that — `None`, not a leftover custom-upload URL.
    assert response.status_code == 200
    assert response.json()["avatar_url"] is None


async def test_export_includes_seeded_data(authed):
    await authed.post(
        "/api/v1/weight-entries",
        json={"weight_kg": 80.0, "logged_at": "2026-07-01"},
        headers=AUTH_HEADERS,
    )

    response = await authed.get("/api/v1/users/me/export", headers=AUTH_HEADERS)

    assert response.status_code == 200
    body = response.json()
    assert body["profile"]["email"] == "athlete@example.com"
    assert len(body["weight_entries"]) == 1
    assert body["weight_entries"][0]["weight_kg"] == 80.0
    assert body["workouts"] == []
    assert "exported_at" in body


async def test_export_requires_auth(client):
    response = await client.get("/api/v1/users/me/export")
    assert response.status_code == 401


async def test_delete_account_removes_the_user_row(authed):
    await authed.post(
        "/api/v1/weight-entries",
        json={"weight_kg": 80.0, "logged_at": "2026-07-01"},
        headers=AUTH_HEADERS,
    )

    delete_response = await authed.delete("/api/v1/users/me", headers=AUTH_HEADERS)
    assert delete_response.status_code == 204

    # Re-authenticating with the same Firebase identity auto-creates a
    # fresh row (`get_current_user`'s normal behavior) — proving the old
    # one, and everything that cascaded from it, is actually gone rather
    # than merely unreachable.
    summary = await authed.get("/api/v1/weight-entries", headers=AUTH_HEADERS)
    assert summary.json()["entries"] == []


async def test_delete_account_tolerates_firebase_failure(authed):
    with patch.object(security.firebase_auth, "delete_user", side_effect=Exception("boom")):
        response = await authed.delete("/api/v1/users/me", headers=AUTH_HEADERS)

    assert response.status_code == 204


async def test_delete_account_requires_auth(client):
    response = await client.delete("/api/v1/users/me")
    assert response.status_code == 401
