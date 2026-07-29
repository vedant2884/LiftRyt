from datetime import datetime

from sqlalchemy import ForeignKey, func
from sqlalchemy.orm import Mapped, mapped_column

from app.db.base_class import Base


class ExerciseFavorite(Base):
    """A user's saved shortcut to an exercise — a pure many-to-many join
    with no payload beyond `created_at`. Deliberately not a column on
    `Exercise` itself: favoriting is per-user, exercises aren't.
    """

    __tablename__ = "exercise_favorites"

    user_id: Mapped[int] = mapped_column(
        ForeignKey("users.id", ondelete="CASCADE"), primary_key=True
    )
    exercise_id: Mapped[int] = mapped_column(
        ForeignKey("exercises.id", ondelete="CASCADE"), primary_key=True
    )
    created_at: Mapped[datetime] = mapped_column(server_default=func.now())
