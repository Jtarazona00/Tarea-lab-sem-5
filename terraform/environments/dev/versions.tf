terraform {
  required_version = ">= 1.7.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.50"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.4"
    }
    null = {
      source  = "hashicorp/null"
      version = "~> 3.2"
    }
  }

  # Uncomment and configure to use S3 remote state
  # backend "s3" {
  #   bucket = "your-terraform-state-bucket"
  #   key    = "image-processor/dev/terraform.tfstate"
  #   region = "us-east-1"
  # }
}

provider "aws" {
  region = "us-east-1"
  default_tags {
    tags = {
      Project     = "image-processor"
      Environment = "dev"
      ManagedBy   = "terraform"
    }
  }
}
