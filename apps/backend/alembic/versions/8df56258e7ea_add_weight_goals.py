"""add weight_goals table

Revision ID: 8df56258e7ea
Revises: e4a7b21c9f56
Create Date: 2026-07-24 11:00:00.000000

"""

from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op

revision: str = "8df56258e7ea"
down_revision: str | None = "e4a7b21c9f56"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.create_table(
        "weight_goals",
        sa.Column("user_id", sa.Integer(), nullable=False),
        sa.Column("goal_weight_kg", sa.Float(), nullable=False),
        sa.Column(
            "updated_at",
            sa.DateTime(),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.ForeignKeyConstraint(["user_id"], ["users.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("user_id"),
    )


def downgrade() -> None:
    op.drop_table("weight_goals")
