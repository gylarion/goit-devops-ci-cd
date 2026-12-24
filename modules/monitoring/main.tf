resource "helm_release" "monitoring" {
  name             = "monitoring"
  repository       = "https://prometheus-community.github.io/helm-charts"
  chart            = "kube-prometheus-stack"
  version          = var.chart_version
  namespace        = "monitoring"
  create_namespace = true
  values           = [file("${path.module}/values.yaml")]
  timeout          = 1200
  wait             = true
  atomic           = true
}
resource "kubernetes_config_map_v1" "dashboard" {
  metadata {
    name      = "final-devops-dashboard"
    namespace = "monitoring"
    labels    = { grafana_dashboard = "1" }
  }
  data       = { "final-devops.json" = file("${path.module}/dashboard.json") }
  depends_on = [helm_release.monitoring]
}
