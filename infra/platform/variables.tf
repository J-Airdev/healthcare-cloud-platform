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
