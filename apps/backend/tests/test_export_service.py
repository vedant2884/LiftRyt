from datetime import date, datetime

from app.models.exercise import Exercise
from app.models.exercise_note import ExerciseNote
from app.models.user import User
from app.models.weight_entry import WeightEntry
from app.models.weight_goal import WeightGoal
from app.models.workout import Workout
from app.models.workout_exercise import WorkoutExercise
from app.models.workout_set import WorkoutSet
from app.services import export_service


async def _seed_user(db_session) -> User:
    async with db_session() as session:
        user = User(firebase_uid="export-test-uid", email="export@example.com")
        session.add(user)
        await session.commit()
        await session.refresh(user)
        return user


class TestBuildUserExport:
    async def test_includes_a_full_workout_with_exercises_and_sets(self, db_session):
        user = await _seed_user(db_session)
        async with db_session() as session:
            exercise = Exercise(
                name="Bench Press",
                primary_muscle="Chest",
                equipment="Barbell",
                movement_type="Compound",
            )
            session.add(exercise)
            await session.flush()

            workout = Workout(
                user_id=user.id,
                name="Push Day",
                performed_at=datetime(2026, 7, 1, 9, 0),
                completed_at=datetime(2026, 7, 1, 10, 0),
                notes="Felt strong",
            )
            we = WorkoutExercise(exercise_id=exercise.id, order_index=0)
            we.sets.extend(
                [
                    WorkoutSet(set_number=1, weight_kg=80.0, reps=5),
                    WorkoutSet(set_number=2, weight_kg=82.5, reps=5),
                ]
            )
            workout.exercises.append(we)
            session.add(workout)
            await session.commit()

        async with db_session() as session:
            refreshed_user = await session.get(User, user.id)
            export = await export_service.build_user_export(session, refreshed_user)

        assert len(export["workouts"]) == 1
        workout_export = export["workouts"][0]
        assert workout_export["name"] == "Push Day"
        assert workout_export["notes"] == "Felt strong"
        assert workout_export["completed_at"] is not None
        assert len(workout_export["exercises"]) == 1
        exercise_export = workout_export["exercises"][0]
        assert exercise_export["exercise_name"] == "Bench Press"
        assert exercise_export["sets"] == [
            {"set_number": 1, "weight_kg": 80.0, "reps": 5},
            {"set_number": 2, "weight_kg": 82.5, "reps": 5},
        ]

    async def test_includes_custom_exercises_and_notes(self, db_session):
        user = await _seed_user(db_session)
        async with db_session() as session:
            custom = Exercise(
                name="Cable Pull-Through",
                primary_muscle="Legs",
                equipment="Cable",
                movement_type="Isolation",
                owner_user_id=user.id,
                is_archived=True,
            )
            session.add(custom)
            await session.flush()
            session.add(
                ExerciseNote(user_id=user.id, exercise_id=custom.id, notes="Keep back flat")
            )
            await session.commit()

        async with db_session() as session:
            refreshed_user = await session.get(User, user.id)
            export = await export_service.build_user_export(session, refreshed_user)

        assert export["custom_exercises"] == [
            {
                "name": "Cable Pull-Through",
                "primary_muscle": "Legs",
                "equipment": "Cable",
                "movement_type": "Isolation",
                "archived": True,
            }
        ]
        assert export["exercise_notes"] == [
            {"exercise_name": "Cable Pull-Through", "notes": "Keep back flat"}
        ]

    async def test_includes_weight_entries_and_goal(self, db_session):
        user = await _seed_user(db_session)
        async with db_session() as session:
            session.add(WeightEntry(user_id=user.id, weight_kg=82.0, logged_at=date(2026, 7, 1)))
            session.add(WeightGoal(user_id=user.id, goal_weight_kg=78.0))
            await session.commit()

        async with db_session() as session:
            refreshed_user = await session.get(User, user.id)
            export = await export_service.build_user_export(session, refreshed_user)

        assert export["weight_entries"] == [{"weight_kg": 82.0, "logged_at": "2026-07-01"}]
        assert export["weight_goal_kg"] == 78.0

    async def test_empty_account_exports_empty_lists_and_null_goal(self, db_session):
        user = await _seed_user(db_session)

        async with db_session() as session:
            refreshed_user = await session.get(User, user.id)
            export = await export_service.build_user_export(session, refreshed_user)

        assert export["workouts"] == []
        assert export["weight_entries"] == []
        assert export["weight_goal_kg"] is None
        assert export["custom_exercises"] == []
        assert export["exercise_notes"] == []
        assert export["profile"]["email"] == "export@example.com"
