terraform {
  required_version = "~> 1.17" # 1.17 or newer, but below 2.0

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0" # 6.0 or newer, but below 7.0
    }
  }
}

provider "aws" {
  # The only region this account's service control policy allowed us to use.
  region = "eu-north-1"

  # No keys here. In each new terminal window: export AWS_PROFILE=tf-course
}

resource "aws_s3_bucket" "state" {
    bucket = "arsen-tfstate-926119236392"
    lifecycle {
      prevent_destroy = true
    }
}

resource "aws_s3_bucket_versioning" "state" {
    bucket = aws_s3_bucket.state.id
    versioning_configuration {
      status = "Enabled"
    }
}

resource "aws_s3_bucket_public_access_block" "state" {
    bucket                  = aws_s3_bucket.state.id
    block_public_acls       = true
    block_public_policy     = true
    ignore_public_acls      = true
    restrict_public_buckets = true
}
