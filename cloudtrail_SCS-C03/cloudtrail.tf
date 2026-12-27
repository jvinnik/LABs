resource "aws_cloudtrail" "main" {
  name                          = local.trail_name
  s3_bucket_name                = aws_s3_bucket.logs.id
  is_multi_region_trail         = true
  include_global_service_events = true
  enable_log_file_validation    = true
  enable_logging                = true
  is_organization_trail         = false

  # v1: management events only, both read and write.
  # v2 will replace this block with advanced_event_selector blocks.
  event_selector {
    read_write_type           = "All"
    include_management_events = true
  }

  tags = merge(local.common_tags, {
    Name = local.trail_name
  })

  depends_on = [
    aws_s3_bucket_policy.cloudtrail_delivery,
    aws_s3_bucket_server_side_encryption_configuration.logs
  ]
}
