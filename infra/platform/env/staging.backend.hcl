# Backend settings for the staging environment.
# The bucket name is passed separately from $TF_STATE_BUCKET so the AWS
# account ID never appears in this public repository.
key          = "envs/staging/terraform.tfstate"
region       = "eu-west-1"
encrypt      = true
use_lockfile = true
