# GitHub Actions authenticates to AWS with OIDC: no long-lived access keys are stored in
# GitHub. Each role trusts only the workflow contexts that need it, matched on the token's
# `sub` claim:
#
#   role                              trusted subject                          used by
#   ea-foods-gha-plan                 pull_request, ref:refs/heads/main        terraform plan on PRs,
#                                                                              destroy plan for review
#   ea-foods-gha-ecr-push             ref:refs/heads/main                      push images after merge
#   ea-foods-gha-deploy-<env>         environment:<env>                        ECS deploy and rollback
#   ea-foods-gha-terraform-<env>      environment:<env>,                       terraform apply,
#                                     environment:destroy-<env>                terraform destroy
#
# Jobs that use a GitHub environment get the environment subject, so production roles can
# only be assumed after the production environment's required reviewers approve.

data "aws_caller_identity" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id
  # How the repo appears in the token's sub claim: owner@id/name@id, or owner/name.
  repo = var.github_repository_ids == null ? var.github_repository : format(
    "%s@%d/%s@%d",
    split("/", var.github_repository)[0], var.github_repository_ids.owner,
    split("/", var.github_repository)[1], var.github_repository_ids.repo,
  )
  state_arn = "arn:aws:s3:::ea-foods-tfstate-${local.account_id}"

  github_oidc_provider_arn = one(concat(
    aws_iam_openid_connect_provider.github[*].arn,
    data.aws_iam_openid_connect_provider.github[*].arn,
  ))
}

# There can be only one GitHub OIDC provider per account, and it is often shared with
# other projects. By default this stack looks up the existing one rather than owning it,
# so destroying this stack never breaks another project's CI. Set
# create_github_oidc_provider = true in an account that has none.
resource "aws_iam_openid_connect_provider" "github" {
  count = var.create_github_oidc_provider ? 1 : 0

  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

data "aws_iam_openid_connect_provider" "github" {
  count = var.create_github_oidc_provider ? 0 : 1

  url = "https://token.actions.githubusercontent.com"
}

data "aws_iam_policy_document" "trust" {
  for_each = {
    # main: the read-only plan shown for review before a destroy is approved.
    plan       = ["repo:${local.repo}:pull_request", "repo:${local.repo}:ref:refs/heads/main"]
    ecr-push   = ["repo:${local.repo}:ref:refs/heads/main"]
    staging    = ["repo:${local.repo}:environment:staging"]
    production = ["repo:${local.repo}:environment:production"]
    # Terraform roles also trust destroy-<env>: the destroy workflow's own environment,
    # with its own required reviewers.
    terraform-staging    = ["repo:${local.repo}:environment:staging", "repo:${local.repo}:environment:destroy-staging"]
    terraform-production = ["repo:${local.repo}:environment:production", "repo:${local.repo}:environment:destroy-production"]
  }

  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [local.github_oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = each.value
    }
  }
}

# --- terraform plan (pull requests) ----------------------------------------------------

resource "aws_iam_role" "plan" {
  name                 = "ea-foods-gha-plan"
  description          = "terraform plan from pull requests: read-only"
  assume_role_policy   = data.aws_iam_policy_document.trust["plan"].json
  max_session_duration = 3600
}

