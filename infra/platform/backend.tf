terraform {
  required_version = ">= 1.11"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  backend "s3" {
    bucket       = "cdebite-tfstate-470926819326"
    key          = "platform/terraform.tfstate"
    region       = "eu-central-1"
    profile      = "platform"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region  = "eu-central-1"
  profile = "platform"
}