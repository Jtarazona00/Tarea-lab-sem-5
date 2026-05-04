############################
# Dead-Letter Queue
############################
resource "aws_sqs_queue" "dlq" {
  name                      = "image-processor-${var.env}-image-dlq"
  message_retention_seconds = 1209600 # 14 days

  tags = { Name = "image-processor-${var.env}-image-dlq" }
}

############################
# Main Queue
############################
resource "aws_sqs_queue" "main" {
  name                       = "image-processor-${var.env}-image-queue"
  visibility_timeout_seconds = 360  # 6x Lambda timeout (60s)
  message_retention_seconds  = 86400 # 1 day
  receive_wait_time_seconds  = 20   # long polling

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.dlq.arn
    maxReceiveCount     = 3
  })

  tags = { Name = "image-processor-${var.env}-image-queue" }
}

############################
# Queue Policy – allow S3 to publish
############################
resource "aws_sqs_queue_policy" "allow_s3" {
  queue_url = aws_sqs_queue.main.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "AllowS3ToSendMessage"
      Effect    = "Allow"
      Principal = { Service = "s3.amazonaws.com" }
      Action    = "sqs:SendMessage"
      Resource  = aws_sqs_queue.main.arn
      Condition = {
        ArnLike = { "aws:SourceArn" = var.bucket_arn }
      }
    }]
  })
}
