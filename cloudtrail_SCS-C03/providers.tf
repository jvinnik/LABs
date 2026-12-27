terraform {
  required_version = ">= 1.5.0, < 2.0.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region

  # Optional guard against deploying to the wrong account.
  allowed_account_ids = var.expected_account_id == null ? null : [var.expected_account_id]
}
