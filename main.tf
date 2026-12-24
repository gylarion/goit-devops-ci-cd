variable "bucket_name" {
  type        = string
  description = "Existing state bucket from lesson-5"
}
variable "use_aurora" {
  type    = bool
  default = false
}
variable "engine" {
  type    = string
  default = "postgres"
}
variable "engine_version" {
  type    = string
  default = null
}
variable "instance_class" {
  type    = string
  default = null
}
variable "multi_az" {
  type    = bool
  default = false
}
variable "name" {
  type    = string
  default = "lesson-db-module"
}
variable "deletion_protection" {
  type    = bool
  default = true
}
variable "skip_final_snapshot" {
  type    = bool
  default = false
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
data "terraform_remote_state" "lesson7" {
  backend = "s3"
  config = {
    bucket  = var.bucket_name
    key     = "lesson-7/terraform.tfstate"
    region  = "eu-north-1"
    encrypt = true
  }
}
data "aws_eks_cluster" "current" {
  name = data.terraform_remote_state.lesson7.outputs.cluster_name
}
module "rds" {
  source                     = "./modules/rds"
  name                       = var.name
  use_aurora                 = var.use_aurora
  engine                     = var.engine
  engine_version             = var.engine_version
  instance_class             = var.instance_class
  multi_az                   = var.multi_az
  deletion_protection        = var.deletion_protection
  skip_final_snapshot        = var.skip_final_snapshot
  vpc_id                     = data.terraform_remote_state.lesson5.outputs.vpc_id
  subnet_ids                 = data.terraform_remote_state.lesson5.outputs.private_subnet_ids
  allowed_security_group_ids = [data.aws_eks_cluster.current.vpc_config[0].cluster_security_group_id]
}
