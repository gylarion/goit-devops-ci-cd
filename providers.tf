terraform {
  required_version = ">= 1.10, < 2.0"
  required_providers {
    aws        = { source = "hashicorp/aws", version = ">= 5.0, < 7.0" }
    helm       = { source = "hashicorp/helm", version = "~> 2.17" }
    kubernetes = { source = "hashicorp/kubernetes", version = "~> 2.36" }
    tls        = { source = "hashicorp/tls", version = "~> 4.0" }
  }
}
provider "aws" {
  region = "eu-north-1"
}
provider "kubernetes" {
  host                   = data.aws_eks_cluster.current.endpoint
  cluster_ca_certificate = base64decode(data.aws_eks_cluster.current.certificate_authority[0].data)
  exec {
    api_version = "client.authentication.k8s.io/v1beta1"
    command     = "aws"
    args        = ["eks", "get-token", "--cluster-name", data.aws_eks_cluster.current.name, "--region", "eu-north-1"]
  }
}
provider "helm" {
  kubernetes {
    host                   = data.aws_eks_cluster.current.endpoint
    cluster_ca_certificate = base64decode(data.aws_eks_cluster.current.certificate_authority[0].data)
    exec {
      api_version = "client.authentication.k8s.io/v1beta1"
      command     = "aws"
      args        = ["eks", "get-token", "--cluster-name", data.aws_eks_cluster.current.name, "--region", "eu-north-1"]
    }
  }
}
