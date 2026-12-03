output "vpc_id" {
  value = module.network.vpc_id
}

output "availability_zones" {
  value = module.network.availability_zones
}

output "public_subnet_ids" {
  value = module.network.public_subnet_ids
}

output "app_subnet_ids" {
  value = module.network.app_subnet_ids
}

output "data_subnet_ids" {
  value = module.network.data_subnet_ids
}

output "security_group_ids" {
  value = {
    alb    = module.security_groups.alb_sg_id
    app    = module.security_groups.app_sg_id
    lambda = module.security_groups.lambda_sg_id
    db     = module.security_groups.db_sg_id
  }
}

# --- Phase 3 -------------------------------------------------------------------

output "kms_key_alias" {
  value = module.kms.alias_name
}

output "db_instance_identifier" {
  value = module.database.instance_identifier
}

output "db_address" {
  value = module.database.address
}

output "db_port" {
  value = module.database.port
}

output "db_name" {
  value = module.database.db_name
}

output "db_master_secret_arn" {
  value = module.database.master_user_secret_arn
}

output "db_subnet_group_name" {
  value = module.database.subnet_group_name
}

output "db_parameter_group_name" {
  value = module.database.parameter_group_name
}

output "bucket_names" {
  value = module.storage.bucket_names
}

# Individual names, so shell scripts can use `output -raw` without a JSON parser.
output "documents_bucket" {
  value = module.storage.bucket_names["documents"]
}

output "reports_bucket" {
  value = module.storage.bucket_names["reports"]
}

output "static_bucket" {
  value = module.storage.bucket_names["static"]
}

output "cloudfront_domain" {
  description = "Open https://<this> in a browser."
  value       = module.edge.domain_name
}

output "cloudfront_distribution_id" {
  value = module.edge.distribution_id
}
