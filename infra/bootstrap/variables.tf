variable "project" {
  description = "Short project name, used as a prefix for resource names."
  type        = string
  default     = "healthcare-platform"
}

variable "region" {
  description = "AWS region for all project resources."
  type        = string
  default     = "eu-west-1"
}

variable "monthly_budget_usd" {
  description = "Monthly cost ceiling for the whole AWS account, in USD."
  type        = number
  default     = 25
}

variable "budget_alert_emails" {
  description = "Email addresses that receive budget alerts."
  type        = list(string)

  validation {
    condition     = length(var.budget_alert_emails) > 0
    error_message = "Provide at least one email address for budget alerts."
  }
}
