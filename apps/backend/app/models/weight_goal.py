from datetime import datetime

from sqlalchemy import Float, ForeignKey, func
from sqlalchemy.orm import Mapped, mapped_column

from app.db.base_class import Base


class WeightGoal(Base):
    """A user's target body weight — at most one row per user, mirroring
    `ExerciseNote`'s "no row means unset" shape rather than a nullable
    column on `User` (keeps the weight-tracking domain's data out of the
    auth/profile model).
    """

    __tablename__ = "weight_goals"

    user_id: Mapped[int] = mapped_column(
        ForeignKey("users.id", ondelete="CASCADE"), primary_key=True
    )
    goal_weight_kg: Mapped[float] = mapped_column(Float)
    updated_at: Mapped[datetime] = mapped_column(server_default=func.now(), onupdate=func.now())
