from datetime import date, datetime

from pydantic import BaseModel, ConfigDict, Field


class WeightEntryCreate(BaseModel):
    weight_kg: float = Field(gt=0, lt=500)
    logged_at: date


class WeightEntryRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    weight_kg: float
    logged_at: date
    created_at: datetime


class WeightTrendPoint(BaseModel):
    date: date
    weight_kg: float


class WeightSummary(BaseModel):
    entries: list[WeightEntryRead]
    trend: list[WeightTrendPoint]
    current_weight_kg: float | None
    starting_weight_kg: float | None
    change_kg: float | None
    goal_weight_kg: float | None
    remaining_to_goal_kg: float | None


class WeightGoalUpdate(BaseModel):
    goal_weight_kg: float | None = Field(default=None, gt=0, lt=500)


class WeightGoalRead(BaseModel):
    goal_weight_kg: float | None
