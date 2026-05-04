variable "env" {
  type = string
}

variable "bucket_name" {
  description = "S3 bucket name for image storage"
  type        = string
}

variable "sqs_queue_arn" {
  type = string
}

variable "upload_lambda_role_arn" {
  type = string
}

variable "crop_lambda_role_arn" {
  type = string
}

variable "priv_subnet_a_id" {
  type = string
}

variable "priv_subnet_b_id" {
  type = string
}

variable "sg_upload_lambda_id" {
  type = string
}

variable "sg_crop_lambda_id" {
  type = string
}

variable "upload_lambda_zip" {
  description = "Path to upload lambda zip file"
  type        = string
}

variable "upload_lambda_source_hash" {
  description = "output_base64sha256 from archive_file data source"
  type        = string
}

variable "crop_lambda_zip" {
  description = "Path to crop lambda zip file"
  type        = string
}

variable "crop_lambda_source_hash" {
  description = "output_base64sha256 from archive_file data source"
  type        = string
}
