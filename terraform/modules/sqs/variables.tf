variable "env" {
  description = "Deployment environment"
  type        = string
}

variable "bucket_arn" {
  description = "ARN of the S3 bucket allowed to send notifications to this queue"
  type        = string
}
