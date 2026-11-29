variable "name" {
  description = "Name prefix for every resource, e.g. ea-foods-staging"
  type        = string
}

variable "cidr" {
  description = "VPC CIDR block. Must be a /16 so each subnet can be a /24"
  type        = string
}

variable "az_count" {
  description = "Number of availability zones to spread subnets across"
  type        = number
  default     = 2
}

variable "single_nat_gateway" {
  description = "One shared NAT gateway (cheaper) instead of one per AZ (survives an AZ outage)"
  type        = bool
  default     = false
}
