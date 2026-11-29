# orders-api

Flask service that lists orders from MySQL.

| Endpoint | Response |
| --- | --- |
| `GET /health` | `200 {"status": "ok"}`. Doesn't touch the database (see below) |
| `GET /orders` | `200 {"orders": [...], "count": n}`, newest first. `?limit=` 1–100, default 100 |
| | `400` if `limit` isn't a number, `503 {"error": "database unavailable"}` if MySQL can't be reached |
| anything else | `404 {"error": "not found"}` |

```json
{
  "count": 1,
  "orders": [
    {"id": 3, "customer": "Grace Mwangi", "item": "Rice 5kg", "quantity": 1,
     "status": "pending", "created_at": "2026-11-28T17:34:46"}
  ]
}
```

## Run

With Docker, together with MySQL and notify-svc: see [../README.md](../README.md).

Without Docker, against a MySQL you already have:

```bash
python3 -m venv .venv && . .venv/bin/activate
pip install -r requirements-dev.txt

export DB_HOST=127.0.0.1 DB_PORT=3306 DB_NAME=orders DB_USER=root DB_PASSWORD=... SEED_SAMPLE_DATA=true
python -m orders_api.migrate              # create the table (and sample rows)
flask --app orders_api.wsgi run --port 8000
```

## Configuration

| Variable | Default | Description |
| --- | --- | --- |
| `PORT` | `8000` | Port gunicorn listens on |
| `DB_HOST` | `127.0.0.1` | |
| `DB_PORT` | `3306` | |
| `DB_NAME` | `orders` | |
| `DB_USER` | `root` | |
| `DB_PASSWORD` | empty | Injected from Secrets Manager in AWS |
| `DB_SSL` | `false` | `true` connects over TLS and verifies the server certificate |
| `DB_SSL_CA` | `/certs/rds-global-bundle.pem` in the image | CA bundle used when `DB_SSL=true` |
| `SEED_SAMPLE_DATA` | `false` | Insert 3 sample orders if the table is empty |
| `GUNICORN_WORKERS` | `2` | |
| `LOG_LEVEL` | `INFO` | |

## How it works

- **Schema:** when the container starts, gunicorn's `on_starting` hook runs
  [`orders_api/migrate.py`](orders_api/migrate.py), which creates the `orders` table if it's
  missing. The statement is idempotent, so several tasks starting at once is safe. If the
  database can't be reached, it logs the error and the service starts anyway.
- **Health check:** `/health` deliberately doesn't query MySQL. If it did, a database
  outage would fail every task's health check and ECS would keep replacing healthy tasks.
  Instead `/orders` returns 503 and the 5xx-rate alarm fires.
- **Connections:** one connection per request, with 5s connect and 10s read timeouts.
  Enough at this size; a connection pool would come with more traffic.

## Tests and lint

```bash
ruff check . && ruff format --check .
pytest
```

[`tests/test_routes.py`](tests/test_routes.py) uses a fake repository, so it needs no
database. [`tests/test_mysql.py`](tests/test_mysql.py) runs against a real MySQL when
`DB_NAME` is set, and is skipped otherwise. CI starts MySQL 8.4 for it. Locally, with the
compose stack running:

```bash
DB_HOST=127.0.0.1 DB_PORT=3307 DB_NAME=orders DB_USER=root DB_PASSWORD=root_local_only pytest
```

## Image

[`Dockerfile`](Dockerfile) has two stages:

1. **build:** installs the dependencies into a virtualenv and downloads the RDS CA bundle.
2. **runtime:** `python:3.12-slim` with Debian security updates applied, plus only the
   virtualenv, the CA bundle and the app code. No compilers, pip cache or tests.

It runs as uid `10001` and works with a read-only root filesystem.
