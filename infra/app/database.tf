module "rds" {
  source = "../modules/rds"

  name              = local.name
  region            = var.region
  subnet_ids        = module.network.private_subnet_ids
  security_group_id = aws_security_group.rds.id

  db_name  = "orders"
  username = "orders_admin"

  instance_class        = var.db_instance_class
  allocated_storage     = var.db_allocated_storage
  max_allocated_storage = var.db_max_allocated_storage
  multi_az              = var.db_multi_az

  backup_retention_days = var.db_backup_retention_days
  deletion_protection   = var.db_deletion_protection
  final_snapshot        = var.db_final_snapshot

  password_version            = var.db_password_version
  secret_recovery_window_days = var.secret_recovery_window_days
}
