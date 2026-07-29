from typing import TYPE_CHECKING

from sqlalchemy import ForeignKey
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base_class import Base

if TYPE_CHECKING:
    from app.models.workout_exercise import WorkoutExercise


class WorkoutSet(Base):
    """A single completed set — weight and reps only. Only completed sets are
    ever synced from the mobile app (see ARCHITECTURE.md's local-first
    decision), so there's no "is this set done" flag here; existing means
    done.
    """

    __tablename__ = "workout_sets"

    id: Mapped[int] = mapped_column(primary_key=True)
    workout_exercise_id: Mapped[int] = mapped_column(
        ForeignKey("workout_exercises.id", ondelete="CASCADE"), index=True
    )
    set_number: Mapped[int] = mapped_column()
    weight_kg: Mapped[float] = mapped_column()
    reps: Mapped[int] = mapped_column()

    workout_exercise: Mapped["WorkoutExercise"] = relationship(back_populates="sets")
