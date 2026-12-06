variable "newrelic_account_id" {
  description = "ID da conta New Relic"
  type        = number
}

variable "newrelic_api_key" {
  description = "User API key (NRAK-...). Passe por TF_VAR_newrelic_api_key; nunca versione."
  type        = string
  sensitive   = true
}

variable "newrelic_region" {
  type    = string
  default = "US"
}

variable "alert_emails" {
  description = "E-mails que recebem os incidentes (issues) criados pelo Applied Intelligence"
  type        = list(string)
}

variable "service_name" {
  description = "service.name (OpenTelemetry) do serviço crítico monitorado"
  type        = string
  default     = "donation-service"
}

variable "anomaly_threshold_stddev" {
  description = "Sensibilidade da detecção de anomalia: desvios-padrão em relação ao baseline aprendido"
  type        = number
  default     = 3
}
