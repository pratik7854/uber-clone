provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "Uber-Clone"
      Environment = var.environment
      ManagedBy   = "Terraform"
      Owner       = "pratik7854"
    }
  }
}