resource "aws_iam_role_policy_attachment" "plan_read_only" {
  role       = aws_iam_role.plan.name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

data "aws_iam_policy_document" "plan" {
  # Terraform takes a lock file next to the state while planning.
  statement {
    sid       = "StateLock"
    actions   = ["s3:PutObject", "s3:DeleteObject"]
    resources = ["${local.state_arn}/app/*.tflock"]
  }

  # Code in a pull request runs with this role, so make sure it can never read secrets,
  # even if a broader policy is attached later.
  statement {
    sid       = "NeverReadSecrets"
    effect    = "Deny"
    actions   = ["secretsmanager:GetSecretValue", "kms:Decrypt"]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "plan" {
  name   = "state-lock"
  role   = aws_iam_role.plan.id
  policy = data.aws_iam_policy_document.plan.json
}

# --- ECR push (main branch) ------------------------------------------------------------

resource "aws_iam_role" "ecr_push" {
  name               = "ea-foods-gha-ecr-push"
  description        = "Push service images to ECR from the main branch"
  assume_role_policy = data.aws_iam_policy_document.trust["ecr-push"].json
}

data "aws_iam_policy_document" "ecr_push" {
  statement {
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:CompleteLayerUpload",
      "ecr:DescribeImages",
      "ecr:InitiateLayerUpload",
      "ecr:PutImage",
      "ecr:UploadLayerPart",
    ]
    resources = [for r in aws_ecr_repository.service : r.arn]
  }
}

resource "aws_iam_role_policy" "ecr_push" {
  name   = "push"
  role   = aws_iam_role.ecr_push.id
  policy = data.aws_iam_policy_document.ecr_push.json
}

# --- ECS deploy and rollback (per environment) -----------------------------------------

resource "aws_iam_role" "deploy" {
  for_each = toset(var.environments)

  name               = "ea-foods-gha-deploy-${each.value}"
  description        = "Deploy and roll back ECS services in ${each.value}"
  assume_role_policy = data.aws_iam_policy_document.trust[each.value].json
}

data "aws_iam_policy_document" "deploy" {
  for_each = toset(var.environments)

  statement {
    sid = "ReadTaskDefinitions"
    # These two actions don't support resource-level permissions.
    actions   = ["ecs:DescribeTaskDefinition", "ecs:RegisterTaskDefinition"]
    resources = ["*"]
  }

  statement {
    sid     = "UpdateServices"
    actions = ["ecs:DescribeServices", "ecs:UpdateService"]
    resources = [
      "arn:aws:ecs:${var.region}:${local.account_id}:service/ea-foods-${each.value}/*",
    ]
  }

  # Registering a task definition hands its roles to ECS. Only this environment's task
  # and execution roles, and only to ECS.
  statement {
    sid     = "PassTaskRoles"
    actions = ["iam:PassRole"]
    resources = [
      "arn:aws:iam::${local.account_id}:role/ea-foods-${each.value}-*",
    ]
    condition {
      test     = "StringEquals"
      variable = "iam:PassedToService"
      values   = ["ecs-tasks.amazonaws.com"]
    }
  }

  # Current and previous image of each service, used for rollback.
  statement {
    sid     = "ReleasePointers"
    actions = ["ssm:GetParameter", "ssm:PutParameter"]
    resources = [
      "arn:aws:ssm:${var.region}:${local.account_id}:parameter/ea-foods/${each.value}/*",
    ]
  }
}

resource "aws_iam_role_policy" "deploy" {
  for_each = toset(var.environments)

  name   = "deploy"
  role   = aws_iam_role.deploy[each.value].id
  policy = data.aws_iam_policy_document.deploy[each.value].json
}

# --- terraform apply (per environment) -------------------------------------------------

resource "aws_iam_role" "terraform" {
  for_each = toset(var.environments)

  name               = "ea-foods-gha-terraform-${each.value}"
  description        = "terraform apply and destroy for ${each.value}"
  assume_role_policy = data.aws_iam_policy_document.trust["terraform-${each.value}"].json
}

# Terraform creates most AWS resource types, so this role gets PowerUserAccess (everything
# except IAM and Organizations) plus IAM limited to this environment's roles.
resource "aws_iam_role_policy_attachment" "terraform_power_user" {
  for_each = toset(var.environments)

  role       = aws_iam_role.terraform[each.value].name
  policy_arn = "arn:aws:iam::aws:policy/PowerUserAccess"
}

data "aws_iam_policy_document" "terraform" {
  for_each = toset(var.environments)

  statement {
    sid = "ManageEnvironmentRoles"
    actions = [
      "iam:AttachRolePolicy",
      "iam:CreateRole",
      "iam:DeleteRole",
      "iam:DeleteRolePolicy",
      "iam:DetachRolePolicy",
      "iam:GetRole",
      "iam:GetRolePolicy",
      "iam:ListAttachedRolePolicies",
      "iam:ListInstanceProfilesForRole",
      "iam:ListRolePolicies",
      "iam:PassRole",
      "iam:PutRolePolicy",
      "iam:TagRole",
      "iam:UntagRole",
      "iam:UpdateAssumeRolePolicy",
      "iam:UpdateRole",
    ]
    resources = ["arn:aws:iam::${local.account_id}:role/ea-foods-${each.value}-*"]
  }

  # ECS and autoscaling create their service-linked roles on first use.
  statement {
    sid       = "ServiceLinkedRoles"
    actions   = ["iam:CreateServiceLinkedRole"]
    resources = ["arn:aws:iam::${local.account_id}:role/aws-service-role/*"]
  }
}

resource "aws_iam_role_policy" "terraform" {
  for_each = toset(var.environments)

  name   = "iam"
  role   = aws_iam_role.terraform[each.value].id
  policy = data.aws_iam_policy_document.terraform[each.value].json
}
