from unittest.mock import patch

import pytest
from httpx import ASGITransport, AsyncClient
from sqlalchemy import event
from sqlalchemy.ext.asyncio import async_sessionmaker, create_async_engine

from app.api.deps import get_db
from app.core import security
from app.db.base import Base
from app.main import app

AUTH_HEADERS = {"Authorization": "Bearer faketoken"}
FAKE_DECODED_TOKEN = {
    "uid": "firebase-uid-123",
    "email": "athlete@example.com",
    "name": "Test Athlete",
    "picture": None,
}


@pytest.fixture
async def db_session():
    """A fresh in-memory SQLite database per test — real SQL, real
    constraints, zero external services required to run `pytest`.
    """
    engine = create_async_engine("sqlite+aiosqlite:///:memory:")

    @event.listens_for(engine.sync_engine, "connect")
    def _enable_sqlite_foreign_keys(dbapi_connection, _connection_record):
        # SQLite ignores every `ondelete="CASCADE"` FK unless this pragma is
        # set per-connection — without it, cascade-delete behavior (e.g.
        # deleting a User and expecting their workouts/weight entries to go
        # with them) would silently pass in tests while working by luck
        # only because Postgres enforces FKs by default.
        dbapi_connection.execute("PRAGMA foreign_keys=ON")

    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)

    session_maker = async_sessionmaker(bind=engine, expire_on_commit=False)

    async def override_get_db():
        async with session_maker() as session:
            yield session

    app.dependency_overrides[get_db] = override_get_db
    yield session_maker
    app.dependency_overrides.clear()
    await engine.dispose()


@pytest.fixture
async def client(db_session):
    transport = ASGITransport(app=app)
    async with AsyncClient(transport=transport, base_url="http://test") as async_client:
        yield async_client


@pytest.fixture
async def authed(client):
    """A `client` with Firebase token verification mocked out for the whole
    test — every request through it authenticates as the same fake user.
    Tests that need the persisted user's id should `GET /api/v1/auth/me`
    first to trigger creation and read back its `id`.
    """
    with (
        patch.object(security, "_get_firebase_app", return_value=object()),
        patch.object(security.firebase_auth, "verify_id_token", return_value=FAKE_DECODED_TOKEN),
    ):
        yield client
