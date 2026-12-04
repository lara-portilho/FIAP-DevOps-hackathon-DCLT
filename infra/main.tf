provider "aws" {
  region = var.aws_region

  # Política de tags FinOps: toda a infraestrutura nasce com as tags obrigatórias.
  default_tags {
    tags = local.common_tags
  }
}

locals {
  eks_cluster_name = "${var.project_name}-cluster"

  common_tags = {
    Project     = var.tag_project
    Environment = var.tag_environment
    CostCenter  = var.tag_cost_center
    Owner       = var.tag_owner
    ManagedBy   = "terraform"
  }
}

module "networking" {
  source = "./modules/networking"

  project_name     = var.project_name
  aws_region       = var.aws_region
  eks_cluster_name = local.eks_cluster_name
}

module "eks" {
  source = "./modules/eks"

  project_name       = var.project_name
  cluster_name       = local.eks_cluster_name
  public_subnet_ids  = module.networking.public_subnet_ids
  private_subnet_ids = module.networking.private_subnet_ids
  node_instance_type = var.eks_node_instance_type
  node_min           = var.eks_node_min
  node_desired       = var.eks_node_desired
  node_max           = var.eks_node_max
  common_tags        = local.common_tags
}

module "database" {
  source = "./modules/database"

  project_name             = var.project_name
  vpc_id                   = module.networking.vpc_id
  vpc_cidr_block           = module.networking.vpc_cidr_block
  private_subnet_ids       = module.networking.private_subnet_ids
  db_instance_class        = var.db_instance_class
  db_username              = var.db_username
  db_password              = var.db_password
  db_backup_retention_days = var.db_backup_retention_days
  donation_db_multi_az     = var.donation_db_multi_az
  enable_elasticache       = var.enable_elasticache
}

module "messaging" {
  source = "./modules/messaging"

  project_name = var.project_name
}

module "ecr" {
  source = "./modules/ecr"

  project_name = var.project_name
}

# ── IRSA: permissões mínimas por serviço (substitui as policies *FullAccess dos nodes) ──

module "irsa_donation" {
  source = "./modules/irsa"

  name              = "${var.project_name}-donation-service"
  oidc_provider_arn = module.eks.oidc_provider_arn
  oidc_issuer       = module.eks.oidc_issuer
  namespace         = var.k8s_namespace
  service_account   = "donation-service"

  policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["sqs:SendMessage", "sqs:GetQueueAttributes", "sqs:GetQueueUrl"]
      Resource = module.messaging.donations_queue_arn
    }]
  })
}

module "irsa_volunteer" {
  source = "./modules/irsa"

  name              = "${var.project_name}-volunteer-service"
  oidc_provider_arn = module.eks.oidc_provider_arn
  oidc_issuer       = module.eks.oidc_issuer
  namespace         = var.k8s_namespace
  service_account   = "volunteer-service"

  policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "dynamodb:PutItem", "dynamodb:GetItem", "dynamodb:Scan",
        "dynamodb:Query", "dynamodb:UpdateItem", "dynamodb:DescribeTable"
      ]
      Resource = [module.database.volunteers_table_arn, "${module.database.volunteers_table_arn}/index/*"]
    }]
  })
}

# ── Budget (FinOps) ─────────────────────────────────────────────────────────

resource "aws_budgets_budget" "monthly" {
  count = length(var.budget_alert_emails) > 0 ? 1 : 0

  name         = "${var.project_name}-monthly"
  budget_type  = "COST"
  limit_amount = tostring(var.budget_monthly_usd)
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  dynamic "notification" {
    for_each = toset(["50", "80", "100"])
    content {
      comparison_operator        = "GREATER_THAN"
      threshold                  = tonumber(notification.value)
      threshold_type             = "PERCENTAGE"
      notification_type          = "ACTUAL"
      subscriber_email_addresses = var.budget_alert_emails
    }
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 100
    threshold_type             = "PERCENTAGE"
    notification_type          = "FORECASTED"
    subscriber_email_addresses = var.budget_alert_emails
  }
}
