output "api_endpoint" {
  description = "POST endpoint for image uploads"
  value       = module.api_gateway.upload_endpoint
}

output "s3_bucket_name" {
  description = "S3 bucket storing images"
  value       = module.s3.bucket_name
}

output "sqs_queue_url" {
  value = module.sqs.queue_url
}
