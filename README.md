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
│   ├── rollback.yml         # manual rollback of one service in one environment
│   └── destroy.yml          # manual, approved teardown of one environment
├── workflows/               # shared reusable workflows, pushed as their own repo
│   └── .github/workflows/
│       ├── nodejs.yml       # Node.js lint, test, image build + scan
│       ├── python.yml       # Python lint, test (MySQL), image build + scan
│       ├── ecr-push.yml     # build, scan, push to ECR
│       ├── ecs-deploy.yml   # deploy or roll back an ECS service
│       └── terraform.yml    # plan, apply or destroy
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

Each environment (staging and production) is a separate copy of the same Terraform stack,
[`infra/app`](infra/app/), in its own VPC across two availability zones.

```
                internet
                   │ :80  (:443 once a domain is set)
        ┌──────────▼───────────┐
        │ ALB (public subnets) │ path routing: /orders* → orders-api, /notify* → notify-svc
        └─────┬───────────┬────┘
              │           │                       private subnets, no public IPs
     ┌────────▼───┐   ┌───▼────────┐
     │ orders-api │   │ notify-svc │   ECS Fargate, 2 AZs, autoscaling on CPU
     │ Flask      │   │ Express    │   read-only root filesystem, non-root user
     └────┬───────┘   └────────────┘
          │ 3306, TLS required
   ┌──────▼────────┐
   │ RDS MySQL 8.4 │   private, encrypted, Multi-AZ in production
   └───────────────┘   password in Secrets Manager, injected into the task at start

   Tasks reach ECR, CloudWatch Logs and Secrets Manager through a NAT gateway
   (image layers through a free S3 gateway endpoint).
```

- **Network:** public subnets hold only the ALB and NAT gateways. Security groups chain
  internet → ALB → each service on its own port → RDS on 3306 (orders-api only).
- **Delivery:** GitHub Actions authenticates to AWS with OIDC, so there are no stored keys.
  Images are tagged with the commit SHA in immutable ECR repos. A deploy registers a new
  task definition revision with that image. ECS rolls it out and its circuit breaker rolls
  back automatically if the new tasks don't become healthy.
- **State:** the services are stateless. All data is in RDS, with point-in-time restore
  (3 days in staging, 14 in production).
- **Monitoring:** container logs go to CloudWatch Logs. Alarms on ALB 5xx, each service's
  5xx rate, CPU and unhealthy targets, and RDS CPU and free storage notify an SNS topic.

