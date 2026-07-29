from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.deps import get_db
from app.core.security import get_current_user
from app.models.user import User
from app.repositories.weight_entry_repository import WeightEntryRepository
from app.schemas.weight_entry import (
    WeightEntryCreate,
    WeightEntryRead,
    WeightGoalRead,
    WeightGoalUpdate,
    WeightSummary,
)
from app.services import weight_service

router = APIRouter()


@router.get("", response_model=WeightSummary)
async def get_weight_summary(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> WeightSummary:
    return await weight_service.build_weight_summary(db, current_user.id)


@router.post("", response_model=WeightEntryRead, status_code=status.HTTP_201_CREATED)
async def create_weight_entry(
    payload: WeightEntryCreate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> WeightEntryRead:
    repo = WeightEntryRepository(db)
    entry = await repo.create_entry(current_user.id, payload.weight_kg, payload.logged_at)
    return WeightEntryRead.model_validate(entry)


@router.patch("/goal", response_model=WeightGoalRead)
async def update_weight_goal(
    payload: WeightGoalUpdate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> WeightGoalRead:
    repo = WeightEntryRepository(db)
    goal = await repo.set_goal(current_user.id, payload.goal_weight_kg)
    return WeightGoalRead(goal_weight_kg=goal.goal_weight_kg if goal else None)


@router.patch("/{entry_id}", response_model=WeightEntryRead)
async def update_weight_entry(
    entry_id: int,
    payload: WeightEntryCreate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> WeightEntryRead:
    repo = WeightEntryRepository(db)
    entry = await repo.get_owned(entry_id, current_user.id)
    if entry is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Weight entry not found")
    entry = await repo.update_entry(entry, payload.weight_kg, payload.logged_at)
    return WeightEntryRead.model_validate(entry)


@router.delete("/{entry_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_weight_entry(
    entry_id: int,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> None:
    repo = WeightEntryRepository(db)
    entry = await repo.get_owned(entry_id, current_user.id)
    if entry is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Weight entry not found")
    await repo.delete(entry)
