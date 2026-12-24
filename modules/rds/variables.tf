variable "name" {
  type        = string
  description = "Unique resource identifier prefix, e.g. lesson-db-dev"
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{0,39}[a-z0-9]$", var.name)) && !strcontains(var.name, "--")
    error_message = "Use a lowercase identifier with 2–41 characters, starting with a letter."
  }
}
variable "use_aurora" {
  type        = bool
  description = "True creates an Aurora cluster; false creates RDS instance"
  default     = false
}
variable "engine" {
  type        = string
  description = "Database family: postgres or mysql. Aurora engine is derived automatically."
  default     = "postgres"
  validation {
    condition     = contains(["postgres", "mysql"], var.engine)
    error_message = "Engine must be postgres or mysql."
  }
}
variable "engine_version" {
  type        = string
  description = "Exact available version; null selects AWS default for chosen engine."
  default     = null
}
variable "instance_class" {
  type        = string
  description = "Class override; null selects db.t4g.medium for RDS or db.r6g.large for Aurora."
  default     = null
}
variable "multi_az" {
  type        = bool
  description = "Enable RDS Multi-AZ standby or Aurora reader in a second AZ."
  default     = false
}
variable "vpc_id" {
  type        = string
  description = "Existing VPC ID."
}
variable "subnet_ids" {
  type        = list(string)
  description = "Private subnet IDs covering at least two AZs."
  validation {
    condition     = length(distinct(var.subnet_ids)) >= 2
    error_message = "At least two distinct subnets are required."
  }
}
variable "allowed_security_group_ids" {
  type        = list(string)
  description = "Only these existing SGs can connect to DB. No public CIDR ingress."
  validation {
    condition     = length(var.allowed_security_group_ids) > 0
    error_message = "At least one client SG is required."
  }
}
variable "database_name" {
  type        = string
  description = "Initial database name"
  default     = "docker_homework"
  validation {
    condition     = can(regex("^[A-Za-z][A-Za-z0-9_]{0,30}$", var.database_name))
    error_message = "Specify an alphanumeric database name with optional underscores."
  }
}
variable "master_username" {
  type        = string
  description = "Administrative user; password managed by AWS Secrets Manager."
  default     = "dbadmin"
}
variable "allocated_storage" {
  type        = number
  description = "RDS gp3 initial GiB (Aurora manages storage independently)."
  default     = 20
  validation {
    condition     = var.allocated_storage >= 20
    error_message = "RDS storage must be at least 20 GiB."
  }
}
variable "max_connections" {
  type        = number
  description = "Maximum client sessions; tune relative to RAM."
  default     = 100
}
variable "log_statement" {
  type        = string
  description = "PostgreSQL SQL logging policy, not used for MySQL."
  default     = "ddl"
  validation {
    condition     = contains(["none", "ddl", "mod", "all"], var.log_statement)
    error_message = "Use none, ddl, mod, or all."
  }
}
variable "work_mem" {
  type        = number
  description = "PostgreSQL work_mem in KiB."
  default     = 4096
}
variable "deletion_protection" {
  type        = bool
  description = "Protect database from accidental deletion."
  default     = true
}
variable "skip_final_snapshot" {
  type        = bool
  description = "Skip final snapshot only for explicitly disposable data."
  default     = false
}
variable "backup_retention_period" {
  type        = number
  description = "Automated backup retention in days."
  default     = 7
  validation {
    condition     = var.backup_retention_period >= 1 && var.backup_retention_period <= 35
    error_message = "Retention must be 1 to 35 days."
  }
}
