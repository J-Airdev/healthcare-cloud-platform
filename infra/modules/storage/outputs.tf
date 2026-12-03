output "bucket_names" {
  description = "Map of bucket purpose to bucket name."
  value       = { for k, b in aws_s3_bucket.this : k => b.id }
}

output "bucket_arns" {
  description = "Map of bucket purpose to bucket ARN (for IAM policies)."
  value       = { for k, b in aws_s3_bucket.this : k => b.arn }
}

output "static_bucket_id" {
  value = aws_s3_bucket.this["static"].id
}

output "static_bucket_arn" {
  value = aws_s3_bucket.this["static"].arn
}

output "static_bucket_regional_domain_name" {
  description = "Regional S3 endpoint used as the CloudFront origin (required for Origin Access Control)."
  value       = aws_s3_bucket.this["static"].bucket_regional_domain_name
}
