from sqlalchemy import select, update
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.models.plan_day import PlanDay
from app.models.template_exercise import TemplateExercise
from app.models.training_plan import TrainingPlan
from app.models.workout_template import WorkoutTemplate
from app.repositories.base_repository import BaseRepository


def _with_detail() -> tuple:
    """Built lazily, inside each query — see `WorkoutRepository`'s
    `_with_set_detail()` for why (avoids relying on every model being
    imported before this module is).
    """
    return (
        selectinload(TrainingPlan.days).selectinload(PlanDay.workout_template),
        selectinload(TrainingPlan.templates)
        .selectinload(WorkoutTemplate.exercises)
        .selectinload(TemplateExercise.exercise),
    )


class TrainingPlanRepository(BaseRepository[TrainingPlan]):
    def __init__(self, session: AsyncSession) -> None:
        super().__init__(TrainingPlan, session)

    async def get_detail(self, plan_id: int, user_id: int) -> TrainingPlan | None:
        result = await self.session.execute(
            select(TrainingPlan)
            .where(TrainingPlan.id == plan_id, TrainingPlan.user_id == user_id)
            .options(*_with_detail())
        )
        return result.scalar_one_or_none()

    async def list_for_user(self, user_id: int) -> list[TrainingPlan]:
        result = await self.session.execute(
            select(TrainingPlan)
            .where(TrainingPlan.user_id == user_id)
            .order_by(TrainingPlan.created_at)
        )
        return list(result.scalars().all())

    async def deactivate_all(self, user_id: int) -> None:
        await self.session.execute(
            update(TrainingPlan)
            .where(TrainingPlan.user_id == user_id, TrainingPlan.is_active.is_(True))
            .values(is_active=False)
        )

    async def get_template_owned(
        self, template_id: int, plan_id: int, user_id: int
    ) -> WorkoutTemplate | None:
        result = await self.session.execute(
            select(WorkoutTemplate)
            .join(TrainingPlan, WorkoutTemplate.training_plan_id == TrainingPlan.id)
            .where(
                WorkoutTemplate.id == template_id,
                WorkoutTemplate.training_plan_id == plan_id,
                TrainingPlan.user_id == user_id,
            )
            .options(
                selectinload(WorkoutTemplate.exercises).selectinload(TemplateExercise.exercise)
            )
        )
        return result.scalar_one_or_none()

    async def get_plan_day(self, plan_id: int, day_of_week: str, user_id: int) -> PlanDay | None:
        result = await self.session.execute(
            select(PlanDay)
            .join(TrainingPlan, PlanDay.training_plan_id == TrainingPlan.id)
            .where(
                PlanDay.training_plan_id == plan_id,
                PlanDay.day_of_week == day_of_week,
                TrainingPlan.user_id == user_id,
            )
            .options(selectinload(PlanDay.workout_template))
        )
        return result.scalar_one_or_none()
