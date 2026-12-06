# New Relic como código (AIOps + notificação de incidentes)

Estado separado de `infra/` (outro `key` no mesmo bucket S3). Aplique **depois** do cluster estar enviando
telemetria (o bootstrap + `scripts/demo/load-gen.sh steady`).

```bash
export TF_VAR_newrelic_api_key='NRAK-...'        # User API key (nunca versione)
cp terraform.tfvars.example terraform.tfvars      # preencha account id e e-mails
terraform init -backend-config=../backend.hcl -backend-config="key=solidarytech/newrelic.tfstate"
terraform plan && terraform apply
```

Cria: política de alertas, 3 condições de **anomalia (baseline / Applied Intelligence)** para o
donation-service (tráfego, taxa de erros, latência p95), 1 limite estático de 5xx, e o workflow que
notifica por e-mail cada incidente (issue).

Observações:
- O baseline precisa de histórico para aprender o padrão (horas a dias). Para a demo use a condição
  estática `[SLO] Erros 5xx acima de 5%` junto com `scripts/demo/chaos.sh db-outage`.
- Os atributos NRQL (`service.name`, `span.kind`, `http.response.status_code`, `duration.ms`) devem ser
  conferidos no Query Builder do New Relic na primeira vez (dados OTLP).
- A correlação automática de issues do Applied Intelligence já vem habilitada na conta e não é gerenciável
  pelo provider Terraform.
- `teardown.sh` da infra AWS não remove estes recursos (estado separado); `terraform destroy` aqui remove.
