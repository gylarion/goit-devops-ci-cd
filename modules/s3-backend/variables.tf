variable "bucket_name" {
  description = "Globally unique name of the state bucket."
  type        = string
}

variable "table_name" {
  description = "Name of the DynamoDB locking table."
  type        = string
}
