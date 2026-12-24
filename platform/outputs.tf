output "cluster_name" {
  value = data.aws_eks_cluster.current.name
}
output "ecr_repository_url" {
  value = local.ecr_url
}
output "jenkins_access" {
  value = module.jenkins.access
}
output "argocd_access" {
  value = module.argo_cd.access
}
output "grafana_access" {
  value = module.monitoring.grafana_access
}
output "prometheus_access" {
  value = module.monitoring.prometheus_access
}
