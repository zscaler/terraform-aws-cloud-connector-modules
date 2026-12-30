################################################################################
# Generate a unique random string for resource name assignment and key pair
################################################################################
resource "random_string" "suffix" {
  length  = 8
  upper   = false
  special = false
}


################################################################################
# Map default tags with values to be assigned to all tagged resources
################################################################################
locals {
  global_tags = {
    Owner                                                                                 = var.owner_tag
    ManagedBy                                                                             = "terraform"
    Vendor                                                                                = "Zscaler"
    "zs-edge-connector-cluster/${var.name_prefix}-cluster-${random_string.suffix.result}" = "shared"
  }
}


################################################################################
# The following lines generates a new SSH key pair and stores the PEM file 
# locally. The public key output is used as the instance_key passed variable 
# to the ec2 modules for admin_ssh_key public_key authentication.
# This is not recommended for production deployments. Please consider modifying 
# to pass your own custom public key file located in a secure location.   
################################################################################
resource "tls_private_key" "key" {
  algorithm = var.tls_key_algorithm
}

resource "aws_key_pair" "deployer" {
  key_name   = "${var.name_prefix}-key-${random_string.suffix.result}"
  public_key = tls_private_key.key.public_key_openssh
}

resource "local_file" "private_key" {
  content         = tls_private_key.key.private_key_pem
  filename        = "../${var.name_prefix}-key-${random_string.suffix.result}.pem"
  file_permission = "0600"
}


################################################################################
# 1. Create/reference all network infrastructure resource dependencies for all 
#    child modules (vpc, igw, nat gateway, subnets, route tables)
################################################################################
module "network" {
  source            = "../../modules/terraform-zscc-network-aws"
  name_prefix       = var.name_prefix
  resource_tag      = random_string.suffix.result
  global_tags       = local.global_tags
  zpa_enabled       = var.zpa_enabled
  workloads_enabled = var.workloads_enabled
  gwlb_enabled      = var.gwlb_enabled
  gwlb_endpoint_ids = module.gwlb_endpoint.gwlbe
  az_count          = var.az_count
  vpc_cidr          = var.vpc_cidr
  public_subnets    = var.public_subnets
  cc_subnets        = var.cc_subnets
  route53_subnets   = var.route53_subnets

  #bring-your-own variables
  byo_vpc                 = var.byo_vpc
  byo_vpc_id              = var.byo_vpc_id
  byo_subnets             = var.byo_subnets
  byo_subnet_ids          = var.byo_subnet_ids
  byo_igw                 = var.byo_igw
  byo_igw_id              = var.byo_igw_id
  byo_ngw                 = var.byo_ngw
  byo_ngw_ids             = var.byo_ngw_ids
  cc_route_table_enabled  = var.cc_route_table_enabled
  byo_r53_subnet_ids      = var.byo_r53_subnet_ids
  r53_route_table_enabled = var.r53_route_table_enabled
}


################################################################################
# 2. Create specified number CC VMs per cc_count which will span equally across 
#    designated availability zones per az_count. E.g. cc_count set to 4 and 
#    az_count set to 2 will create 2x CCs in AZ1 and 2x CCs in AZ2
################################################################################
# Create the user_data file with necessary bootstrap variables for Cloud Connector registration
locals {
  userdata = <<USERDATA
[ZSCALER]
CC_URL=${var.cc_vm_prov_url}
SECRET_NAME=${var.secret_name}
HTTP_PROBE_PORT=${var.http_probe_port}
FIPS_ENABLED=${var.fips_enabled}
CONNTRACK_METRICS_ENABLED=${var.conntrack_metrics_enabled}
USERDATA
}

# Write the file to local filesystem for storage/reference
resource "local_file" "user_data_file" {
  content  = local.userdata
  filename = "../user_data"
}

################################################################################
# Locate Latest CC AMI by product code
################################################################################
data "aws_ami" "cloudconnector" {
  most_recent = true

  filter {
    name   = "product-code"
    values = var.aws_region == "cn-north-1" || var.aws_region == "cn-northwest-1" ? ["axnpwhsb4facossmbm1h9yad6"] : ["2l8tfysndbav4tv2nfjwak3cu"]
    #change product code value for China marketplace
  }

  owners = ["aws-marketplace"]
}

