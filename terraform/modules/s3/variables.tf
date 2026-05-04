variable "env" {
  description = "Deployment environment"
  type        = string
}

variable "bucket_suffix" {
  description = "Random suffix to make bucket name globally unique"
  type        = string
}

variable "sqs_queue_arn" {
  description = "ARN of the SQS queue to receive S3 event notifications"
  type        = string
}
