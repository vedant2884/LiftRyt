import logging
from pathlib import Path

from fastapi import APIRouter, Depends, File, HTTPException, UploadFile, status
from fastapi.responses import JSONResponse
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.deps import get_db
from app.core import security
from app.core.config import settings
from app.core.security import get_current_user
from app.models.user import User
from app.repositories.user_repository import UserRepository
from app.schemas.user import UserPreferencesUpdate, UserRead, to_user_read
from app.services import export_service

logger = logging.getLogger(__name__)

router = APIRouter()

_MAX_AVATAR_BYTES = 5 * 1024 * 1024


def _detect_image_extension(contents: bytes) -> str | None:
    """Sniffs the actual file signature rather than trusting the client-
    supplied `Content-Type` header, which is trivially spoofable (nothing
    stops a request from labeling arbitrary bytes `image/png`). Only
    formats safe to serve back as a static file are accepted — no SVG
    (can embed script), no formats this app doesn't render.
    """
    if contents.startswith(b"\xff\xd8\xff"):
        return "jpg"
    if contents.startswith(b"\x89PNG\r\n\x1a\n"):
        return "png"
    if contents[:4] == b"RIFF" and contents[8:12] == b"WEBP":
        return "webp"
    return None


@router.patch("/me/preferences", response_model=UserRead)
async def update_preferences(
    payload: UserPreferencesUpdate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> UserRead:
    repo = UserRepository(db)
    user = await repo.update_preferences(current_user, payload.unit_preference)
    return to_user_read(user)


@router.post("/me/avatar", response_model=UserRead)
async def upload_avatar(
    file: UploadFile = File(...),
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> UserRead:
    contents = await file.read()
    if len(contents) > _MAX_AVATAR_BYTES:
        raise HTTPException(status.HTTP_413_CONTENT_TOO_LARGE, "Avatar must be under 5MB")

    extension = _detect_image_extension(contents)
    if extension is None:
        raise HTTPException(
            status.HTTP_415_UNSUPPORTED_MEDIA_TYPE,
            "Avatar must be a JPEG, PNG, or WebP image",
        )

    relative_path = f"avatars/{current_user.id}.{extension}"
    uploads_root = Path(settings.uploads_dir)
    _delete_existing_avatar_file(uploads_root, current_user.avatar_override_path)

    destination = uploads_root / relative_path
    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_bytes(contents)

    repo = UserRepository(db)
    user = await repo.set_avatar_override(current_user, relative_path)
    return to_user_read(user)


@router.delete("/me/avatar", response_model=UserRead)
async def delete_avatar(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> UserRead:
    _delete_existing_avatar_file(Path(settings.uploads_dir), current_user.avatar_override_path)
    repo = UserRepository(db)
    user = await repo.clear_avatar_override(current_user)
    return to_user_read(user)


def _delete_existing_avatar_file(uploads_root: Path, relative_path: str | None) -> None:
    """Best-effort cleanup of a previous upload — missing files are not an
    error (e.g. the directory was pruned externally); a failed delete
    should never block the user from setting a new avatar.
    """
    if relative_path is None:
        return
    existing = uploads_root / relative_path
    try:
        existing.unlink(missing_ok=True)
    except OSError:
        logger.warning("Could not remove previous avatar file %s", existing)


@router.get("/me/export")
async def export_my_data(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> JSONResponse:
    data = await export_service.build_user_export(db, current_user)
    return JSONResponse(
        content=data,
        headers={"Content-Disposition": "attachment; filename=liftryt-export.json"},
    )


@router.delete("/me", status_code=status.HTTP_204_NO_CONTENT)
async def delete_account(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> None:
    """Deletes the local account first (every other table cascades via
    `ondelete="CASCADE"` FKs), then best-effort deletes the Firebase user.
    That order means a Firebase-side failure never leaves local data behind
    after the user was told it was gone; a Firebase-side success with a
    local failure is prevented by raising before any Firebase call.
    """
    firebase_uid = current_user.firebase_uid
    await db.delete(current_user)
    await db.commit()

    try:
        app = security._get_firebase_app()
        security.firebase_auth.delete_user(firebase_uid, app=app)
    except Exception:
        logger.warning("Could not delete Firebase user %s", firebase_uid, exc_info=True)
