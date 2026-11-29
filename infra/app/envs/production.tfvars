# Production: two NAT gateways, two tasks per service across both AZs, Multi-AZ database.

environment = "production"
region      = "us-east-2"

vpc_cidr           = "10.20.0.0/16"
single_nat_gateway = false

# HTTPS is off until a Route 53 zone exists. To enable it, uncomment both lines:
# hosted_zone_name = "eafoods.example.com"
# domain_name      = "api.eafoods.example.com"

alb_deletion_protection = true

service_min_count  = 2
service_max_count  = 6
use_fargate_spot   = false
container_insights = true
log_retention_days = 30

db_instance_class        = "db.t4g.small"
db_allocated_storage     = 20
db_max_allocated_storage = 100
db_multi_az              = true
# 14 days: covers bad data or a bad migration noticed up to two weeks later (a missed
# weekend plus a sprint). Backup storage up to the database's size is free, so the cost of
# going from 7 to 14 days is small at this size. Long-term retention would come from
# separate snapshots, not from stretching this window.
db_backup_retention_days    = 14
db_deletion_protection      = true
db_final_snapshot           = true # kept after a destroy; delete it by hand when no longer needed
secret_recovery_window_days = 30

alarm_emails = [] # TODO: on-call address(es)
