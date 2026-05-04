locals {
  env = "dev"
}

############################
# Random suffix for S3 bucket
############################
resource "random_id" "suffix" {
  byte_length = 4
}

############################
# Build Lambda packages
############################
resource "null_resource" "build_upload_lambda" {
  triggers = {
    src_hash = sha256(join("", [
      filesha256("${path.module}/../../../lambda/upload/index.js"),
      filesha256("${path.module}/../../../lambda/upload/package.json"),
    ]))
  }

  provisioner "local-exec" {
    working_dir = "${path.module}/../../../lambda/upload"
    command     = "npm install --omit=dev"
  }
}

resource "null_resource" "build_crop_lambda" {
  triggers = {
    src_hash = sha256(join("", [
      filesha256("${path.module}/../../../lambda/crop/index.js"),
      filesha256("${path.module}/../../../lambda/crop/package.json"),
    ]))
  }

  provisioner "local-exec" {
    working_dir = "${path.module}/../../../lambda/crop"
    command     = "npm install --omit=dev"
  }
}

data "archive_file" "upload_lambda" {
  type        = "zip"
  source_dir  = "${path.module}/../../../lambda/upload"
  output_path = "${path.module}/../../../lambda/upload.zip"
  depends_on  = [null_resource.build_upload_lambda]
}

data "archive_file" "crop_lambda" {
  type        = "zip"
  source_dir  = "${path.module}/../../../lambda/crop"
  output_path = "${path.module}/../../../lambda/crop.zip"
  depends_on  = [null_resource.build_crop_lambda]
}

############################
# SQS (created before S3 because S3 needs queue ARN)
############################
module "sqs" {
  source     = "../../modules/sqs"
  env        = local.env
  bucket_arn = "arn:aws:s3:::image-processor-${local.env}-images-${random_id.suffix.hex}"
}

############################
# S3
############################
module "s3" {
  source        = "../../modules/s3"
  env           = local.env
  bucket_suffix = random_id.suffix.hex
  sqs_queue_arn = module.sqs.queue_arn
}

############################
# VPC
############################
module "vpc" {
  source = "../../modules/vpc"
  env    = local.env
}

############################
# IAM
############################
module "iam" {
  source        = "../../modules/iam"
  env           = local.env
  bucket_arn    = module.s3.bucket_arn
  sqs_queue_arn = module.sqs.queue_arn
}

############################
# Lambda
############################
module "lambda" {
  source                 = "../../modules/lambda"
  env                    = local.env
  bucket_name            = module.s3.bucket_name
  sqs_queue_arn          = module.sqs.queue_arn
  upload_lambda_role_arn = module.iam.upload_lambda_role_arn
  crop_lambda_role_arn   = module.iam.crop_lambda_role_arn
  priv_subnet_a_id       = module.vpc.priv_subnet_a_id
  priv_subnet_b_id       = module.vpc.priv_subnet_b_id
  sg_upload_lambda_id    = module.vpc.sg_upload_lambda_id
  sg_crop_lambda_id      = module.vpc.sg_crop_lambda_id
  upload_lambda_zip         = data.archive_file.upload_lambda.output_path
  upload_lambda_source_hash = data.archive_file.upload_lambda.output_base64sha256
  crop_lambda_zip           = data.archive_file.crop_lambda.output_path
  crop_lambda_source_hash   = data.archive_file.crop_lambda.output_base64sha256
}

############################
# API Gateway
############################
module "api_gateway" {
  source                      = "../../modules/api_gateway"
  env                         = local.env
  upload_lambda_invoke_arn    = module.lambda.upload_lambda_invoke_arn
  upload_lambda_function_name = module.lambda.upload_lambda_function_name
}

############################
# Observability
############################
module "observability" {
  source      = "../../modules/observability"
  env         = local.env
  dlq_name    = module.sqs.dlq_name
  alarm_email = var.alarm_email
}
