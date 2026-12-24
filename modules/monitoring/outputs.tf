output "grafana_access" {
  value = "kubectl -n monitoring port-forward svc/grafana 3000:80"
}
output "prometheus_access" {
  value = "kubectl -n monitoring port-forward svc/monitoring-kube-prometheus-prometheus 9090:9090"
}
