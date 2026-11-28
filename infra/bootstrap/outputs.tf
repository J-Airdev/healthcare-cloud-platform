output "state_bucket_name" {
  description = "Use this as the `bucket` value in every environment's backend block."
  value       = aws_s3_bucket.tfstate.id
}

output "region" {
  value = var.region
}

output "backend_snippet" {
  description = "Paste into infra/envs/<env>/backend.tf (change the key per environment)."
  value       = <<-EOT
    terraform {
      backend "s3" {
        bucket       = "${aws_s3_bucket.tfstate.id}"
        key          = "envs/dev/terraform.tfstate"
        region       = "${var.region}"
        encrypt      = true
        use_lockfile = true
      }
    }
  EOT
}
