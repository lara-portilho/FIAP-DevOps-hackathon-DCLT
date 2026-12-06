#!/usr/bin/env bash
# Funções compartilhadas pelos scripts de demonstração.
CLUSTER_NAME="${CLUSTER_NAME:-solidarytech-cluster}"
AWS_REGION="${AWS_REGION:-us-east-1}"
DR_REGION="${DR_REGION:-us-west-2}"
NS="${NS:-solidarytech}"
OBS_NS="${OBS_NS:-observability}"

ok()   { printf '  \033[32m✔\033[0m %s\n' "$*"; }
fail() { printf '  \033[31m✘\033[0m %s\n' "$*"; FAILED=1; }
info() { printf '\033[36m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[33m!!\033[0m %s\n' "$*"; }

need() { command -v "$1" >/dev/null 2>&1 || { echo "ERRO: '$1' não encontrado no PATH"; exit 1; }; }

use_cluster() {
  aws eks update-kubeconfig --region "$AWS_REGION" --name "$CLUSTER_NAME" >/dev/null
}

# URL pública do NGINX Ingress (NLB). Pode ser sobrescrita com BASE_URL=http://...
base_url() {
  if [[ -n "${BASE_URL:-}" ]]; then echo "$BASE_URL"; return; fi
  local host
  host=$(kubectl get svc ingress-nginx-controller -n ingress-nginx \
    -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null || true)
  [[ -n "$host" ]] || { echo "ERRO: ingress sem endereço (o NLB ainda está subindo?)" >&2; return 1; }
  echo "http://${host}"
}
