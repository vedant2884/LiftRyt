from __future__ import annotations

from datetime import datetime
from enum import Enum
from typing import TYPE_CHECKING

from pydantic import BaseModel, Field

if TYPE_CHECKING:
    from app.models.plan_day import PlanDay
    from app.models.training_plan import TrainingPlan
    from app.models.workout_template import WorkoutTemplate


class DayOfWeek(str, Enum):
    monday = "monday"
    tuesday = "tuesday"
    wednesday = "wednesday"
    thursday = "thursday"
    friday = "friday"
    saturday = "saturday"
    sunday = "sunday"


class TemplateExerciseCreate(BaseModel):
    exercise_id: int


class WorkoutTemplateCreate(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    exercises: list[TemplateExerciseCreate] = Field(default_factory=list)


class TemplateExerciseRead(BaseModel):
    exercise_id: int
    exercise_name: str
    primary_muscle: str
    order_index: int


class WorkoutTemplateRead(BaseModel):
    id: int
    name: str
    order_index: int
    exercises: list[TemplateExerciseRead]

    @classmethod
    def from_model(cls, template: WorkoutTemplate) -> WorkoutTemplateRead:
        return cls(
            id=template.id,
            name=template.name,
            order_index=template.order_index,
            exercises=[
                TemplateExerciseRead(
                    exercise_id=te.exercise_id,
                    exercise_name=te.exercise.name,
                    primary_muscle=te.exercise.primary_muscle,
                    order_index=te.order_index,
                )
                for te in template.exercises
            ],
        )


class WorkoutTemplateSummary(BaseModel):
    """The lightweight shape embedded in a `PlanDayRead` — a day only needs
    to know *which* template, not its full exercise list again (that's
    already in `TrainingPlanRead.templates`).
    """

    id: int
    name: str
    exercise_count: int

    @classmethod
    def from_model(cls, template: WorkoutTemplate) -> WorkoutTemplateSummary:
        return cls(id=template.id, name=template.name, exercise_count=len(template.exercises))


class PlanDayRead(BaseModel):
    day_of_week: DayOfWeek
    workout_template: WorkoutTemplateSummary | None

    @classmethod
    def from_model(cls, day: PlanDay) -> PlanDayRead:
        return cls(
            day_of_week=DayOfWeek(day.day_of_week),
            workout_template=(
                WorkoutTemplateSummary.from_model(day.workout_template)
                if day.workout_template is not None
                else None
            ),
        )


class TrainingPlanCreate(BaseModel):
    name: str = Field(min_length=1, max_length=120)


class TrainingPlanUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=1, max_length=120)
    is_active: bool | None = None


class TrainingPlanRead(BaseModel):
    id: int
    name: str
    is_active: bool
    created_at: datetime
    days: list[PlanDayRead]
    templates: list[WorkoutTemplateRead]

    @classmethod
    def from_model(cls, plan: TrainingPlan) -> TrainingPlanRead:
        return cls(
            id=plan.id,
            name=plan.name,
            is_active=plan.is_active,
            created_at=plan.created_at,
            days=[PlanDayRead.from_model(day) for day in plan.days],
            templates=[WorkoutTemplateRead.from_model(t) for t in plan.templates],
        )


class TrainingPlanSummary(BaseModel):
    id: int
    name: str
    is_active: bool

    @classmethod
    def from_model(cls, plan: TrainingPlan) -> TrainingPlanSummary:
        return cls(id=plan.id, name=plan.name, is_active=plan.is_active)


class ReorderTemplatesRequest(BaseModel):
    """Every id in `template_ids` must belong to the plan, and the plan's
    full set of template ids must appear exactly once — enforced in the
    service, not here, since it needs the plan loaded to check.
    """

    template_ids: list[int]


class SetPlanDayRequest(BaseModel):
    workout_template_id: int | None
