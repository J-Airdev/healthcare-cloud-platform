variable "name" {
  description = "Prefix for resource names, e.g. healthcare-platform-dev."
  type        = string
}

variable "static_bucket_id" {
  description = "Name of the static assets bucket (from the storage module)."
  type        = string
}

variable "static_bucket_arn" {
  description = "ARN of the static assets bucket."
  type        = string
}

variable "static_bucket_regional_domain_name" {
  description = "Regional domain of the static bucket, e.g. bucket.s3.eu-west-1.amazonaws.com."
  type        = string
}

variable "price_class" {
  description = <<-EOT
    Which CloudFront edge locations to use:
      PriceClass_100 = North America and Europe only (cheapest)
      PriceClass_200 = adds Asia, the Middle East and Africa (includes Lagos)
      PriceClass_All = every edge location
  EOT
  type        = string
  default     = "PriceClass_200"
}
