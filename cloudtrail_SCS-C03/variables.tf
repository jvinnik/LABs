variable "aws_region" {
  description = "Home Region of the trail and both S3 buckets."
  type        = string
  default     = "us-east-1"

  validation {
    condition     = contains(["us-east-1", "us-west-2"], var.aws_region)
    error_message = "Choose us-east-1 or us-west-2 for the Pluralsight sandbox."
  }
}

variable "name_prefix" {
  description = "Prefix used for lab resource names."
  type        = string
  default     = "jojo-cloudtrail"

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{1,33}[a-z0-9]$", var.name_prefix))
    error_message = "Use 3-35 lowercase letters, digits, or hyphens, beginning and ending with a letter or digit."
  }
}

variable "expected_account_id" {
  description = "Optional 12-digit AWS account ID; prevents deployment into a different account."
  type        = string
  default     = null

  validation {
    condition     = var.expected_account_id == null ? true : can(regex("^[0-9]{12}$", var.expected_account_id))
    error_message = "Provide a 12-digit account ID or null."
  }
}

variable "force_destroy" {
  description = "LAB ONLY: permit Terraform to permanently delete S3 objects when destroying the lab."
  type        = bool
  default     = true
}
