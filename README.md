## EA Foods

Two small services on AWS:

- **orders-api**: Python/Flask, `GET /health` and `GET /orders` (MySQL)
- **notify-svc**: Node.js/Express, `GET /health` and `GET /notify`, logs one line per request

## Repository layout

```
.
├── apps/                    # see apps/README.md
│   ├── orders-api/          # Flask service + Dockerfile
│   ├── notify-svc/          # Express service + Dockerfile
│   └── docker-compose.yaml  # both services + MySQL
├── infra/                   # Terraform (AWS), see infra/README.md
│   ├── bootstrap/           # state bucket
│   ├── global/              # ECR, GitHub OIDC, CI roles
│   ├── app/                 # one environment; envs/ holds staging and production values
│   └── modules/             # network, alb, rds, ecs-service
├── .github/workflows/
│   ├── notify-svc.yml       # CI on PRs; push, deploy staging → production on main
│   ├── orders-api.yml       # same, for orders-api
│   ├── infra.yml            # terraform plan on PRs; apply staging → production on main
│   └── rollback.yml         # manual rollback of one service in one environment
├── workflows/               # shared reusable workflows, pushed as their own repo
│   └── .github/workflows/
│       ├── nodejs.yml       # Node.js lint, test, image build + scan
│       ├── python.yml       # Python lint, test (MySQL), image build + scan
│       ├── ecr-push.yml     # build, scan, push to ECR
│       ├── ecs-deploy.yml   # deploy or roll back an ECS service
│       └── terraform.yml    # plan or apply
└── README.md
```

## CI/CD

The pipeline logic lives in reusable workflows in [`workflows/`](workflows/), which is
pushed as its own GitHub repo (`karosi12/workflows`). The workflows in this repo
are short callers. See [workflows/README.md](workflows/README.md) for every input.

| Event | Services (`notify-svc.yml`, `orders-api.yml`) | Infrastructure (`infra.yml`) |
| --- | --- | --- |
| Pull request | lint, test, build and scan the image | fmt, validate, `terraform plan` for staging and production |
| Merge to `main` | the same, then push to ECR → deploy staging → **approval** → deploy production | apply staging → **approval** → apply production |

Each service workflow only runs when that service's folder changes, and `infra.yml` only
when `infra/app/` or `infra/modules/` changes.

### GitHub setup

1. **Repository variables** (Settings → Secrets and variables → Actions → Variables):
   `AWS_ACCOUNT_ID` and `AWS_REGION` (e.g. `us-east-2`). No secrets are needed: AWS access
   is through OIDC roles created by `infra/global`.
2. **Environments** (Settings → Environments): create `staging` and `production`, both
   limited to the `main` branch. Give `production` **required reviewers**; that is the
   manual approval before production deploys, infra applies and rollbacks.
3. If this repo is renamed, re-created or forked, update `github_repository` and
   `github_repository_ids` in `infra/global/variables.tf` (currently `karosi12/ea-foods`,
   owner ID 16787421, repo ID 1476708599), then re-apply `infra/global`. GitHub's OIDC
   tokens identify the repo by name *and* numeric ID
   (`repo:karosi12@16787421/ea-foods@1476708599:...`), and the CI roles trust only that.

## Deploy

1. Set up the infrastructure once: [infra/README.md](infra/README.md#first-time-setup).
2. Merge to `main`. The service's workflow pushes the image (tagged with the first 12
   characters of the commit SHA), deploys it to staging, then waits for a reviewer to
   approve `production` in the Actions run.

A deploy only passes once ECS reports the service stable on the new task definition. If the
new tasks fail their health checks, ECS's deployment circuit breaker puts the old ones back
automatically and the workflow fails.

## Rollback

Actions → **rollback** → Run workflow, then choose the service and environment:

- **image-tag empty:** goes back to the image that ran before the current one. Each deploy
  records this in SSM Parameter Store (`/ea-foods/<env>/<service>/previous-image`).
  Running it twice swaps back to the image you rolled back from.
- **image-tag set:** deploys that exact image, e.g. `3f2a9c1b7d4e`. Any of the last 50
  images in ECR can be used. Tags are immutable, so a tag always means the same image.

Production rollbacks wait for approval like deploys. The run summary shows the image before
and after.

From a terminal, the same thing is:

```bash
gh workflow run rollback.yml -f service=orders-api -f environment=production   # previous image
gh workflow run rollback.yml -f service=orders-api -f environment=production -f image-tag=3f2a9c1b7d4e
```

## Run locally

```bash
cd apps
docker compose up --build -d
curl localhost:8000/orders
curl localhost:3000/notify
```

Details, logs and troubleshooting: [apps/README.md](apps/README.md).

## Architecture

_TODO_

## Trade-offs

_TODO_

## What I'd add for production

_TODO_

## Estimated monthly AWS cost

_TODO_
