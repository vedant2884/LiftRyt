from fastapi import APIRouter, Depends

from app.core.security import get_current_user
from app.models.user import User
from app.schemas.user import UserRead, to_user_read

router = APIRouter()


@router.get("/me", response_model=UserRead)
async def read_current_user(current_user: User = Depends(get_current_user)) -> UserRead:
    """Returns the authenticated user's profile, auto-creating (and keeping
    it in sync with the Google identity) on every call — see
    `get_current_user`. This is the single endpoint that implements
    "Automatic profile creation" from the mobile side: it's called right
    after Google Sign-In succeeds.
    """
    return to_user_read(current_user)
