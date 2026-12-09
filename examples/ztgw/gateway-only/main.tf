# ==============================================================================
# examples/aws/gateway-only
#
# Dedicated reference for InfoSec and Platform teams provisioning ONLY the
# Zscaler Managed Zero Trust Gateway (ZTGW) on AWS via Zscaler OneAPI.
#
# This module creates the Cloud Connector cluster and AWS Gateway Load Balancer,
# registers with the Zscaler Cloud, and outputs the Endpoint Service name.
# It does NOT touch customer VPCs, subnets, or route tables.
# ==============================================================================

locals {
  # Normalize cloud domain for Zscaler OneAPI:
  # - "beta" and "zscalerbeta" authenticate at https://<vanity>.zsloginbeta.net
  # - All other commercial clouds (zscaler, zscalerone, zscalertwo, zscalerthree, zscloud)
  #   authenticate at https://<vanity>.zslogin.net, which the SDK selects when cloud is "production".
  clean_cloud = (
    lower(var.cloud) == "beta" || lower(var.cloud) == "zscalerbeta"
    ? "beta"
    : lower(var.cloud) == "gov" || lower(var.cloud) == "zscalergov"
    ? "gov"
    : lower(var.cloud) == "govus"
    ? "govus"
    : "production"
  )
}

provider "ztc" {
  client_id     = var.client_id
  client_secret = var.client_secret
  vanity_domain = var.vanity_domain
  zscaler_cloud = local.clean_cloud
}

module "ztgw_gateway" {
  source = "../../../modules/terraform-ztgw-gateway-aws"

  client_id             = var.client_id
  client_secret         = var.client_secret
  vanity_domain         = var.vanity_domain
  cloud                 = local.clean_cloud
  login_domain          = var.login_domain
  gateway_name          = var.gateway_name
  platform              = "AWS"
  region                = var.aws_region
  availability_zones    = var.availability_zones
  location_name         = var.location_name != null && var.location_name != "" ? var.location_name : "Unified-${var.gateway_name}"
  allowlist_projects    = var.customer_aws_account_ids
  insecure_skip_verify  = var.insecure_skip_verify
  auto_activate_pending = var.auto_activate_pending
}
