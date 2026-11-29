locals {
  orders_api_port = 8000
  notify_svc_port = 3000
}

# Repositories are created once, for both environments, by infra/global.
data "aws_ecr_repository" "orders_api" {
  name = "ea-foods/orders-api"
}

data "aws_ecr_repository" "notify_svc" {
  name = "ea-foods/notify-svc"
}

module "orders_api" {
  source = "../modules/ecs-service"

  name              = "orders-api"
  name_prefix       = local.name
  cluster_name      = aws_ecs_cluster.this.name
  cluster_arn       = aws_ecs_cluster.this.arn
  vpc_id            = module.network.vpc_id
  subnet_ids        = module.network.private_subnet_ids
  security_group_id = aws_security_group.orders_api.id

  image              = "${data.aws_ecr_repository.orders_api.repository_url}:${var.initial_image_tag}"
  ecr_repository_arn = data.aws_ecr_repository.orders_api.arn
  container_port     = local.orders_api_port
  min_count          = var.service_min_count
  max_count          = var.service_max_count
  use_fargate_spot   = var.use_fargate_spot

  environment = {
    DB_HOST = module.rds.address
    DB_PORT = tostring(module.rds.port)
    DB_NAME = module.rds.db_name
    DB_USER = module.rds.username
    DB_SSL  = "true"
  }

  secrets = {
    DB_PASSWORD = module.rds.password_secret_arn
  }

  listener_arn      = module.alb.https_listener_arn
  listener_priority = 100
  path_patterns     = ["/orders", "/orders/*"]

  log_retention_days = var.log_retention_days
  alb_arn_suffix     = module.alb.arn_suffix
  alarm_topic_arn    = aws_sns_topic.alarms.arn

  depends_on = [aws_ecs_cluster_capacity_providers.this]
}

module "notify_svc" {
  source = "../modules/ecs-service"

  name              = "notify-svc"
  name_prefix       = local.name
  cluster_name      = aws_ecs_cluster.this.name
  cluster_arn       = aws_ecs_cluster.this.arn
  vpc_id            = module.network.vpc_id
  subnet_ids        = module.network.private_subnet_ids
  security_group_id = aws_security_group.notify_svc.id

  image              = "${data.aws_ecr_repository.notify_svc.repository_url}:${var.initial_image_tag}"
  ecr_repository_arn = data.aws_ecr_repository.notify_svc.arn
  container_port     = local.notify_svc_port
  min_count          = var.service_min_count
  max_count          = var.service_max_count
  use_fargate_spot   = var.use_fargate_spot

  environment = {
    NODE_ENV = "production"
  }

  listener_arn      = module.alb.https_listener_arn
  listener_priority = 200
  path_patterns     = ["/notify", "/notify/*"]

  log_retention_days = var.log_retention_days
  alb_arn_suffix     = module.alb.arn_suffix
  alarm_topic_arn    = aws_sns_topic.alarms.arn

  depends_on = [aws_ecs_cluster_capacity_providers.this]
}
