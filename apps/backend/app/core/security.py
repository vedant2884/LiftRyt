import json
import os

import firebase_admin
from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from firebase_admin import auth as firebase_auth
from firebase_admin import credentials
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.deps import get_db
from app.core.config import settings
from app.models.user import User
from app.repositories.user_repository import UserRepository

_bearer_scheme = HTTPBearer()
_firebase_app: firebase_admin.App | None = None


def _get_firebase_app() -> firebase_admin.App:
    """Lazily initializes the Firebase Admin SDK on first use, not at import
    time — so the rest of the API keeps working (and Phase 0's endpoints
    keep passing their tests) even before a service account key exists.

    Prefers `FIREBASE_SERVICE_ACCOUNT_JSON` (the key's raw JSON contents,
    pasted directly into an env var) over the file-path variable: hosts
    like Render have no equivalent to docker-compose's bind-mounted file,
    so an env var is the only way to get the credential there at all.
    Local Docker dev is unaffected — it never sets that env var, so it
    keeps using the mounted file exactly as before.
    """
    global _firebase_app
    if _firebase_app is None:
        if settings.firebase_service_account_json:
            cred = credentials.Certificate(json.loads(settings.firebase_service_account_json))
        elif os.path.exists(settings.firebase_service_account_path):
            cred = credentials.Certificate(settings.firebase_service_account_path)
        else:
            raise RuntimeError(
                "Firebase Admin SDK is not configured: no service account key found at "
                f"'{settings.firebase_service_account_path}' and FIREBASE_SERVICE_ACCOUNT_JSON "
                "is not set. Download one from the Firebase console (Project settings -> "
                "Service accounts) and set FIREBASE_SERVICE_ACCOUNT_PATH (local file) or "
                "FIREBASE_SERVICE_ACCOUNT_JSON (its contents, for hosts with no file mount)."
            )
        _firebase_app = firebase_admin.initialize_app(cred)
    return _firebase_app


async def get_current_user(
    auth_credentials: HTTPAuthorizationCredentials = Depends(_bearer_scheme),
    db: AsyncSession = Depends(get_db),
) -> User:
    """Verifies the Firebase ID token on the request, then loads the matching
    local `User` row — creating it on first sign-in and keeping its
    display name / avatar in sync with the Google identity on every call.
    """
    try:
        app = _get_firebase_app()
        decoded = firebase_auth.verify_id_token(auth_credentials.credentials, app=app)
    except RuntimeError as exc:
        raise HTTPException(status.HTTP_503_SERVICE_UNAVAILABLE, str(exc)) from exc
    except Exception as exc:
        raise HTTPException(
            status.HTTP_401_UNAUTHORIZED, "Invalid or expired authentication token"
        ) from exc

    repo = UserRepository(db)
    display_name = decoded.get("name")
    avatar_url = decoded.get("picture")

    user = await repo.get_by_firebase_uid(decoded["uid"])
    if user is None:
        user = await repo.create(
            User(
                firebase_uid=decoded["uid"],
                email=decoded.get("email", ""),
                display_name=display_name,
                avatar_url=avatar_url,
            )
        )
    elif user.display_name != display_name or user.avatar_url != avatar_url:
        user.display_name = display_name
        user.avatar_url = avatar_url
        await db.commit()
        await db.refresh(user)

    return user
