from datetime import datetime
from typing import TYPE_CHECKING

from sqlalchemy import ForeignKey, String, func
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base_class import Base

if TYPE_CHECKING:
    from app.models.template_exercise import TemplateExercise
    from app.models.training_plan import TrainingPlan


class WorkoutTemplate(Base):
    """A blueprint — a named, ordered exercise list, with no weights/reps/
    completion state (those only exist on a real, dated `Workout`). A
    completed `Workout`'s `WorkoutExercise`/`WorkoutSet` rows have no
    foreign key to this table at all: starting a workout "from" a template
    just copies its exercise list into a new session client-side at that
    moment. This means editing, reordering, or deleting a template can
    never retroactively change a previously completed workout — there is
    no link back to trace. It also means templates can be hard-deleted
    (unlike a custom `Exercise`, which is archived because completed
    workouts *do* reference it directly).
    """

    __tablename__ = "workout_templates"

    id: Mapped[int] = mapped_column(primary_key=True)
    training_plan_id: Mapped[int] = mapped_column(
        ForeignKey("training_plans.id", ondelete="CASCADE"), index=True
    )
    name: Mapped[str] = mapped_column(String(120))
    order_index: Mapped[int] = mapped_column(default=0)
    created_at: Mapped[datetime] = mapped_column(server_default=func.now())

    training_plan: Mapped["TrainingPlan"] = relationship(back_populates="templates")
    exercises: Mapped[list["TemplateExercise"]] = relationship(
        back_populates="workout_template",
        cascade="all, delete-orphan",
        order_by="TemplateExercise.order_index",
    )
