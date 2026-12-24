output "endpoint" {
  value = var.use_aurora ? aws_rds_cluster.main[0].endpoint : aws_db_instance.main[0].address
}
output "port" {
  value = local.port
}
output "database_name" {
  value = var.database_name
}
output "database_type" {
  value = local.actual_engine
}
output "master_secret_arn" {
  value = var.use_aurora ? aws_rds_cluster.main[0].master_user_secret[0].secret_arn : aws_db_instance.main[0].master_user_secret[0].secret_arn
}
output "security_group_id" {
  value = aws_security_group.db.id
}
