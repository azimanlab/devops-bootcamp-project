variable "aws_region" {
  description = "AWS region for all resources."
  type        = string
  default     = "ap-southeast-1"
}

variable "availability_zone" {
  description = "Availability zone for subnets."
  type        = string
  default     = "ap-southeast-1a"
}

variable "instance_type" {
  description = "EC2 instance type for all three servers."
  type        = string
  default     = "t3.small"
}

variable "vpc_cidr" {
  description = "CIDR block for devops-vpc."
  type        = string
  default     = "10.0.0.0/24"
}

variable "public_subnet_cidr" {
  description = "CIDR block for devops-public-subnet."
  type        = string
  default     = "10.0.0.0/25"
}

variable "private_subnet_cidr" {
  description = "CIDR block for devops-private-subnet."
  type        = string
  default     = "10.0.0.128/25"
}

variable "web_private_ip" {
  description = "Static private IP for the web server."
  type        = string
  default     = "10.0.0.5"
}

variable "controller_private_ip" {
  description = "Static private IP for the Ansible controller."
  type        = string
  default     = "10.0.0.135"
}

variable "monitoring_private_ip" {
  description = "Static private IP for the monitoring server."
  type        = string
  default     = "10.0.0.136"
}
