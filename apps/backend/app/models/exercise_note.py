from datetime import datetime

from sqlalchemy import ForeignKey, String, func
from sqlalchemy.orm import Mapped, mapped_column

from app.db.base_class import Base


class ExerciseNote(Base):
    """A user's personal annotation on an exercise — a form cue, a training
    note, whatever they want to remember next time. Mirrors
    `ExerciseFavorite`'s shape exactly and for the same reason: it's
    user-scoped data hung off a possibly-global exercise, so it can't live
    on `Exercise` itself. Independent of performance history — a user can
    write a note before ever logging the exercise.
    """

    __tablename__ = "exercise_notes"

    user_id: Mapped[int] = mapped_column(
        ForeignKey("users.id", ondelete="CASCADE"), primary_key=True
    )
    exercise_id: Mapped[int] = mapped_column(
        ForeignKey("exercises.id", ondelete="CASCADE"), primary_key=True
    )
    notes: Mapped[str] = mapped_column(String(2000))
    updated_at: Mapped[datetime] = mapped_column(server_default=func.now(), onupdate=func.now())
