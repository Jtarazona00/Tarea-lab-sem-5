variable "env" {
  type = string
}

variable "bucket_arn" {
  description = "ARN of the S3 images bucket"
  type        = string
}

variable "sqs_queue_arn" {
  description = "ARN of the main SQS queue"
  type        = string
}
