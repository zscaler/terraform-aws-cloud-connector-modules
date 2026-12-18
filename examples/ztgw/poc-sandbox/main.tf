# ==============================================================================
# examples/ztgw/poc-sandbox (AWS)
#
# Greenfield POC and Sandbox Lab Reference for AWS.
# Builds a self-contained testing VPC with an AWS SSM-managed private EC2 instance,
# provisions the GWLB Endpoint, and steers traffic (0.0.0.0/0) through Zscaler ZTGW.
# ==============================================================================

provider "aws" {
  region = var.aws_region
}

# ------------------------------------------------------------------------------
# 1. Sandbox VPC and Subnets
# ------------------------------------------------------------------------------
resource "aws_vpc" "this" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name  = "${var.deploy_key}-vpc"
    Stack = var.deploy_key
  }
}

# Dedicated subnet for the Gateway Load Balancer Endpoint
resource "aws_subnet" "endpoint" {
  vpc_id               = aws_vpc.this.id
  cidr_block           = var.endpoint_subnet_cidr
  availability_zone_id = var.physical_az_id

  tags = {
    Name  = "${var.deploy_key}-endpoint-subnet"
    Stack = var.deploy_key
  }
}

# Workload subnet where the test VM resides
resource "aws_subnet" "workload" {
  vpc_id               = aws_vpc.this.id
  cidr_block           = var.workload_subnet_cidr
  availability_zone_id = var.physical_az_id

  tags = {
    Name  = "${var.deploy_key}-workload-subnet"
    Stack = var.deploy_key
  }
}

# Route table for the workload subnet
resource "aws_route_table" "workload" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name  = "${var.deploy_key}-workload-rt"
    Stack = var.deploy_key
  }
}

resource "aws_route_table_association" "workload" {
  subnet_id      = aws_subnet.workload.id
  route_table_id = aws_route_table.workload.id
}

# ------------------------------------------------------------------------------
# 2. Test Workload VM (Amazon Linux 2023 with AWS SSM Session Manager)
# ------------------------------------------------------------------------------
data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  # Fix N9: Pin to kernel-6.1 to prevent oscillation between 6.1 and 6.6 builds
  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-kernel-6.1-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_security_group" "workload" {
  name        = "${var.deploy_key}-workload-sg"
  description = "Security group for sandbox workload test instance"
  vpc_id      = aws_vpc.this.id

  egress {
    description = "Allow all outbound traffic to Zscaler ZTGW"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name  = "${var.deploy_key}-workload-sg"
    Stack = var.deploy_key
  }
}

# Fix N8: IAM Role for AWS Systems Manager (SSM) — conditional on var.create_iam_role
resource "aws_iam_role" "ssm" {
  count = var.create_iam_role ? 1 : 0
  name  = "${var.deploy_key}-ssm-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "ec2.amazonaws.com"
      }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "ssm" {
  count      = var.create_iam_role ? 1 : 0
  role       = aws_iam_role.ssm[0].name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "workload" {
  count = var.create_iam_role ? 1 : 0
  name  = "${var.deploy_key}-instance-profile"
  role  = aws_iam_role.ssm[0].name
}

resource "aws_instance" "workload" {
  ami                    = data.aws_ami.al2023.id
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.workload.id
  vpc_security_group_ids = [aws_security_group.workload.id]
  iam_instance_profile   = var.create_iam_role ? aws_iam_instance_profile.workload[0].name : var.existing_iam_instance_profile_name

  lifecycle {
    ignore_changes = [ami]
  }

  tags = {
    Name  = "${var.deploy_key}-workload-instance"
    Stack = var.deploy_key
  }
}

# ------------------------------------------------------------------------------
# 3. Zscaler ZTGW Consumer Plumbing (GWLB Endpoint & Route Steering)
# ------------------------------------------------------------------------------
module "gwlb_consumer" {
  source = "../../../modules/terraform-ztgw-gwlb-consumer-aws"

  vpc_id                    = aws_vpc.this.id
  endpoint_subnet_ids       = [aws_subnet.endpoint.id]
  endpoint_service_name     = var.endpoint_service_name
  workload_route_table_ids  = [aws_route_table.workload.id]
  intercept_cidr_block      = "0.0.0.0/0"
  deploy_key                = var.deploy_key
  overwrite_existing_routes = true
}
