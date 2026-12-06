#!/usr/bin/env bash
# Gera secrets/*.yaml com valores reais a partir dos outputs do Terraform (infra/).
# O diretório secrets/ está no .gitignore: esses arquivos NUNCA são commitados, e o ArgoCD
# não os rastreia (não fazem parte de k8s/<serviço>); aplique com kubectl.
#
# Uso:
#   export DB_PASSWORD='a mesma senha de db_password no terraform.tfvars'
#   ./render-secrets.sh && kubectl apply -f secrets/
set -euo pipefail

TF_DIR="${TF_DIR:-../infra}"
DB_USERNAME="${DB_USERNAME:-postgres}"
AWS_REGION="${AWS_REGION:-us-east-1}"
NAMESPACE="${NAMESPACE:-solidarytech}"
: "${DB_PASSWORD:?defina DB_PASSWORD (a mesma senha de db_password no terraform.tfvars)}"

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

echo "Secrets gerados em secrets/. Aplique com: kubectl apply -f secrets/"
