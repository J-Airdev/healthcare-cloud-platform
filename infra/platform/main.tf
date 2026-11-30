locals {
  name = "${var.project}-${var.environment}" # e.g. healthcare-platform-dev
}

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

# Later phases add modules here: database, storage, ecs, lambdas, email, monitoring.
