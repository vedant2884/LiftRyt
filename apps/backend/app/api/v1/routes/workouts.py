from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.deps import get_db
from app.core.security import get_current_user
from app.models.user import User
from app.repositories.workout_repository import WorkoutRepository
from app.schemas.workout import WorkoutCreate, WorkoutCreateResponse, WorkoutRead, WorkoutSummary
from app.services import workout_service

router = APIRouter()


@router.post("", response_model=WorkoutCreateResponse, status_code=status.HTTP_201_CREATED)
async def create_workout(
    payload: WorkoutCreate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> WorkoutCreateResponse:
    try:
        workout, summary = await workout_service.create_workout(db, current_user.id, payload)
    except ValueError as exc:
        raise HTTPException(status.HTTP_400_BAD_REQUEST, str(exc)) from exc
    return WorkoutCreateResponse(
        workout=WorkoutRead.from_model(workout), completion_summary=summary
    )


@router.get("", response_model=list[WorkoutSummary])
async def list_workouts(
    limit: int = 20,
    offset: int = 0,
    name: str | None = None,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[WorkoutSummary]:
    repo = WorkoutRepository(db)
    workouts = await repo.list_recent(current_user.id, limit=limit, offset=offset, name=name)
    return [workout_service.to_summary(workout) for workout in workouts]


@router.get("/latest", response_model=WorkoutRead)
async def get_latest_workout_by_name(
    name: str,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> WorkoutRead:
    repo = WorkoutRepository(db)
    workout = await repo.get_latest_by_name(current_user.id, name)
    if workout is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "No previous workout with that name")
    return WorkoutRead.from_model(workout)


@router.get("/{workout_id}", response_model=WorkoutRead)
async def get_workout(
    workout_id: int,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> WorkoutRead:
    repo = WorkoutRepository(db)
    workout = await repo.get_detail(workout_id, current_user.id)
    if workout is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Workout not found")
    return WorkoutRead.from_model(workout)


@router.patch("/{workout_id}", response_model=WorkoutRead)
async def update_workout(
    workout_id: int,
    payload: WorkoutCreate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> WorkoutRead:
    try:
        workout = await workout_service.update_workout(db, current_user.id, workout_id, payload)
    except ValueError as exc:
        raise HTTPException(status.HTTP_400_BAD_REQUEST, str(exc)) from exc
    if workout is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Workout not found")
    return WorkoutRead.from_model(workout)


@router.delete("/{workout_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_workout(
    workout_id: int,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> None:
    repo = WorkoutRepository(db)
    workout = await repo.get_detail(workout_id, current_user.id)
    if workout is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Workout not found")
    await repo.delete_workout(workout)
