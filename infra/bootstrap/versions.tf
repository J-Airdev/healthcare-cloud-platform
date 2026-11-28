terraform {
  # 1.10+ is required for native S3 state locking (use_lockfile), so no DynamoDB lock table is needed.
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # The bootstrap stack keeps LOCAL state on purpose: it creates the bucket
  # that every other stack uses for remote state (chicken-and-egg problem).
  # terraform.tfstate for this folder is git-ignored.
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project     = var.project
      ManagedBy   = "terraform"
      Stack       = "bootstrap"
      Environment = "shared"
      
    }
  }
}
