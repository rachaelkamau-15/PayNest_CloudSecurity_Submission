variable "aws_region" {
  type    = string
  default = "us-east-1"
}
variable "vpc_cidr" {
  type    = string
  default = "10.20.0.0/16"
}
#  CIDRs ONLY
variable "public_a_cidr" {
  type    = string
  default = "10.20.1.0/24"
}

variable "private_a_cidr" {
  type    = string
  default = "10.20.2.0/24"
}

variable "public_b_cidr" {
  type    = string
  default = "10.20.3.0/24"
}

variable "private_b_cidr" {
  type    = string
  default = "10.20.4.0/24"
}

variable "az_a" {
  type    = string
  default = "us-east-1a"
}

variable "az_b" {
  type    = string
  default = "us-east-1b"
}
