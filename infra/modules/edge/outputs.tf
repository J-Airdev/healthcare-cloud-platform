output "domain_name" {
  description = "Public HTTPS address, e.g. d1234abcd.cloudfront.net."
  value       = aws_cloudfront_distribution.this.domain_name
}

output "distribution_id" {
  description = "Needed for cache invalidations."
  value       = aws_cloudfront_distribution.this.id
}

output "distribution_arn" {
  value = aws_cloudfront_distribution.this.arn
}
