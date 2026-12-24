variable "node_instance_type" {
  description = "AMD64 worker instance type eligible for AWS Free plan in eu-north-1; verify current eligibility before apply."
  type        = string
  default     = "m7i-flex.large"
  validation {
    condition     = contains(["m7i-flex.large", "c7i-flex.large"], var.node_instance_type)
    error_message = "Choose m7i-flex.large or c7i-flex.large (verified Free-eligible AMD64 types)."
  }
}

variable "admin_cidr" {
  type        = string
  description = "Public IPv4 /32 for EKS API access."
  validation {
    condition     = can(cidrhost(var.admin_cidr, 0)) && endswith(var.admin_cidr, "/32")
    error_message = "Use an individual public IPv4 address with /32."
  }
}
variable "use_aurora" {
  type    = bool
  default = false
}
variable "db_instance_class" {
  description = "Standalone PostgreSQL RDS class for the final demo; Free-plan compatible default."
  type        = string
  default     = "db.t4g.micro"
}
variable "db_engine_version" {
  description = "Standalone PostgreSQL engine version verified orderable in eu-north-1."
  type        = string
  default     = "17.12"
}
variable "db_backup_retention_period" {
  description = "Automated backup retention in days for the final RDS demo; Free plan uses one day."
  type        = number
  default     = 1
  validation {
    condition     = var.db_backup_retention_period >= 1 && var.db_backup_retention_period <= 35
    error_message = "Backup retention must be 1 to 35 days; Free plan may limit the maximum."
  }
}
variable "db_deletion_protection" {
  type    = bool
  default = true
}
variable "db_skip_final_snapshot" {
  type    = bool
  default = false
}
module "vpc" {
  source             = "./modules/vpc"
  vpc_cidr_block     = "10.10.0.0/16"
  public_subnets     = ["10.10.1.0/24", "10.10.2.0/24", "10.10.3.0/24"]
  private_subnets    = ["10.10.4.0/24", "10.10.5.0/24", "10.10.6.0/24"]
  availability_zones = ["eu-north-1a", "eu-north-1b", "eu-north-1c"]
  vpc_name           = "final-devops-vpc"
}
module "ecr" {
  source       = "./modules/ecr"
  ecr_name     = "final-devops-django"
  scan_on_push = true
}
module "eks" {
  source             = "./modules/eks"
  cluster_name       = "final-devops-eks"
  private_subnet_ids = module.vpc.private_subnet_ids
  admin_cidr         = var.admin_cidr
  node_instance_type = var.node_instance_type
}
module "rds" {
  source                     = "./modules/rds"
  name                       = "final-devops-db"
  vpc_id                     = module.vpc.vpc_id
  subnet_ids                 = module.vpc.private_subnet_ids
  allowed_security_group_ids = [module.eks.cluster_security_group_id]
  use_aurora                 = var.use_aurora
  engine                     = "postgres"
  instance_class             = var.use_aurora ? null : var.db_instance_class
  engine_version             = var.use_aurora ? null : var.db_engine_version
  backup_retention_period    = var.db_backup_retention_period
  deletion_protection        = var.db_deletion_protection
  skip_final_snapshot        = var.db_skip_final_snapshot
}
