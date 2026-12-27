#!/usr/bin/env bash
# Shared setup, sourced by the verification and test scripts.
# Uses Terraform outputs rather than hard-coding resource names.
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$PROJECT_DIR"

for command in terraform aws; do
  command -v "$command" >/dev/null 2>&1 || {
    echo "Required command not found: $command" >&2
    exit 1
  }
done

export AWS_PAGER=""
AWS_REGION="$(terraform output -raw aws_region)"
ACCOUNT_ID="$(terraform output -raw aws_account_id)"
TRAIL_NAME="$(terraform output -raw trail_name)"
TRAIL_ARN="$(terraform output -raw trail_arn)"
LOG_BUCKET="$(terraform output -raw log_bucket_name)"
DATA_BUCKET="$(terraform output -raw data_bucket_name)"
export AWS_REGION AWS_DEFAULT_REGION="$AWS_REGION"

CURRENT_ACCOUNT="$(aws sts get-caller-identity --region "$AWS_REGION" --query Account --output text)"
if [[ "$CURRENT_ACCOUNT" != "$ACCOUNT_ID" ]]; then
  echo "Account mismatch: Terraform state=$ACCOUNT_ID; current credentials=$CURRENT_ACCOUNT." >&2
  echo "Use the matching sandbox credentials and Terraform working directory." >&2
  exit 1
fi

echo "Account: $ACCOUNT_ID | Region: $AWS_REGION | Trail: $TRAIL_NAME"
