variable "name" {
  description = "Load balancer name (32 characters max)"
  type        = string
}

variable "subnet_ids" {
  description = "Public subnets, one per AZ"
  type        = list(string)
}

variable "security_group_id" {
  type = string
}

variable "enable_https" {
  description = "Create the HTTPS listener and redirect HTTP to it. Requires certificate_arn"
  type        = bool
}

variable "certificate_arn" {
  description = "Validated ACM certificate for the HTTPS listener (null when HTTPS is disabled)"
  type        = string
  default     = null
}

variable "deletion_protection" {
  type    = bool
  default = false
}
