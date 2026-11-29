locals {
  name = "ea-foods-${var.environment}"
}

module "network" {
  source = "../modules/network"

  name               = local.name
  cidr               = var.vpc_cidr
  az_count           = 2
  single_nat_gateway = var.single_nat_gateway
}

module "alb" {
  source = "../modules/alb"

  name                = local.name
  subnet_ids          = module.network.public_subnet_ids
  security_group_id   = aws_security_group.alb.id
  enable_https        = local.https_enabled
  certificate_arn     = local.https_enabled ? aws_acm_certificate_validation.this[0].certificate_arn : null
  deletion_protection = var.alb_deletion_protection
}

resource "aws_ecs_cluster" "this" {
  name = local.name

  setting {
    name  = "containerInsights"
    value = var.container_insights ? "enabled" : "disabled"
  }
}

resource "aws_ecs_cluster_capacity_providers" "this" {
  cluster_name       = aws_ecs_cluster.this.name
  capacity_providers = ["FARGATE", "FARGATE_SPOT"]
}