# Create specified number of CC appliances
module "cc_vm" {
  source                             = "../../modules/terraform-zscc-ccvm-aws"
  cc_count                           = var.cc_count
  ami_id                             = contains(var.ami_id, "") ? [data.aws_ami.cloudconnector.id] : var.ami_id
  name_prefix                        = var.name_prefix
  resource_tag                       = random_string.suffix.result
  global_tags                        = local.global_tags
  mgmt_subnet_id                     = module.network.cc_subnet_ids
  service_subnet_id                  = module.network.cc_subnet_ids
  instance_key                       = aws_key_pair.deployer.key_name
  user_data                          = local.userdata
  ccvm_instance_type                 = var.ccvm_instance_type
  cc_instance_size                   = var.cc_instance_size
  iam_instance_profile               = module.cc_iam.iam_instance_profile_id
  mgmt_security_group_id             = module.cc_sg.mgmt_security_group_id
  service_security_group_id          = module.cc_sg.service_security_group_id
  ebs_volume_type                    = var.ebs_volume_type
  ebs_encryption_enabled             = var.ebs_encryption_enabled
  byo_kms_key_alias                  = var.byo_kms_key_alias
  hostname_type                      = var.hostname_type
  resource_name_dns_a_record_enabled = var.resource_name_dns_a_record_enabled

  depends_on = [
    null_resource.cc_error_checker
  ]
}


################################################################################
# 3. Create IAM Policy, Roles, and Instance Profiles to be assigned to CC. 
#    Default behavior will create 1 of each IAM resource per CC VM. Set variable 
#    "reuse_iam" to true if you would like a single IAM profile created and 
#    assigned to ALL Cloud Connectors instead.
################################################################################
module "cc_iam" {
  source             = "../../modules/terraform-zscc-iam-aws"
  iam_count          = var.reuse_iam == false ? var.cc_count : 1
  name_prefix        = var.name_prefix
  resource_tag       = random_string.suffix.result
  global_tags        = local.global_tags
  secret_name        = var.secret_name
  cloud_tags_enabled = var.cloud_tags_enabled

  byo_iam = var.byo_iam
  # optional inputs. only required if byo_iam set to true
  byo_iam_instance_profile_id = var.byo_iam_instance_profile_id
  # optional inputs. only required if byo_iam set to true

  conntrack_metrics_enabled = var.conntrack_metrics_enabled == "True"
}


################################################################################
# 4. Create Security Group and rules to be assigned to CC mgmt and and service 
#    interface(s). Default behavior will create 1 of each SG resource per CC VM. 
#    Set variable "reuse_security_group" to true if you would like a single 
#    security group created and assigned to ALL Cloud Connectors instead.
################################################################################
module "cc_sg" {
  source                   = "../../modules/terraform-zscc-sg-aws"
  sg_count                 = var.reuse_security_group == false ? var.cc_count : 1
  name_prefix              = var.name_prefix
  resource_tag             = random_string.suffix.result
  global_tags              = local.global_tags
  vpc_id                   = module.network.vpc_id
  zpa_enabled              = var.zpa_enabled
  http_probe_port          = var.http_probe_port
  mgmt_ssh_enabled         = var.mgmt_ssh_enabled
  all_ports_egress_enabled = var.all_ports_egress_enabled
  support_access_enabled   = var.support_access_enabled
  zssupport_server         = var.zssupport_server

  byo_security_group = var.byo_security_group
  # optional inputs. only required if byo_security_group set to true
  byo_mgmt_security_group_id    = var.byo_mgmt_security_group_id
  byo_service_security_group_id = var.byo_service_security_group_id
  # optional inputs. only required if byo_security_group set to true
  byo_route53_resolver_outbound_endpoint_group_id = var.byo_route53_resolver_outbound_endpoint_group_id
}


################################################################################
# 5. Create GWLB in all CC subnets/availability zones. Create a Target Group 
#    and attach primary forwarding IP from all created CCs as registered targets.
################################################################################
module "gwlb" {
  source                = "../../modules/terraform-zscc-gwlb-aws"
  gwlb_name             = "${var.name_prefix}-cc-gwlb-${random_string.suffix.result}"
  target_group_name     = "${var.name_prefix}-cc-target-${random_string.suffix.result}"
  global_tags           = local.global_tags
  vpc_id                = module.network.vpc_id
  cc_subnet_ids         = module.network.cc_subnet_ids
  cc_service_ips        = module.cc_vm.forwarding_ip
  http_probe_port       = var.http_probe_port
  health_check_interval = var.health_check_interval
  healthy_threshold     = var.healthy_threshold
  unhealthy_threshold   = var.unhealthy_threshold
  cross_zone_lb_enabled = var.cross_zone_lb_enabled
  deregistration_delay  = var.deregistration_delay
  flow_stickiness       = var.flow_stickiness
  rebalance_enabled     = var.rebalance_enabled
}


