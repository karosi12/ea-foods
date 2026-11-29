variable "region" {
  type    = string
  default = "us-east-2"
}

variable "github_repository" {
  description = "GitHub repo allowed to assume the CI roles, as owner/name"
  type        = string
  default     = "karosi12/ea-foods"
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
