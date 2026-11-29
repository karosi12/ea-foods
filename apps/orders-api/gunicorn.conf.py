import os

from orders_api.migrate import main as run_migrations

bind = f"0.0.0.0:{os.environ.get('PORT', '8000')}"
workers = int(os.environ.get("GUNICORN_WORKERS", "2"))
timeout = 30
graceful_timeout = 20
accesslog = "-"
errorlog = "-"
# The root filesystem is read-only in ECS; /dev/shm is always writable.
worker_tmp_dir = "/dev/shm"  # noqa: S108


def on_starting(server):
    run_migrations()
