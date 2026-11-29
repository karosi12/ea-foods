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

## Destroy an environment

The [`destroy`](.github/workflows/destroy.yml) workflow tears down one environment's
`infra/app` stack, after approval.

**One-time setup:** in Settings → Environments, create `destroy-staging` and
`destroy-production`. Give each **required reviewers**, limit deployments to the `main`
branch, and consider **Prevent self-review** so the person who starts a destroy can't
approve it too.

**To destroy:** Actions → destroy → Run workflow, from `main`. Pick the environment and
type its name again in `confirm`.

```bash
gh workflow run destroy.yml -f environment=staging -f confirm=staging
```

1. **Destroy plan** runs with the read-only role and lists every resource to be deleted in
   its job summary.
2. **Destroy** waits for a reviewer on `destroy-<environment>`. Read the plan first.
3. Once approved, it turns off ALB and RDS deletion protection, then destroys.

What's kept, and what's left behind:

- **Kept:** ECR repositories and images, CI roles, the state bucket (`infra/global` and
  `infra/bootstrap`). Production's RDS final snapshot `ea-foods-production-final`, and
  RDS automated backups until their retention period ends.
- **Production's Secrets Manager secret** is scheduled for deletion with a 30-day
  recovery window, so recreating production within 30 days fails on the secret's name.
  Delete it for good with `aws secretsmanager delete-secret --secret-id <arn>
  --force-delete-without-recovery`.
- **Created by CI, not Terraform, so left behind (free):** the SSM release pointers under
  `/ea-foods/<environment>/` and task definition revisions registered by deploys.
- **Destroying production again** fails while `ea-foods-production-final` exists. Delete or
  rename that snapshot first.

To bring an environment back, re-run the `infra` workflow (or apply locally), then deploy
each service: the new services start on the `initial` placeholder tag until a deploy.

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
