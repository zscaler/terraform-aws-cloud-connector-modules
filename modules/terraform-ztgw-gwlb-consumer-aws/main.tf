# -----------------------------------------------------------------------------
# modules/consumer-aws/gwlb-consumer — AWS GWLB Consumer Integration
#
# Attaches customer AWS VPC workloads to the Zscaler ZTGW Gateway Load Balancer
# via an AWS VPC Endpoint (type GatewayLoadBalancer) and configures subnet route tables.
# -----------------------------------------------------------------------------

# Native Terraform validation of the VPC Endpoint Service via official AWS Provider
data "aws_vpc_endpoint_service" "this" {
  service_name = var.endpoint_service_name
}

# Fix R5: Ensure zero-downtime upgrades from earlier singular aws_vpc_endpoint.this
moved {
  from = aws_vpc_endpoint.this
  to   = aws_vpc_endpoint.this[0]
}

# Fix N6: Use count over length(endpoint_subnet_ids) so greenfield deployments plan in one pass
resource "aws_vpc_endpoint" "this" {
  count             = length(var.endpoint_subnet_ids)
  vpc_id            = var.vpc_id
  service_name      = data.aws_vpc_endpoint_service.this.service_name
  vpc_endpoint_type = "GatewayLoadBalancer"
  subnet_ids        = [var.endpoint_subnet_ids[count.index]]

  tags = merge(
    var.global_tags,
    var.tags,
    {
      Name        = length(var.endpoint_subnet_ids) > 1 ? "${var.deploy_key}-gwlbe-${count.index + 1}" : "${var.deploy_key}-gwlbe"
      ManagedBy   = "terraform-zscaler-ztgw"
      Environment = var.deploy_key
    }
  )
}

locals {
  # Fix F8: Dedicated route table is only created if explicitly requested AND no existing route tables were passed
  has_existing_route_tables    = length(var.workload_route_table_ids) > 0 || length(var.az_to_route_table_ids) > 0
  create_dedicated_route_table = var.create_dedicated_route_table && !local.has_existing_route_tables
  endpoint_count               = max(length(var.endpoint_subnet_ids), 1)

  # Fix R10 & F7: Route table list (az_to_route_table_ids takes precedence over workload_route_table_ids)
  effective_route_tables = length(var.az_to_route_table_ids) > 0 ? values(var.az_to_route_table_ids) : var.workload_route_table_ids

  # Map existing route tables to endpoints across AZs (round-robin by index)
  route_table_to_endpoint_id = {
    for idx, rtb in local.effective_route_tables : rtb => aws_vpc_endpoint.this[idx % local.endpoint_count].id
  }

  all_workload_route_tables = keys(local.route_table_to_endpoint_id)
}

# Fix F7: Dedicated ZTGW Route Tables — one per endpoint subnet (per AZ) for true HA
resource "aws_route_table" "ztgw" {
  count  = local.create_dedicated_route_table ? local.endpoint_count : 0
  vpc_id = var.vpc_id

  tags = merge(
    var.global_tags,
    var.tags,
    {
      Name        = local.endpoint_count > 1 ? "${var.deploy_key}-rtb-ztgw-${count.index + 1}" : "${var.deploy_key}-rtb-ztgw"
      ManagedBy   = "terraform-zscaler-ztgw"
      Environment = var.deploy_key
    }
  )
}

# Steer egress in each dedicated route table to its matching ZTGW Endpoint
resource "aws_route" "dedicated_to_ztgw" {
  count                  = local.create_dedicated_route_table ? local.endpoint_count : 0
  route_table_id         = aws_route_table.ztgw[count.index].id
  destination_cidr_block = var.intercept_cidr_block
  vpc_endpoint_id        = aws_vpc_endpoint.this[count.index].id

  depends_on = [
    aws_vpc_endpoint.this
  ]
}

# Associate customer workload subnets with the dedicated route tables (distributed across endpoints)
resource "aws_route_table_association" "workloads" {
  count          = local.create_dedicated_route_table ? length(var.workload_subnet_ids) : 0
  subnet_id      = var.workload_subnet_ids[count.index]
  route_table_id = aws_route_table.ztgw[count.index % local.endpoint_count].id
}

# Fix F6: If overwrite_existing_routes is true, clear any existing conflicting route so aws_route can create it
resource "terraform_data" "prepare_routes" {
  for_each = var.overwrite_existing_routes ? toset(local.all_workload_route_tables) : []

  input = each.value

  provisioner "local-exec" {
    command = <<-EOT
      if command -v aws &>/dev/null; then
        aws ec2 delete-route --route-table-id "${each.value}" --destination-cidr-block "${var.intercept_cidr_block}" 2>/dev/null || true
      fi
    EOT
  }
}

# In-place route steering for existing route tables (with per-endpoint targeting)
resource "aws_route" "workload_to_ztgw" {
  for_each = toset(local.all_workload_route_tables)

  route_table_id         = each.value
  destination_cidr_block = var.intercept_cidr_block
  vpc_endpoint_id        = local.route_table_to_endpoint_id[each.value]

  depends_on = [
    aws_vpc_endpoint.this,
    terraform_data.prepare_routes
  ]
}