################################################################################
# 6. Create a VPC Endpoint Service associated with GWLB and 1x GWLB Endpoint 
#    per Cloud Connector subnet/availability zone.
################################################################################
module "gwlb_endpoint" {
  source       = "../../modules/terraform-zscc-gwlbendpoint-aws"
  name_prefix  = var.name_prefix
  resource_tag = random_string.suffix.result
  global_tags  = local.global_tags
  vpc_id       = module.network.vpc_id
  # In TGW Hub-and-Spoke mode, GWLB Endpoints must be placed in dedicated
  # GWLB endpoint subnets (separate from CC subnets) so that the TGW attach
  # route table's 0.0.0.0/0 → GWLB Endpoint route steers traffic correctly.
  # In standard mode, endpoints are placed in the CC subnets as usual.
  subnet_ids                = var.tgw_enabled ? var.byo_gwlb_endpoint_subnet_ids : module.network.cc_subnet_ids
  gwlb_arn                  = module.gwlb.gwlb_arn
  acceptance_required       = var.acceptance_required
  allowed_principals        = var.allowed_principals
  byo_endpoint_service_name = var.byo_endpoint_service_name
}


################################################################################
# 7. Create Route 53 Resolver Rules and Endpoints for utilization with DNS 
#    redirection to facilitate Cloud Connector ZPA service.
#    This can optionally be enabled/disabled per variable "zpa_enabled".
################################################################################
module "route53" {
  count                                = var.zpa_enabled == true ? 1 : 0
  source                               = "../../modules/terraform-zscc-route53-aws"
  name_prefix                          = var.name_prefix
  resource_tag                         = random_string.suffix.result
  global_tags                          = local.global_tags
  vpc_id                               = module.network.vpc_id
  r53_subnet_ids                       = module.network.route53_subnet_ids
  outbound_endpoint_security_group_ids = module.cc_sg.outbound_endpoint_security_group_id
  domain_names                         = var.domain_names
  target_address                       = var.target_address
}


################################################################################
# 8. (Optional) TGW Hub-and-Spoke route injection
#    Only created when tgw_enabled = true. Injects:
#      - 0.0.0.0/0 → GWLB Endpoint into each TGW attach subnet route table
#      - spoke_vpc_cidrs → TGW into each GWLB endpoint subnet route table
#    This enables centralized CC inspection of spoke VPC traffic routed via TGW.
################################################################################
resource "aws_route" "tgw_attach_to_gwlbe" {
  count                  = var.tgw_enabled ? var.az_count : 0
  route_table_id         = var.byo_tgw_attach_rt_ids[count.index]
  destination_cidr_block = "0.0.0.0/0"
  vpc_endpoint_id        = module.gwlb_endpoint.gwlbe[count.index]

  depends_on = [module.gwlb_endpoint]
}

locals {
  gwlbe_rt_spoke_routes = var.tgw_enabled ? flatten([
    for az_idx, rt_id in var.byo_gwlb_endpoint_rt_ids : [
      for cidr in var.spoke_vpc_cidrs : {
        key   = "${az_idx}-${cidr}"
        rt_id = rt_id
        cidr  = cidr
      }
    ]
  ]) : []
}

resource "aws_route" "gwlbe_to_tgw" {
  for_each               = { for r in local.gwlbe_rt_spoke_routes : r.key => r }
  route_table_id         = each.value.rt_id
  destination_cidr_block = each.value.cidr
  transit_gateway_id     = var.byo_tgw_id
}


################################################################################
# Validation for Cloud Connector instance size and EC2 Instance Type 
# compatibilty. Terraform does not have a good/native way to raise an error at 
# the moment, so this will trigger off an invalid count value if there is an 
# improper deployment configuration.
################################################################################
resource "null_resource" "cc_error_checker" {
  count = local.valid_cc_create ? 0 : "Cloud Connector parameters were invalid. No appliances were created. Please check the documentation and cc_instance_size / ccvm_instance_type values that were chosen" # 0 means no error is thrown, else throw error
  provisioner "local-exec" {
    command = <<EOF
      echo "Cloud Connector parameters were invalid. No appliances were created. Please check the documentation and cc_instance_size / ccvm_instance_type values that were chosen" >> ../errorlog.txt
EOF
  }
}
