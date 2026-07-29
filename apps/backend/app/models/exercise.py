from datetime import datetime
from typing import TYPE_CHECKING

from sqlalchemy import CheckConstraint, ForeignKey, Index, String, UniqueConstraint, func, text
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base_class import Base

if TYPE_CHECKING:
    from app.models.user import User

MUSCLE_GROUPS = ("Chest", "Back", "Shoulders", "Legs", "Biceps", "Triceps", "Core")
EQUIPMENT_OPTIONS = ("Barbell", "Dumbbell", "Machine", "Cable", "Bodyweight")
MOVEMENT_TYPES = ("Compound", "Isolation")


def _sql_in_list(values: tuple[str, ...]) -> str:
    return "(" + ", ".join(f"'{value}'" for value in values) + ")"


class Exercise(Base):
    """Global (admin-curated, seeded via migration) or user-owned (custom)
    exercise data — one table for both kinds, distinguished by whether
    `owner_user_id` is null. This means `workout_exercises.exercise_id`
    never has to know or care which kind it references, and every future
    analytics/Exercise Intelligence query treats them identically. See
    ARCHITECTURE.md's Phase 4 section for why this shape was chosen over
    two separate tables.

    A custom exercise is only ever visible to its owner (see
    `ExerciseRepository.search`/`get_detail`) — there's no sharing/
    moderation system, which is out of scope until it's actually needed.

    "Deleting" a custom exercise archives it (`is_archived`) rather than
    removing the row: a hard delete would either orphan or have to be
    blocked by any past workout that references it, since
    `workout_exercises.exercise_id` denormalizes nothing else about the
    exercise. Archiving removes it from search/the picker while keeping
    workout history intact.
    """

    __tablename__ = "exercises"
    __table_args__ = (
        # Scoped uniqueness: a user's custom exercise names must be unique
        # among *their own* custom exercises, but may freely collide with a
        # global exercise's name or another user's custom exercise (the
        # mobile UI badges custom exercises, so this isn't ambiguous to the
        # user). NULLs are distinct under this constraint in both Postgres
        # and SQLite, so it does not by itself enforce global-name
        # uniqueness — the partial index below does that.
        UniqueConstraint("owner_user_id", "name", name="uq_exercises_owner_name"),
        Index(
            "ix_exercises_global_name_unique",
            "name",
            unique=True,
            postgresql_where=text("owner_user_id IS NULL"),
            sqlite_where=text("owner_user_id IS NULL"),
        ),
        CheckConstraint(
            f"primary_muscle IN {_sql_in_list(MUSCLE_GROUPS)}",
            name="ck_exercises_primary_muscle",
        ),
        CheckConstraint(
            f"equipment IN {_sql_in_list(EQUIPMENT_OPTIONS)}", name="ck_exercises_equipment"
        ),
        CheckConstraint(
            f"movement_type IN {_sql_in_list(MOVEMENT_TYPES)}", name="ck_exercises_movement_type"
        ),
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    name: Mapped[str] = mapped_column(String(120), index=True)
    primary_muscle: Mapped[str] = mapped_column(String(40), index=True)
    equipment: Mapped[str] = mapped_column(String(40), index=True)
    movement_type: Mapped[str] = mapped_column(String(20))
    owner_user_id: Mapped[int | None] = mapped_column(
        ForeignKey("users.id", ondelete="CASCADE"), index=True
    )
    is_archived: Mapped[bool] = mapped_column(default=False)
    created_at: Mapped[datetime] = mapped_column(server_default=func.now())

    owner: Mapped["User | None"] = relationship()
