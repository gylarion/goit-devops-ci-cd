output "endpoint" {
  value = module.rds.endpoint
}
output "port" {
  value = module.rds.port
}
output "database_name" {
  value = module.rds.database_name
}
output "master_secret_arn" {
  value = module.rds.master_secret_arn
}
output "database_type" {
  value = module.rds.database_type
}
