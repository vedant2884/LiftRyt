from datetime import datetime
from typing import TYPE_CHECKING

from sqlalchemy import ForeignKey, Index, String, func, text
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base_class import Base

if TYPE_CHECKING:
    from app.models.plan_day import PlanDay
    from app.models.workout_template import WorkoutTemplate


class TrainingPlan(Base):
    """A user-defined weekly training schedule — completely free-form (not
    restricted to any particular split like Push/Pull/Legs). Made of
    `WorkoutTemplate`s assigned to `PlanDay`s. See `WorkoutTemplate`'s doc
    comment for why templates can be hard-deleted/edited freely without
    ever affecting a completed `Workout`.
    """

    __tablename__ = "training_plans"
    __table_args__ = (
        # Exactly one active plan per user. A partial index rather than a
        # plain UniqueConstraint on user_id — most rows have is_active
        # false, and only "true" rows need to collide. The service layer
        # deactivates the previous active plan before activating a new one
        # in the same transaction, so this is a correctness backstop, not
        # the primary mechanism — mirrors
        # `ix_exercises_global_name_unique`'s technique exactly.
        Index(
            "ix_training_plans_one_active_per_user",
            "user_id",
            unique=True,
            postgresql_where=text("is_active"),
            sqlite_where=text("is_active"),
        ),
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    name: Mapped[str] = mapped_column(String(120))
    is_active: Mapped[bool] = mapped_column(default=False)
    created_at: Mapped[datetime] = mapped_column(server_default=func.now())

    days: Mapped[list["PlanDay"]] = relationship(
        back_populates="training_plan",
        cascade="all, delete-orphan",
    )
    templates: Mapped[list["WorkoutTemplate"]] = relationship(
        back_populates="training_plan",
        cascade="all, delete-orphan",
        order_by="WorkoutTemplate.order_index",
    )
