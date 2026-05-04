variable "env" {
  description = "Deployment environment (dev, qa, prod)"
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "az_a" {
  description = "Availability zone A"
  type        = string
  default     = "us-east-1a"
}

variable "az_b" {
  description = "Availability zone B"
  type        = string
  default     = "us-east-1b"
}

variable "pub_subnet_a_cidr" {
  type    = string
  default = "10.0.1.0/24"
}

variable "pub_subnet_b_cidr" {
  type    = string
  default = "10.0.2.0/24"
}

variable "priv_subnet_a_cidr" {
  type    = string
  default = "10.0.11.0/24"
}

variable "priv_subnet_b_cidr" {
  type    = string
  default = "10.0.12.0/24"
}
