from functools import lru_cache

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8", extra="ignore")

    project_name: str = "LiftRyt API"
    env: str = "development"
    api_v1_prefix: str = "/api/v1"

    database_url: str = "postgresql+asyncpg://gymist:gymist_dev_password@localhost:5433/gymist"
    database_echo: bool = False

    firebase_service_account_path: str = "firebase-service-account.json"
    firebase_service_account_json: str | None = None
    """The service account key's raw JSON contents, as an env var — the
    alternative to `firebase_service_account_path` for hosts (e.g. Render)
    with no equivalent to docker-compose's bind-mounted file. Takes
    priority over the path variable when set; see
    `security._get_firebase_app`.
    """

    cors_origins: list[str] = ["http://localhost", "http://10.0.2.2"]

    uploads_dir: str = "uploads"
    """Where user-uploaded files (avatars) are written and served from —
    overridable so tests can point it at a throwaway temp directory instead
    of writing real files into the repo checkout.
    """

    log_level: str = "INFO"


@lru_cache
def get_settings() -> Settings:
    return Settings()


settings = get_settings()
