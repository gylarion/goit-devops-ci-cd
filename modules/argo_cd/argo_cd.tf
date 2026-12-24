resource "helm_release" "argo_cd" {
  name             = "argocd"
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  version          = var.chart_version
  namespace        = "argocd"
  create_namespace = true
  values           = [file("${path.module}/values.yaml")]
  timeout          = 1200
  wait             = true
  atomic           = true
}
resource "helm_release" "apps" {
  name       = "lesson-8-9-apps"
  chart      = "${path.module}/charts"
  namespace  = "argocd"
  values     = [yamlencode({ repository = { url = var.gitops_repo_url } })]
  depends_on = [helm_release.argo_cd]
}
