from typing import TYPE_CHECKING

from sqlalchemy import ForeignKey
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base_class import Base

if TYPE_CHECKING:
    from app.models.exercise import Exercise
    from app.models.workout_template import WorkoutTemplate


class TemplateExercise(Base):
    """One exercise's ordered slot within a `WorkoutTemplate` — just a
    reference and a position, no sets/reps/weight (those are planned per
    session, not per template).
    """

    __tablename__ = "template_exercises"

    id: Mapped[int] = mapped_column(primary_key=True)
    workout_template_id: Mapped[int] = mapped_column(
        ForeignKey("workout_templates.id", ondelete="CASCADE"), index=True
    )
    # No ondelete cascade from exercises: exercises are archived, never hard
    # deleted (see Exercise's doc comment), so this FK never needs to react
    # to an exercise disappearing.
    exercise_id: Mapped[int] = mapped_column(ForeignKey("exercises.id"), index=True)
    order_index: Mapped[int] = mapped_column(default=0)

    workout_template: Mapped["WorkoutTemplate"] = relationship(back_populates="exercises")
    exercise: Mapped["Exercise"] = relationship()
