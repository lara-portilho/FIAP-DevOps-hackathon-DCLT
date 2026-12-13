output "alert_policy_id" {
  value = newrelic_alert_policy.aiops.id
}

output "aiops_conditions" {
  value = {
    throughput_anomaly = newrelic_nrql_alert_condition.throughput_anomaly.name
    error_rate_anomaly = newrelic_nrql_alert_condition.error_rate_anomaly.name
    latency_anomaly    = newrelic_nrql_alert_condition.latency_anomaly.name
    error_rate_static  = newrelic_nrql_alert_condition.error_rate_static.name
  }
}
