output "rds_endpoints" {
  value = { for k, v in aws_db_instance.services : k => v.address }
}

output "redis_endpoint" {
  value = var.enable_elasticache ? aws_elasticache_cluster.redis[0].cache_nodes[0].address : null
}

output "volunteers_table_name" {
  value = aws_dynamodb_table.volunteers.name
}

output "volunteers_table_arn" {
  value = aws_dynamodb_table.volunteers.arn
}
