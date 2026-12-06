# ── GitHub Actions -> AWS via OIDC (sem access keys) ─────────────────────────────────────────────
# Uma role assumível SOMENTE pelo repositório do projeto, na branch main, usada por:
#   - CI: login e push de imagens no ECR (workflows de cada serviço)
#   - Self-healing: kubectl rollout restart disparado por alerta (workflow self-healing.yml)
# Elimina o par de secrets AWS_ACCESS_KEY_ID/AWS_SECRET_ACCESS_KEY no GitHub.

variable "github_repository" {
  description = "Repositório (org/nome) autorizado a assumir a role do GitHub Actions"
  type        = string
  default     = "lara-portilho/FIAP-DevOps-hackathon-DCLT"
}

variable "github_branch" {
  type    = string
  default = "main"
}

resource "aws_iam_openid_connect_provider" "github" {
  url             = "https://token.actions.githubusercontent.com"
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = ["6938fd4d98bab03faadb97b34396831e3780aea1"]

  tags = { Name = "${var.project_name}-github-oidc" }
}

data "aws_iam_policy_document" "github_trust" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["repo:${var.github_repository}:ref:refs/heads/${var.github_branch}"]
    }
  }
}

resource "aws_iam_role" "github_actions" {
  name               = "${var.project_name}-github-actions"
  assume_role_policy = data.aws_iam_policy_document.github_trust.json
}

data "aws_iam_policy_document" "github_actions" {
  statement {
    sid       = "EcrLogin"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    sid = "EcrPush"
    actions = [
      "ecr:BatchCheckLayerAvailability", "ecr:InitiateLayerUpload", "ecr:UploadLayerPart",
      "ecr:CompleteLayerUpload", "ecr:PutImage", "ecr:BatchGetImage", "ecr:GetDownloadUrlForLayer"
    ]
    resources = ["arn:aws:ecr:${var.aws_region}:${data.aws_caller_identity.current.account_id}:repository/${var.project_name}/*"]
  }

  # Só descobrir o endpoint do cluster; o que a role pode fazer DENTRO do cluster é definido pelo RBAC
  statement {
    sid       = "EksDescribe"
    actions   = ["eks:DescribeCluster"]
    resources = [module.eks.cluster_arn]
  }
}

resource "aws_iam_role_policy" "github_actions" {
  name   = "${var.project_name}-github-actions-policy"
  role   = aws_iam_role.github_actions.id
  policy = data.aws_iam_policy_document.github_actions.json
}

# Self-healing: a role entra no cluster no grupo "solidarytech:self-healing", que o RBAC em
# k8s/platform/self-healing-rbac.yaml limita a reiniciar deployments do namespace da aplicação.
resource "aws_eks_access_entry" "github_self_healing" {
  cluster_name      = module.eks.cluster_name
  principal_arn     = aws_iam_role.github_actions.arn
  kubernetes_groups = ["${var.k8s_namespace}:self-healing"]
  type              = "STANDARD"
}

output "github_actions_role_arn" {
  description = "Já referenciada nos workflows (.github/workflows)"
  value       = aws_iam_role.github_actions.arn
}
