variable "aws_region" {
  description = "Região principal"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Prefixo usado no nome de todos os recursos"
  type        = string
  default     = "solidarytech"
}

# ── Tags FinOps (obrigatórias, aplicadas a TODOS os recursos via default_tags) ──

variable "tag_project" {
  type    = string
  default = "SolidaryTech"
}

variable "tag_environment" {
  type    = string
  default = "Production"
}

variable "tag_cost_center" {
  type    = string
  default = "NGO-Core"
}

variable "tag_owner" {
  description = "Time responsável (tag Owner)"
  type        = string
  default     = "DCLT"
}

variable "k8s_namespace" {
  description = "Namespace das aplicações (usado nas trust policies IRSA)"
  type        = string
  default     = "solidarytech"
}

# ── EKS ────────────────────────────────────────────────────────────────────

variable "eks_node_instance_type" {
  description = "Tipo de instância dos nodes. m7i-flex.large é Free Tier eligible; t3.small não comporta a stack de observabilidade."
  type        = string
  default     = "m7i-flex.large"
}

variable "eks_node_min" {
  type    = number
  default = 1
}

variable "eks_node_desired" {
  type    = number
  default = 2
}

variable "eks_node_max" {
  type    = number
  default = 3
}

# ── RDS ────────────────────────────────────────────────────────────────────

variable "db_instance_class" {
  type    = string
  default = "db.t3.micro"
}

variable "db_username" {
  type    = string
  default = "postgres"
}

variable "db_password" {
  type      = string
  sensitive = true
}

variable "db_backup_retention_days" {
  description = "Retenção de backups automáticos do RDS (base do RPO). Contas Free Tier podem limitar a 1."
  type        = number
  default     = 1
}

variable "donation_db_multi_az" {
  description = "Multi-AZ no banco de doações (hot path). Dobra o custo do RDS; ligue para a demo de resiliência."
  type        = bool
  default     = false
}

# ── ElastiCache ────────────────────────────────────────────────────────────

variable "enable_elasticache" {
  type    = bool
  default = true
}

# ── FinOps / Budgets ───────────────────────────────────────────────────────

variable "budget_monthly_usd" {
  description = "Limite mensal do AWS Budget, em USD"
  type        = number
  default     = 150
}

variable "budget_alert_emails" {
  description = "E-mails que recebem os alertas do Budget (vazio desativa o budget)"
  type        = list(string)
  default     = []
}
