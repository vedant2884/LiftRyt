from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.deps import get_db
from app.core.security import get_current_user
from app.models.user import User
from app.repositories.exercise_repository import ExerciseRepository
from app.schemas.exercise import (
    Equipment,
    ExerciseCreate,
    ExerciseDetail,
    ExerciseRead,
    ExerciseUpdate,
    MovementType,
    MuscleGroup,
    NotesUpdate,
)
from app.services import analytics_service

router = APIRouter()


@router.get("", response_model=list[ExerciseRead])
async def list_exercises(
    search: str | None = None,
    muscle: MuscleGroup | None = None,
    equipment: Equipment | None = None,
    movement_type: MovementType | None = None,
    favorites_only: bool = False,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[ExerciseRead]:
    repo = ExerciseRepository(db)
    rows = await repo.search(
        user_id=current_user.id,
        query=search,
        muscle=muscle.value if muscle else None,
        equipment=equipment.value if equipment else None,
        movement_type=movement_type.value if movement_type else None,
        favorites_only=favorites_only,
    )
    return [ExerciseRead.from_model(exercise, is_favorite) for exercise, is_favorite in rows]


@router.get("/recent", response_model=list[ExerciseRead])
async def recent_exercises(
    limit: int = 10,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[ExerciseRead]:
    repo = ExerciseRepository(db)
    rows = await repo.recent_for_user(current_user.id, limit=limit)
    return [ExerciseRead.from_model(exercise, is_favorite) for exercise, is_favorite in rows]


@router.post("", response_model=ExerciseRead, status_code=status.HTTP_201_CREATED)
async def create_exercise(
    payload: ExerciseCreate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> ExerciseRead:
    repo = ExerciseRepository(db)
    try:
        exercise = await repo.create_custom(current_user.id, payload)
    except IntegrityError as exc:
        raise HTTPException(
            status.HTTP_409_CONFLICT, "You already have a custom exercise with this name"
        ) from exc
    return ExerciseRead.from_model(exercise, is_favorite=False)


@router.get("/{exercise_id}", response_model=ExerciseDetail)
async def get_exercise(
    exercise_id: int,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> ExerciseDetail:
    repo = ExerciseRepository(db)
    row = await repo.get_detail(exercise_id, current_user.id)
    if row is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Exercise not found")
    exercise, is_favorite = row
    stats = await analytics_service.exercise_stats(db, current_user.id, exercise_id)
    intelligence = await analytics_service.build_exercise_intelligence(
        db, current_user.id, exercise_id
    )
    notes = await repo.get_note(current_user.id, exercise_id)
    return ExerciseDetail(
        **ExerciseRead.from_model(exercise, is_favorite).model_dump(),
        stats=stats,
        notes=notes,
        intelligence=intelligence,
    )


@router.patch("/{exercise_id}", response_model=ExerciseRead)
async def update_exercise(
    exercise_id: int,
    payload: ExerciseUpdate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> ExerciseRead:
    repo = ExerciseRepository(db)
    exercise = await repo.get_owned(exercise_id, current_user.id)
    if exercise is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Exercise not found")
    try:
        exercise = await repo.update_custom(exercise, payload)
    except IntegrityError as exc:
        raise HTTPException(
            status.HTTP_409_CONFLICT, "You already have a custom exercise with this name"
        ) from exc
    is_favorite = await repo.is_favorite(current_user.id, exercise_id)
    return ExerciseRead.from_model(exercise, is_favorite)


@router.delete("/{exercise_id}", status_code=status.HTTP_204_NO_CONTENT)
async def archive_exercise(
    exercise_id: int,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> None:
    repo = ExerciseRepository(db)
    exercise = await repo.get_owned(exercise_id, current_user.id)
    if exercise is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Exercise not found")
    await repo.archive(exercise)


@router.post("/{exercise_id}/favorite", status_code=status.HTTP_204_NO_CONTENT)
async def favorite_exercise(
    exercise_id: int,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> None:
    repo = ExerciseRepository(db)
    if await repo.get_detail(exercise_id, current_user.id) is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Exercise not found")
    await repo.add_favorite(current_user.id, exercise_id)


@router.delete("/{exercise_id}/favorite", status_code=status.HTTP_204_NO_CONTENT)
async def unfavorite_exercise(
    exercise_id: int,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> None:
    repo = ExerciseRepository(db)
    await repo.remove_favorite(current_user.id, exercise_id)


@router.patch("/{exercise_id}/notes", response_model=NotesUpdate)
async def update_exercise_notes(
    exercise_id: int,
    payload: NotesUpdate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> NotesUpdate:
    """Works for any exercise visible to the user, global or custom — a
    note is a personal annotation independent of who owns the underlying
    exercise, exactly like favoriting.
    """
    repo = ExerciseRepository(db)
    if await repo.get_detail(exercise_id, current_user.id) is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Exercise not found")
    saved = await repo.set_note(current_user.id, exercise_id, payload.notes)
    return NotesUpdate(notes=saved)
