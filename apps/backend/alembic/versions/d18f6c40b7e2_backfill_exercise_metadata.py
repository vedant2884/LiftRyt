"""backfill equipment/movement type for the seeded exercise library

Revision ID: d18f6c40b7e2
Revises: c7e4f18a92b3
Create Date: 2026-07-24 09:31:00.000000

"""

from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op

revision: str = "d18f6c40b7e2"
down_revision: str | None = "c7e4f18a92b3"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

# (name, equipment, movement_type) — individually assigned per exercise,
# not defaulted, matching how each one is actually trained.
METADATA = [
    ("Bench Press", "Barbell", "Compound"),
    ("Incline Bench Press", "Barbell", "Compound"),
    ("Decline Bench Press", "Barbell", "Compound"),
    ("Dumbbell Fly", "Dumbbell", "Isolation"),
    ("Push-Up", "Bodyweight", "Compound"),
    ("Cable Crossover", "Cable", "Isolation"),
    ("Deadlift", "Barbell", "Compound"),
    ("Pull-Up", "Bodyweight", "Compound"),
    ("Lat Pulldown", "Cable", "Compound"),
    ("Barbell Row", "Barbell", "Compound"),
    ("Seated Cable Row", "Cable", "Compound"),
    ("T-Bar Row", "Machine", "Compound"),
    ("Overhead Press", "Barbell", "Compound"),
    ("Dumbbell Shoulder Press", "Dumbbell", "Compound"),
    ("Lateral Raise", "Dumbbell", "Isolation"),
    ("Front Raise", "Dumbbell", "Isolation"),
    ("Rear Delt Fly", "Dumbbell", "Isolation"),
    ("Arnold Press", "Dumbbell", "Compound"),
    ("Squat", "Barbell", "Compound"),
    ("Leg Press", "Machine", "Compound"),
    ("Lunges", "Bodyweight", "Compound"),
    ("Leg Extension", "Machine", "Isolation"),
    ("Leg Curl", "Machine", "Isolation"),
    ("Romanian Deadlift", "Barbell", "Compound"),
    ("Calf Raise", "Machine", "Isolation"),
    ("Barbell Curl", "Barbell", "Isolation"),
    ("Dumbbell Curl", "Dumbbell", "Isolation"),
    ("Hammer Curl", "Dumbbell", "Isolation"),
    ("Preacher Curl", "Barbell", "Isolation"),
    ("Concentration Curl", "Dumbbell", "Isolation"),
    ("Triceps Pushdown", "Cable", "Isolation"),
    ("Skull Crusher", "Barbell", "Isolation"),
    ("Overhead Triceps Extension", "Dumbbell", "Isolation"),
    ("Close-Grip Bench Press", "Barbell", "Compound"),
    ("Dips", "Bodyweight", "Compound"),
    ("Plank", "Bodyweight", "Isolation"),
    ("Crunch", "Bodyweight", "Isolation"),
    ("Hanging Leg Raise", "Bodyweight", "Isolation"),
    ("Russian Twist", "Bodyweight", "Isolation"),
    ("Ab Wheel Rollout", "Bodyweight", "Compound"),
    ("Cable Crunch", "Cable", "Isolation"),
]

exercises_table = sa.table(
    "exercises",
    sa.column("name", sa.String),
    sa.column("equipment", sa.String),
    sa.column("movement_type", sa.String),
)


def upgrade() -> None:
    for name, equipment, movement_type in METADATA:
        op.execute(
            exercises_table.update()
            .where(exercises_table.c.name == name)
            .values(equipment=equipment, movement_type=movement_type)
        )

    op.alter_column("exercises", "equipment", existing_type=sa.String(length=40), nullable=False)
    op.alter_column(
        "exercises", "movement_type", existing_type=sa.String(length=20), nullable=False
    )

    op.create_check_constraint(
        "ck_exercises_primary_muscle",
        "exercises",
        "primary_muscle IN ('Chest', 'Back', 'Shoulders', 'Legs', 'Biceps', 'Triceps', 'Core')",
    )
    op.create_check_constraint(
        "ck_exercises_equipment",
        "exercises",
        "equipment IN ('Barbell', 'Dumbbell', 'Machine', 'Cable', 'Bodyweight')",
    )
    op.create_check_constraint(
        "ck_exercises_movement_type",
        "exercises",
        "movement_type IN ('Compound', 'Isolation')",
    )


def downgrade() -> None:
    op.drop_constraint("ck_exercises_movement_type", "exercises", type_="check")
    op.drop_constraint("ck_exercises_equipment", "exercises", type_="check")
    op.drop_constraint("ck_exercises_primary_muscle", "exercises", type_="check")
    op.alter_column("exercises", "movement_type", existing_type=sa.String(length=20), nullable=True)
    op.alter_column("exercises", "equipment", existing_type=sa.String(length=40), nullable=True)
    names = [name for name, _, _ in METADATA]
    op.execute(
        exercises_table.update()
        .where(exercises_table.c.name.in_(names))
        .values(equipment=None, movement_type=None)
    )
