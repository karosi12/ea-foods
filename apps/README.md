# EA Foods services

Two small services and a [`docker-compose.yaml`](docker-compose.yaml) that runs them
together with MySQL.

| Service | Stack | Port | Endpoints | Details |
| --- | --- | --- | --- | --- |
| [orders-api](orders-api/) | Python 3.12, Flask, gunicorn, PyMySQL | 8000 | `GET /health`, `GET /orders` | [README](orders-api/README.md) |
| [notify-svc](notify-svc/) | Node.js 22, Express 5 | 3000 | `GET /health`, `GET /notify` | [README](notify-svc/README.md) |

```
                 ┌──────────────┐      ┌──────────────┐
  localhost:8000 │  orders-api  │─────▶│  MySQL 8.4   │ localhost:3307
                 └──────────────┘      └──────────────┘
  localhost:3000 ┌──────────────┐
                 │  notify-svc  │
                 └──────────────┘
```

## Run both services

You need Docker with Compose v2. From this folder:

```bash
docker compose up --build -d
docker compose ps            # wait until all three are "healthy" (about 20 seconds)
```

Try them:

```bash
curl localhost:8000/health   # {"status":"ok"}
curl localhost:8000/orders   # 3 sample orders
curl localhost:3000/health   # {"status":"ok"}
curl localhost:3000/notify   # {"message":"notification logged"}
```

Logs, and stopping:

```bash
docker compose logs -f notify-svc    # one JSON line per request
docker compose logs -f orders-api
docker compose down                  # stop; keeps the database volume
docker compose down -v               # stop and delete the database
```

After changing code, run `docker compose up --build -d` again to rebuild.

## What compose sets up

- **mysql:** MySQL 8.4 (the version RDS runs), with database `orders` and user `orders_app`.
  Data is kept in the `mysql-data` volume. It is published on `127.0.0.1:3307`, not 3306, so
  it doesn't clash with a MySQL already running on your machine. Set `MYSQL_HOST_PORT` to
  change that.
- **orders-api:** starts once MySQL is healthy, creates the `orders` table and adds 3
  sample orders (`SEED_SAMPLE_DATA=true`).
- **notify-svc:** no dependencies.

Both apps run with the same restrictions as on ECS: read-only root filesystem (only `/tmp`
is writable), non-root user, all Linux capabilities dropped, and `no-new-privileges`. If
something works locally it won't fail in AWS because it tried to write to disk.

The passwords in the compose file are for local use only. Override them with
`MYSQL_PASSWORD` and `MYSQL_ROOT_PASSWORD` in the environment or a `.env` file next to
`docker-compose.yaml`. In AWS, the database password comes from Secrets Manager and
connections must use TLS.

## How this maps to AWS

| Locally | In AWS (see [../infra/README.md](../infra/README.md)) |
| --- | --- |
| `localhost:8000/orders` | `<url>/orders`, routed by the ALB (`url` is a Terraform output) |
| `localhost:3000/notify` | `<url>/notify`, routed by the ALB |
| `mysql` container | RDS MySQL 8.4 in private subnets, TLS required |
| Password in the compose file | Secrets Manager, injected by ECS at task start |
| compose health checks | ALB target group health checks on `/health` |
| `docker compose logs` | CloudWatch Logs, `/ecs/ea-foods-<env>-<service>` |

## Troubleshooting

| Symptom | Fix |
| --- | --- |
| `address already in use` on 3307, 8000 or 3000 | Something else uses that port. Stop it, or change the left side of `ports:` (for MySQL, set `MYSQL_HOST_PORT`) |
| `/orders` returns 503 | MySQL isn't reachable. Check `docker compose ps` and `docker compose logs mysql` |
| Changed `MYSQL_PASSWORD` and orders-api can't log in | MySQL only reads it when the volume is first created. Run `docker compose down -v` |
