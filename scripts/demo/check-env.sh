#!/usr/bin/env bash
# Verifica se o ambiente está pronto para gravar. Termina com código 1 se algo falhar.
cd "$(dirname "$0")"; source ./_common.sh
need aws; need kubectl; need curl
FAILED=0

info "AWS"
ID=$(aws sts get-caller-identity --query Arn --output text 2>/dev/null) && ok "credenciais: $ID" || fail "sem credenciais AWS"

info "Cluster ${CLUSTER_NAME}"
if use_cluster 2>/dev/null && kubectl get nodes >/dev/null 2>&1; then
  READY=$(kubectl get nodes --no-headers | grep -c ' Ready' || true)
  TOTAL=$(kubectl get nodes --no-headers | wc -l | tr -d ' ')
  [ "$READY" = "$TOTAL" ] && ok "nodes Ready: ${READY}/${TOTAL}" || fail "nodes Ready: ${READY}/${TOTAL}"
else
  fail "cluster inacessível"; exit 1
fi

info "ArgoCD (Applications)"
while read -r name sync health; do
  if [ "$sync" = Synced ] && [ "$health" = Healthy ]; then ok "$name"; else fail "$name ($sync/$health)"; fi
done < <(kubectl get applications -n argocd --no-headers -o custom-columns=N:.metadata.name,S:.status.sync.status,H:.status.health.status 2>/dev/null)

info "Pods"
for ns in "$NS" "$OBS_NS" velero; do
  BAD=$(kubectl get pods -n "$ns" --no-headers 2>/dev/null | grep -vE 'Running|Completed' || true)
  if [ -z "$BAD" ]; then ok "namespace $ns: todos os pods Running"; else fail "namespace $ns com pods com problema:"; echo "$BAD" | sed 's/^/      /'; fi
done

info "Endpoints públicos (Ingress)"
if URL=$(base_url 2>/dev/null); then
  for p in ngos donations volunteers; do
    code=$(curl -s -o /dev/null -w '%{http_code}' -m 10 "$URL/$p" || true)
    [ "$code" = 200 ] && ok "GET /$p -> 200" || fail "GET /$p -> ${code:-sem resposta}"
  done
else
  fail "ingress sem endereço"
fi

info "Velero / DR"
PH=$(kubectl get backupstoragelocation default -n velero -o jsonpath='{.status.phase}' 2>/dev/null || true)
[ "$PH" = Available ] && ok "local de backup Available" || fail "local de backup: ${PH:-ausente}"

info "ECR (imagens publicadas pelo CI)"
for s in ngo-service donation-service volunteer-service; do
  n=$(aws ecr list-images --region "$AWS_REGION" --repository-name "solidarytech/$s" --query 'length(imageIds)' --output text 2>/dev/null || echo 0)
  [ "${n:-0}" -gt 0 ] && ok "$s: ${n} imagem(ns)" || fail "$s: sem imagem no ECR (rode o CI)"
done

echo
if [ "$FAILED" = 0 ]; then ok "Ambiente pronto para gravar."; else fail "Há itens pendentes acima."; exit 1; fi
