terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }

  # Partial backend configuration: the bucket, key and region are supplied at
  # `terraform init` time from env/<env>.backend.hcl and $TF_STATE_BUCKET
  # (see scripts/tf.sh). One codebase, one state file per environment.
  backend "s3" {}
}
