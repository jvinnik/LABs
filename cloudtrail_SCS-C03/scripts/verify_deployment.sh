#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lab_env.sh"

# Optional --wait polls for the first log for up to 10 minutes.
# Digest availability is reported separately and is not a deployment failure.
WAIT=false
if [[ "${1:-}" == "--wait" ]]; then
  WAIT=true
elif [[ $# -ne 0 ]]; then
  echo "Usage: $0 [--wait]" >&2
  exit 1
fi
if [[ $# -gt 1 ]]; then
  echo "Usage: $0 [--wait]" >&2
  exit 1
fi

check_true() {
  local description="$1"
  local value="$2"
  case "$value" in
    True|true) echo "PASS: $description" ;;
    *) echo "FAIL: $description (returned: $value)" >&2; exit 1 ;;
  esac
}

echo
echo "=== CloudTrail configuration ==="
aws cloudtrail describe-trails --trail-name-list "$TRAIL_ARN" \
  --no-include-shadow-trails --region "$AWS_REGION" --output json

check_true "Multi-region trail, global service events, and digest generation enabled" \
  "$(aws cloudtrail describe-trails --trail-name-list "$TRAIL_ARN" \
      --no-include-shadow-trails --region "$AWS_REGION" \
      --query 'trailList[0].IsMultiRegionTrail && trailList[0].IncludeGlobalServiceEvents && trailList[0].LogFileValidationEnabled && !trailList[0].IsOrganizationTrail' \
      --output text)"

actual_bucket="$(aws cloudtrail describe-trails --trail-name-list "$TRAIL_ARN" \
  --no-include-shadow-trails --region "$AWS_REGION" --query 'trailList[0].S3BucketName' --output text)"
[[ "$actual_bucket" == "$LOG_BUCKET" ]] || { echo "FAIL: Wrong trail destination." >&2; exit 1; }
echo "PASS: Correct dedicated log bucket"

echo
echo "=== Logging status ==="
aws cloudtrail get-trail-status --name "$TRAIL_ARN" --region "$AWS_REGION" --output json

check_true "Trail is actively logging" \
  "$(aws cloudtrail get-trail-status --name "$TRAIL_ARN" --region "$AWS_REGION" \
      --query 'IsLogging' --output text)"

echo
echo "=== Event selectors ==="
aws cloudtrail get-event-selectors --trail-name "$TRAIL_ARN" --region "$AWS_REGION" --output json

check_true "All management events enabled, data events disabled" \
  "$(aws cloudtrail get-event-selectors --trail-name "$TRAIL_ARN" --region "$AWS_REGION" \
      --query 'length(EventSelectors || `[]`) == `1` && EventSelectors[0].IncludeManagementEvents && EventSelectors[0].ReadWriteType == `"All"` && length(EventSelectors[0].DataResources || `[]`) == `0` && length(EventSelectors[0].ExcludeManagementEventSources || `[]`) == `0`' \
      --output text)"

echo
echo "=== S3 security settings ==="
for bucket in "$LOG_BUCKET" "$DATA_BUCKET"; do
  check_true "All four public access blocks enabled: $bucket" \
    "$(aws s3api get-public-access-block --bucket "$bucket" --region "$AWS_REGION" \
        --query 'PublicAccessBlockConfiguration.BlockPublicAcls && PublicAccessBlockConfiguration.IgnorePublicAcls && PublicAccessBlockConfiguration.BlockPublicPolicy && PublicAccessBlockConfiguration.RestrictPublicBuckets' \
        --output text)"

  encryption="$(aws s3api get-bucket-encryption --bucket "$bucket" --region "$AWS_REGION" \
    --query 'ServerSideEncryptionConfiguration.Rules[0].ApplyServerSideEncryptionByDefault.SSEAlgorithm' --output text)"
  [[ "$encryption" == "AES256" ]] || { echo "FAIL: Unexpected encryption on $bucket: $encryption" >&2; exit 1; }
  echo "PASS: SSE-S3 (AES256): $bucket"
done

echo
echo "=== CloudTrail bucket policy ==="
aws s3api get-bucket-policy --bucket "$LOG_BUCKET" --region "$AWS_REGION" --query Policy --output text

echo
echo "=== S3 log delivery ==="
log_prefix="AWSLogs/${ACCOUNT_ID}/CloudTrail/"
digest_prefix="AWSLogs/${ACCOUNT_ID}/CloudTrail-Digest/"
deadline=$((SECONDS + 600))

while true; do
  count="$(aws s3api list-objects-v2 --bucket "$LOG_BUCKET" \
    --prefix "$log_prefix" --max-keys 1 --no-paginate --region "$AWS_REGION" \
    --query 'KeyCount' --output text)"
  if [[ "$count" == "1" ]]; then
    echo "PASS: CloudTrail log file(s) found."
    aws s3 ls "s3://${LOG_BUCKET}/${log_prefix}" --recursive --human-readable --region "$AWS_REGION"
    break
  fi
  if [[ "$WAIT" != true || "$SECONDS" -ge "$deadline" ]]; then
    echo "PENDING: No CloudTrail log files yet. Wait and rerun verification."
    break
  fi
  echo "Waiting for first CloudTrail log file (checking every 30 seconds)..."
  sleep 30
done

delivery_error="$(aws cloudtrail get-trail-status --name "$TRAIL_ARN" --region "$AWS_REGION" \
  --query 'LatestDeliveryError' --output text)"
case "$delivery_error" in
  None|null|"") ;;
  *) echo "FAIL: CloudTrail reports a delivery error: $delivery_error" >&2; exit 1 ;;
esac

echo
echo "=== Digest delivery ==="
digest_count="$(aws s3api list-objects-v2 --bucket "$LOG_BUCKET" \
  --prefix "$digest_prefix" --max-keys 1 --no-paginate --region "$AWS_REGION" \
  --query 'KeyCount' --output text)"
if [[ "$digest_count" == "1" ]]; then
  echo "PASS: Digest file(s) found. Cryptographic validation is a separate test."
  aws s3 ls "s3://${LOG_BUCKET}/${digest_prefix}" --recursive --human-readable --region "$AWS_REGION"
else
  echo "PENDING: Digest files normally begin arriving after about one hour."
fi

digest_error="$(aws cloudtrail get-trail-status --name "$TRAIL_ARN" --region "$AWS_REGION" \
  --query 'LatestDigestDeliveryError' --output text)"
case "$digest_error" in
  None|null|"") ;;
  *) echo "FAIL: CloudTrail reports a digest delivery error: $digest_error" >&2; exit 1 ;;
esac

echo
if [[ "$count" == "1" ]]; then
  echo "Foundational configuration verified and log delivery observed."
else
  echo "Configuration verified; end-to-end log delivery is still pending."
  exit 2
fi
