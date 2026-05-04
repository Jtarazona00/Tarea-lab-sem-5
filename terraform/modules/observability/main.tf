############################
# SNS Topic for alarms
############################
resource "aws_sns_topic" "alarms" {
  name = "image-processor-${var.env}-alarms"
}

resource "aws_sns_topic_subscription" "email" {
  count     = var.alarm_email != "" ? 1 : 0
  topic_arn = aws_sns_topic.alarms.arn
  protocol  = "email"
  endpoint  = var.alarm_email
}

############################
# CloudWatch Alarm — DLQ messages
############################
resource "aws_cloudwatch_metric_alarm" "dlq_messages" {
  alarm_name          = "image-processor-${var.env}-dlq-messages-alarm"
  alarm_description   = "Alert when messages appear in the Dead-Letter Queue"
  namespace           = "AWS/SQS"
  metric_name         = "ApproximateNumberOfMessagesVisible"
  dimensions          = { QueueName = var.dlq_name }
  statistic           = "Sum"
  period              = 60
  evaluation_periods  = 1
  threshold           = 0
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alarms.arn]
}
