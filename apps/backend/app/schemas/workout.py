from __future__ import annotations

from datetime import datetime
from typing import TYPE_CHECKING

from pydantic import BaseModel, ConfigDict, Field

if TYPE_CHECKING:
    from app.models.workout import Workout


class SetCreate(BaseModel):
    weight_kg: float = Field(ge=0, lt=1000)
    reps: int = Field(ge=1, le=100)


class ExerciseEntryCreate(BaseModel):
    exercise_id: int
    sets: list[SetCreate] = Field(default_factory=list)


class WorkoutCreate(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    started_at: datetime
    completed_at: datetime | None = None
    notes: str | None = None
    exercises: list[ExerciseEntryCreate] = Field(default_factory=list)


class SetRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    set_number: int
    weight_kg: float
    reps: int


class ExerciseEntryRead(BaseModel):
    exercise_id: int
    exercise_name: str
    sets: list[SetRead]


class WorkoutRead(BaseModel):
    id: int
    name: str
    started_at: datetime
    completed_at: datetime | None
    notes: str | None
    exercises: list[ExerciseEntryRead]

    @classmethod
    def from_model(cls, workout: Workout) -> WorkoutRead:
        return cls(
            id=workout.id,
            name=workout.name,
            started_at=workout.performed_at,
            completed_at=workout.completed_at,
            notes=workout.notes,
            exercises=[
                ExerciseEntryRead(
                    exercise_id=we.exercise_id,
                    exercise_name=we.exercise.name,
                    sets=[SetRead.model_validate(s) for s in we.sets],
                )
                for we in workout.exercises
            ],
        )


class WorkoutSummary(BaseModel):
    id: int
    name: str
    started_at: datetime
    completed_at: datetime | None
    exercise_count: int
    set_count: int
    volume_kg: float


class PersonalRecord(BaseModel):
    exercise_name: str
    weight_kg: float
    reps: int
    estimated_one_rm_kg: float
    previous_best_kg: float | None


class WorkoutCompletionSummary(BaseModel):
    duration_seconds: int
    total_exercises: int
    total_sets: int
    total_volume_kg: float
    volume_delta_vs_last_kg: float | None
    personal_records: list[PersonalRecord]


class WorkoutCreateResponse(BaseModel):
    workout: WorkoutRead
    completion_summary: WorkoutCompletionSummary | None
