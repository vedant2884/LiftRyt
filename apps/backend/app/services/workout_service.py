from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.workout import Workout
from app.models.workout_exercise import WorkoutExercise
from app.models.workout_set import WorkoutSet
from app.repositories.workout_repository import WorkoutRepository
from app.schemas.workout import (
    PersonalRecord,
    WorkoutCompletionSummary,
    WorkoutCreate,
    WorkoutSummary,
)
from app.services.exercise_validation import validate_exercise_ids


def estimate_one_rm(weight_kg: float, reps: int) -> float:
    """Epley formula. `reps == 1` reduces to `weight_kg`, the correct edge
    case for a true one-rep max.
    """
    return weight_kg * (1 + reps / 30.0)


def _total_volume(workout: Workout) -> float:
    return sum(s.weight_kg * s.reps for we in workout.exercises for s in we.sets)


def to_summary(workout: Workout) -> WorkoutSummary:
    sets = [s for we in workout.exercises for s in we.sets]
    return WorkoutSummary(
        id=workout.id,
        name=workout.name,
        started_at=workout.performed_at,
        completed_at=workout.completed_at,
        exercise_count=len(workout.exercises),
        set_count=len(sets),
        volume_kg=round(sum(s.weight_kg * s.reps for s in sets), 1),
    )


def _build_exercise_rows(payload: WorkoutCreate) -> list[WorkoutExercise]:
    rows = []
    for index, entry in enumerate(payload.exercises):
        we = WorkoutExercise(exercise_id=entry.exercise_id, order_index=index)
        for set_number, set_payload in enumerate(entry.sets, start=1):
            we.sets.append(
                WorkoutSet(
                    set_number=set_number, weight_kg=set_payload.weight_kg, reps=set_payload.reps
                )
            )
        rows.append(we)
    return rows


async def create_workout(
    session: AsyncSession, user_id: int, payload: WorkoutCreate
) -> tuple[Workout, WorkoutCompletionSummary | None]:
    await validate_exercise_ids(session, {e.exercise_id for e in payload.exercises})

    workout = Workout(
        user_id=user_id,
        name=payload.name,
        performed_at=payload.started_at,
        completed_at=payload.completed_at,
        notes=payload.notes,
        exercises=_build_exercise_rows(payload),
    )
    session.add(workout)
    await session.commit()

    workout_repo = WorkoutRepository(session)
    workout = await workout_repo.get_detail(workout.id, user_id)

    summary = None
    if workout.completed_at is not None:
        summary = await _build_completion_summary(session, user_id, workout)

    return workout, summary


async def update_workout(
    session: AsyncSession, user_id: int, workout_id: int, payload: WorkoutCreate
) -> Workout | None:
    await validate_exercise_ids(session, {e.exercise_id for e in payload.exercises})

    workout_repo = WorkoutRepository(session)
    workout = await workout_repo.get_detail(workout_id, user_id)
    if workout is None:
        return None

    workout.name = payload.name
    workout.performed_at = payload.started_at
    workout.completed_at = payload.completed_at
    workout.notes = payload.notes
    workout.exercises.clear()
    workout.exercises.extend(_build_exercise_rows(payload))
    await session.commit()

    return await workout_repo.get_detail(workout_id, user_id)


async def best_one_rm_before(
    session: AsyncSession, user_id: int, exercise_id: int, exclude_workout_id: int
) -> float | None:
    """The highest estimated 1RM this user has ever hit on `exercise_id`,
    across all *other* completed workouts.
    """
    result = await session.execute(
        select(WorkoutSet.weight_kg, WorkoutSet.reps)
        .join(WorkoutExercise, WorkoutSet.workout_exercise_id == WorkoutExercise.id)
        .join(Workout, WorkoutExercise.workout_id == Workout.id)
        .where(
            Workout.user_id == user_id,
            Workout.completed_at.is_not(None),
            Workout.id != exclude_workout_id,
            WorkoutExercise.exercise_id == exercise_id,
        )
    )
    rows = result.all()
    if not rows:
        return None
    return max(estimate_one_rm(weight_kg, reps) for weight_kg, reps in rows)


async def _build_completion_summary(
    session: AsyncSession, user_id: int, workout: Workout
) -> WorkoutCompletionSummary:
    total_sets = sum(len(we.sets) for we in workout.exercises)
    total_volume = _total_volume(workout)
    duration_seconds = int((workout.completed_at - workout.performed_at).total_seconds())

    workout_repo = WorkoutRepository(session)
    previous = await workout_repo.get_latest_by_name(user_id, workout.name, exclude_id=workout.id)
    volume_delta = _total_volume(previous) if previous is not None else None
    if volume_delta is not None:
        volume_delta = round(total_volume - volume_delta, 1)

    records: list[PersonalRecord] = []
    for we in workout.exercises:
        if not we.sets:
            continue
        best_set = max(we.sets, key=lambda s: estimate_one_rm(s.weight_kg, s.reps))
        best_one_rm = estimate_one_rm(best_set.weight_kg, best_set.reps)
        previous_best = await best_one_rm_before(session, user_id, we.exercise_id, workout.id)
        if previous_best is None or best_one_rm > previous_best:
            records.append(
                PersonalRecord(
                    exercise_name=we.exercise.name,
                    weight_kg=best_set.weight_kg,
                    reps=best_set.reps,
                    estimated_one_rm_kg=round(best_one_rm, 1),
                    previous_best_kg=round(previous_best, 1) if previous_best is not None else None,
                )
            )

    return WorkoutCompletionSummary(
        duration_seconds=duration_seconds,
        total_exercises=len(workout.exercises),
        total_sets=total_sets,
        total_volume_kg=round(total_volume, 1),
        volume_delta_vs_last_kg=volume_delta,
        personal_records=records,
    )
