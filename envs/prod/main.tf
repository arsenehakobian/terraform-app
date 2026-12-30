terraform {
  required_version = "~> 1.17" # 1.17 or newer, but below 2.0

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0" # 6.0 or newer, but below 7.0
    }
  }

  backend "s3" {
    bucket       = "arsen-tfstate-926119236392"
    key          = "app/prod/terraform.tfstate"
    region       = "eu-north-1"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  # The only region this account's service control policy allowed us to use.
  region = "eu-north-1"

  # No keys here. In each new terminal window: export AWS_PROFILE=tf-course
}

module "app" {
  source        = "../../modules/app"
  env           = "prod"
  desired_count = 2
}

output "dns_name" {
  description = "DNS name of the module"
  value       = module.app.dns_name
}

output "db_address" {
  description = "DB address"
  value       = module.app.db_address
}
