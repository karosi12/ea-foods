import os
from dataclasses import dataclass


def _bool(value: str | None) -> bool:
    return (value or "").strip().lower() in {"1", "true", "yes"}


@dataclass(frozen=True)
class Config:
    db_host: str
    db_port: int
    db_name: str
    db_user: str
    db_password: str
    db_ssl: bool
    db_ssl_ca: str | None
    log_level: str = "INFO"

    @classmethod
    def from_env(cls) -> "Config":
        return cls(
            db_host=os.environ.get("DB_HOST", "127.0.0.1"),
            db_port=int(os.environ.get("DB_PORT", "3306")),
            db_name=os.environ.get("DB_NAME", "orders"),
            db_user=os.environ.get("DB_USER", "root"),
            db_password=os.environ.get("DB_PASSWORD", ""),
            db_ssl=_bool(os.environ.get("DB_SSL")),
            db_ssl_ca=os.environ.get("DB_SSL_CA") or None,
            log_level=os.environ.get("LOG_LEVEL", "INFO").upper(),
        )
