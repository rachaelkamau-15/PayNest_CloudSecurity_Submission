terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

# REFERENCE TEMPLATE:
# The PayNest lab resources were created manually. Do NOT run `terraform apply`
# against this configuration until you either import existing resources into
# Terraform state or deliberately choose a new, isolated set of resource names.
# CIDRs below are proposed example allocations inside 10.20.0.0/16 and must be
# checked against the actual subnet CIDRs before use.

data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  common_tags = {
    Project     = "PayNest-CloudSecurity"
    Owner       = "LabOwner"
    Environment = "Lab"
  }
}

resource "aws_vpc" "paynest" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = merge(local.common_tags, { Name = "paynest-lab" })
}

resource "aws_internet_gateway" "paynest" {
  vpc_id = aws_vpc.paynest.id
  tags   = merge(local.common_tags, { Name = "paynest-lab-igw" })
}

resource "aws_subnet" "public_a" {
  vpc_id                  = aws_vpc.paynest.id
  cidr_block              = var.public_a_cidr
  availability_zone       = var.az_a
  map_public_ip_on_launch = true
  tags                    = merge(local.common_tags, { Name = "paynest-lab-subnet-public1-us-east-1a" })
}

resource "aws_subnet" "private_a" {
  vpc_id            = aws_vpc.paynest.id
  cidr_block        = var.private_a_cidr
  availability_zone = var.az_a
  tags              = merge(local.common_tags, { Name = "paynest-lab-subnet-private1-us-east-1a" })
}

resource "aws_subnet" "public_b" {
  vpc_id                  = aws_vpc.paynest.id
  cidr_block              = var.public_b_cidr
  availability_zone       = var.az_b
  map_public_ip_on_launch = true
  tags                    = merge(local.common_tags, { Name = "paynest-lab-subnet-public2-us-east-1b" })
}

resource "aws_subnet" "private_b" {
  vpc_id            = aws_vpc.paynest.id
  cidr_block        = var.private_b_cidr
  availability_zone = var.az_b
  tags              = merge(local.common_tags, { Name = "paynest-lab-subnet-private2-us-east-1b" })
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.paynest.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.paynest.id
  }
  tags = merge(local.common_tags, { Name = "paynest-lab-rtb-public" })
}

resource "aws_route_table_association" "public_a" {
  subnet_id      = aws_subnet.public_a.id
  route_table_id = aws_route_table.public.id
}
resource "aws_route_table_association" "public_b" {
  subnet_id      = aws_subnet.public_b.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table" "private_a" {
  vpc_id = aws_vpc.paynest.id
  tags   = merge(local.common_tags, { Name = "paynest-lab-rtb-private1-us-east-1a" })
}
resource "aws_route_table" "private_b" {
  vpc_id = aws_vpc.paynest.id
  tags   = merge(local.common_tags, { Name = "paynest-lab-rtb-private2-us-east-1b" })
}
resource "aws_route_table_association" "private_a" {
  subnet_id      = aws_subnet.private_a.id
  route_table_id = aws_route_table.private_a.id
}
resource "aws_route_table_association" "private_b" {
  subnet_id      = aws_subnet.private_b.id
  route_table_id = aws_route_table.private_b.id
}

resource "aws_vpc_endpoint" "s3" {
  vpc_id            = aws_vpc.paynest.id
  service_name      = "com.amazonaws.${var.aws_region}.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids = [
    aws_route_table.private_a.id,
    aws_route_table.private_b.id
  ]
  tags = merge(local.common_tags, { Name = "paynest-lab-vpce-s3" })
}

resource "aws_security_group" "alb" {
  name        = "PayNest-ALB-SG"
  description = "Public HTTP and HTTPS ingress for the PayNest ALB"
  vpc_id      = aws_vpc.paynest.id
  ingress {
    description = "HTTP from internet"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    description = "HTTPS from internet"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    description     = "Forward web traffic to application tier"
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.app.id]
  }
  tags = merge(local.common_tags, { Name = "PayNest-ALB-SG" })
}

resource "aws_security_group" "app" {
  name        = "PayNest-App-SG"
  description = "Application traffic only from the ALB security group"
  vpc_id      = aws_vpc.paynest.id

  # Egress remains explicitly open in this starter template to avoid
  # breaking SSM/service connectivity before endpoints and endpoint SGs
  # have been designed. Restrict after connectivity tests.
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = merge(local.common_tags, { Name = "PayNest-App-SG" })
}

# Separate ingress rule breaks the cyclic dependency between alb and app SGs.
resource "aws_vpc_security_group_ingress_rule" "app_from_alb" {
  security_group_id            = aws_security_group.app.id
  description                  = "HTTP only from ALB"
  from_port                    = 80
  to_port                      = 80
  ip_protocol                  = "tcp"
  referenced_security_group_id = aws_security_group.alb.id
}

resource "aws_lb" "paynest" {
  name               = "paynest-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]
  subnets            = [aws_subnet.public_a.id, aws_subnet.public_b.id]
  tags               = local.common_tags
}

resource "aws_lb_target_group" "app" {
  name        = "PayNest-App-TG"
  port        = 80
  protocol    = "HTTP"
  vpc_id      = aws_vpc.paynest.id
  target_type = "instance"
  health_check {
    enabled             = true
    path                = "/"
    protocol            = "HTTP"
    matcher             = "200"
    healthy_threshold   = 2
    unhealthy_threshold = 2
  }
  tags = local.common_tags
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.paynest.arn
  port              = 80
  protocol          = "HTTP"
  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app.arn
  }
}

output "vpc_id" { value = aws_vpc.paynest.id }
output "alb_dns_name" { value = aws_lb.paynest.dns_name }
output "target_group_arn" { value = aws_lb_target_group.app.arn }
