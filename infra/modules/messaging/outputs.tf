output "donations_queue_url" {
  value = aws_sqs_queue.donations.url
}

output "donations_queue_arn" {
  value = aws_sqs_queue.donations.arn
}

output "donations_dlq_url" {
  value = aws_sqs_queue.donations_dlq.url
}

output "donations_dlq_arn" {
  value = aws_sqs_queue.donations_dlq.arn
}
