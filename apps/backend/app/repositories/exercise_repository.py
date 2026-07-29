from collections.abc import Sequence

from sqlalchemy import and_, func, or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.exercise import Exercise
from app.models.exercise_favorite import ExerciseFavorite
from app.models.exercise_note import ExerciseNote
from app.models.workout import Workout
from app.models.workout_exercise import WorkoutExercise
from app.repositories.base_repository import BaseRepository
from app.schemas.exercise import ExerciseCreate, ExerciseUpdate


class ExerciseRepository(BaseRepository[Exercise]):
    def __init__(self, session: AsyncSession) -> None:
        super().__init__(Exercise, session)

    def _visible_to(self, user_id: int):
        return or_(Exercise.owner_user_id.is_(None), Exercise.owner_user_id == user_id)

    def _favorite_join(self, user_id: int):
        """A `(Exercise, is_favorite)` select, joined once against this
        user's favorites — every read path needs `is_favorite`, so this is
        the one place that join is built.
        """
        is_favorite = ExerciseFavorite.user_id.is_not(None)
        return select(Exercise, is_favorite.label("is_favorite")).outerjoin(
            ExerciseFavorite,
            and_(
                ExerciseFavorite.exercise_id == Exercise.id,
                ExerciseFavorite.user_id == user_id,
            ),
        )

    async def search(
        self,
        user_id: int,
        query: str | None = None,
        muscle: str | None = None,
        equipment: str | None = None,
        movement_type: str | None = None,
        favorites_only: bool = False,
        limit: int = 200,
    ) -> Sequence[tuple[Exercise, bool]]:
        stmt = self._favorite_join(user_id).where(
            self._visible_to(user_id), Exercise.is_archived.is_(False)
        )
        if query:
            stmt = stmt.where(Exercise.name.ilike(f"%{query}%"))
        if muscle:
            stmt = stmt.where(Exercise.primary_muscle == muscle)
        if equipment:
            stmt = stmt.where(Exercise.equipment == equipment)
        if movement_type:
            stmt = stmt.where(Exercise.movement_type == movement_type)
        if favorites_only:
            stmt = stmt.where(ExerciseFavorite.user_id.is_not(None))
        stmt = stmt.order_by(Exercise.name).limit(limit)
        result = await self.session.execute(stmt)
        return [(row.Exercise, row.is_favorite) for row in result]

    async def get_detail(self, exercise_id: int, user_id: int) -> tuple[Exercise, bool] | None:
        stmt = self._favorite_join(user_id).where(
            Exercise.id == exercise_id, self._visible_to(user_id), Exercise.is_archived.is_(False)
        )
        result = await self.session.execute(stmt)
        row = result.first()
        return (row.Exercise, row.is_favorite) if row is not None else None

    async def get_owned(self, exercise_id: int, user_id: int) -> Exercise | None:
        """For update/archive authorization — only ever the user's own
        custom exercises, never a global one.
        """
        result = await self.session.execute(
            select(Exercise).where(
                Exercise.id == exercise_id,
                Exercise.owner_user_id == user_id,
                Exercise.is_archived.is_(False),
            )
        )
        return result.scalar_one_or_none()

    async def recent_for_user(
        self, user_id: int, limit: int = 10
    ) -> Sequence[tuple[Exercise, bool]]:
        """Exercises actually logged in a completed workout, most recent
        first — not a separately tracked "recently viewed" list. This is a
        more meaningful signal ("what did I train") and needs no extra
        write path to stay accurate.
        """
        recency = await self.session.execute(
            select(WorkoutExercise.exercise_id, func.max(Workout.completed_at).label("last_used"))
            .join(Workout, Workout.id == WorkoutExercise.workout_id)
            .where(Workout.user_id == user_id, Workout.completed_at.is_not(None))
            .group_by(WorkoutExercise.exercise_id)
            .order_by(func.max(Workout.completed_at).desc())
            .limit(limit)
        )
        ordered_ids = [row.exercise_id for row in recency]
        if not ordered_ids:
            return []

        rows = await self.session.execute(
            self._favorite_join(user_id).where(
                Exercise.id.in_(ordered_ids), Exercise.is_archived.is_(False)
            )
        )
        by_id = {row.Exercise.id: (row.Exercise, row.is_favorite) for row in rows}
        return [by_id[exercise_id] for exercise_id in ordered_ids if exercise_id in by_id]

    async def create_custom(self, user_id: int, payload: ExerciseCreate) -> Exercise:
        exercise = Exercise(
            name=payload.name,
            primary_muscle=payload.primary_muscle.value,
            equipment=payload.equipment.value,
            movement_type=payload.movement_type.value,
            owner_user_id=user_id,
        )
        self.session.add(exercise)
        await self.session.commit()
        await self.session.refresh(exercise)
        return exercise

    async def update_custom(self, exercise: Exercise, payload: ExerciseUpdate) -> Exercise:
        exercise.name = payload.name
        exercise.primary_muscle = payload.primary_muscle.value
        exercise.equipment = payload.equipment.value
        exercise.movement_type = payload.movement_type.value
        await self.session.commit()
        await self.session.refresh(exercise)
        return exercise

    async def archive(self, exercise: Exercise) -> None:
        exercise.is_archived = True
        await self.session.commit()

    async def is_favorite(self, user_id: int, exercise_id: int) -> bool:
        favorite = await self.session.get(ExerciseFavorite, (user_id, exercise_id))
        return favorite is not None

    async def add_favorite(self, user_id: int, exercise_id: int) -> None:
        """Idempotent by design (checked, not a DB-level upsert): the
        add/remove endpoints are called from a toggle in the UI, which can
        legitimately be tapped twice in a row without erroring."""
        if await self.is_favorite(user_id, exercise_id):
            return
        self.session.add(ExerciseFavorite(user_id=user_id, exercise_id=exercise_id))
        await self.session.commit()

    async def remove_favorite(self, user_id: int, exercise_id: int) -> None:
        favorite = await self.session.get(ExerciseFavorite, (user_id, exercise_id))
        if favorite is None:
            return
        await self.session.delete(favorite)
        await self.session.commit()

    async def get_note(self, user_id: int, exercise_id: int) -> str | None:
        note = await self.session.get(ExerciseNote, (user_id, exercise_id))
        return note.notes if note is not None else None

    async def set_note(self, user_id: int, exercise_id: int, notes: str | None) -> str | None:
        """A blank/`None` note deletes the row rather than storing an empty
        string — "no note" and "a note that's an empty string" shouldn't
        be different states.
        """
        existing = await self.session.get(ExerciseNote, (user_id, exercise_id))
        stripped = notes.strip() if notes else None

        if stripped is None:
            if existing is not None:
                await self.session.delete(existing)
                await self.session.commit()
            return None

        if existing is not None:
            existing.notes = stripped
        else:
            self.session.add(ExerciseNote(user_id=user_id, exercise_id=exercise_id, notes=stripped))
        await self.session.commit()
        return stripped
