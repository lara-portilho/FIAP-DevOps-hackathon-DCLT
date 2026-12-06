#!/usr/bin/env bash
# Bootstrap do GitOps, depois de um `terraform apply` em infra/.
#
# Uso:
#   export DB_PASSWORD='a mesma senha de db_password no terraform.tfvars'
#   ./bootstrap.sh
set -euo pipefail

CLUSTER_NAME="${CLUSTER_NAME:-solidarytech-cluster}"
AWS_REGION="${AWS_REGION:-us-east-1}"
NAMESPACE="solidarytech"

: "${DB_PASSWORD:?defina DB_PASSWORD (a mesma senha de db_password no terraform.tfvars)}"

echo "==> [1/4] Configurando kubectl para ${CLUSTER_NAME}..."
aws eks update-kubeconfig --region "$AWS_REGION" --name "$CLUSTER_NAME"

echo "==> [2/4] Criando namespace ${NAMESPACE} (idempotente)..."
kubectl create namespace "$NAMESPACE" --dry-run=client -o yaml | kubectl apply -f -

echo "==> [3/4] Gerando e aplicando os Secrets (não vão para o Git)..."
./render-secrets.sh
kubectl apply -f secrets/

echo "==> [4/4] Aplicando a Application raiz do ArgoCD (app-of-apps)..."
kubectl apply -f argocd/root-app.yaml

echo ""
echo "Os Deployments começam com a tag :latest; os pods só sobem depois que o CI de cada"
echo "serviço rodar uma vez (push na main) e publicar a imagem no ECR."
echo ""
kubectl get applications -n argocd
kubectl get pods -n "$NAMESPACE" -w
