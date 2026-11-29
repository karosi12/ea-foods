variable "name" {
  description = "Identifier prefix, e.g. ea-foods-staging"
  type        = string
}

variable "region" {
  description = "AWS region, used by the step that writes the password to Secrets Manager"
  type        = string
}

variable "subnet_ids" {
  description = "Private subnets in at least two AZs"
  type        = list(string)
}

variable "security_group_id" {
  type = string
}

variable "db_name" {
  type = string
}

variable "username" {
  type = string
}

variable "instance_class" {
  type = string
}

variable "allocated_storage" {
  description = "Initial storage in GiB"
  type        = number
}

variable "max_allocated_storage" {
  description = "Storage autoscaling ceiling in GiB"
  type        = number
}

variable "multi_az" {
  type = bool
}

variable "backup_retention_days" {
  description = "Automated backup and point-in-time restore window (1-35 days)"
  type        = number

  validation {
    condition     = var.backup_retention_days >= 1 && var.backup_retention_days <= 35
    error_message = "Must be between 1 and 35 so point-in-time restore stays enabled."
  }
}

variable "deletion_protection" {
  type = bool
}

variable "final_snapshot" {
  description = <<-EOT
    Take a snapshot named <name>-final when the database is deleted. Separate from
    deletion_protection, which is turned off just before an intentional destroy. Delete or
    rename an old <name>-final snapshot before destroying again, or the destroy fails.
  EOT
  type        = bool
}

variable "password_version" {
  description = "Increase to generate and apply a new master password"
  type        = number
  default     = 1
}

variable "secret_recovery_window_days" {
  description = "0 deletes the secret immediately on destroy; 7-30 keeps it recoverable"
  type        = number
  default     = 30
}
