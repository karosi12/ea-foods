variable "region" {
  type    = string
  default = "us-east-2"
}

variable "github_repository" {
  description = "GitHub repo allowed to assume the CI roles, as owner/name"
  type        = string
  default     = "karosi12/ea-foods"
}

variable "github_repository_ids" {
  description = <<-EOT
    Numeric IDs of the repo's owner and the repo. GitHub puts them in the OIDC token's sub
    claim (repo:owner@<owner>/name@<repo>:...), so a deleted and re-created repo with the
    same name can't assume the roles. Look them up with:
      curl -s https://api.github.com/repos/<owner>/<name> | jq '{owner: .owner.id, repo: .id}'
    Set to null for the older name-only claim format.
  EOT
  type = object({
    owner = number
    repo  = number
  })
  default = {
    owner = 16787421
    repo  = 1476708599
  }
}

variable "environments" {
  type    = list(string)
  default = ["staging", "production"]
}

variable "services" {
  description = "One ECR repository is created for each"
  type        = list(string)
  default     = ["orders-api", "notify-svc"]
}

variable "create_github_oidc_provider" {
  description = "Create the account's GitHub Actions OIDC provider. Leave false if one already exists (it is shared by every repo in the account)."
  type        = bool
  default     = false
}
