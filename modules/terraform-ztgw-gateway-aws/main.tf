# -----------------------------------------------------------------------------
# modules/terraform-ztgw-gateway-aws — Zscaler Managed ZTGW (Native ZTC Provider)
#
# Interacts with the Zscaler OneAPI / Connector Gateway via the official
# ztc_zero_trust_gateway Terraform provider resource across AWS.
# -----------------------------------------------------------------------------

data "ztc_location_template" "this" {
  count = var.location_template_id == null ? 1 : 0
  name  = var.location_template_name
}

resource "ztc_zero_trust_gateway" "this" {
  name                  = var.gateway_name
  platform              = "AWS"
  region                = var.region
  availability_zone_ids = var.availability_zones

  prov_data {
    location_name = var.location_name != null && var.location_name != "" ? var.location_name : var.gateway_name
    location_template {
      id = var.location_template_id != null ? var.location_template_id : data.ztc_location_template.this[0].id
    }
    additional_aws_accounts = toset(var.allowlist_projects)
  }
}
