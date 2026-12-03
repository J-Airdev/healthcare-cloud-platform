output "instance_identifier" {
  value = aws_db_instance.this.identifier
}

output "address" {
  description = "DNS name of the database (no port)."
  value       = aws_db_instance.this.address
}

output "port" {
  value = aws_db_instance.this.port
}

output "db_name" {
  value = aws_db_instance.this.db_name
}

output "master_username" {
  value = aws_db_instance.this.username
}

output "master_user_secret_arn" {
  description = "Secrets Manager secret holding the generated master password."
  value       = aws_db_instance.this.master_user_secret[0].secret_arn
}

output "resource_id" {
  description = "DbiResourceId; needed to build rds-db:connect IAM policy ARNs for IAM database authentication."
  value       = aws_db_instance.this.resource_id
}

output "subnet_group_name" {
  value = aws_db_subnet_group.this.name
}

output "parameter_group_name" {
  value = aws_db_parameter_group.this.name
}
