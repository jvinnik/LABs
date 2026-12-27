locals {
  account_id = data.aws_caller_identity.current.account_id
  partition  = data.aws_partition.current.partition

  trail_name       = var.name_prefix
  trail_arn        = "arn:${local.partition}:cloudtrail:${var.aws_region}:${local.account_id}:trail/${local.trail_name}"
  log_bucket_name  = "${var.name_prefix}-logs-${local.account_id}"
  data_bucket_name = "${var.name_prefix}-data-${local.account_id}"

  common_tags = {
    Project   = "jojo-cloudtrail-lab"
    ManagedBy = "Terraform"
    Purpose   = "SCS-C03"
  }
}
