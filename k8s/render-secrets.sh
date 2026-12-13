#!/usr/bin/env bash
# Gera secrets/*.yaml com valores reais a partir dos outputs do Terraform (infra/).
# O diretório secrets/ está no .gitignore: esses arquivos NUNCA são commitados, e o ArgoCD
# não os rastreia (não fazem parte de k8s/<serviço>); aplique com kubectl.
#
# Uso:
#   export DB_PASSWORD='a mesma senha de db_password no terraform.tfvars'
#   export NEW_RELIC_LICENSE_KEY='license key de ingest do New Relic (tipo INGEST - LICENSE)'
#   export SLACK_WEBHOOK_URL='https://hooks.slack.com/services/...'   # opcional (alertas)
#   export PAGERDUTY_INTEGRATION_KEY='Integration Key (Events API v2) do serviço no PagerDuty'
#   export GITHUB_DISPATCH_TOKEN='PAT com escopo repo (self-healing)' # opcional
#   ./render-secrets.sh && kubectl apply -f secrets/
set -euo pipefail

TF_DIR="${TF_DIR:-../infra}"
DB_USERNAME="${DB_USERNAME:-postgres}"
AWS_REGION="${AWS_REGION:-us-east-1}"
NAMESPACE="${NAMESPACE:-solidarytech}"
OBS_NAMESPACE="${OBS_NAMESPACE:-observability}"
: "${DB_PASSWORD:?defina DB_PASSWORD (a mesma senha de db_password no terraform.tfvars)}"
: "${NEW_RELIC_LICENSE_KEY:?defina NEW_RELIC_LICENSE_KEY (license key de ingest do New Relic)}"
# Sem webhook real o contact point do Slack é criado com uma URL de mentira (o Grafana sobe normalmente)
SLACK_WEBHOOK_URL="${SLACK_WEBHOOK_URL:-https://hooks.slack.com/services/T000/B000/replace-me}"
GRAFANA_ADMIN_PASSWORD="${GRAFANA_ADMIN_PASSWORD:-$(openssl rand -hex 16)}"
# Sem token o webhook do self-healing fica inativo (o GitHub recusa), mas o Grafana sobe normalmente
GITHUB_DISPATCH_TOKEN="${GITHUB_DISPATCH_TOKEN:-not-configured}"
# Sem chave real o PagerDuty recusa os eventos (o Grafana sobe normalmente)
PAGERDUTY_INTEGRATION_KEY="${PAGERDUTY_INTEGRATION_KEY:-00000000000000000000000000000000}"

mkdir -p secrets

echo "==> Lendo outputs do Terraform em ${TF_DIR}..."
RDS_JSON=$(terraform -chdir="$TF_DIR" output -json rds_endpoints)
RDS_NGO=$(echo "$RDS_JSON" | python3 -c "import json,sys;print(json.load(sys.stdin)['ngo'])")
RDS_DONATION=$(echo "$RDS_JSON" | python3 -c "import json,sys;print(json.load(sys.stdin)['donation'])")
SQS_URL=$(terraform -chdir="$TF_DIR" output -raw sqs_donations_queue_url)

echo "==> secrets/ngo-service-secret.yaml"
cat > secrets/ngo-service-secret.yaml <<YAML
apiVersion: v1
kind: Secret
metadata:
  name: ngo-service-secrets
  namespace: ${NAMESPACE}
type: Opaque
stringData:
  DATABASE_URL: "postgres://${DB_USERNAME}:${DB_PASSWORD}@${RDS_NGO}:5432/ngo_db"
YAML

echo "==> secrets/donation-service-secret.yaml"
cat > secrets/donation-service-secret.yaml <<YAML
apiVersion: v1
kind: Secret
metadata:
  name: donation-service-secrets
  namespace: ${NAMESPACE}
type: Opaque
stringData:
  DATABASE_URL: "postgres://${DB_USERNAME}:${DB_PASSWORD}@${RDS_DONATION}:5432/donation_db"
  AWS_SQS_URL: "${SQS_URL}"
YAML

echo "==> secrets/newrelic-secret.yaml (license key lida pelo Alloy)"
cat > secrets/newrelic-secret.yaml <<YAML
apiVersion: v1
kind: Secret
metadata:
  name: newrelic-license
  namespace: ${OBS_NAMESPACE}
type: Opaque
stringData:
  NEW_RELIC_LICENSE_KEY: "${NEW_RELIC_LICENSE_KEY}"
YAML

echo "==> secrets/grafana-admin-secret.yaml"
cat > secrets/grafana-admin-secret.yaml <<YAML
apiVersion: v1
kind: Secret
metadata:
  name: grafana-admin
  namespace: ${OBS_NAMESPACE}
type: Opaque
stringData:
  admin-user: admin
  admin-password: "${GRAFANA_ADMIN_PASSWORD}"
YAML

echo "==> secrets/grafana-alerting-secrets.yaml"
cat > secrets/grafana-alerting-secrets.yaml <<YAML
apiVersion: v1
kind: Secret
metadata:
  name: grafana-alerting-secrets
  namespace: ${OBS_NAMESPACE}
type: Opaque
stringData:
  SLACK_WEBHOOK_URL: "${SLACK_WEBHOOK_URL}"
  GITHUB_DISPATCH_TOKEN: "${GITHUB_DISPATCH_TOKEN}"
  PAGERDUTY_INTEGRATION_KEY: "${PAGERDUTY_INTEGRATION_KEY}"
YAML

echo "Secrets gerados em secrets/. Senha do admin do Grafana: ${GRAFANA_ADMIN_PASSWORD}"
echo "Aplique com: kubectl apply -f secrets/"
