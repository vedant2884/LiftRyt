from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.exercise import Exercise


async def validate_exercise_ids(session: AsyncSession, exercise_ids: set[int]) -> None:
    """Raises `ValueError` naming any id in `exercise_ids` that doesn't
    exist — shared by `workout_service` (logging a workout) and
    `training_plan_service` (building a workout template), both of which
    accept a raw list of exercise ids from the client.
    """
    if not exercise_ids:
        return
    result = await session.execute(select(Exercise.id).where(Exercise.id.in_(exercise_ids)))
    found = {row[0] for row in result.all()}
    missing = exercise_ids - found
    if missing:
        raise ValueError(f"Unknown exercise id(s): {sorted(missing)}")
