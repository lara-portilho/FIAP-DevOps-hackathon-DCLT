# DLQ: mensagens que falham 5x ficam retidas 14 dias para análise (nenhuma doação é perdida).
resource "aws_sqs_queue" "donations_dlq" {
  name                      = "${var.project_name}-donations-dlq"
  message_retention_seconds = 1209600
  sqs_managed_sse_enabled   = true

  tags = { Name = "${var.project_name}-donations-dlq" }
}

resource "aws_sqs_queue" "donations" {
  name                       = "${var.project_name}-donations"
  message_retention_seconds  = 345600
  visibility_timeout_seconds = 60
  receive_wait_time_seconds  = 20
  sqs_managed_sse_enabled    = true

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.donations_dlq.arn
    maxReceiveCount     = 5
  })

  tags = { Name = "${var.project_name}-donations" }
}

resource "aws_sqs_queue_redrive_allow_policy" "donations_dlq" {
  queue_url = aws_sqs_queue.donations_dlq.id

  redrive_allow_policy = jsonencode({
    redrivePermission = "byQueue"
    sourceQueueArns   = [aws_sqs_queue.donations.arn]
  })
}
