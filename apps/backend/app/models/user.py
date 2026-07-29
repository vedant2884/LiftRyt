from datetime import datetime

from sqlalchemy import CheckConstraint, String, func
from sqlalchemy.orm import Mapped, mapped_column

from app.db.base_class import Base


class User(Base):
    __tablename__ = "users"
    __table_args__ = (CheckConstraint("unit_preference IN ('kg', 'lb')"),)

    id: Mapped[int] = mapped_column(primary_key=True)
    firebase_uid: Mapped[str] = mapped_column(String(128), unique=True, index=True)
    email: Mapped[str] = mapped_column(String(255), unique=True, index=True)
    display_name: Mapped[str | None] = mapped_column(String(255))
    avatar_url: Mapped[str | None] = mapped_column(String(512))
    """Synced from the Google identity on every sign-in — see
    `get_current_user`. Not what a user sees if they've uploaded a custom
    photo; use `effective_avatar_url` for that.
    """
    avatar_override_path: Mapped[str | None] = mapped_column(String(512))
    """Relative path under `settings.uploads_dir` to a user-uploaded
    avatar, e.g. `avatars/42.jpg`. Kept separate from `avatar_url` so a
    custom upload never gets silently overwritten by the next Google
    sync, and clearing it (`DELETE /users/me/avatar`) cleanly reverts to
    the Google photo instead of losing it.
    """
    unit_preference: Mapped[str] = mapped_column(String(4), server_default="kg")
    created_at: Mapped[datetime] = mapped_column(server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(server_default=func.now(), onupdate=func.now())

    @property
    def effective_avatar_url(self) -> str | None:
        if self.avatar_override_path:
            return f"/uploads/{self.avatar_override_path}"
        return self.avatar_url
