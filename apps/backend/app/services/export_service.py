"""Assembles a user's full data export — the "download your data" feature.
A plain nested `dict`, not a Pydantic response model: the shape mirrors
the ORM graph closely enough that a schema would just restate it, and this
is a write-once, read-by-humans JSON file rather than an API contract
another client depends on.
"""

from datetime import UTC, datetime
from typing import Any

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.models.exercise import Exercise
from app.models.exercise_note import ExerciseNote
from app.models.user import User
from app.models.weight_entry import WeightEntry
from app.models.weight_goal import WeightGoal
from app.models.workout import Workout
from app.models.workout_exercise import WorkoutExercise


async def build_user_export(session: AsyncSession, user: User) -> dict[str, Any]:
    workouts = await _export_workouts(session, user.id)
    weight_entries = await _export_weight_entries(session, user.id)
    goal = await session.get(WeightGoal, user.id)
    custom_exercises = await _export_custom_exercises(session, user.id)
    notes = await _export_notes(session, user.id)

    return {
        "exported_at": datetime.now(UTC).isoformat(),
        "profile": {
            "email": user.email,
            "display_name": user.display_name,
            "unit_preference": user.unit_preference,
            "member_since": user.created_at.isoformat(),
        },
        "workouts": workouts,
        "weight_entries": weight_entries,
        "weight_goal_kg": goal.goal_weight_kg if goal else None,
        "custom_exercises": custom_exercises,
        "exercise_notes": notes,
    }


async def _export_workouts(session: AsyncSession, user_id: int) -> list[dict[str, Any]]:
    result = await session.execute(
        select(Workout)
        .where(Workout.user_id == user_id)
        .options(selectinload(Workout.exercises).selectinload(WorkoutExercise.exercise))
        .options(selectinload(Workout.exercises).selectinload(WorkoutExercise.sets))
        .order_by(Workout.performed_at)
    )
    workouts = result.scalars().unique().all()

    return [
        {
            "name": workout.name,
            "performed_at": workout.performed_at.isoformat(),
            "completed_at": workout.completed_at.isoformat() if workout.completed_at else None,
            "notes": workout.notes,
            "exercises": [
                {
                    "exercise_name": we.exercise.name,
                    "sets": [
                        {
                            "set_number": s.set_number,
                            "weight_kg": s.weight_kg,
                            "reps": s.reps,
                        }
                        for s in we.sets
                    ],
                }
                for we in workout.exercises
            ],
        }
        for workout in workouts
    ]


async def _export_weight_entries(session: AsyncSession, user_id: int) -> list[dict[str, Any]]:
    result = await session.execute(
        select(WeightEntry).where(WeightEntry.user_id == user_id).order_by(WeightEntry.logged_at)
    )
    return [
        {"weight_kg": entry.weight_kg, "logged_at": entry.logged_at.isoformat()}
        for entry in result.scalars()
    ]


async def _export_custom_exercises(session: AsyncSession, user_id: int) -> list[dict[str, Any]]:
    result = await session.execute(
        select(Exercise).where(Exercise.owner_user_id == user_id).order_by(Exercise.name)
    )
    return [
        {
            "name": exercise.name,
            "primary_muscle": exercise.primary_muscle,
            "equipment": exercise.equipment,
            "movement_type": exercise.movement_type,
            "archived": exercise.is_archived,
        }
        for exercise in result.scalars()
    ]


async def _export_notes(session: AsyncSession, user_id: int) -> list[dict[str, Any]]:
    result = await session.execute(
        select(ExerciseNote, Exercise.name)
        .join(Exercise, Exercise.id == ExerciseNote.exercise_id)
        .where(ExerciseNote.user_id == user_id)
    )
    return [
        {"exercise_name": exercise_name, "notes": note.notes}
        for note, exercise_name in result.all()
    ]
