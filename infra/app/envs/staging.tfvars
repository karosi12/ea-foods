# Staging: same shape as production, sized and configured for cost.

environment = "staging"
region      = "us-east-2"

vpc_cidr           = "10.10.0.0/16"
single_nat_gateway = true # one NAT (~$35/month) instead of two; an AZ outage is acceptable here

# HTTPS is off until a Route 53 zone exists. To enable it, uncomment both lines:
# hosted_zone_name = "eafoods.example.com"
# domain_name      = "staging.api.eafoods.example.com"

alb_deletion_protection = false

service_min_count  = 1
service_max_count  = 2
use_fargate_spot   = true # ~70% cheaper; interruptions are fine outside production
container_insights = false
log_retention_days = 14

db_instance_class        = "db.t4g.micro"
db_allocated_storage     = 20
db_max_allocated_storage = 50
db_multi_az              = false
# 3 days: long enough to rehearse the point-in-time restore runbook against real backups,
# short because staging data can be recreated.
db_backup_retention_days    = 3
db_deletion_protection      = false
db_final_snapshot           = false
secret_recovery_window_days = 0 # lets staging be destroyed and recreated with the same names

alarm_emails = []
