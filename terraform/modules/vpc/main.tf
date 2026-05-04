############################
# VPC
############################
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_resolution = true
  enable_dns_hostnames = true

  tags = { Name = "image-processor-${var.env}-vpc" }
}

############################
# Internet Gateway
############################
resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "image-processor-${var.env}-igw" }
}

############################
# Public Subnets
############################
resource "aws_subnet" "pub_a" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = var.pub_subnet_a_cidr
  availability_zone = var.az_a
  tags              = { Name = "image-processor-${var.env}-pub-a" }
}

resource "aws_subnet" "pub_b" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = var.pub_subnet_b_cidr
  availability_zone = var.az_b
  tags              = { Name = "image-processor-${var.env}-pub-b" }
}

############################
# Private Subnets
############################
resource "aws_subnet" "priv_a" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = var.priv_subnet_a_cidr
  availability_zone = var.az_a
  tags              = { Name = "image-processor-${var.env}-priv-a" }
}

resource "aws_subnet" "priv_b" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = var.priv_subnet_b_cidr
  availability_zone = var.az_b
  tags              = { Name = "image-processor-${var.env}-priv-b" }
}

############################
# Elastic IPs + NAT Gateways
############################
resource "aws_eip" "nat_a" {
  domain = "vpc"
  tags   = { Name = "image-processor-${var.env}-eip-nat-a" }
}

resource "aws_eip" "nat_b" {
  domain = "vpc"
  tags   = { Name = "image-processor-${var.env}-eip-nat-b" }
}

resource "aws_nat_gateway" "nat_a" {
  allocation_id = aws_eip.nat_a.id
  subnet_id     = aws_subnet.pub_a.id
  depends_on    = [aws_internet_gateway.igw]
  tags          = { Name = "image-processor-${var.env}-nat-a" }
}

resource "aws_nat_gateway" "nat_b" {
  allocation_id = aws_eip.nat_b.id
  subnet_id     = aws_subnet.pub_b.id
  depends_on    = [aws_internet_gateway.igw]
  tags          = { Name = "image-processor-${var.env}-nat-b" }
}

############################
# Route Tables
############################
resource "aws_route_table" "pub" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }
  tags = { Name = "image-processor-${var.env}-rt-pub" }
}

resource "aws_route_table_association" "pub_a" {
  subnet_id      = aws_subnet.pub_a.id
  route_table_id = aws_route_table.pub.id
}

resource "aws_route_table_association" "pub_b" {
  subnet_id      = aws_subnet.pub_b.id
  route_table_id = aws_route_table.pub.id
}

resource "aws_route_table" "priv_a" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.nat_a.id
  }
  tags = { Name = "image-processor-${var.env}-rt-priv-a" }
}

resource "aws_route_table" "priv_b" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.nat_b.id
  }
  tags = { Name = "image-processor-${var.env}-rt-priv-b" }
}

resource "aws_route_table_association" "priv_a" {
  subnet_id      = aws_subnet.priv_a.id
  route_table_id = aws_route_table.priv_a.id
}

resource "aws_route_table_association" "priv_b" {
  subnet_id      = aws_subnet.priv_b.id
  route_table_id = aws_route_table.priv_b.id
}

############################
# Security Groups
############################
resource "aws_security_group" "upload_lambda" {
  name        = "sg-upload-lambda-${var.env}"
  description = "SG for upload-lambda: no inbound, HTTPS outbound only"
  vpc_id      = aws_vpc.main.id

  egress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTPS to AWS services via VPC endpoints"
  }

  tags = { Name = "sg-upload-lambda-${var.env}" }
}

resource "aws_security_group" "crop_lambda" {
  name        = "sg-crop-lambda-${var.env}"
  description = "SG for crop-lambda: no inbound, HTTPS outbound only"
  vpc_id      = aws_vpc.main.id

  egress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTPS to AWS services via VPC endpoints"
  }

  tags = { Name = "sg-crop-lambda-${var.env}" }
}

resource "aws_security_group" "vpce_sqs" {
  name        = "sg-vpce-sqs-${var.env}"
  description = "SG for SQS Interface VPC Endpoint"
  vpc_id      = aws_vpc.main.id

  ingress {
    from_port       = 443
    to_port         = 443
    protocol        = "tcp"
    security_groups = [aws_security_group.upload_lambda.id, aws_security_group.crop_lambda.id]
    description     = "HTTPS from Lambda SGs"
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "sg-vpce-sqs-${var.env}" }
}

############################
# VPC Endpoints
############################

# S3 Gateway Endpoint (free)
resource "aws_vpc_endpoint" "s3" {
  vpc_id            = aws_vpc.main.id
  service_name      = "com.amazonaws.us-east-1.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = [aws_route_table.priv_a.id, aws_route_table.priv_b.id]

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = "*"
      Action    = ["s3:GetObject", "s3:PutObject"]
      Resource  = "*"
    }]
  })

  tags = { Name = "vpce-s3-${var.env}" }
}

# SQS Interface Endpoint (one ENI per AZ)
resource "aws_vpc_endpoint" "sqs" {
  vpc_id              = aws_vpc.main.id
  service_name        = "com.amazonaws.us-east-1.sqs"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = [aws_subnet.priv_a.id, aws_subnet.priv_b.id]
  security_group_ids  = [aws_security_group.vpce_sqs.id]
  private_dns_enabled = true

  tags = { Name = "vpce-sqs-${var.env}" }
}
