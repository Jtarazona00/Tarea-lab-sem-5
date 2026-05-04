variable "env" {
  type = string
}

variable "dlq_name" {
  description = "Name of the Dead-Letter Queue (used for CloudWatch metric filter)"
  type        = string
}

variable "alarm_email" {
  description = "Email address to notify when DLQ has messages"
  type        = string
  default     = ""
}
