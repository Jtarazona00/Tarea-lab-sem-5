############################
# Upload Lambda
############################
resource "aws_lambda_function" "upload" {
  function_name    = "image-processor-${var.env}-upload"
  filename         = var.upload_lambda_zip
  source_code_hash = filebase64sha256(var.upload_lambda_zip)
  handler          = "index.handler"
  runtime          = "nodejs20.x"
  memory_size      = 256
  timeout          = 30
  role             = var.upload_lambda_role_arn

  environment {
    variables = {
      S3_BUCKET     = var.bucket_name
      UPLOAD_PREFIX = "uploads/"
    }
  }

  vpc_config {
    subnet_ids         = [var.priv_subnet_a_id, var.priv_subnet_b_id]
    security_group_ids = [var.sg_upload_lambda_id]
  }

  tags = { Name = "image-processor-${var.env}-upload" }
}

resource "aws_cloudwatch_log_group" "upload" {
  name              = "/aws/lambda/image-processor-${var.env}-upload"
  retention_in_days = 14
}

############################
# Crop Lambda
############################
resource "aws_lambda_function" "crop" {
  function_name    = "image-processor-${var.env}-crop"
  filename         = var.crop_lambda_zip
  source_code_hash = filebase64sha256(var.crop_lambda_zip)
  handler          = "index.handler"
  runtime          = "nodejs20.x"
  memory_size      = 512
  timeout          = 60
  role             = var.crop_lambda_role_arn

  environment {
    variables = {
      S3_BUCKET        = var.bucket_name
      PROCESSED_PREFIX = "processed/"
    }
  }

  vpc_config {
    subnet_ids         = [var.priv_subnet_a_id, var.priv_subnet_b_id]
    security_group_ids = [var.sg_crop_lambda_id]
  }

  tags = { Name = "image-processor-${var.env}-crop" }
}

resource "aws_cloudwatch_log_group" "crop" {
  name              = "/aws/lambda/image-processor-${var.env}-crop"
  retention_in_days = 14
}

############################
# SQS Event Source Mapping (Crop Lambda)
############################
resource "aws_lambda_event_source_mapping" "sqs_to_crop" {
  event_source_arn                   = var.sqs_queue_arn
  function_name                      = aws_lambda_function.crop.arn
  batch_size                         = 5
  function_response_types            = ["ReportBatchItemFailures"]
  enabled                            = true
}
