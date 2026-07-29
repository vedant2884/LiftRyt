from fastapi import APIRouter

from app.api.v1.routes.auth import router as auth_router
from app.api.v1.routes.dashboard import router as dashboard_router
from app.api.v1.routes.exercises import router as exercises_router
from app.api.v1.routes.insights import router as insights_router
from app.api.v1.routes.training_plans import router as training_plans_router
from app.api.v1.routes.users import router as users_router
from app.api.v1.routes.weight import router as weight_router
from app.api.v1.routes.workouts import router as workouts_router

api_router = APIRouter()

api_router.include_router(auth_router, prefix="/auth", tags=["auth"])
api_router.include_router(dashboard_router, prefix="/dashboard", tags=["dashboard"])
api_router.include_router(weight_router, prefix="/weight-entries", tags=["weight"])
api_router.include_router(exercises_router, prefix="/exercises", tags=["exercises"])
api_router.include_router(workouts_router, prefix="/workouts", tags=["workouts"])
api_router.include_router(insights_router, prefix="/insights", tags=["insights"])
api_router.include_router(users_router, prefix="/users", tags=["users"])
api_router.include_router(training_plans_router, prefix="/training-plans", tags=["training-plans"])
