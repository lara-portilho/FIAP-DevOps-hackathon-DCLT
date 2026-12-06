# Infra (Terraform) — SolidaryTech

Provisiona na AWS: VPC (2 AZs, NAT, endpoints S3/DynamoDB), EKS 1.35, RDS PostgreSQL (`ngo_db`, `donation_db`),
ElastiCache Redis, SQS (`donations` + DLQ), DynamoDB (`SolidaryTechVolunteers`), ECR (3 repos),
IRSA por serviço, AWS Budget e add-ons Helm (metrics-server, ingress-nginx, ArgoCD).

## FinOps — tags
`default_tags` no provider (`main.tf`) aplica `Project=SolidaryTech`, `Environment=Production`,
`CostCenter=NGO-Core`, `Owner`, `ManagedBy=terraform` a todos os recursos. Nodes do EKS recebem as tags
também via launch template. Ative as tags em Billing → Cost allocation tags para filtrar no Cost Explorer.

## Uso
```bash
cp terraform.tfvars.example terraform.tfvars   # defina db_password (e budget_alert_emails)
cp backend.hcl.example backend.hcl             # bucket S3 de state (criar antes, com versionamento)
terraform init -backend-config=backend.hcl
terraform plan && terraform apply
$(terraform output -raw kubeconfig_command)
```
Destruir: `./teardown.sh` (remove LBs do cluster antes do `destroy`).

## IRSA
`terraform output irsa_role_arns` → anotar nas ServiceAccounts `donation-service` e `volunteer-service`
(namespace `solidarytech`) com `eks.amazonaws.com/role-arn`. Os nodes não têm acesso a SQS/DynamoDB, e o IMDS
não é acessível por pods (IMDSv2 obrigatório, hop limit 1).

## GitHub Actions (OIDC)
[github-actions.tf](github-actions.tf) cria a role `solidarytech-github-actions`, assumível só pelo repositório (branch main)
via OIDC: push no ECR (CI) e reinício de deployments (self-healing, via EKS access entry + RBAC em `k8s/platform`).
Não há access keys da AWS nos secrets do GitHub.

## DR — Velero ([dr.tf](dr.tf))
Bucket S3 em `us-west-2` (versionado, criptografado, lifecycle) + Velero no cluster com IRSA restrita a esse bucket.
Backup agendado a cada 6h (namespaces `solidarytech` e `argocd`, volumes via node agent). Desligue com `enable_velero=false`.

Demo / restore:
```bash
velero backup create demo --include-namespaces solidarytech --wait
kubectl delete deploy --all -n solidarytech        # simula o desastre
velero restore create --from-backup demo --wait
```
Atenção: o `teardown.sh` apaga o bucket (`force_destroy`); faça a demo de DR antes de destruir a infra.

## Pendente
Módulos de observabilidade; IAM dos integrantes (feito por CLI no final).
