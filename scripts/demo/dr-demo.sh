#!/usr/bin/env bash
# Demonstração de Disaster Recovery com Velero (backup em S3 de outra região).
#
#   ./dr-demo.sh backup     # cria o backup do namespace e mostra os objetos no bucket de DR
#   ./dr-demo.sh disaster   # SIMULA o desastre: apaga o namespace (pausa o ArgoCD para não recriá-lo)
#   ./dr-demo.sh restore    # restaura do backup e religa o ArgoCD
#   ./dr-demo.sh status     # backups, restores e local de armazenamento
set -euo pipefail
cd "$(dirname "$0")"; source ./_common.sh
need kubectl; need aws
use_cluster

BACKUP_FILE="${TMPDIR:-/tmp}/solidarytech-dr-backup-name"
phase() { kubectl get "$1" "$2" -n velero -o jsonpath='{.status.phase}' 2>/dev/null || true; }
wait_phase() { # kind name
  for _ in $(seq 1 90); do
    p=$(phase "$1" "$2")
    case "$p" in
      Completed) ok "$1/$2 concluído"; return 0 ;;
      Failed|PartiallyFailed|FailedValidation) fail "$1/$2: $p"; kubectl describe "$1" "$2" -n velero | tail -20; return 1 ;;
    esac
    printf '\r  aguardando %s/%s: %s   ' "$1" "$2" "${p:-iniciando}"; sleep 5
  done
  return 1
}

case "${1:-}" in
  backup)
    NAME="demo-$(date +%Y%m%d-%H%M%S)"
    info "Criando backup ${NAME} (namespace ${NS})"
    kubectl apply -f - <<YAML
apiVersion: velero.io/v1
kind: Backup
metadata:
  name: ${NAME}
  namespace: velero
spec:
  includedNamespaces: ["${NS}"]
  storageLocation: default
  ttl: 168h0m0s
YAML
    wait_phase backups.velero.io "$NAME"
    echo "$NAME" > "$BACKUP_FILE"
    BUCKET=$(kubectl get backupstoragelocation default -n velero -o jsonpath='{.spec.objectStorage.bucket}')
    info "Conteúdo do bucket de DR (${DR_REGION}):"
    aws s3 ls "s3://${BUCKET}/backups/${NAME}/" --region "$DR_REGION"
    ;;
  disaster)
    warn "Isto APAGA o namespace ${NS} (aplicação fora do ar até o restore)."
    read -r -p "Confirmar? [s/N] " ans; [[ "$ans" =~ ^[sS]$ ]] || exit 0
    info "Pausando o ArgoCD (senão ele recriaria tudo sozinho e mascararia o desastre)"
    kubectl scale statefulset argocd-application-controller -n argocd --replicas=0
    info "Apagando o namespace ${NS}"
    kubectl delete namespace "$NS" --wait=true
    ok "Desastre simulado. Verifique: kubectl get all -n ${NS}  (namespace não existe)"
    ;;
  restore)
    NAME="${2:-$(cat "$BACKUP_FILE" 2>/dev/null || true)}"
    [[ -n "$NAME" ]] || { echo "Informe o backup: $0 restore <nome>  (veja '$0 status')"; exit 1; }
    RNAME="restore-${NAME}-$(date +%H%M%S)"
    info "Restaurando ${NAME}"
    kubectl apply -f - <<YAML
apiVersion: velero.io/v1
kind: Restore
metadata:
  name: ${RNAME}
  namespace: velero
spec:
  backupName: ${NAME}
YAML
    wait_phase restores.velero.io "$RNAME"
    info "Religando o ArgoCD"
    kubectl scale statefulset argocd-application-controller -n argocd --replicas=1
    kubectl get pods -n "$NS"
    ;;
  status)
    kubectl get backupstoragelocation -n velero
    kubectl get backups.velero.io,restores.velero.io -n velero
    ;;
  *) sed -n 2,7p "$0"; exit 1 ;;
esac
