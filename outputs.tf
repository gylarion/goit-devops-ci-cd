output "cluster_name" {
  value = module.eks.cluster_name
}
output "cluster_endpoint" {
  value = module.eks.cluster_endpoint
}
output "vpc_id" {
  value = data.terraform_remote_state.lesson5.outputs.vpc_id
}
output "public_subnet_ids" {
  value = data.terraform_remote_state.lesson5.outputs.public_subnet_ids
}
output "ecr_repository_url" {
  value = module.ecr.repository_url
}
