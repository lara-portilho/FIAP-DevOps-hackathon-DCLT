# ── Disaster Recovery (Opção A do hackathon): backup do cluster com Velero → S3 em outra região ──
#
# O Velero salva os manifestos (e, via node agent, o conteúdo dos volumes) num bucket S3 na região
# secundária. Se a região principal cair, o bucket continua acessível e permite restaurar o cluster
# em um EKS novo (terraform apply + velero restore). Os dados de doação ficam no RDS (ver PCN).

variable "enable_velero" {
  description = "Instala o Velero e cria o bucket de backup na região de DR"
  type        = bool
  default     = true
}

variable "dr_region" {
  description = "Região secundária que guarda os backups do cluster"
  type        = string
  default     = "us-west-2"
}

variable "velero_backup_schedule" {
  description = "Cron do backup agendado (UTC)"
  type        = string
  default     = "0 */6 * * *"
}

variable "velero_backup_ttl" {
  description = "Retenção de cada backup"
  type        = string
  default     = "168h"
}

provider "aws" {
  alias  = "dr"
  region = var.dr_region

  default_tags {
    tags = local.common_tags
  }
}

data "aws_caller_identity" "current" {}

locals {
  velero_bucket    = "${var.project_name}-velero-dr-${data.aws_caller_identity.current.account_id}"
  velero_namespace = "velero"
}

resource "aws_s3_bucket" "velero" {
  count    = var.enable_velero ? 1 : 0
  provider = aws.dr

  bucket        = local.velero_bucket
  force_destroy = true # teardown do hackathon; em produção real: false

  tags = { Name = local.velero_bucket }
}

resource "aws_s3_bucket_versioning" "velero" {
  count    = var.enable_velero ? 1 : 0
  provider = aws.dr
  bucket   = aws_s3_bucket.velero[0].id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "velero" {
  count    = var.enable_velero ? 1 : 0
  provider = aws.dr
  bucket   = aws_s3_bucket.velero[0].id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "velero" {
  count    = var.enable_velero ? 1 : 0
  provider = aws.dr
  bucket   = aws_s3_bucket.velero[0].id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# FinOps: versões antigas e uploads incompletos não ficam acumulando custo.
resource "aws_s3_bucket_lifecycle_configuration" "velero" {
  count    = var.enable_velero ? 1 : 0
  provider = aws.dr
  bucket   = aws_s3_bucket.velero[0].id

  rule {
    id     = "expire-old"
    status = "Enabled"

    filter {}

    noncurrent_version_expiration {
      noncurrent_days = 7
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 3
    }
  }
}

# IRSA: o Velero só enxerga o bucket de DR (nada de EC2/EBS: volumes vão pelo node agent para o S3).
module "irsa_velero" {
  count  = var.enable_velero ? 1 : 0
  source = "./modules/irsa"

  name              = "${var.project_name}-velero"
  oidc_provider_arn = module.eks.oidc_provider_arn
  oidc_issuer       = module.eks.oidc_issuer
  namespace         = local.velero_namespace
  service_account   = "velero"

  policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:GetObject", "s3:PutObject", "s3:DeleteObject",
          "s3:AbortMultipartUpload", "s3:ListMultipartUploadParts"
        ]
        Resource = "${aws_s3_bucket.velero[0].arn}/*"
      },
      {
        Effect   = "Allow"
        Action   = ["s3:ListBucket", "s3:GetBucketLocation"]
        Resource = aws_s3_bucket.velero[0].arn
      }
    ]
  })
}

resource "helm_release" "velero" {
  count = var.enable_velero ? 1 : 0

  name             = "velero"
  repository       = "https://vmware-tanzu.github.io/helm-charts"
  chart            = "velero"
  namespace        = local.velero_namespace
  create_namespace = true
  version          = "12.2.5"

  values = [yamlencode({
    # fsGroup necessário para ler o token do IRSA
    podSecurityContext = { fsGroup = 1337 }

    initContainers = [{
      name            = "velero-plugin-for-aws"
      image           = "velero/velero-plugin-for-aws:v1.13.1"
      imagePullPolicy = "IfNotPresent"
      volumeMounts    = [{ mountPath = "/target", name = "plugins" }]
    }]

    credentials = { useSecret = false }

    serviceAccount = {
      server = {
        create = true
        name   = "velero"
        annotations = {
          "eks.amazonaws.com/role-arn" = module.irsa_velero[0].role_arn
        }
      }
    }

    configuration = {
      backupStorageLocation = [{
        name     = "default"
        provider = "aws"
        bucket   = aws_s3_bucket.velero[0].id
        default  = true
        config   = { region = var.dr_region }
      }]
      # Volumes (PVs) são copiados para o bucket via node agent (kopia); sem snapshots EBS regionais.
      defaultVolumesToFsBackup = true
    }

    snapshotsEnabled = false
    deployNodeAgent  = true

    resources = {
      requests = { cpu = "50m", memory = "128Mi" }
      limits   = { cpu = "500m", memory = "512Mi" }
    }

    schedules = {
      cluster-backup = {
        disabled = false
        schedule = var.velero_backup_schedule
        template = {
          ttl                = var.velero_backup_ttl
          includedNamespaces = [var.k8s_namespace, "argocd"]
          storageLocation    = "default"
        }
      }
    }
  })]

  depends_on = [module.eks, aws_s3_bucket.velero]
}

output "velero_bucket" {
  value = var.enable_velero ? aws_s3_bucket.velero[0].id : null
}
