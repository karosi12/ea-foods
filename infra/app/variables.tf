# Values for each environment live in envs/<environment>.tfvars.

variable "environment" {
  description = "staging or production"
  type        = string

  validation {
    condition     = contains(["staging", "production"], var.environment)
    error_message = "Must be staging or production."
  }
}

variable "region" {
  type    = string
  default = "us-east-2"
}

# --- Network ---------------------------------------------------------------------------

variable "vpc_cidr" {
  type = string
}

variable "single_nat_gateway" {
  type = bool
}

# --- DNS and TLS -----------------------------------------------------------------------

variable "domain_name" {
  description = <<-EOT
    Hostname for this environment's ALB, inside hosted_zone_name. Setting it enables HTTPS:
    an ACM certificate, a DNS record, and an HTTP-to-HTTPS redirect. Leave null to serve
    plain HTTP on the ALB's own hostname.
  EOT
  type        = string
  default     = null
}

variable "hosted_zone_name" {
  description = "Existing Route 53 public hosted zone, e.g. eafoods.example.com. Required with domain_name"
  type        = string
  default     = null

  validation {
    condition     = var.domain_name == null || var.hosted_zone_name != null
    error_message = "hosted_zone_name is required when domain_name is set."
  }
}

variable "alb_deletion_protection" {
  type = bool
}

# --- Services --------------------------------------------------------------------------

variable "initial_image_tag" {
  description = "Image tag for the very first task definitions. Later deploys come from CI"
  type        = string
  default     = "initial"
}

variable "service_min_count" {
  description = "Minimum tasks per service. 2+ spreads them across both AZs"
  type        = number
}

variable "service_max_count" {
  type = number
}

variable "use_fargate_spot" {
  type = bool
}

variable "container_insights" {
  description = "CloudWatch Container Insights (per-task metrics, extra cost)"
  type        = bool
}

variable "log_retention_days" {
  type = number
}

# --- Database --------------------------------------------------------------------------

variable "db_instance_class" {
  type = string
}

variable "db_allocated_storage" {
  type = number
}

variable "db_max_allocated_storage" {
  type = number
}

variable "db_multi_az" {
  type = bool
}

variable "db_backup_retention_days" {
  type = number
}

variable "db_deletion_protection" {
  type = bool
}

variable "db_final_snapshot" {
  description = "Snapshot the database when it is destroyed"
  type        = bool
}

variable "db_password_version" {
  description = "Increase to rotate the database password"
  type        = number
  default     = 1
}

variable "secret_recovery_window_days" {
  type = number
}

# --- Alerts ----------------------------------------------------------------------------

variable "alarm_emails" {
  description = "Addresses subscribed to the alarm topic (each must confirm by email)"
  type        = list(string)
  default     = []
}
