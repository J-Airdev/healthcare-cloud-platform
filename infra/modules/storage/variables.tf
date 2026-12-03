variable "name" {
  description = "Prefix for resource names, e.g. healthcare-platform-dev."
  type        = string
}

variable "kms_key_arn" {
  description = "Customer-managed KMS key for the documents and reports buckets."
  type        = string
}

variable "force_destroy" {
  description = "Allow `terraform destroy` to delete buckets that still contain objects. true only for throwaway environments."
  type        = bool
  default     = false
}

variable "noncurrent_version_days" {
  description = "Days to keep old (overwritten or deleted) object versions before removing them."
  type        = number
  default     = 90
}

variable "report_retention_days" {
  description = "Days to keep generated reports."
  type        = number
  default     = 90
}

variable "cors_allowed_origins" {
  description = "Web origins allowed to upload/download documents directly from a browser using presigned URLs."
  type        = list(string)
  default     = []
}
