#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# Run Terraform for one environment of infra/platform.
#
#   scripts/tf.sh <dev|staging|prod> <command> [extra terraform args]
#
#   scripts/tf.sh dev init        # connect to envs/dev state
#   scripts/tf.sh dev plan        # plan with env/dev.tfvars, save dev.tfplan
#   scripts/tf.sh dev apply       # apply the saved dev.tfplan
#   scripts/tf.sh dev destroy     # tear dev down
#   scripts/tf.sh dev output      # any other command is passed straight through
#
# Requires: TF_STATE_BUCKET set to the bootstrap state bucket name.
# ---------------------------------------------------------------------------
set -euo pipefail

usage() {
  echo "Usage: $0 <dev|staging|prod> <init|plan|apply|destroy|other terraform command> [args]" >&2
  exit 1
}

[[ $# -lt 2 ]] && usage
ENV="$1"; shift
CMD="$1"; shift

case "$ENV" in
  dev|staging|prod) ;;
  *) echo "Unknown environment: $ENV" >&2; usage ;;
esac

: "${TF_STATE_BUCKET:?Set TF_STATE_BUCKET first, e.g. export TF_STATE_BUCKET=\$(terraform -chdir=infra/bootstrap output -raw state_bucket_name)}"

# Absolute path to infra/platform. On Git Bash, 'pwd -W' gives a Windows path
# (C:/...) that the Windows Terraform binary understands.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/../infra/platform" && (pwd -W 2>/dev/null || pwd))"

# Each environment gets its own .terraform data directory, so switching
# environments never mixes up which state backend you are connected to.
export TF_DATA_DIR="$ROOT/.terraform/$ENV"

tf() { terraform -chdir="$ROOT" "$@"; }

confirm_prod() {
  if [[ "$ENV" == "prod" ]]; then
    read -r -p "You are about to $CMD PROD. Type 'prod' to continue: " answer
    [[ "$answer" == "prod" ]] || { echo "Aborted."; exit 1; }
  fi
}

echo ">> [$ENV] terraform $CMD" >&2

case "$CMD" in
  init)
    tf init -reconfigure \
      -backend-config="env/$ENV.backend.hcl" \
      -backend-config="bucket=$TF_STATE_BUCKET" "$@"
    ;;
  plan)
    tf plan -var-file="env/$ENV.tfvars" -out="$ENV.tfplan" "$@"
    ;;
  apply)
    [[ -f "$ROOT/$ENV.tfplan" ]] || { echo "No $ENV.tfplan found. Run: $0 $ENV plan" >&2; exit 1; }
    confirm_prod
    tf apply "$ENV.tfplan" "$@"
    rm -f "$ROOT/$ENV.tfplan" # a plan is single-use; never re-apply a stale one
    ;;
  destroy)
    confirm_prod
    tf destroy -var-file="env/$ENV.tfvars" "$@"
    ;;
  *)
    tf "$CMD" "$@"
    ;;
esac
