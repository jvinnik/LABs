output "aws_region" {
  description = "Home Region of the CloudTrail trail."
  value       = var.aws_region
}

output "aws_account_id" {
  description = "AWS account in which the lab was provisioned."
  value       = local.account_id
}

output "trail_name" {
  description = "CloudTrail trail name."
  value       = aws_cloudtrail.main.name
}

output "trail_arn" {
  description = "ARN of the CloudTrail trail."
  value       = aws_cloudtrail.main.arn
}

output "log_bucket_name" {
  description = "Dedicated CloudTrail log bucket."
  value       = aws_s3_bucket.logs.id
}

output "data_bucket_name" {
  description = "Test workload bucket."
  value       = aws_s3_bucket.data.id
}

output "log_prefix" {
  description = "S3 URI containing regional CloudTrail log files."
  value       = "s3://${aws_s3_bucket.logs.id}/AWSLogs/${local.account_id}/CloudTrail/"
}

output "digest_prefix" {
  description = "S3 URI containing regional CloudTrail digest files."
  value       = "s3://${aws_s3_bucket.logs.id}/AWSLogs/${local.account_id}/CloudTrail-Digest/"
}
