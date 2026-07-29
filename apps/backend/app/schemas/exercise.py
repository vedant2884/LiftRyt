from __future__ import annotations

from datetime import datetime
from enum import Enum
from typing import TYPE_CHECKING

from pydantic import BaseModel, Field

from app.schemas.analytics import InsightItem

if TYPE_CHECKING:
    from app.models.exercise import Exercise


class MuscleGroup(str, Enum):
    chest = "Chest"
    back = "Back"
    shoulders = "Shoulders"
    legs = "Legs"
    biceps = "Biceps"
    triceps = "Triceps"
    core = "Core"


class Equipment(str, Enum):
    barbell = "Barbell"
    dumbbell = "Dumbbell"
    machine = "Machine"
    cable = "Cable"
    bodyweight = "Bodyweight"


class MovementType(str, Enum):
    compound = "Compound"
    isolation = "Isolation"


class ExerciseCreate(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    primary_muscle: MuscleGroup
    equipment: Equipment
    movement_type: MovementType


class ExerciseUpdate(ExerciseCreate):
    """Same shape as create — full-replace on edit, matching the
    `WorkoutCreate` update convention elsewhere in this API.
    """


class NotesUpdate(BaseModel):
    notes: str | None = Field(default=None, max_length=2000)


class ExerciseRead(BaseModel):
    id: int
    name: str
    primary_muscle: str
    equipment: str
    movement_type: str
    is_custom: bool
    is_favorite: bool

    @classmethod
    def from_model(cls, exercise: Exercise, is_favorite: bool) -> ExerciseRead:
        return cls(
            id=exercise.id,
            name=exercise.name,
            primary_muscle=exercise.primary_muscle,
            equipment=exercise.equipment,
            movement_type=exercise.movement_type,
            is_custom=exercise.owner_user_id is not None,
            is_favorite=is_favorite,
        )


class PersonalBest(BaseModel):
    weight_kg: float
    reps: int
    estimated_one_rm_kg: float


class ExerciseStats(BaseModel):
    times_performed: int
    last_performed_at: datetime | None
    personal_best: PersonalBest | None


class ProgressPoint(BaseModel):
    """One completed session's performance on this exercise — the atomic
    unit of the progress timeline, the movers calculation, and the
    strength-change/plateau insight rules. See `analytics_service.
    session_timeseries_for_exercise`.
    """

    performed_at: datetime
    workout_id: int
    best_weight_kg: float
    best_reps: int
    estimated_one_rm_kg: float
    session_volume_kg: float


class ExerciseIntelligence(BaseModel):
    """`None` on `ExerciseDetail` until the exercise has been performed at
    least once — every field here is meaningless without history.
    """

    lifetime_volume_kg: float
    average_weight_kg: float
    average_reps: float
    average_sets_per_session: float
    training_frequency_per_week: float
    first_performed_at: datetime
    progress_timeline: list[ProgressPoint]
    insights: list[InsightItem]


class ExerciseDetail(ExerciseRead):
    stats: ExerciseStats
    notes: str | None
    intelligence: ExerciseIntelligence | None
