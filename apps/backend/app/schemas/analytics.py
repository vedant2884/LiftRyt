from datetime import date, datetime

from pydantic import BaseModel


class InsightItem(BaseModel):
    """One sentence of the narrative — the "story," not a chart. `type`
    drives the UI's dot color only; the message itself is always plain,
    descriptive language, never a chart-less claim with no number behind
    it.
    """

    type: str  # "positive" | "warning" | "neutral"
    message: str


class WeeklySessionPoint(BaseModel):
    week_start: date
    session_count: int


class WeeklyVolumePoint(BaseModel):
    week_start: date
    volume_kg: float


class ConsistencySummary(BaseModel):
    weekly_sessions: list[WeeklySessionPoint]
    current_streak_days: int
    last_4_weeks_sessions: int
    prior_4_weeks_sessions: int
    delta_pct: float | None


class VolumeSummary(BaseModel):
    weekly_volume_kg: list[WeeklyVolumePoint]
    last_4_weeks_volume_kg: float
    prior_4_weeks_volume_kg: float
    delta_pct: float | None


class MuscleBalanceEntry(BaseModel):
    muscle: str
    volume_kg: float
    session_count: int
    share_pct: float


class MoverExercise(BaseModel):
    exercise_id: int
    exercise_name: str
    change_pct: float
    current_one_rm_kg: float


class PlateauedExercise(BaseModel):
    exercise_id: int
    exercise_name: str
    weeks_plateaued: int


class Movers(BaseModel):
    improving: list[MoverExercise]
    plateaued: list[PlateauedExercise]


class RecentPr(BaseModel):
    exercise_id: int
    exercise_name: str
    achieved_at: datetime
    estimated_one_rm_kg: float
    weight_kg: float
    reps: int


class InsightsSummary(BaseModel):
    """`GET /api/v1/insights`'s full response. When `has_enough_data` is
    `False`, every other field is empty/`None` and the mobile app shows a
    single honest empty state rather than rendering charts built from one
    or two points.
    """

    has_enough_data: bool
    story: list[InsightItem]
    consistency: ConsistencySummary | None
    volume: VolumeSummary | None
    muscle_balance: list[MuscleBalanceEntry]
    muscle_balance_insight: str | None
    movers: Movers
    recent_prs: list[RecentPr]
