"""seed exercise library

Revision ID: 1115020f32a8
Revises: 5faac5dc072f
Create Date: 2026-07-24 08:54:00.332522

"""

from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op

revision: str = "1115020f32a8"
down_revision: str | None = "5faac5dc072f"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

# A starter set across every muscle group the Workout Logger needs to
# function — not the full Exercise Library (custom exercises, equipment,
# descriptions, admin management are that phase's scope). "Bench Press" is
# named exactly that deliberately, matching the spec's own worked examples.
EXERCISES = [
    ("Bench Press", "Chest"),
    ("Incline Bench Press", "Chest"),
    ("Decline Bench Press", "Chest"),
    ("Dumbbell Fly", "Chest"),
    ("Push-Up", "Chest"),
    ("Cable Crossover", "Chest"),
    ("Deadlift", "Back"),
    ("Pull-Up", "Back"),
    ("Lat Pulldown", "Back"),
    ("Barbell Row", "Back"),
    ("Seated Cable Row", "Back"),
    ("T-Bar Row", "Back"),
    ("Overhead Press", "Shoulders"),
    ("Dumbbell Shoulder Press", "Shoulders"),
    ("Lateral Raise", "Shoulders"),
    ("Front Raise", "Shoulders"),
    ("Rear Delt Fly", "Shoulders"),
    ("Arnold Press", "Shoulders"),
    ("Squat", "Legs"),
    ("Leg Press", "Legs"),
    ("Lunges", "Legs"),
    ("Leg Extension", "Legs"),
    ("Leg Curl", "Legs"),
    ("Romanian Deadlift", "Legs"),
    ("Calf Raise", "Legs"),
    ("Barbell Curl", "Biceps"),
    ("Dumbbell Curl", "Biceps"),
    ("Hammer Curl", "Biceps"),
    ("Preacher Curl", "Biceps"),
    ("Concentration Curl", "Biceps"),
    ("Triceps Pushdown", "Triceps"),
    ("Skull Crusher", "Triceps"),
    ("Overhead Triceps Extension", "Triceps"),
    ("Close-Grip Bench Press", "Triceps"),
    ("Dips", "Triceps"),
    ("Plank", "Core"),
    ("Crunch", "Core"),
    ("Hanging Leg Raise", "Core"),
    ("Russian Twist", "Core"),
    ("Ab Wheel Rollout", "Core"),
    ("Cable Crunch", "Core"),
]

exercises_table = sa.table(
    "exercises",
    sa.column("name", sa.String),
    sa.column("primary_muscle", sa.String),
)


def upgrade() -> None:
    op.bulk_insert(
        exercises_table,
        [{"name": name, "primary_muscle": muscle} for name, muscle in EXERCISES],
    )


def downgrade() -> None:
    names = [name for name, _ in EXERCISES]
    op.execute(exercises_table.delete().where(exercises_table.c.name.in_(names)))
