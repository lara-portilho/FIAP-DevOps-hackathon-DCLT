# Scripts de demonstração (gravação do vídeo)

Pré-requisitos: `aws` (com credenciais), `kubectl`, `curl`. Todos os scripts configuram o kubeconfig sozinhos
(`aws eks update-kubeconfig`) e descobrem a URL pública do Ingress.

| Script | Para quê | Cena do vídeo |
|---|---|---|
| `check-env.sh` | Confere nodes, Applications do ArgoCD, pods, endpoints, Velero e imagens no ECR | Antes de qualquer gravação |
| `load-gen.sh steady` | Tráfego constante (~5 req/s) | Dashboard SRE, traces no New Relic, baseline do AIOps |
| `load-gen.sh spike` | Pico de carga | HPA escalando, saturação de CPU |
| `chaos.sh db-outage` | Reinicia o RDS do donation-service | Alertas de burn rate, AIOps, queima do error budget |
| `chaos.sh kill-pod` | Apaga 1 pod do donation-service | Resiliência: 2+ réplicas e PDB, sem erro |
| `chaos.sh drift` | Altera o Deployment fora do Git | GitOps: ArgoCD reverte (selfHeal) |
| `dr-demo.sh backup` → `disaster` → `restore` | Backup Velero em S3 (outra região), apaga o namespace e restaura | Disaster Recovery |

## Ordem sugerida
1. `./check-env.sh`
2. Em outro terminal: `./load-gen.sh steady 900` (deixe rodando)
3. Mostre CI/CD, ArgoCD, traces, dashboard SRE
4. `./chaos.sh db-outage` e acompanhe os alertas
5. `./dr-demo.sh backup`, `./dr-demo.sh disaster`, `./dr-demo.sh restore`

## Self-healing (MTTR)
Alertas `critical` do Grafana notificam o Slack e disparam o workflow **Self-Healing** (GitHub Actions), que
reinicia o deployment afetado e registra o tempo até o rollout concluir no resumo da execução.
- Fluxo da demo: `chaos.sh db-outage` -> alerta crítico no Grafana -> workflow Self-Healing na aba Actions.
- Teste direto, sem esperar alerta: `gh workflow run self-healing.yml -f service=donation-service`
- Requer `GITHUB_DISPATCH_TOKEN` (PAT com escopo `repo`) e, para abrir incidente, `PAGERDUTY_INTEGRATION_KEY` (Events API v2) no `bootstrap.sh`/`render-secrets.sh`.

Observações:
- `dr-demo.sh disaster` pausa o controller do ArgoCD (senão ele recriaria o namespace sozinho); `restore` o religa.
- `chaos.sh db-outage` causa ~2-4 min de erros 5xx de propósito.
- `BASE_URL=http://...` sobrescreve a URL do Ingress (útil para testes locais).
