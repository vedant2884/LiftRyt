from datetime import date, datetime, time, timedelta

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.models.workout import Workout
from app.models.workout_exercise import WorkoutExercise
from app.repositories.base_repository import BaseRepository


def _with_set_detail() -> tuple:
    """Built lazily, inside each query, rather than as a module-level
    constant — `selectinload(Workout.exercises)` forces SQLAlchemy to
    resolve `WorkoutExercise`'s own string-based relationship targets
    (`"Exercise"`, `"WorkoutSet"`) against its class registry immediately.
    At module-import time there's no guarantee every model has been
    imported yet (import order is easy to get subtly wrong across a
    growing app); by the time a request is actually being handled, it has.
    """
    return (
        selectinload(Workout.exercises).selectinload(WorkoutExercise.sets),
        selectinload(Workout.exercises).selectinload(WorkoutExercise.exercise),
    )


class WorkoutRepository(BaseRepository[Workout]):
    def __init__(self, session: AsyncSession) -> None:
        super().__init__(Workout, session)

    async def get_detail(self, workout_id: int, user_id: int) -> Workout | None:
        result = await self.session.execute(
            select(Workout)
            .where(Workout.id == workout_id, Workout.user_id == user_id)
            .options(*_with_set_detail())
        )
        return result.scalar_one_or_none()

    async def list_recent(
        self, user_id: int, *, limit: int = 20, offset: int = 0, name: str | None = None
    ) -> list[Workout]:
        stmt = select(Workout).where(Workout.user_id == user_id)
        if name:
            stmt = stmt.where(Workout.name == name)
        stmt = (
            stmt.order_by(Workout.performed_at.desc())
            .offset(offset)
            .limit(limit)
            .options(*_with_set_detail())
        )
        result = await self.session.execute(stmt)
        return list(result.scalars().all())

    async def get_latest_by_name(
        self, user_id: int, name: str, *, exclude_id: int | None = None
    ) -> Workout | None:
        stmt = select(Workout).where(
            Workout.user_id == user_id,
            Workout.name == name,
            Workout.completed_at.is_not(None),
        )
        if exclude_id is not None:
            stmt = stmt.where(Workout.id != exclude_id)
        stmt = stmt.order_by(Workout.performed_at.desc()).limit(1).options(*_with_set_detail())
        result = await self.session.execute(stmt)
        return result.scalar_one_or_none()

    async def delete_workout(self, workout: Workout) -> None:
        await self.session.delete(workout)
        await self.session.commit()

    async def get_for_date(self, user_id: int, day: date) -> Workout | None:
        """Used by the Dashboard's "today's workout" card — deliberately
        lighter-weight than `get_detail` (no exercise eager-loading needed
        there).
        """
        start = datetime.combine(day, time.min)
        end = start + timedelta(days=1)
        result = await self.session.execute(
            select(Workout)
            .where(
                Workout.user_id == user_id,
                Workout.performed_at >= start,
                Workout.performed_at < end,
            )
            .order_by(Workout.performed_at.desc())
            .limit(1)
        )
        return result.scalar_one_or_none()

    async def get_dates_since(self, user_id: int, since: date) -> list[date]:
        """Used for the Dashboard's streak/weekly-progress calculation."""
        start = datetime.combine(since, time.min)
        result = await self.session.execute(
            select(Workout.performed_at).where(
                Workout.user_id == user_id, Workout.performed_at >= start
            )
        )
        return [performed_at.date() for (performed_at,) in result.all()]
