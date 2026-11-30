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
