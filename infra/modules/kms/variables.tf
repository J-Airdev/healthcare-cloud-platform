variable "name" {
  description = "Prefix for resource names, e.g. healthcare-platform-dev."
  type        = string
}

variable "deletion_window_in_days" {
  description = "Days between `terraform destroy` and permanent key deletion (7-30). The key can be recovered during this window."
  type        = number
  default     = 30

  validation {
    condition     = var.deletion_window_in_days >= 7 && var.deletion_window_in_days <= 30
    error_message = "deletion_window_in_days must be between 7 and 30."
  }
}
