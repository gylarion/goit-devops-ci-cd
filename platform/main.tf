variable "bucket_name" {
  type = string
}
variable "jenkins_chart_version" {
  type = string
}
variable "argocd_chart_version" {
  type = string
}
variable "gitops_repo_url" {
  type        = string
  description = "HTTPS URL of the separate GitOps repo, main branch."
  validation {
    condition     = startswith(var.gitops_repo_url, "https://")
    error_message = "An HTTPS repository URL is required."
  }
}

data "terraform_remote_state" "infra" {
  backend = "s3"
  config = {
    bucket  = var.bucket_name
    region  = "eu-north-1"
    key     = "final-project/infrastructure.tfstate"
    encrypt = true
  }
}
data "aws_eks_cluster" "current" {
  name = data.terraform_remote_state.infra.outputs.cluster_name
}
data "aws_caller_identity" "current" {}
locals {
  ecr_url         = data.terraform_remote_state.infra.outputs.ecr_repository_url
  repository_name = split("/", local.ecr_url)[1]
  repository_arn  = "arn:aws:ecr:eu-north-1:${data.aws_caller_identity.current.account_id}:repository/${local.repository_name}"
}
module "eks" {
  source       = "../modules/eks-addons"
  cluster_name = data.aws_eks_cluster.current.name
  oidc_issuer  = data.aws_eks_cluster.current.identity[0].oidc[0].issuer
  ecr_arn      = local.repository_arn
}
module "jenkins" {
  source         = "../modules/jenkins"
  chart_version  = var.jenkins_chart_version
  agent_role_arn = module.eks.kaniko_role_arn
  depends_on     = [module.eks]
}
module "argo_cd" {
  source          = "../modules/argo_cd"
  chart_version   = var.argocd_chart_version
  gitops_repo_url = var.gitops_repo_url
  depends_on      = [module.eks]
}
variable "monitoring_chart_version" {
  type        = string
  description = "Verified exact kube-prometheus-stack chart version."
}
module "monitoring" {
  source        = "../modules/monitoring"
  chart_version = var.monitoring_chart_version
  depends_on    = [module.eks]
}
