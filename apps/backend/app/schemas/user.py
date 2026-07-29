from datetime import datetime
from typing import Literal

from pydantic import BaseModel

from app.models.user import User


class UserRead(BaseModel):
    id: int
    email: str
    display_name: str | None
    avatar_url: str | None
    unit_preference: str
    created_at: datetime


def to_user_read(user: User) -> UserRead:
    """The one place a `User` ORM row becomes a `UserRead` — every route
    goes through this so `avatar_url` always resolves through
    `effective_avatar_url` rather than each call site remembering to.
    """
    return UserRead(
        id=user.id,
        email=user.email,
        display_name=user.display_name,
        avatar_url=user.effective_avatar_url,
        unit_preference=user.unit_preference,
        created_at=user.created_at,
    )


class UserPreferencesUpdate(BaseModel):
    unit_preference: Literal["kg", "lb"]
