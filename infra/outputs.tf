output "eks_cluster_name" {
  value = module.eks.cluster_name
}

output "eks_cluster_endpoint" {
  value = module.eks.cluster_endpoint
}

output "ecr_repositories" {
  value = module.ecr.repository_urls
}

output "rds_endpoints" {
  value = module.database.rds_endpoints
}

output "redis_endpoint" {
  value = module.database.redis_endpoint
}

output "sqs_donations_queue_url" {
  value = module.messaging.donations_queue_url
}

output "sqs_donations_dlq_url" {
  value = module.messaging.donations_dlq_url
}

output "dynamodb_volunteers_table" {
  value = module.database.volunteers_table_name
}

output "irsa_role_arns" {
  description = "Anotar nas ServiceAccounts: eks.amazonaws.com/role-arn"
  value = {
    donation-service  = module.irsa_donation.role_arn
    volunteer-service = module.irsa_volunteer.role_arn
  }
}

output "kubeconfig_command" {
  value = "aws eks update-kubeconfig --region ${var.aws_region} --name ${module.eks.cluster_name}"
}
