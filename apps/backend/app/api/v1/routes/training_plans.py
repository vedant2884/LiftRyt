from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.deps import get_db
from app.core.security import get_current_user
from app.models.user import User
from app.repositories.training_plan_repository import TrainingPlanRepository
from app.schemas.training_plan import (
    DayOfWeek,
    PlanDayRead,
    ReorderTemplatesRequest,
    SetPlanDayRequest,
    TrainingPlanCreate,
    TrainingPlanRead,
    TrainingPlanSummary,
    TrainingPlanUpdate,
    WorkoutTemplateCreate,
    WorkoutTemplateRead,
)
from app.services import training_plan_service

router = APIRouter()


@router.post("", response_model=TrainingPlanRead, status_code=status.HTTP_201_CREATED)
async def create_training_plan(
    payload: TrainingPlanCreate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> TrainingPlanRead:
    plan = await training_plan_service.create_plan(db, current_user.id, payload)
    return training_plan_service.to_read(plan)


@router.get("", response_model=list[TrainingPlanSummary])
async def list_training_plans(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[TrainingPlanSummary]:
    repo = TrainingPlanRepository(db)
    plans = await repo.list_for_user(current_user.id)
    return [TrainingPlanSummary.from_model(plan) for plan in plans]


@router.get("/{plan_id}", response_model=TrainingPlanRead)
async def get_training_plan(
    plan_id: int,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> TrainingPlanRead:
    repo = TrainingPlanRepository(db)
    plan = await repo.get_detail(plan_id, current_user.id)
    if plan is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Training plan not found")
    return training_plan_service.to_read(plan)


@router.patch("/{plan_id}", response_model=TrainingPlanRead)
async def update_training_plan(
    plan_id: int,
    payload: TrainingPlanUpdate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> TrainingPlanRead:
    plan = await training_plan_service.update_plan(db, current_user.id, plan_id, payload)
    if plan is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Training plan not found")
    return training_plan_service.to_read(plan)


@router.delete("/{plan_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_training_plan(
    plan_id: int,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> None:
    repo = TrainingPlanRepository(db)
    plan = await repo.get_detail(plan_id, current_user.id)
    if plan is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Training plan not found")
    await repo.delete(plan)


@router.post(
    "/{plan_id}/duplicate",
    response_model=TrainingPlanRead,
    status_code=status.HTTP_201_CREATED,
)
async def duplicate_training_plan(
    plan_id: int,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> TrainingPlanRead:
    clone = await training_plan_service.duplicate_plan(db, current_user.id, plan_id)
    if clone is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Training plan not found")
    return training_plan_service.to_read(clone)


@router.post(
    "/{plan_id}/templates",
    response_model=WorkoutTemplateRead,
    status_code=status.HTTP_201_CREATED,
)
async def create_workout_template(
    plan_id: int,
    payload: WorkoutTemplateCreate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> WorkoutTemplateRead:
    try:
        template = await training_plan_service.create_template(
            db, current_user.id, plan_id, payload
        )
    except ValueError as exc:
        raise HTTPException(status.HTTP_400_BAD_REQUEST, str(exc)) from exc
    if template is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Training plan not found")
    return WorkoutTemplateRead.from_model(template)


@router.patch("/{plan_id}/templates/reorder", response_model=list[WorkoutTemplateRead])
async def reorder_workout_templates(
    plan_id: int,
    payload: ReorderTemplatesRequest,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[WorkoutTemplateRead]:
    # Registered before `/{template_id}` below — FastAPI/Starlette matches
    # path patterns in registration order, and `{template_id}: int` would
    # otherwise try (and fail, 422) to parse the literal "reorder" as an id.
    try:
        templates = await training_plan_service.reorder_templates(
            db, current_user.id, plan_id, payload.template_ids
        )
    except ValueError as exc:
        raise HTTPException(status.HTTP_400_BAD_REQUEST, str(exc)) from exc
    if templates is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Training plan not found")
    return [WorkoutTemplateRead.from_model(t) for t in templates]


@router.patch("/{plan_id}/templates/{template_id}", response_model=WorkoutTemplateRead)
async def update_workout_template(
    plan_id: int,
    template_id: int,
    payload: WorkoutTemplateCreate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> WorkoutTemplateRead:
    try:
        template = await training_plan_service.update_template(
            db, current_user.id, plan_id, template_id, payload
        )
    except ValueError as exc:
        raise HTTPException(status.HTTP_400_BAD_REQUEST, str(exc)) from exc
    if template is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Workout template not found")
    return WorkoutTemplateRead.from_model(template)


@router.delete("/{plan_id}/templates/{template_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_workout_template(
    plan_id: int,
    template_id: int,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> None:
    repo = TrainingPlanRepository(db)
    template = await repo.get_template_owned(template_id, plan_id, current_user.id)
    if template is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Workout template not found")
    # Any `plan_days` row pointing at this template falls back to Rest
    # automatically (ondelete="SET NULL" — see the model's doc comment).
    await repo.delete(template)


@router.post(
    "/{plan_id}/templates/{template_id}/duplicate",
    response_model=WorkoutTemplateRead,
    status_code=status.HTTP_201_CREATED,
)
async def duplicate_workout_template(
    plan_id: int,
    template_id: int,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> WorkoutTemplateRead:
    template = await training_plan_service.duplicate_template(
        db, current_user.id, plan_id, template_id
    )
    if template is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Workout template not found")
    return WorkoutTemplateRead.from_model(template)


@router.put("/{plan_id}/days/{day_of_week}", response_model=PlanDayRead)
async def set_plan_day(
    plan_id: int,
    day_of_week: DayOfWeek,
    payload: SetPlanDayRequest,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> PlanDayRead:
    try:
        day = await training_plan_service.set_plan_day(
            db, current_user.id, plan_id, day_of_week.value, payload.workout_template_id
        )
    except ValueError as exc:
        raise HTTPException(status.HTTP_400_BAD_REQUEST, str(exc)) from exc
    if day is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Training plan not found")
    return day
