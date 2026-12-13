#!/usr/bin/env bash
# Gerador de carga para a demo: doações (e um pouco de ONGs/voluntários) pelo Ingress público.
# Alimenta dashboard de SLO, traces no New Relic, HPA e o AIOps (que precisa de baseline).
#
# Uso:
#   ./load-gen.sh steady [segundos]   # ~5 req/s constantes (padrão 300s) - deixe rodando antes da demo
#   ./load-gen.sh spike  [segundos]   # pico forte (padrão 120s): satura CPU e dispara o HPA
set -euo pipefail
cd "$(dirname "$0")"; source ./_common.sh
need curl; [ -n "${BASE_URL:-}" ] || { need kubectl; need aws; }

MODE="${1:-steady}"
case "$MODE" in
  steady) CONC=3;  BATCH=15;  DURATION="${2:-300}" ;;
  spike)  CONC=80; BATCH=400; DURATION="${2:-120}" ;;
  *) echo "uso: $0 steady|spike [segundos]"; exit 1 ;;
esac

[ -n "${BASE_URL:-}" ] || use_cluster
URL=$(base_url)
info "Carga '$MODE' por ${DURATION}s contra ${URL}"

OUT=$(mktemp)
trap 'rm -f "$OUT"' EXIT
export URL

# Uma requisição aleatória: ~80% doações, 10% listagem de ONGs, 10% cadastro de voluntários
FIRE='
r=$((RANDOM % 10))
if   [ $r -eq 0 ]; then
  curl -s -o /dev/null -w "%{http_code}\n" -m 10 "$URL/ngos"
elif [ $r -eq 1 ]; then
  curl -s -o /dev/null -w "%{http_code}\n" -m 10 -X POST "$URL/volunteers" -H "Content-Type: application/json" \
    -d "{\"name\":\"voluntario-$RANDOM\",\"email\":\"v$RANDOM@exemplo.org\",\"ngo_id\":$((RANDOM % 2 + 1))}"
else
  curl -s -o /dev/null -w "%{http_code}\n" -m 10 -X POST "$URL/donations" -H "Content-Type: application/json" \
    -d "{\"ngo_id\":$((RANDOM % 2 + 1)),\"amount\":$((RANDOM % 490 + 10)),\"donor_name\":\"doador-$RANDOM\"}"
fi'

END=$((SECONDS + DURATION))
while [ $SECONDS -lt $END ]; do
  seq 1 "$BATCH" | xargs -P "$CONC" -I'%%' bash -c "$FIRE" >> "$OUT" || true
  [ "$MODE" = steady ] && sleep 2
  printf '\r  requisições: %s   ' "$(wc -l < "$OUT" | tr -d ' ')"
done
echo
info "Resumo dos códigos HTTP:"
sort "$OUT" | uniq -c | sort -rn
TOTAL=$(wc -l < "$OUT" | tr -d ' ')
OKC=$(grep -cE '^(2|3)' "$OUT" || true)
echo "  sucesso: ${OKC}/${TOTAL}"
