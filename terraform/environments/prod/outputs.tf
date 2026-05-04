output "api_endpoint"    { value = module.api_gateway.upload_endpoint }
output "s3_bucket_name" { value = module.s3.bucket_name }
output "sqs_queue_url"  { value = module.sqs.queue_url }
