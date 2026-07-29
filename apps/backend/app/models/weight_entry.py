from datetime import date, datetime

from sqlalchemy import Date, Float, ForeignKey, func
from sqlalchemy.orm import Mapped, mapped_column

from app.db.base_class import Base


class WeightEntry(Base):
    """A single body-weight reading, stored canonically in kilograms —
    display-unit conversion (kg/lb) is a Profile-phase concern. The goal
    weight lives in the separate `WeightGoal` table, not here, since a goal
    is a single per-user target rather than a dated reading.
    """

    __tablename__ = "weight_entries"

    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    weight_kg: Mapped[float] = mapped_column(Float)
    logged_at: Mapped[date] = mapped_column(Date, index=True)
    created_at: Mapped[datetime] = mapped_column(server_default=func.now())
