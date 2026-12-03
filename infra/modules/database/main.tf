# ---------------------------------------------------------------------------
# RDS for PostgreSQL — Task C of the brief.
#   automated backups + point-in-time recovery  -> backup_retention_period
#   encryption at rest                          -> storage_encrypted + kms_key_id
#   Multi-AZ                                    -> multi_az (variable per environment)
#   parameter group                             -> aws_db_parameter_group.this
#   connection pooling                          -> application level (ADR-003)
# ---------------------------------------------------------------------------

locals {
  identifier    = "${var.name}-postgres"
  major_version = split(".", var.engine_version)[0] # "17.4" -> "17"
}

# Which subnets RDS may place the primary and standby in: the private data tier.
resource "aws_db_subnet_group" "this" {
  name        = "${var.name}-db-subnets"
  description = "Private data subnets for ${local.identifier}"
  subnet_ids  = var.subnet_ids

  tags = { Name = "${var.name}-db-subnets" }
}

# Database engine settings. A custom group is needed to change any of them;
# the default group cannot be edited.
resource "aws_db_parameter_group" "this" {
  name        = "${var.name}-postgres${local.major_version}"
  family      = "postgres${local.major_version}"
  description = "PostgreSQL ${local.major_version} settings for ${var.name}"

  # Reject any connection that is not encrypted with TLS.
  parameter {
    name  = "rds.force_ssl"
    value = "1"
  }

  # Log any query slower than 1 second, to find performance problems.
  parameter {
    name  = "log_min_duration_statement"
    value = "1000"
  }

  # Log sessions that wait on locks longer than deadlock_timeout.
  parameter {
    name  = "log_lock_waits"
    value = "1"
  }

  # Changing the family (major upgrade) needs a new group before the old is removed.
  lifecycle {
    create_before_destroy = true
  }
}

# Pre-create the log groups RDS exports to, so we control retention.
# (If RDS created them, logs would be kept forever and cost grows.)
resource "aws_cloudwatch_log_group" "postgresql" {
  name              = "/aws/rds/instance/${local.identifier}/postgresql"
  retention_in_days = var.log_retention_days
}

resource "aws_cloudwatch_log_group" "upgrade" {
  name              = "/aws/rds/instance/${local.identifier}/upgrade"
  retention_in_days = var.log_retention_days
}

# Random suffix so each final snapshot has a unique name. Without it,
# re-creating and destroying the same environment twice would fail because
# a snapshot with that name already exists.
resource "random_id" "final_snapshot" {
  byte_length = 4
}

resource "aws_db_instance" "this" {
  identifier     = local.identifier
  engine         = "postgres"
  engine_version = var.engine_version
  instance_class = var.instance_class

  # --- Storage ------------------------------------------------------------
  storage_type          = "gp3"
  allocated_storage     = var.allocated_storage_gb
  max_allocated_storage = var.max_allocated_storage_gb
  storage_encrypted     = true
  kms_key_id            = var.kms_key_arn

  # --- Database and credentials -------------------------------------------
  db_name  = var.db_name
  username = var.master_username

  # RDS generates the password, stores it in Secrets Manager (encrypted with
  # our key) and rotates it every 7 days. It never appears in Terraform code
  # or state.
  manage_master_user_password   = true
  master_user_secret_kms_key_id = var.kms_key_arn

  # Lambdas log in with short-lived IAM tokens instead of passwords (ADR-002).
  iam_database_authentication_enabled = true

  # --- Network --------------------------------------------------------------
  db_subnet_group_name   = aws_db_subnet_group.this.name
  vpc_security_group_ids = var.security_group_ids
  publicly_accessible    = false
  multi_az               = var.multi_az

  parameter_group_name = aws_db_parameter_group.this.name

  # --- Backups and point-in-time recovery -----------------------------------
  backup_retention_period = var.backup_retention_days
  backup_window           = "01:00-02:00"         # UTC = 02:00-03:00 Lagos
  maintenance_window      = "sun:03:00-sun:04:00" # after the backup window
  copy_tags_to_snapshot   = true

  # Environments that keep a final snapshot also keep their automated backups
  # after deletion (prod); throwaway environments clean everything up (dev).
  delete_automated_backups  = var.skip_final_snapshot
  deletion_protection       = var.deletion_protection
  skip_final_snapshot       = var.skip_final_snapshot
  final_snapshot_identifier = var.skip_final_snapshot ? null : "${local.identifier}-final-${random_id.final_snapshot.hex}"

  # --- Operations -----------------------------------------------------------
  auto_minor_version_upgrade      = true
  apply_immediately               = var.apply_immediately
  enabled_cloudwatch_logs_exports = ["postgresql", "upgrade"]

  tags = { Name = local.identifier }

  depends_on = [
    aws_cloudwatch_log_group.postgresql,
    aws_cloudwatch_log_group.upgrade,
  ]
}
