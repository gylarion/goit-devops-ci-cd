variable "node_instance_type" {
  description = "AMD64 worker instance type eligible for AWS Free plan in eu-north-1; verify current eligibility before apply."
  type        = string
  default     = "m7i-flex.large"
  validation {
    condition     = contains(["m7i-flex.large", "c7i-flex.large"], var.node_instance_type)
    error_message = "Choose m7i-flex.large or c7i-flex.large (verified Free-eligible AMD64 types)."
  }
}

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
  node_instance_type = var.node_instance_type
}

module "ecr" {
  source       = "./modules/ecr"
  ecr_name     = "lesson-7-django"
  scan_on_push = true
}
