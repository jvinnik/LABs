#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lab_env.sh"

# Refuse to run if logging is off or if the workload bucket is the archive.
logging="$(aws cloudtrail get-trail-status --name "$TRAIL_ARN" --region "$AWS_REGION" \
  --query IsLogging --output text)"
case "$logging" in
  True|true) ;;
  *) echo "Trail is not logging; start it before generating events." >&2; exit 1 ;;
esac
[[ "$DATA_BUCKET" != "$LOG_BUCKET" ]] || { echo "Refusing to write into the log archive." >&2; exit 1; }

temp_dir="$(mktemp -d "${TMPDIR:-/tmp}/jojo-ct.XXXXXXXX")"
key="lab-tests/$(date -u +%Y%m%dT%H%M%SZ)-$(basename "$temp_dir").txt"
uploaded=false

cleanup() {
  if [[ "$uploaded" == true ]]; then
    aws s3api delete-object --bucket "$DATA_BUCKET" --key "$key" \
      --region "$AWS_REGION" >/dev/null 2>&1 || \
      echo "Warning: test object cleanup failed: s3://${DATA_BUCKET}/${key}" >&2
  fi
  rm -rf "$temp_dir"
}
trap cleanup EXIT

echo
echo "=== Management events ==="
aws s3api list-buckets --region "$AWS_REGION" --query 'Buckets[].Name' --output table
aws s3api get-bucket-encryption --bucket "$DATA_BUCKET" --region "$AWS_REGION" --output json

# Reapply the Terraform-managed SSE-S3 configuration to generate a management
# write API request without introducing configuration drift.
aws s3api put-bucket-encryption --bucket "$DATA_BUCKET" --region "$AWS_REGION" \
  --server-side-encryption-configuration '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'

echo
echo "=== S3 object data events ==="
printf 'CloudTrail SCS-C03 test: %s\n' "$(date -u +%FT%TZ)" > "$temp_dir/test.txt"

aws s3api put-object --bucket "$DATA_BUCKET" --key "$key" \
  --body "$temp_dir/test.txt" --region "$AWS_REGION" --output json
uploaded=true

aws s3api get-object --bucket "$DATA_BUCKET" --key "$key" \
  --region "$AWS_REGION" "$temp_dir/downloaded.txt" --output json

cmp "$temp_dir/test.txt" "$temp_dir/downloaded.txt"
echo "PASS: Downloaded object matches original."

aws s3api delete-object --bucket "$DATA_BUCKET" --key "$key" --region "$AWS_REGION"
uploaded=false

echo
echo "Generated at UTC: $(date -u +%FT%TZ)"
echo "Test key: $key"
echo "v1 expectation: management events are recorded; object-level data events are not."
echo "Allow several minutes for delivery, then run scripts/verify_deployment.sh."
