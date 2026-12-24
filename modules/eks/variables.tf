variable "cluster_name" {
  type = string
}
variable "private_subnet_ids" {
  type = list(string)
}
variable "admin_cidr" {
  type = string
}
