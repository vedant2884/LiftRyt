from datetime import date, datetime

from pydantic import BaseModel, ConfigDict


class TodayWorkout(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    name: str
    performed_at: datetime


class RecentPr(BaseModel):
    """`None` until a user has logged any workout with a set that beat their
    prior best on that exercise (see `dashboard_service._find_recent_pr`) —
    an honest empty state for a new user, not a permanent stub.
    """

    exercise_name: str
    weight_kg: float
    reps: int
    estimated_one_rm_kg: float
    achieved_at: date


class WeeklyProgressDay(BaseModel):
    date: date
    completed: bool


class DashboardResponse(BaseModel):
    today_workout: TodayWorkout | None
    streak_days: int
    current_weight_kg: float | None
    current_weight_logged_at: date | None
    recent_pr: RecentPr | None
    weekly_progress: list[WeeklyProgressDay]
