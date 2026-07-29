from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.user import User
from app.repositories.base_repository import BaseRepository


class UserRepository(BaseRepository[User]):
    def __init__(self, session: AsyncSession) -> None:
        super().__init__(User, session)

    async def get_by_firebase_uid(self, firebase_uid: str) -> User | None:
        result = await self.session.execute(select(User).where(User.firebase_uid == firebase_uid))
        return result.scalar_one_or_none()

    async def update_preferences(self, user: User, unit_preference: str) -> User:
        user.unit_preference = unit_preference
        await self.session.commit()
        await self.session.refresh(user)
        return user

    async def set_avatar_override(self, user: User, relative_path: str) -> User:
        user.avatar_override_path = relative_path
        await self.session.commit()
        await self.session.refresh(user)
        return user

    async def clear_avatar_override(self, user: User) -> User:
        user.avatar_override_path = None
        await self.session.commit()
        await self.session.refresh(user)
        return user
