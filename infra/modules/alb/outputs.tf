output "arn_suffix" {
  description = "Used as the LoadBalancer dimension in CloudWatch metrics"
  value       = aws_lb.this.arn_suffix
}

output "dns_name" {
  value = aws_lb.this.dns_name
}

output "zone_id" {
  value = aws_lb.this.zone_id
}

output "listener_arn" {
  description = "Listener that services attach their routing rules to: HTTPS if enabled, else HTTP"
  value       = var.enable_https ? aws_lb_listener.https[0].arn : aws_lb_listener.http.arn
}
