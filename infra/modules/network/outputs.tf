output "vpc_id" {
  value = aws_vpc.this.id
}

output "vpc_cidr" {
  value = aws_vpc.this.cidr_block
}

output "availability_zones" {
  value = local.azs
}

output "public_subnet_ids" {
  description = "ALB, NAT Gateways, and ECS tasks in dev."
  value       = aws_subnet.public[*].id
}

output "app_subnet_ids" {
  description = "ECS tasks in staging/prod, and VPC-attached Lambdas."
  value       = aws_subnet.app[*].id
}

output "data_subnet_ids" {
  description = "RDS subnet group."
  value       = aws_subnet.data[*].id
}

output "app_route_table_ids" {
  value = aws_route_table.app[*].id
}

output "s3_prefix_list_id" {
  description = "Managed prefix list for S3, used in security group rules for the gateway endpoint."
  value       = aws_vpc_endpoint.s3.prefix_list_id
}

output "nat_gateway_ids" {
  value = aws_nat_gateway.this[*].id
}
