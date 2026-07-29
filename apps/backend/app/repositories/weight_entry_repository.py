from collections.abc import Sequence
from datetime import date

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.weight_entry import WeightEntry
from app.models.weight_goal import WeightGoal
from app.repositories.base_repository import BaseRepository


class WeightEntryRepository(BaseRepository[WeightEntry]):
    def __init__(self, session: AsyncSession) -> None:
        super().__init__(WeightEntry, session)

    async def get_latest(self, user_id: int) -> WeightEntry | None:
        result = await self.session.execute(
            select(WeightEntry)
            .where(WeightEntry.user_id == user_id)
            .order_by(WeightEntry.logged_at.desc(), WeightEntry.created_at.desc())
            .limit(1)
        )
        return result.scalar_one_or_none()

    async def list_for_user(self, user_id: int, limit: int = 365) -> Sequence[WeightEntry]:
        """Most recent first, for the history list. Chronological order
        (oldest first) is derived where needed by the service layer, since
        the list view and the trend chart want opposite orderings.
        """
        result = await self.session.execute(
            select(WeightEntry)
            .where(WeightEntry.user_id == user_id)
            .order_by(WeightEntry.logged_at.desc(), WeightEntry.created_at.desc())
            .limit(limit)
        )
        return result.scalars().all()

    async def get_owned(self, entry_id: int, user_id: int) -> WeightEntry | None:
        result = await self.session.execute(
            select(WeightEntry).where(WeightEntry.id == entry_id, WeightEntry.user_id == user_id)
        )
        return result.scalar_one_or_none()

    async def create_entry(self, user_id: int, weight_kg: float, logged_at: date) -> WeightEntry:
        return await self.create(
            WeightEntry(user_id=user_id, weight_kg=weight_kg, logged_at=logged_at)
        )

    async def update_entry(
        self, entry: WeightEntry, weight_kg: float, logged_at: date
    ) -> WeightEntry:
        entry.weight_kg = weight_kg
        entry.logged_at = logged_at
        await self.session.commit()
        await self.session.refresh(entry)
        return entry

    async def get_goal(self, user_id: int) -> WeightGoal | None:
        return await self.session.get(WeightGoal, user_id)

    async def set_goal(self, user_id: int, goal_weight_kg: float | None) -> WeightGoal | None:
        """`None` clears the goal — deletes the row rather than storing a
        null weight, matching the "no row means unset" shape used for
        exercise notes.
        """
        existing = await self.session.get(WeightGoal, user_id)

        if goal_weight_kg is None:
            if existing is not None:
                await self.session.delete(existing)
                await self.session.commit()
            return None

        if existing is not None:
            existing.goal_weight_kg = goal_weight_kg
        else:
            existing = WeightGoal(user_id=user_id, goal_weight_kg=goal_weight_kg)
            self.session.add(existing)
        await self.session.commit()
        await self.session.refresh(existing)
        return existing
