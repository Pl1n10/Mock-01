# Security Group allowing SSH and HTTP
resource "aws_security_group" "web_sg" {
  name        = "web-sg"
  description = "Allow SSH and HTTP inbound"
  vpc_id      = data.aws_vpc.default.id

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

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "web-sg"
  }
}

# Use default VPC and a public subnet
data "aws_vpc" "default" {
  default = true
}

# Fixed: use aws_subnets instead of deprecated aws_subnet_ids
data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

# Get latest Amazon Linux 2023 AMI
data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["137112412989"] # Amazon

  filter {
    name   = "name"
    values = ["al2023-ami-*-kernel-6.1-x86_64"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }
}

# Pick first subnet id (public) - for demo
locals {
  subnet_id = tolist(data.aws_subnets.default.ids)[0]
  user_data = <<-EOT
    #!/bin/bash
    set -eux
    dnf update -y
    dnf install -y nginx jq
    systemctl enable nginx
    INSTANCE_ID=$(curl -s http://169.254.169.254/latest/meta-data/instance-id)
    AZ=$(curl -s http://169.254.169.254/latest/meta-data/placement/availability-zone)
    cat > /usr/share/nginx/html/index.html <<HTML
    <!DOCTYPE html>
    <html>
    <head>
      <meta charset="UTF-8">
      <title>AWS Demo - EC2 + Nginx</title>
      <style>
        body {
          font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif;
          max-width: 800px;
          margin: 50px auto;
          padding: 20px;
          background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
          color: white;
        }
        .container {
          background: rgba(255, 255, 255, 0.1);
          border-radius: 15px;
          padding: 40px;
          backdrop-filter: blur(10px);
          box-shadow: 0 8px 32px 0 rgba(31, 38, 135, 0.37);
        }
        h1 { margin-top: 0; font-size: 2.5em; }
        .info { 
          background: rgba(255, 255, 255, 0.2);
          padding: 15px;
          border-radius: 8px;
          margin: 10px 0;
        }
        .label { opacity: 0.8; font-size: 0.9em; }
        .value { font-size: 1.3em; font-weight: bold; }
      </style>
    </head>
    <body>
      <div class="container">
        <h1>🚀 It works!</h1>
        <p>Your EC2 instance is running Nginx successfully.</p>
        <div class="info">
          <div class="label">Instance ID</div>
          <div class="value">${INSTANCE_ID}</div>
        </div>
        <div class="info">
          <div class="label">Availability Zone</div>
          <div class="value">${AZ}</div>
        </div>
      </div>
    </body>
    </html>
    HTML
    systemctl start nginx
  EOT
}

resource "aws_instance" "web" {
  ami                         = data.aws_ami.al2023.id
  instance_type               = var.instance_type
  subnet_id                   = local.subnet_id
  vpc_security_group_ids      = [aws_security_group.web_sg.id]
  associate_public_ip_address = true
  key_name                    = var.key_name
  user_data                   = local.user_data

  tags = {
    Name = "aws-demo-web"
  }
}
