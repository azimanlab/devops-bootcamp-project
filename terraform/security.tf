# Public Security Group (for web server)
resource "aws_security_group" "public" {
  name        = "devops-public-sg"
  description = "Security group for public web server"
  vpc_id      = aws_vpc.main.id

  tags = {
    Name = "devops-public-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "public_http" {
  security_group_id = aws_security_group.public.id
  description       = "Allow HTTP from anywhere"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
}

resource "aws_vpc_security_group_ingress_rule" "public_node_exporter" {
  security_group_id = aws_security_group.public.id
  description       = "Allow node_exporter (9100) from monitoring server"
  cidr_ipv4         = "${var.monitoring_private_ip}/32"
  ip_protocol       = "tcp"
  from_port         = 9100
  to_port           = 9100
}

resource "aws_vpc_security_group_ingress_rule" "public_ssh_vpc" {
  security_group_id = aws_security_group.public.id
  description       = "Allow SSH from VPC subnet"
  cidr_ipv4         = var.vpc_cidr
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
}

resource "aws_vpc_security_group_egress_rule" "public_all_outbound" {
  security_group_id = aws_security_group.public.id
  description       = "Allow all outbound traffic"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

# Private Security Group (for Ansible controller & monitoring server)
resource "aws_security_group" "private" {
  name        = "devops-private-sg"
  description = "Security group for private servers (controller and monitoring)"
  vpc_id      = aws_vpc.main.id

  tags = {
    Name = "devops-private-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "private_ssh_vpc" {
  security_group_id = aws_security_group.private.id
  description       = "Allow SSH from VPC subnet"
  cidr_ipv4         = var.vpc_cidr
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
}

resource "aws_vpc_security_group_egress_rule" "private_all_outbound" {
  security_group_id = aws_security_group.private.id
  description       = "Allow all outbound traffic"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}
