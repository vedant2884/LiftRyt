import logging
import os
from collections.abc import AsyncGenerator
from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles

from app.api.health import router as health_router
from app.api.v1 import api_router
from app.core.config import settings
from app.core.logging import configure_logging
from app.db.session import engine

configure_logging(getattr(logging, settings.log_level.upper(), logging.INFO))
logger = logging.getLogger("app")


@asynccontextmanager
async def lifespan(app: FastAPI) -> AsyncGenerator[None, None]:
    logger.info("%s starting up (env=%s)", settings.project_name, settings.env)
    yield
    logger.info("%s shutting down", settings.project_name)
    # Closes every pooled connection cleanly instead of leaving them for the
    # process to abandon mid-transaction on SIGTERM.
    await engine.dispose()


app = FastAPI(title=settings.project_name, lifespan=lifespan)

app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_origins,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(health_router)
app.include_router(api_router, prefix=settings.api_v1_prefix)

os.makedirs(os.path.join(settings.uploads_dir, "avatars"), exist_ok=True)
app.mount("/uploads", StaticFiles(directory=settings.uploads_dir), name="uploads")
