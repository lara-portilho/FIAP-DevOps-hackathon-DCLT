# ── AIOps como código (requisito 3 do hackathon) ────────────────────────────────────────────────
# Detecção de anomalias comportamentais (Applied Intelligence) via condições NRQL do tipo "baseline":
# o New Relic aprende o padrão normal do donation-service (inclusive sazonalidade) e abre um incidente
# quando a métrica foge dele, sem limite fixo configurado. Um limite estático de 5xx complementa
# (determinístico para a demo, pois o baseline precisa de histórico para aprender).

locals {
  # Spans SERVER do serviço, sem o /health das probes (já filtrado na instrumentação)
  spans = "FROM Span WHERE service.name = '${var.service_name}' AND span.kind = 'server'"
}

resource "newrelic_alert_policy" "aiops" {
  name = "SolidaryTech - AIOps (${var.service_name})"
  # Cada condição abre o próprio incidente; o Applied Intelligence correlaciona incidentes
  # relacionados em um único "issue", reduzindo ruído.
  incident_preference = "PER_CONDITION"
}

# --- 1. Anomalia de tráfego (queda ou pico fora do padrão: doadores não conseguem doar / ataque) ---
resource "newrelic_nrql_alert_condition" "throughput_anomaly" {
  policy_id          = newrelic_alert_policy.aiops.id
  name               = "[AIOps] Anomalia de tráfego - ${var.service_name}"
  description        = "Volume de requisições fora do comportamento aprendido (queda indica doações bloqueadas)."
  type               = "baseline"
  baseline_direction = "lower_only"

  nrql {
    query = "SELECT rate(count(*), 1 minute) ${local.spans}"
  }

  critical {
    operator              = "above"
    threshold             = var.anomaly_threshold_stddev
    threshold_duration    = 600
    threshold_occurrences = "all"
  }

  aggregation_method = "event_flow"
  aggregation_window = 60
  aggregation_delay  = 120
}

# --- 2. Anomalia de taxa de erros (5xx acima do padrão) ---
resource "newrelic_nrql_alert_condition" "error_rate_anomaly" {
  policy_id          = newrelic_alert_policy.aiops.id
  name               = "[AIOps] Anomalia de taxa de erros - ${var.service_name}"
  description        = "Percentual de respostas 5xx acima do padrão aprendido."
  type               = "baseline"
  baseline_direction = "upper_only"

  nrql {
    query = "SELECT percentage(count(*), WHERE numeric(http.response.status_code) >= 500) ${local.spans}"
  }

  critical {
    operator              = "above"
    threshold             = var.anomaly_threshold_stddev
    threshold_duration    = 300
    threshold_occurrences = "all"
  }

  aggregation_method = "event_flow"
  aggregation_window = 60
  aggregation_delay  = 120
}

# --- 3. Anomalia de latência (p95 acima do padrão) ---
resource "newrelic_nrql_alert_condition" "latency_anomaly" {
  policy_id          = newrelic_alert_policy.aiops.id
  name               = "[AIOps] Anomalia de latência p95 - ${var.service_name}"
  description        = "Latência p95 acima do comportamento aprendido (antecipa violação do SLO de 500 ms)."
  type               = "baseline"
  baseline_direction = "upper_only"

  nrql {
    query = "SELECT percentile(duration.ms, 95) ${local.spans}"
  }

  critical {
    operator              = "above"
    threshold             = var.anomaly_threshold_stddev
    threshold_duration    = 300
    threshold_occurrences = "all"
  }

  aggregation_method = "event_flow"
  aggregation_window = 60
  aggregation_delay  = 120
}

# --- 4. Limite estático de 5xx (rede de segurança determinística, usada na demo de falha) ---
resource "newrelic_nrql_alert_condition" "error_rate_static" {
  policy_id   = newrelic_alert_policy.aiops.id
  name        = "[SLO] Erros 5xx acima de 5% - ${var.service_name}"
  description = "Complementa a detecção de anomalia: mais de 5% das doações falhando."
  type        = "static"

  nrql {
    query = "SELECT percentage(count(*), WHERE numeric(http.response.status_code) >= 500) ${local.spans}"
  }

  critical {
    operator              = "above"
    threshold             = 5
    threshold_duration    = 120
    threshold_occurrences = "all"
  }

  aggregation_method = "event_flow"
  aggregation_window = 60
  aggregation_delay  = 120
}

# ── Notificação dos incidentes (ITSM): destino e-mail -> canal -> workflow ──────────────────────

resource "newrelic_notification_destination" "email" {
  name = "SolidaryTech - plantão (e-mail)"
  type = "EMAIL"

  property {
    key   = "email"
    value = join(",", var.alert_emails)
  }
}

resource "newrelic_notification_channel" "email" {
  name           = "SolidaryTech - incidentes por e-mail"
  type           = "EMAIL"
  product        = "IINT"
  destination_id = newrelic_notification_destination.email.id

  property {
    key   = "subject"
    value = "[SolidaryTech] {{ issueTitle }} ({{ priority }})"
  }
}

resource "newrelic_workflow" "incidents" {
  name                  = "SolidaryTech - incidentes AIOps"
  muting_rules_handling = "NOTIFY_ALL_ISSUES"

  issues_filter {
    name = "Política AIOps do ${var.service_name}"
    type = "FILTER"

    predicate {
      attribute = "labels.policyIds"
      operator  = "EXACTLY_MATCHES"
      values    = [newrelic_alert_policy.aiops.id]
    }
  }

  destination {
    channel_id = newrelic_notification_channel.email.id
  }
}
