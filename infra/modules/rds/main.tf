# Private MySQL 8.4 instance. The master password is generated per run as an ephemeral value,
# so it never lands in Terraform state or plan files. It is written to RDS (write-only
# argument) and to Secrets Manager (by a local-exec step), and ECS injects it from there.
#
# Terraform never reads the secret back, so the read-only CI role used for `terraform plan`
# on pull requests needs no secretsmanager:GetSecretValue permission.
#
# Bump `password_version` to rotate: both the database and the secret get a new value, and
# the next deploy (or a forced new deployment) picks it up.

ephemeral "random_password" "master" {
  length  = 32
  special = true
  # RDS rejects '/', '@', '"' and spaces.
  override_special = "!#%^*()-_=+[]{}:?"
}

resource "aws_secretsmanager_secret" "master_password" {
  name                    = "${var.name}/db-password"
  description             = "Master password for the ${var.name} MySQL instance"
  recovery_window_in_days = var.secret_recovery_window_days
}

resource "terraform_data" "master_password_value" {
  triggers_replace = [aws_secretsmanager_secret.master_password.id, var.password_version]

  provisioner "local-exec" {
    # The value is piped on stdin, so it never appears in a process argument list.
    command = "printf '%s' \"$SECRET_VALUE\" | aws secretsmanager put-secret-value --region \"$AWS_REGION\" --secret-id \"$SECRET_ID\" --secret-string file:///dev/stdin > /dev/null"
    environment = {
      AWS_REGION   = var.region
      SECRET_ID    = aws_secretsmanager_secret.master_password.arn
      SECRET_VALUE = ephemeral.random_password.master.result
    }
  }
}

resource "aws_db_subnet_group" "this" {
  name       = var.name
  subnet_ids = var.subnet_ids
}

resource "aws_db_parameter_group" "this" {
  name   = var.name
  family = "mysql8.4"

  # Refuse unencrypted client connections.
  parameter {
    name  = "require_secure_transport"
    value = "1"
  }
}

resource "aws_db_instance" "this" {
  identifier     = var.name
  engine         = "mysql"
  engine_version = "8.4"
  instance_class = var.instance_class

  db_name             = var.db_name
  username            = var.username
  password_wo         = ephemeral.random_password.master.result
  password_wo_version = var.password_version

  allocated_storage     = var.allocated_storage
  max_allocated_storage = var.max_allocated_storage
  storage_type          = "gp3"
  storage_encrypted     = true

  db_subnet_group_name   = aws_db_subnet_group.this.name
  vpc_security_group_ids = [var.security_group_id]
  parameter_group_name   = aws_db_parameter_group.this.name
  publicly_accessible    = false
  multi_az               = var.multi_az
  ca_cert_identifier     = "rds-ca-rsa2048-g1"

  backup_retention_period   = var.backup_retention_days
  backup_window             = "02:00-03:00"
  maintenance_window        = "sun:03:30-sun:04:30"
  copy_tags_to_snapshot     = true
  delete_automated_backups  = false
  deletion_protection       = var.deletion_protection
  skip_final_snapshot       = !var.deletion_protection
  final_snapshot_identifier = var.deletion_protection ? "${var.name}-final" : null

  auto_minor_version_upgrade      = true
  enabled_cloudwatch_logs_exports = ["error", "slowquery"]

  # The secret must hold the new password before the database switches to it.
  depends_on = [terraform_data.master_password_value]
}
