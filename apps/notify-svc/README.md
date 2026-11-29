# notify-svc

Express service that logs one JSON line for every request.

| Endpoint | Response |
| --- | --- |
| `GET /health` | `200 {"status": "ok"}` |
| `GET /notify`, `GET /notify/*` | `200 {"message": "notification logged"}`, and logs `notification received` |
| anything else | `404 {"error": "not found"}` |

Every request, including health checks, produces a log line when the response finishes:

```json
{"time":"2026-11-28T17:34:52.470Z","level":"info","service":"notify-svc","msg":"request","method":"GET","path":"/notify","status":200,"durationMs":2.45}
```

In AWS these go to CloudWatch Logs (`/ecs/ea-foods-<env>-notify-svc`). Because they are
JSON, Logs Insights can filter on any field, for example
`filter status >= 500 | stats count() by path`.

## Run

With Docker, together with orders-api and MySQL: see [../README.md](../README.md).

Without Docker (Node 22 or later):

```bash
npm install
npm run dev        # restarts on file changes; or: npm start
curl localhost:3000/notify
```

## Configuration

| Variable | Default | Description |
| --- | --- | --- |
| `PORT` | `3000` | Port to listen on |
| `NODE_ENV` | `production` in the image | |

## How it works

- [`src/app.js`](src/app.js) builds the Express app and takes the logger as an argument, so
  tests can capture log lines.
- [`src/server.js`](src/server.js) starts it, and on `SIGTERM` (sent by ECS before stopping a
  task) stops accepting connections and lets in-flight requests finish, for up to 10 seconds.
- [`src/logger.js`](src/logger.js) is a small JSON logger with no dependencies.

## Tests and lint

```bash
npm run lint    # ESLint
npm test        # node:test, against a real server on a random port
```

## Image

[`Dockerfile`](Dockerfile) has two stages:

1. **deps:** `node:22-alpine`, runs `npm ci --omit=dev`.
2. **runtime:** `gcr.io/distroless/nodejs22-debian13:nonroot`, with only `node_modules`,
   `package.json` and `src/`. No shell, no package manager, no npm.

It runs as the `nonroot` user and works with a read-only root filesystem. Because there's no
shell, the compose health check calls `/nodejs/bin/node` directly.
