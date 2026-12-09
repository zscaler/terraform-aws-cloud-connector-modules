# -----------------------------------------------------------------------------
# modules/consumer-aws/gwlb-consumer — AWS GWLB Consumer Integration
#
# Attaches customer AWS VPC workloads to the Zscaler ZTGW Gateway Load Balancer
# via an AWS VPC Endpoint (type GatewayLoadBalancer) and configures subnet route tables.
# -----------------------------------------------------------------------------

data "aws_region" "current" {}

# Native Terraform validation of the VPC Endpoint Service via official AWS Provider
data "aws_vpc_endpoint_service" "this" {
  service_name = var.endpoint_service_name
}

resource "aws_vpc_endpoint" "this" {
  for_each          = toset(var.endpoint_subnet_ids)
  vpc_id            = var.vpc_id
  service_name      = data.aws_vpc_endpoint_service.this.service_name
  vpc_endpoint_type = "GatewayLoadBalancer"
  subnet_ids        = [each.value]

  tags = merge(
    var.global_tags,
    var.tags,
    {
      Name        = length(var.endpoint_subnet_ids) > 1 ? "${var.deploy_key}-gwlbe-${each.value}" : "${var.deploy_key}-gwlbe"
      ManagedBy   = "terraform-zscaler-ztgw"
      Environment = var.deploy_key
    }
  )
}

# Dedicated ZTGW Route Table (Enterprise Best Practice: Leaves existing route tables untouched)
resource "aws_route_table" "ztgw" {
  count  = var.create_dedicated_route_table ? 1 : 0
  vpc_id = var.vpc_id

  tags = merge(
    var.global_tags,
    var.tags,
    {
      Name        = "${var.deploy_key}-rtb-ztgw"
      ManagedBy   = "terraform-zscaler-ztgw"
      Environment = var.deploy_key
    }
  )
}

# Steer default egress in the dedicated route table to the ZTGW Endpoint
resource "aws_route" "dedicated_to_ztgw" {
  count                  = var.create_dedicated_route_table ? 1 : 0
  route_table_id         = aws_route_table.ztgw[0].id
  destination_cidr_block = var.intercept_cidr_block
  vpc_endpoint_id        = values(aws_vpc_endpoint.this)[0].id

  depends_on = [
    aws_vpc_endpoint.this
  ]
}

# Associate customer workload subnets with the dedicated ZTGW route table
resource "aws_route_table_association" "workloads" {
  for_each       = var.create_dedicated_route_table ? toset(var.workload_subnet_ids) : []
  subnet_id      = each.value
  route_table_id = aws_route_table.ztgw[0].id
}

# In-place route steering (only applies if workload_route_table_ids is explicitly provided)
resource "aws_route" "workload_to_ztgw" {
  for_each = toset(var.workload_route_table_ids)

  route_table_id         = each.value
  destination_cidr_block = var.intercept_cidr_block
  vpc_endpoint_id        = values(aws_vpc_endpoint.this)[0].id

  depends_on = [
    aws_vpc_endpoint.this
  ]
}
