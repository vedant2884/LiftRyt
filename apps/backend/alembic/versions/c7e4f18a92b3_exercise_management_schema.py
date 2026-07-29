"""exercise management schema: equipment, movement type, ownership,
archiving, favorites

Revision ID: c7e4f18a92b3
Revises: 1115020f32a8
Create Date: 2026-07-24 09:30:00.000000

"""

from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op

revision: str = "c7e4f18a92b3"
down_revision: str | None = "1115020f32a8"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    # `equipment`/`movement_type` are added nullable here — the next
    # migration backfills real values for the 41 existing seeded rows, then
    # tightens both to NOT NULL and adds their CHECK constraints. Splitting
    # schema from data mirrors the Phase 3 exercise-seed migration pair.
    op.add_column("exercises", sa.Column("equipment", sa.String(length=40), nullable=True))
    op.add_column("exercises", sa.Column("movement_type", sa.String(length=20), nullable=True))
    op.add_column("exercises", sa.Column("owner_user_id", sa.Integer(), nullable=True))
    op.add_column(
        "exercises",
        sa.Column("is_archived", sa.Boolean(), nullable=False, server_default=sa.false()),
    )
    op.add_column(
        "exercises",
        sa.Column("created_at", sa.DateTime(), server_default=sa.text("now()"), nullable=False),
    )
    op.create_foreign_key(
        "fk_exercises_owner_user_id_users",
        "exercises",
        "users",
        ["owner_user_id"],
        ["id"],
        ondelete="CASCADE",
    )
    op.create_index(op.f("ix_exercises_owner_user_id"), "exercises", ["owner_user_id"])
    op.create_index(op.f("ix_exercises_equipment"), "exercises", ["equipment"])

    # The old global-uniqueness index on `name` alone is superseded by the
    # scoped constraints below (a custom exercise may share a name with a
    # global one or another user's custom exercise).
    op.drop_index(op.f("ix_exercises_name"), table_name="exercises")
    op.create_index(op.f("ix_exercises_name"), "exercises", ["name"], unique=False)
    op.create_unique_constraint("uq_exercises_owner_name", "exercises", ["owner_user_id", "name"])
    op.create_index(
        "ix_exercises_global_name_unique",
        "exercises",
        ["name"],
        unique=True,
        postgresql_where=sa.text("owner_user_id IS NULL"),
        sqlite_where=sa.text("owner_user_id IS NULL"),
    )

    op.create_table(
        "exercise_favorites",
        sa.Column("user_id", sa.Integer(), nullable=False),
        sa.Column("exercise_id", sa.Integer(), nullable=False),
        sa.Column("created_at", sa.DateTime(), server_default=sa.text("now()"), nullable=False),
        sa.ForeignKeyConstraint(["exercise_id"], ["exercises.id"], ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["user_id"], ["users.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("user_id", "exercise_id"),
    )


def downgrade() -> None:
    op.drop_table("exercise_favorites")
    op.drop_index("ix_exercises_global_name_unique", table_name="exercises")
    op.drop_constraint("uq_exercises_owner_name", "exercises", type_="unique")
    op.drop_index(op.f("ix_exercises_name"), table_name="exercises")
    op.create_index(op.f("ix_exercises_name"), "exercises", ["name"], unique=True)
    op.drop_index(op.f("ix_exercises_equipment"), table_name="exercises")
    op.drop_index(op.f("ix_exercises_owner_user_id"), table_name="exercises")
    op.drop_constraint("fk_exercises_owner_user_id_users", "exercises", type_="foreignkey")
    op.drop_column("exercises", "created_at")
    op.drop_column("exercises", "is_archived")
    op.drop_column("exercises", "owner_user_id")
    op.drop_column("exercises", "movement_type")
    op.drop_column("exercises", "equipment")