Per-environment differences, security details and the full diagram:
[infra/README.md](infra/README.md). The CI/CD flow is described [above](#cicd).

## Trade-offs

| Decision | Why | Cost of it |
| --- | --- | --- |
| **ECS Fargate**, not EKS | Two small services don't need Kubernetes. No nodes or control plane to run or patch. | Less control over scheduling and networking. No Helm or Kubernetes tooling. |
| **One ALB, path routing** | One load balancer, listener and (later) certificate for both services. Saves ~$18 a month per extra ALB. | The services share a hostname and a failure domain at the edge. |
| **NAT gateways**, not VPC interface endpoints | Endpoints for ECR (2), Logs and Secrets Manager in 2 AZs cost ~$58 a month, more than staging's single NAT. | Traffic to AWS APIs crosses the NAT and is billed per GB. |
| **Single NAT and Fargate Spot in staging** | Cuts staging's cost by roughly half. | An AZ outage or Spot interruption can take staging down. Acceptable outside production. |
| **Terraform owns the task definition, CI owns the image** | Terraform manages CPU, memory, env vars and secrets. CI only swaps the image, so the two never fight over revisions (`ignore_changes`). | A config change in Terraform takes effect on the next deploy, not immediately. |
| **Rollback = redeploy an older immutable tag** | Every release is a SHA tag that can't be overwritten. SSM stores the previous one, so rollback is one click and needs no rebuild. | Rollback doesn't undo database migrations. Migrations must stay backward compatible. |
| **DB password is write-only in Terraform** | It never appears in Terraform state or plans, and the PR plan role is explicitly denied from reading the secret. | Rotation is manual: bump `db_password_version` and apply. |
| **Migrations run at container start** | No extra pipeline step. `CREATE TABLE IF NOT EXISTS` is safe to run from several tasks at once. | Doesn't scale to real schema changes. See below. |
| **Plain HTTP for now** | No domain or Route 53 zone yet. HTTPS turns on with two lines in the tfvars file ([infra/README.md](infra/README.md#https)). | **Doesn't meet the brief's HTTPS requirement until enabled.** Traffic to the ALB is unencrypted. |
| **orders-api uses the RDS master user** | Keeps the take-home to one secret and no SQL user management in Terraform. | The app has full admin rights on the database. Fixing this is first on the list below. |
| **Reusable workflows in a separate repo** | The pipeline logic is shared and versioned, and each service's workflow is about 60 lines. | Callers track `@main`, so a library change affects every repo at once. Pin to a `v1` tag to avoid that. |
| **Backup retention: 3 days staging, 14 days production** | 14 days covers a problem found a week or more later, such as bad data from a bug noticed in the next sprint, at little storage cost. Staging data can be recreated. | Anything older needs the final snapshot or a manual one. |

## What I'd add for production

**Security**
- HTTPS with a real domain, plus an HSTS header and a WAF on the ALB (AWS managed rule
  sets and rate limiting).
- A least-privilege MySQL user for orders-api (`SELECT` on `orders` only), with a
  separate migration user. Keep the master password for emergencies, with rotation turned on.
- Staging and production in separate AWS accounts (AWS Organizations), so a staging
  mistake can't touch production.
- GuardDuty, Security Hub, an organisation CloudTrail trail, and VPC flow logs.
- Third-party actions pinned to commit SHAs, Dependabot or Renovate for dependencies, and
  signed images (cosign) with an SBOM attached.

**Reliability and delivery**
- Migrations as a one-off ECS task in the pipeline, run before the deploy, with a
  backward-compatible (expand/contract) migration policy.
- Blue/green or canary deploys (CodeDeploy, or ECS's built-in blue/green) with automatic
  rollback on alarms, not only on failed health checks.
- Autoscaling on ALB request count per target as well as CPU.
- AWS Backup with a cross-region copy, and a scheduled restore drill that proves the
  backups actually restore.
- The library repo tagged `v1` and every caller pinned to it.

**Observability**
- Latency alarms (p95 `TargetResponseTime`) and SLOs, not only error and CPU alarms.
- Tracing (OpenTelemetry / ADOT to X-Ray) and a CloudWatch dashboard per service.
- Synthetic checks (CloudWatch Synthetics) on `/health` and `/orders` from outside AWS.
- Alerts routed to an on-call tool (PagerDuty or Opsgenie), not just email.

**Cost**
- AWS Budgets alerts, and a Compute Savings Plan once the baseline is known (~20–50% off
  Fargate).
- Staging scaled to zero out of hours, or destroyed when unused, with the `destroy` workflow.

## Estimated monthly AWS cost

Approximate us-east-2 on-demand list prices, 730 hours a month, light traffic. Check
current prices with the [AWS Pricing Calculator](https://calculator.aws/) before relying on
these.

| Item | Staging | Production |
| --- | --- | --- |
| NAT gateway ($0.045/h each) | 1 → $33 | 2 → $66 |
| ALB ($0.0225/h + light LCU use) | $18 | $18 |
| Public IPv4 addresses ($0.005/h each: 2 ALB, 1 per NAT) | 3 → $11 | 4 → $15 |
| Fargate tasks (0.25 vCPU / 0.5 GB, ~$9 each on demand) | 2 on Spot → $6 | 4 → $36 |
| RDS MySQL | db.t4g.micro, single AZ → $12 | db.t4g.small, Multi-AZ → $47 |
| RDS storage (20 GB gp3) and backups | $3 | $6 |
| CloudWatch (logs, 9 alarms; Container Insights in production) | $2 | $10 |
| Secrets Manager, SNS, S3 state | $1 | $1 |
| **Total** | **≈ $85** | **≈ $200** |

Shared across both environments: ECR storage, about $1 a month.

- **The biggest cost is networking, not compute.** NAT gateways and public IPv4 are about
  half of staging's bill.
- **At full autoscale** (6 tasks per service), production's Fargate cost rises by about
  $72, to roughly $270 a month in total.
- **Data transfer** (NAT processing at $0.045/GB, internet egress at $0.09/GB) is extra
  and depends on traffic.
- **Biggest savings:** destroying staging when it's not in use saves the whole $85. A
  Savings Plan cuts Fargate costs, and Reserved Instances cut RDS costs, by about a third.
