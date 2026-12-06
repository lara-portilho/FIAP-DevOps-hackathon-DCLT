#!/usr/bin/env bash
# Falhas controladas para demonstrar alertas, AIOps, auto-healing e GitOps.
# Rode o load-gen.sh em outro terminal ANTES, para o dashboard e os alertas terem tráfego.
#
#   ./chaos.sh db-outage   # reinicia o RDS do donation-service (~2-4 min): erros 5xx -> queima do error budget
#   ./chaos.sh kill-pod    # apaga 1 pod do donation-service: com 2+ réplicas e PDB não deve haver erro (resiliência)
#   ./chaos.sh drift       # altera o Deployment "na mão": o ArgoCD detecta e reverte (selfHeal / GitOps)
#   ./chaos.sh status      # estado dos pods e das Applications do ArgoCD
set -euo pipefail
cd "$(dirname "$0")"; source ./_common.sh
need kubectl; need aws
use_cluster

case "${1:-}" in
  db-outage)
    DB_ID="${DB_ID:-solidarytech-donation-db}"
    warn "Isto reinicia o RDS '${DB_ID}': o donation-service retorna 5xx até o banco voltar."
    read -r -p "Confirmar? [s/N] " ans; [[ "$ans" =~ ^[sS]$ ]] || exit 0
    aws rds reboot-db-instance --region "$AWS_REGION" --db-instance-identifier "$DB_ID" >/dev/null
    info "Reboot disparado em $(date +%H:%M:%S). Acompanhe o dashboard SRE e os alertas (burn rate) no Grafana/New Relic."
    info "Aguardando o banco voltar (o serviço se recupera sozinho)..."
    aws rds wait db-instance-available --region "$AWS_REGION" --db-instance-identifier "$DB_ID"
    info "Banco disponível em $(date +%H:%M:%S)."
    ;;
  kill-pod)
    POD=$(kubectl get pods -n "$NS" -l app=donation-service -o jsonpath='{.items[0].metadata.name}')
    info "Apagando o pod ${POD}"
    kubectl delete pod "$POD" -n "$NS" --wait=false
    kubectl get pods -n "$NS" -l app=donation-service -w --request-timeout=60s || true
    ;;
  drift)
    info "Alterando o Deployment manualmente (kubectl set env) - fora do Git"
    kubectl set env deploy/donation-service -n "$NS" MANUAL_CHANGE="$(date +%s)"
    info "Aguarde o ArgoCD reverter (selfHeal). Acompanhe:"
    echo "    kubectl get deploy donation-service -n $NS -o jsonpath='{.spec.template.spec.containers[0].env}'"
    echo "    kubectl get applications -n argocd"
    ;;
  status)
    kubectl get applications -n argocd
    kubectl get pods -n "$NS" -o wide
    kubectl get hpa -n "$NS"
    ;;
  *) sed -n 2,9p "$0"; exit 1 ;;
esac
