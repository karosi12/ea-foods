variable "name" {
  description = "Service and container name, e.g. orders-api"
  type        = string
}

variable "name_prefix" {
  description = "Environment prefix, e.g. ea-foods-staging"
  type        = string
}

variable "cluster_name" {
  type = string
}

variable "cluster_arn" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "subnet_ids" {
  description = "Private subnets for the tasks"
  type        = list(string)
}

variable "security_group_id" {
  type = string
}

variable "image" {
  description = "Image for the first task definition. Later deploys replace it from CI"
  type        = string
}

variable "ecr_repository_arn" {
  description = "Repository the execution role may pull from"
  type        = string
}

variable "container_port" {
  type = number
}

variable "cpu" {
  type    = number
  default = 256
}

variable "memory" {
  type    = number
  default = 512
}

variable "min_count" {
  description = "Minimum (and initial) number of tasks"
  type        = number
}

variable "max_count" {
  description = "Maximum number of tasks autoscaling may run"
  type        = number
}

variable "use_fargate_spot" {
  description = "Run on Fargate Spot (about 70% cheaper, tasks can be interrupted)"
  type        = bool
  default     = false
}

variable "environment" {
  description = "Plain environment variables for the container"
  type        = map(string)
  default     = {}
}

variable "secrets" {
  description = "Environment variable name => Secrets Manager secret ARN, injected at task start"
  type        = map(string)
  default     = {}
}

variable "listener_arn" {
  description = "ALB HTTPS listener to attach the routing rule to"
  type        = string
}

variable "listener_priority" {
  type = number
}

variable "path_patterns" {
  description = "Request paths routed to this service, e.g. [\"/orders\", \"/orders/*\"]"
  type        = list(string)
}

variable "health_check_path" {
  type    = string
  default = "/health"
}

variable "log_retention_days" {
  type = number
}

variable "alb_arn_suffix" {
  type = string
}

variable "alarm_topic_arn" {
  description = "SNS topic notified when an alarm changes state"
  type        = string
}

variable "cpu_alarm_threshold" {
  type    = number
  default = 80
}

variable "error_rate_threshold" {
  description = "Percentage of 5xx responses that raises the alarm"
  type        = number
  default     = 5
}
