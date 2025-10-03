provider "aws" {
  region = "us-east-1"
}

# 🔑 Generate a new SSH key pair (or replace with your own)
resource "tls_private_key" "ec2_key" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

resource "aws_key_pair" "ec2_key" {
  key_name   = "demo-ec2-key"
  public_key = tls_private_key.ec2_key.public_key_openssh
}

resource "local_file" "private_key" {
  content         = tls_private_key.ec2_key.private_key_pem
  filename        = "${path.module}/demo-ec2-key.pem"
  file_permission = "0400"
}

# 📡 Find the demo VPC by name
data "aws_vpc" "demo" {
  filter {
    name   = "tag:Name"
    values = ["demo-vpc"]
  }
}

# Pick a subnet from the demo-vpc
data "aws_subnets" "demo" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.demo.id]
  }
}

# 🔒 Security Group for SSH, HTTP, HTTPS
resource "aws_security_group" "demo_sg" {
  name        = "demo-ec2-sg"
  description = "Allow SSH, HTTP, and HTTPS"
  vpc_id      = data.aws_vpc.demo.id

  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTPS"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "Allow all outbound"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# 🖥️ EC2 Instance
resource "aws_instance" "demo_ec2" {
  ami                    = "ami-0c02fb55956c7d316" # Amazon Linux 2 (us-east-1)
  instance_type          = "t3.micro"
  subnet_id              = element(data.aws_subnets.demo.ids, 0)
  vpc_security_group_ids = [aws_security_group.demo_sg.id]
  key_name               = aws_key_pair.ec2_key.key_name
  associate_public_ip_address = true

  tags = {
    Name = "Demo-EC2"
  }
}

# 📤 Outputs
output "ec2_public_ip" {
  value = aws_instance.demo_ec2.public_ip
}

output "ssh_command" {
  value = "ssh -i demo-ec2-key.pem ec2-user@${aws_instance.demo_ec2.public_ip}"
}