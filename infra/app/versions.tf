terraform {
  required_version = ">= 1.11"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.7"
    }
  }

  # Partial config. The bucket comes from the command line and the key from
  # envs/<environment>.backend.hcl:
  #   terraform init -backend-config=envs/staging.backend.hcl \
  #                  -backend-config="bucket=ea-foods-tfstate-<account id>"
  backend "s3" {
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project     = "ea-foods"
      Environment = var.environment
      ManagedBy   = "terraform"
    }
  }
}
