variable "project" {
  description = "Project name, used as a prefix for every resource."
  type        = string
  default     = "healthcare-platform"
}

variable "environment" {
  description = "Deployment environment."
  type        = string

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be dev, staging or prod."
  }
}

variable "aws_region" {
  description = "AWS region for all resources."
  type        = string
  default     = "eu-west-1"
}

# --- Network ---------------------------------------------------------------

variable "vpc_cidr" {
  description = "VPC CIDR block; must not overlap with other environments."
  type        = string
}

variable "az_count" {
  description = "Number of Availability Zones."
  type        = number
  default     = 2
}

variable "nat_gateway_mode" {
  description = "none | single | per_az (see the network module)."
  type        = string
  default     = "none"
}

variable "enable_flow_logs" {
  description = "Enable VPC flow logs."
  type        = bool
  default     = true
}

variable "flow_log_retention_days" {
  description = "Retention for VPC flow logs."
  type        = number
  default     = 7
}

# --- Encryption --------------------------------------------------------------

variable "kms_deletion_window_days" {
  description = "Waiting period before a destroyed KMS key is permanently deleted (7-30)."
  type        = number
  default     = 30
}

# --- Database ------------------------------------------------------------------

variable "db_instance_class" {
  description = "RDS instance size."
  type        = string
  default     = "db.t4g.micro"
}

variable "db_multi_az" {
  description = "Synchronous standby in a second AZ with automatic failover."
  type        = bool
  default     = false
}

variable "db_backup_retention_days" {
  description = "Automated backup retention = point-in-time recovery window."
  type        = number
  default     = 7
}

variable "db_deletion_protection" {
  description = "Block deletion of the database."
  type        = bool
  default     = true
}

variable "db_skip_final_snapshot" {
  description = "Skip the final snapshot on deletion (throwaway environments only)."
  type        = bool
  default     = false
}

variable "db_apply_immediately" {
  description = "Apply DB changes immediately instead of in the maintenance window."
  type        = bool
  default     = false
}

# --- Storage -------------------------------------------------------------------

variable "s3_force_destroy" {
  description = "Allow destroy to delete non-empty buckets (throwaway environments only)."
  type        = bool
  default     = false
}

variable "s3_noncurrent_version_days" {
  description = "Days to keep old object versions."
  type        = number
  default     = 90
}

# --- Logging -------------------------------------------------------------------

variable "log_retention_days" {
  description = "Retention for service logs (RDS) in CloudWatch."
  type        = number
  default     = 30
}
