variable "bucket_name" {
  type        = string
  description = "Existing lesson-5 Terraform state bucket."
}
variable "admin_cidr" {
  type        = string
  description = "Your actual public IP /32 for kubectl access; no world-open API."
  validation {
    condition     = can(cidrhost(var.admin_cidr, 0)) && endswith(var.admin_cidr, "/32")
    error_message = "Provide your public IPv4 address with /32."
  }
}

data "terraform_remote_state" "lesson5" {
  backend = "s3"
  config = {
    bucket  = var.bucket_name
    key     = "lesson-5/terraform.tfstate"
    region  = "eu-north-1"
    encrypt = true
  }
}

module "eks" {
  source             = "./modules/eks"
  cluster_name       = "lesson-7-eks"
  private_subnet_ids = data.terraform_remote_state.lesson5.outputs.private_subnet_ids
  admin_cidr         = var.admin_cidr
}

module "ecr" {
  source       = "./modules/ecr"
  ecr_name     = "lesson-7-django"
  scan_on_push = true
}
