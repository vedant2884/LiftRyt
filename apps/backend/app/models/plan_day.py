from typing import TYPE_CHECKING

from sqlalchemy import CheckConstraint, ForeignKey, String, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base_class import Base

if TYPE_CHECKING:
    from app.models.training_plan import TrainingPlan
    from app.models.workout_template import WorkoutTemplate

DAYS_OF_WEEK = (
    "monday",
    "tuesday",
    "wednesday",
    "thursday",
    "friday",
    "saturday",
    "sunday",
)


def _sql_in_list(values: tuple[str, ...]) -> str:
    return "(" + ", ".join(f"'{value}'" for value in values) + ")"


class PlanDay(Base):
    """One weekday's assignment within a `TrainingPlan` — a template to
    train, or `workout_template_id IS NULL` for a Rest Day. Uses
    `ondelete="SET NULL"` (not CASCADE) on `workout_template_id`: deleting
    a template that's currently assigned to a day should turn that day
    into Rest, not delete the day or block the delete.
    """

    __tablename__ = "plan_days"
    __table_args__ = (
        UniqueConstraint("training_plan_id", "day_of_week", name="uq_plan_days_plan_weekday"),
        CheckConstraint(f"day_of_week IN {_sql_in_list(DAYS_OF_WEEK)}", name="ck_plan_days_day"),
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    training_plan_id: Mapped[int] = mapped_column(
        ForeignKey("training_plans.id", ondelete="CASCADE"), index=True
    )
    day_of_week: Mapped[str] = mapped_column(String(9))
    workout_template_id: Mapped[int | None] = mapped_column(
        ForeignKey("workout_templates.id", ondelete="SET NULL"), index=True
    )

    training_plan: Mapped["TrainingPlan"] = relationship(back_populates="days")
    workout_template: Mapped["WorkoutTemplate | None"] = relationship()
