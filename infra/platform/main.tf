locals {
  name = "${var.project}-${var.environment}" # e.g. healthcare-platform-dev
}

# --- Phase 2: network ---------------------------------------------------------

module "network" {
  source = "../modules/network"

  name                    = local.name
  vpc_cidr                = var.vpc_cidr
  az_count                = var.az_count
  nat_gateway_mode        = var.nat_gateway_mode
  enable_flow_logs        = var.enable_flow_logs
  flow_log_retention_days = var.flow_log_retention_days
}

module "security_groups" {
  source = "../modules/security-groups"

  name              = local.name
  vpc_id            = module.network.vpc_id            # output of one module ...
  s3_prefix_list_id = module.network.s3_prefix_list_id # ... becomes input of another
}

# --- Phase 3: data --------------------------------------------------------------

module "kms" {
  source = "../modules/kms"

  name                    = local.name
  deletion_window_in_days = var.kms_deletion_window_days
}

module "database" {
  source = "../modules/database"

  name               = local.name
  subnet_ids         = module.network.data_subnet_ids
  security_group_ids = [module.security_groups.db_sg_id]
  kms_key_arn        = module.kms.key_arn

  instance_class        = var.db_instance_class
  multi_az              = var.db_multi_az
  backup_retention_days = var.db_backup_retention_days
  deletion_protection   = var.db_deletion_protection
  skip_final_snapshot   = var.db_skip_final_snapshot
  apply_immediately     = var.db_apply_immediately
  log_retention_days    = var.log_retention_days
}

module "storage" {
  source = "../modules/storage"

  name                    = local.name
  kms_key_arn             = module.kms.key_arn
  force_destroy           = var.s3_force_destroy
  noncurrent_version_days = var.s3_noncurrent_version_days

  # Browsers on our own CloudFront site may upload with presigned URLs.
  cors_allowed_origins = ["https://${module.edge.domain_name}"]
}

module "edge" {
  source = "../modules/edge"

  name                               = local.name
  static_bucket_id                   = module.storage.static_bucket_id
  static_bucket_arn                  = module.storage.static_bucket_arn
  static_bucket_regional_domain_name = module.storage.static_bucket_regional_domain_name
}

# Later phases add modules here: ecs, lambdas, email, monitoring.
