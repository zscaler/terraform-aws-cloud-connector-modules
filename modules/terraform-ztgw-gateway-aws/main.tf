# -----------------------------------------------------------------------------
# modules/terraform-ztgw-gateway-aws — Zscaler Managed ZTGW (Native ZTC Provider)
#
# Interacts with the Zscaler OneAPI / Connector Gateway via the official
# ztc_zero_trust_gateway Terraform provider resource across AWS.
# -----------------------------------------------------------------------------

resource "ztc_zero_trust_gateway" "this" {
  name                  = var.gateway_name
  platform              = "AWS"
  region                = var.region
  availability_zone_ids = var.availability_zones

  dynamic "prov_data" {
    for_each = length(var.allowlist_projects) > 0 ? [1] : []
    content {
      additional_aws_accounts = toset(var.allowlist_projects)
    }
  }
}
