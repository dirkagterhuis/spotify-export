# Which Terraform and which provider versions this config works with.
# `~> 1.17.0` allows patch releases (1.17.x) but not 1.18, so a new minor version
# is an explicit choice. The exact provider build is pinned in .terraform.lock.hcl.
terraform {
  required_version = "~> 1.17.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}
