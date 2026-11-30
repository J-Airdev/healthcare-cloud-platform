provider "aws" {
  region = var.aws_region

  # Applied to every resource; used for cost reports and finding resources.
  default_tags {
    tags = {
      Project     = var.project
      Environment = var.environment
      ManagedBy   = "terraform"
      Repository  = "github.com/J-Airdev/healthcare-cloud-platform"
    }
  }
}
