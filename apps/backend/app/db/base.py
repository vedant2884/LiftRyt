"""Single import point for Alembic autogenerate.

Every ORM model must be imported here (even though unused directly) so that
`Base.metadata` is fully populated when Alembic compares it against the
database. Future phases add one import per model module below.
"""

from app.db.base_class import Base  # noqa: F401
from app.models.exercise import Exercise  # noqa: F401
from app.models.exercise_favorite import ExerciseFavorite  # noqa: F401
from app.models.exercise_note import ExerciseNote  # noqa: F401
from app.models.plan_day import PlanDay  # noqa: F401
from app.models.template_exercise import TemplateExercise  # noqa: F401
from app.models.training_plan import TrainingPlan  # noqa: F401
from app.models.user import User  # noqa: F401
from app.models.weight_entry import WeightEntry  # noqa: F401
from app.models.weight_goal import WeightGoal  # noqa: F401
from app.models.workout import Workout  # noqa: F401
from app.models.workout_exercise import WorkoutExercise  # noqa: F401
from app.models.workout_set import WorkoutSet  # noqa: F401
from app.models.workout_template import WorkoutTemplate  # noqa: F401
