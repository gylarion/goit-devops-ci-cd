output "cluster_name" {
  value = module.eks.cluster_name
}
output "ecr_repository_url" {
  value = module.ecr.repository_url
}
output "database_endpoint" {
  value = module.rds.endpoint
}
output "database_port" {
  value = module.rds.port
}
output "database_name" {
  value = module.rds.database_name
}
output "master_secret_arn" {
  value = module.rds.master_secret_arn
}
output "public_subnet_ids" {
  value = module.vpc.public_subnet_ids
}
output "vpc_id" {
  value = module.vpc.vpc_id
}
