resource "kubernetes_namespace_v1" "jenkins" {
  metadata {
    name = "jenkins"
  }
}
resource "kubernetes_service_account_v1" "kaniko" {
  metadata {
    name        = "kaniko-agent"
    namespace   = kubernetes_namespace_v1.jenkins.metadata[0].name
    annotations = { "eks.amazonaws.com/role-arn" = var.agent_role_arn }
  }
}
resource "helm_release" "jenkins" {
  name       = "jenkins"
  repository = "https://charts.jenkins.io"
  chart      = "jenkins"
  version    = var.chart_version
  namespace  = kubernetes_namespace_v1.jenkins.metadata[0].name
  values     = [file("${path.module}/values.yaml")]
  timeout    = 1200
  wait       = true
  atomic     = true
  depends_on = [kubernetes_service_account_v1.kaniko]
}
