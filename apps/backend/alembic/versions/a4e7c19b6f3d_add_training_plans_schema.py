"""add training plans schema: training_plans, plan_days, workout_templates,
template_exercises

Revision ID: a4e7c19b6f3d
Revises: 0789f4d8f942
Create Date: 2026-07-28 10:00:00.000000

"""

from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op

revision: str = "a4e7c19b6f3d"
down_revision: str | None = "0789f4d8f942"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

DAYS_OF_WEEK = (
    "monday",
    "tuesday",
    "wednesday",
    "thursday",
    "friday",
    "saturday",
    "sunday",
)


def upgrade() -> None:
    op.create_table(
        "training_plans",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("user_id", sa.Integer(), nullable=False),
        sa.Column("name", sa.String(length=120), nullable=False),
        sa.Column("is_active", sa.Boolean(), nullable=False, server_default=sa.false()),
        sa.Column("created_at", sa.DateTime(), server_default=sa.text("now()"), nullable=False),
        sa.ForeignKeyConstraint(["user_id"], ["users.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index(op.f("ix_training_plans_user_id"), "training_plans", ["user_id"])
    # Exactly one active plan per user — see `TrainingPlan`'s doc comment.
    op.create_index(
        "ix_training_plans_one_active_per_user",
        "training_plans",
        ["user_id"],
        unique=True,
        postgresql_where=sa.text("is_active"),
        sqlite_where=sa.text("is_active"),
    )

    op.create_table(
        "workout_templates",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("training_plan_id", sa.Integer(), nullable=False),
        sa.Column("name", sa.String(length=120), nullable=False),
        sa.Column("order_index", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("created_at", sa.DateTime(), server_default=sa.text("now()"), nullable=False),
        sa.ForeignKeyConstraint(["training_plan_id"], ["training_plans.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index(
        op.f("ix_workout_templates_training_plan_id"),
        "workout_templates",
        ["training_plan_id"],
    )

    op.create_table(
        "plan_days",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("training_plan_id", sa.Integer(), nullable=False),
        sa.Column("day_of_week", sa.String(length=9), nullable=False),
        sa.Column("workout_template_id", sa.Integer(), nullable=True),
        sa.ForeignKeyConstraint(["training_plan_id"], ["training_plans.id"], ondelete="CASCADE"),
        sa.ForeignKeyConstraint(
            ["workout_template_id"], ["workout_templates.id"], ondelete="SET NULL"
        ),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("training_plan_id", "day_of_week", name="uq_plan_days_plan_weekday"),
        sa.CheckConstraint(
            "day_of_week IN (" + ", ".join(f"'{day}'" for day in DAYS_OF_WEEK) + ")",
            name="ck_plan_days_day",
        ),
    )
    op.create_index(op.f("ix_plan_days_training_plan_id"), "plan_days", ["training_plan_id"])
    op.create_index(op.f("ix_plan_days_workout_template_id"), "plan_days", ["workout_template_id"])

    op.create_table(
        "template_exercises",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("workout_template_id", sa.Integer(), nullable=False),
        sa.Column("exercise_id", sa.Integer(), nullable=False),
        sa.Column("order_index", sa.Integer(), nullable=False, server_default="0"),
        sa.ForeignKeyConstraint(
            ["workout_template_id"], ["workout_templates.id"], ondelete="CASCADE"
        ),
        sa.ForeignKeyConstraint(["exercise_id"], ["exercises.id"]),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index(
        op.f("ix_template_exercises_workout_template_id"),
        "template_exercises",
        ["workout_template_id"],
    )
    op.create_index(
        op.f("ix_template_exercises_exercise_id"), "template_exercises", ["exercise_id"]
    )


def downgrade() -> None:
    op.drop_index(op.f("ix_template_exercises_exercise_id"), table_name="template_exercises")
    op.drop_index(
        op.f("ix_template_exercises_workout_template_id"),
        table_name="template_exercises",
    )
    op.drop_table("template_exercises")

    op.drop_index(op.f("ix_plan_days_workout_template_id"), table_name="plan_days")
    op.drop_index(op.f("ix_plan_days_training_plan_id"), table_name="plan_days")
    op.drop_table("plan_days")

    op.drop_index(op.f("ix_workout_templates_training_plan_id"), table_name="workout_templates")
    op.drop_table("workout_templates")

    op.drop_index("ix_training_plans_one_active_per_user", table_name="training_plans")
    op.drop_index(op.f("ix_training_plans_user_id"), table_name="training_plans")
    op.drop_table("training_plans")
