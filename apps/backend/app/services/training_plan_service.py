from sqlalchemy.ext.asyncio import AsyncSession

from app.models.plan_day import DAYS_OF_WEEK, PlanDay
from app.models.template_exercise import TemplateExercise
from app.models.training_plan import TrainingPlan
from app.models.workout_template import WorkoutTemplate
from app.repositories.training_plan_repository import TrainingPlanRepository
from app.schemas.training_plan import (
    DayOfWeek,
    PlanDayRead,
    TrainingPlanCreate,
    TrainingPlanRead,
    TrainingPlanUpdate,
    WorkoutTemplateCreate,
    WorkoutTemplateRead,
)
from app.services.exercise_validation import validate_exercise_ids


def to_read(plan: TrainingPlan) -> TrainingPlanRead:
    """Fills in every weekday with an explicit Rest entry when it has no
    `PlanDay` row yet, so the client always renders a complete 7-day grid
    without having to know that "no row" and "a row with no template" mean
    the same thing.
    """
    by_day = {day.day_of_week: PlanDayRead.from_model(day) for day in plan.days}
    days = [
        by_day.get(day, PlanDayRead(day_of_week=DayOfWeek(day), workout_template=None))
        for day in DAYS_OF_WEEK
    ]
    return TrainingPlanRead(
        id=plan.id,
        name=plan.name,
        is_active=plan.is_active,
        created_at=plan.created_at,
        days=days,
        templates=[WorkoutTemplateRead.from_model(t) for t in plan.templates],
    )


async def create_plan(
    session: AsyncSession, user_id: int, payload: TrainingPlanCreate
) -> TrainingPlan:
    plan = TrainingPlan(user_id=user_id, name=payload.name)
    session.add(plan)
    await session.commit()
    repo = TrainingPlanRepository(session)
    return await repo.get_detail(plan.id, user_id)


async def update_plan(
    session: AsyncSession, user_id: int, plan_id: int, payload: TrainingPlanUpdate
) -> TrainingPlan | None:
    repo = TrainingPlanRepository(session)
    plan = await repo.get_detail(plan_id, user_id)
    if plan is None:
        return None

    if payload.name is not None:
        plan.name = payload.name
    if payload.is_active is True and not plan.is_active:
        # Deactivate whatever was active first — the partial unique index
        # would otherwise reject having two active plans, even mid-swap.
        await repo.deactivate_all(user_id)
        plan.is_active = True
    elif payload.is_active is False:
        plan.is_active = False

    await session.commit()
    return await repo.get_detail(plan_id, user_id)


async def duplicate_plan(session: AsyncSession, user_id: int, plan_id: int) -> TrainingPlan | None:
    """Clones a plan's templates and day assignments. The clone is never
    active (a duplicate is a starting point to tweak, not an implicit
    swap), and every cloned `PlanDay` points at its own cloned template —
    never the original — by assigning the *relationship* (not an id) while
    building the clone, which SQLAlchemy resolves correctly at flush even
    though the cloned templates have no id yet in Python.
    """
    repo = TrainingPlanRepository(session)
    source = await repo.get_detail(plan_id, user_id)
    if source is None:
        return None

    clone = TrainingPlan(user_id=user_id, name=f"{source.name} Copy", is_active=False)

    template_map: dict[int, WorkoutTemplate] = {}
    for template in source.templates:
        cloned_template = WorkoutTemplate(
            name=template.name,
            order_index=template.order_index,
            exercises=[
                TemplateExercise(exercise_id=te.exercise_id, order_index=te.order_index)
                for te in template.exercises
            ],
        )
        clone.templates.append(cloned_template)
        template_map[template.id] = cloned_template

    for day in source.days:
        clone.days.append(
            PlanDay(
                day_of_week=day.day_of_week,
                workout_template=(
                    template_map[day.workout_template_id]
                    if day.workout_template_id is not None
                    else None
                ),
            )
        )

    session.add(clone)
    await session.commit()
    return await repo.get_detail(clone.id, user_id)


def _build_template_exercise_rows(
    payload: WorkoutTemplateCreate,
) -> list[TemplateExercise]:
    return [
        TemplateExercise(exercise_id=entry.exercise_id, order_index=index)
        for index, entry in enumerate(payload.exercises)
    ]


