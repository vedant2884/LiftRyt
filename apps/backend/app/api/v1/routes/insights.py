from fastapi import APIRouter, Depends
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.deps import get_db
from app.core.security import get_current_user
from app.models.user import User
from app.schemas.analytics import InsightsSummary
from app.services import analytics_service

router = APIRouter()


@router.get("", response_model=InsightsSummary)
async def get_insights(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> InsightsSummary:
    return await analytics_service.build_insights_summary(db, current_user.id)
