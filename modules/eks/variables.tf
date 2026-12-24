variable "cluster_name" {
  type = string
}
variable "private_subnet_ids" {
  type = list(string)
}
variable "admin_cidr" {
  type = string
}

variable "node_instance_type" {
  description = "AMD64 worker instance type eligible for AWS Free plan in eu-north-1; verify current eligibility before apply."
  type        = string
  default     = "m7i-flex.large"
  validation {
    condition     = contains(["m7i-flex.large", "c7i-flex.large"], var.node_instance_type)
    error_message = "Choose m7i-flex.large or c7i-flex.large (verified Free-eligible AMD64 types)."
  }
}