async def create_template(
    session: AsyncSession, user_id: int, plan_id: int, payload: WorkoutTemplateCreate
) -> WorkoutTemplate | None:
    repo = TrainingPlanRepository(session)
    plan = await repo.get_detail(plan_id, user_id)
    if plan is None:
        return None

    await validate_exercise_ids(session, {e.exercise_id for e in payload.exercises})

    template = WorkoutTemplate(
        training_plan_id=plan_id,
        name=payload.name,
        order_index=len(plan.templates),
        exercises=_build_template_exercise_rows(payload),
    )
    session.add(template)
    await session.commit()
    return await repo.get_template_owned(template.id, plan_id, user_id)


async def update_template(
    session: AsyncSession,
    user_id: int,
    plan_id: int,
    template_id: int,
    payload: WorkoutTemplateCreate,
) -> WorkoutTemplate | None:
    repo = TrainingPlanRepository(session)
    template = await repo.get_template_owned(template_id, plan_id, user_id)
    if template is None:
        return None

    await validate_exercise_ids(session, {e.exercise_id for e in payload.exercises})

    template.name = payload.name
    template.exercises.clear()
    template.exercises.extend(_build_template_exercise_rows(payload))
    await session.commit()
    return await repo.get_template_owned(template_id, plan_id, user_id)


async def duplicate_template(
    session: AsyncSession, user_id: int, plan_id: int, template_id: int
) -> WorkoutTemplate | None:
    repo = TrainingPlanRepository(session)
    source = await repo.get_template_owned(template_id, plan_id, user_id)
    if source is None:
        return None

    plan = await repo.get_detail(plan_id, user_id)
    copy = WorkoutTemplate(
        training_plan_id=plan_id,
        name=f"{source.name} Copy",
        order_index=len(plan.templates),
        exercises=[
            TemplateExercise(exercise_id=te.exercise_id, order_index=te.order_index)
            for te in source.exercises
        ],
    )
    session.add(copy)
    await session.commit()
    return await repo.get_template_owned(copy.id, plan_id, user_id)


async def reorder_templates(
    session: AsyncSession, user_id: int, plan_id: int, template_ids: list[int]
) -> list[WorkoutTemplate] | None:
    repo = TrainingPlanRepository(session)
    plan = await repo.get_detail(plan_id, user_id)
    if plan is None:
        return None

    existing_ids = {t.id for t in plan.templates}
    if set(template_ids) != existing_ids:
        raise ValueError("template_ids must contain exactly this plan's template ids")

    by_id = {t.id: t for t in plan.templates}
    for index, template_id in enumerate(template_ids):
        by_id[template_id].order_index = index
    await session.commit()

    # Sort the already-mutated in-memory objects directly rather than
    # re-querying: a fresh `get_detail` call hits the same session's
    # identity map for this plan, and doesn't reliably re-sort an
    # already-loaded `templates` collection by the just-changed
    # `order_index` (the same staleness class as `set_plan_day`'s fix
    # above).
    return sorted(plan.templates, key=lambda t: t.order_index)


async def set_plan_day(
    session: AsyncSession,
    user_id: int,
    plan_id: int,
    day_of_week: str,
    workout_template_id: int | None,
) -> PlanDayRead | None:
    """Returns `None` only when the plan itself doesn't exist/isn't owned
    by this user (→ 404 at the route). Clearing a day that never had a
    `PlanDay` row is a no-op — there's nothing to persist for "still Rest",
    so this returns a synthesized Rest reading instead of creating a row.
    """
    repo = TrainingPlanRepository(session)
    plan = await repo.get_detail(plan_id, user_id)
    if plan is None:
        return None

    template = None
    if workout_template_id is not None:
        template = next((t for t in plan.templates if t.id == workout_template_id), None)
        if template is None:
            raise ValueError("workout_template_id must belong to this plan")

    day = await repo.get_plan_day(plan_id, day_of_week, user_id)
    if day is None:
        if workout_template_id is None:
            return PlanDayRead(day_of_week=DayOfWeek(day_of_week), workout_template=None)
        day = PlanDay(training_plan_id=plan_id, day_of_week=day_of_week)
        session.add(day)

    # Assigning the *relationship* (not the raw `workout_template_id`
    # column) keeps `day.workout_template` correct in memory immediately —
    # setting only the FK column left the previously-loaded relationship
    # stale under this session's `expire_on_commit=False`, so a re-fetch
    # in the same request kept showing the old template even after
    # clearing a day back to Rest.
    day.workout_template = template
    await session.commit()
    return PlanDayRead.from_model(day)
