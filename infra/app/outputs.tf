output "url" {
  description = "Base URL of the API: the custom domain over HTTPS if set, else the ALB over HTTP"
  value       = local.https_enabled ? "https://${var.domain_name}" : "http://${module.alb.dns_name}"
}

output "alb_dns_name" {
  value = module.alb.dns_name
}

output "cluster_name" {
  value = aws_ecs_cluster.this.name
}

output "services" {
  description = "ECS service, task definition family and log group for each service"
  value = {
    orders-api = {
      service   = module.orders_api.service_name
      family    = module.orders_api.task_definition_family
      log_group = module.orders_api.log_group_name
    }
    notify-svc = {
      service   = module.notify_svc.service_name
      family    = module.notify_svc.task_definition_family
      log_group = module.notify_svc.log_group_name
    }
  }
}

output "db_identifier" {
  description = "Used by the point-in-time restore steps in RUNBOOK.md"
  value       = module.rds.identifier
}

output "db_address" {
  value = module.rds.address
}

output "alarm_topic_arn" {
  value = aws_sns_topic.alarms.arn
}
