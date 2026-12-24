terraform {
  required_version = ">= 1.10, < 2.0"
  required_providers {
    aws = { source = "hashicorp/aws", version = ">= 5.0, < 7.0" }
  }
}
provider "aws" {
  region = "eu-north-1"
}
variable "bucket_name" {
  type        = string
  description = "Globally unique final-project state bucket name"
}
module "s3_backend" {
  source      = "../modules/s3-backend"
  bucket_name = var.bucket_name
  table_name  = "final-devops-locks"
}
output "bucket_url" {
  value = module.s3_backend.bucket_url
}
