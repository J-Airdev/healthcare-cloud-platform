variable "name" {
  description = "Prefix for resource names, e.g. healthcare-platform-dev."
  type        = string
}

variable "vpc_id" {
  description = "VPC to create the security groups in."
  type        = string
}

variable "s3_prefix_list_id" {
  description = "Prefix list ID of the S3 gateway endpoint (from the network module)."
  type        = string
}

variable "app_port" {
  description = "Port the FastAPI container listens on."
  type        = number
  default     = 8000
}

variable "db_port" {
  description = "PostgreSQL port."
  type        = number
  default     = 5432
}
