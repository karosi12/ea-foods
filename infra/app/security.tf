# Security groups. Traffic allowed, and nothing else:
#
#   internet ──443/80──▶ alb ──8000──▶ orders-api ──3306──▶ rds
#                            └─3000──▶ notify-svc
#
# Tasks also need outbound HTTPS to reach ECR, CloudWatch Logs and Secrets Manager through
# the NAT gateway.

resource "aws_security_group" "alb" {
  name        = "${local.name}-alb"
  description = "Public HTTPS entry point"
  vpc_id      = module.network.vpc_id
}

resource "aws_security_group" "orders_api" {
  name        = "${local.name}-orders-api"
  description = "orders-api tasks"
  vpc_id      = module.network.vpc_id
}

resource "aws_security_group" "notify_svc" {
  name        = "${local.name}-notify-svc"
  description = "notify-svc tasks"
  vpc_id      = module.network.vpc_id
}

resource "aws_security_group" "rds" {
  name        = "${local.name}-rds"
  description = "MySQL, reachable only from orders-api"
  vpc_id      = module.network.vpc_id
}

# --- ALB -------------------------------------------------------------------------------

resource "aws_vpc_security_group_ingress_rule" "alb_https" {
  count = local.https_enabled ? 1 : 0

  security_group_id = aws_security_group.alb.id
  description       = "HTTPS from the internet"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

resource "aws_vpc_security_group_ingress_rule" "alb_http" {
  security_group_id = aws_security_group.alb.id
  description       = local.https_enabled ? "HTTP from the internet, redirected to HTTPS" : "HTTP from the internet"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
}

resource "aws_vpc_security_group_egress_rule" "alb_to_orders_api" {
  security_group_id            = aws_security_group.alb.id
  referenced_security_group_id = aws_security_group.orders_api.id
  ip_protocol                  = "tcp"
  from_port                    = local.orders_api_port
  to_port                      = local.orders_api_port
}

resource "aws_vpc_security_group_egress_rule" "alb_to_notify_svc" {
  security_group_id            = aws_security_group.alb.id
  referenced_security_group_id = aws_security_group.notify_svc.id
  ip_protocol                  = "tcp"
  from_port                    = local.notify_svc_port
  to_port                      = local.notify_svc_port
}

# --- orders-api ------------------------------------------------------------------------

resource "aws_vpc_security_group_ingress_rule" "orders_api_from_alb" {
  security_group_id            = aws_security_group.orders_api.id
  referenced_security_group_id = aws_security_group.alb.id
  ip_protocol                  = "tcp"
  from_port                    = local.orders_api_port
  to_port                      = local.orders_api_port
}

resource "aws_vpc_security_group_egress_rule" "orders_api_to_rds" {
  security_group_id            = aws_security_group.orders_api.id
  referenced_security_group_id = aws_security_group.rds.id
  ip_protocol                  = "tcp"
  from_port                    = 3306
  to_port                      = 3306
}

resource "aws_vpc_security_group_egress_rule" "orders_api_https" {
  security_group_id = aws_security_group.orders_api.id
  description       = "AWS APIs (ECR, Logs, Secrets Manager) via NAT"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

# --- notify-svc ------------------------------------------------------------------------

resource "aws_vpc_security_group_ingress_rule" "notify_svc_from_alb" {
  security_group_id            = aws_security_group.notify_svc.id
  referenced_security_group_id = aws_security_group.alb.id
  ip_protocol                  = "tcp"
  from_port                    = local.notify_svc_port
  to_port                      = local.notify_svc_port
}

resource "aws_vpc_security_group_egress_rule" "notify_svc_https" {
  security_group_id = aws_security_group.notify_svc.id
  description       = "AWS APIs (ECR, Logs) via NAT"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

# --- RDS -------------------------------------------------------------------------------

resource "aws_vpc_security_group_ingress_rule" "rds_from_orders_api" {
  security_group_id            = aws_security_group.rds.id
  referenced_security_group_id = aws_security_group.orders_api.id
  ip_protocol                  = "tcp"
  from_port                    = 3306
  to_port                      = 3306
}
