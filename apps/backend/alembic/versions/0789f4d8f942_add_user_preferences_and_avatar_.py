"""add user preferences and avatar override

Revision ID: 0789f4d8f942
Revises: 8df56258e7ea
Create Date: 2026-07-25 09:00:00.000000

"""

from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op

revision: str = "0789f4d8f942"
down_revision: str | None = "8df56258e7ea"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.add_column(
        "users",
        sa.Column("avatar_override_path", sa.String(length=512), nullable=True),
    )
    op.add_column(
        "users",
        sa.Column(
            "unit_preference",
            sa.String(length=4),
            server_default="kg",
            nullable=False,
        ),
    )
    op.create_check_constraint(
        "ck_users_unit_preference", "users", "unit_preference IN ('kg', 'lb')"
    )


def downgrade() -> None:
    op.drop_constraint("ck_users_unit_preference", "users", type_="check")
    op.drop_column("users", "unit_preference")
    op.drop_column("users", "avatar_override_path")
