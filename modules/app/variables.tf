variable "env" {
  description = "Environment name, used in resource names and tags."
  type        = string

  validation {
    condition     = contains(["dev", "prod"], var.env)
    error_message = "env must be dev or prod."
  }
}

locals {
  prefix = "arsen-${var.env}"
}

# Maps of availability zone => IP range.
# A map instead of a set, because each subnet needs two values.
# Ranges must fit inside the VPC (10.0.0.0/16) and must not overlap.
# 10.0.1.0/24 = every address starting "10.0.1.".
variable "public_subnets" {
  description = "Public subnets: availability zone => IP range."
  type        = map(string)
  default = {
    "eu-north-1a" = "10.0.1.0/24"
    "eu-north-1b" = "10.0.2.0/24"
  }
}

variable "private_subnets" {
  description = "Private subnets: availability zone => IP range."
  type        = map(string)
  default = {
    "eu-north-1a" = "10.0.3.0/24"
    "eu-north-1b" = "10.0.4.0/24"
  }
}

variable "buckets" {
  description = "Short names of the buckets to create."

  # A set has no order and no duplicates, and for_each accepts it directly.
  # For a list, you'd write: for_each = toset(var.some_list)
  type    = set(string)
  default = ["logs", "uploads", "backups"]
}

variable "desired_count" {
  type    = number
  default = 1
}
