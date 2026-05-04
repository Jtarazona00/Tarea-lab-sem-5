output "vpc_id"              { value = aws_vpc.main.id }
output "priv_subnet_a_id"   { value = aws_subnet.priv_a.id }
output "priv_subnet_b_id"   { value = aws_subnet.priv_b.id }
output "sg_upload_lambda_id" { value = aws_security_group.upload_lambda.id }
output "sg_crop_lambda_id"   { value = aws_security_group.crop_lambda.id }
output "vpce_s3_id"          { value = aws_vpc_endpoint.s3.id }
output "vpce_sqs_id"         { value = aws_vpc_endpoint.sqs.id }
