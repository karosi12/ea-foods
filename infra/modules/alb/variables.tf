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

variable "certificate_arn" {
  description = "Validated ACM certificate for the HTTPS listener"
  type        = string
}

variable "deletion_protection" {
  type    = bool
  default = false
}
