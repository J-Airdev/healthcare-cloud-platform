variable "name" {
  description = "Prefix for resource names, e.g. healthcare-platform-dev."
  type        = string
}

variable "subnet_ids" {
  description = "Private data subnets (from the network module), one per AZ."
  type        = list(string)
}

variable "security_group_ids" {
  description = "Security groups for the DB instance (the db-sg from the security-groups module)."
  type        = list(string)
}

variable "kms_key_arn" {
  description = "Customer-managed KMS key for storage, snapshots and the master password secret."
  type        = string
}

variable "engine_version" {
  description = "PostgreSQL major version. RDS picks the latest minor version and upgrades minors automatically."
  type        = string
  default     = "17"
}

variable "instance_class" {
  description = "DB instance size."
  type        = string
  default     = "db.t4g.micro"
}

variable "allocated_storage_gb" {
  description = "Initial storage size."
  type        = number
  default     = 20
}

variable "max_allocated_storage_gb" {
  description = "Storage autoscaling ceiling; RDS grows the disk automatically up to this size."
  type        = number
  default     = 50
}

variable "db_name" {
  description = "Name of the application database created at launch."
  type        = string
  default     = "healthcare"
}

variable "master_username" {
  description = "Administrator login. The password is generated and stored in Secrets Manager by RDS."
  type        = string
  default     = "hc_admin"
}

variable "multi_az" {
  description = "Run a synchronous standby in a second AZ with automatic failover."
  type        = bool
  default     = false
}

variable "backup_retention_days" {
  description = "Days of automated backups to keep; also the point-in-time recovery window (1-35)."
  type        = number
  default     = 7

  validation {
    condition     = var.backup_retention_days >= 1 && var.backup_retention_days <= 35
    error_message = "backup_retention_days must be 1-35. 0 would disable backups and point-in-time recovery."
  }
}

variable "deletion_protection" {
  description = "Block deletion of the instance until this is switched off."
  type        = bool
  default     = true
}

variable "skip_final_snapshot" {
  description = "If false, RDS takes a final snapshot when the instance is deleted."
  type        = bool
  default     = false
}

variable "apply_immediately" {
  description = "Apply changes now (true) or in the next maintenance window (false)."
  type        = bool
  default     = false
}

variable "log_retention_days" {
  description = "Retention for PostgreSQL logs exported to CloudWatch."
  type        = number
  default     = 30
}
