# -----------------------------------------------------------------------------
# modules/terraform-ztgw-gateway-aws — inputs
# -----------------------------------------------------------------------------

variable "gateway_name" {
  description = "Descriptive name for the ZTGW in the Zscaler portal (e.g. aws-ztgw-us-west-2)."
  type        = string
  default     = "aws-ztgw"
}

variable "region" {
  description = "AWS region where ZTGW is deployed (e.g. us-west-2, us-east-1)."
  type        = string
}

variable "availability_zones" {
  description = "List of physical Availability Zone IDs in the target region (e.g. [\"use1-az1\", \"use1-az2\"]). Minimum 2 zones for high availability."
  type        = list(string)

  validation {
    condition     = length(var.availability_zones) >= 2
    error_message = "At least two availability zones must be specified for high availability."
  }
}

variable "location_name" {
  description = "Descriptive location name registered in the Zscaler cloud (e.g. 'aws-ztgw-us-west-2'). Defaults to <gateway_name>."
  type        = string
  default     = null
}

variable "location_template_id" {
  description = "Optional ID of an existing location template in the Zscaler tenant. If null, location_template_name is looked up."
  type        = number
  default     = null
}

variable "location_template_name" {
  description = "Name of the location template to apply to the gateway (defaults to 'Default Location Template')."
  type        = string
  default     = "Default Location Template"
}

variable "allowlist_projects" {
  description = "List of customer AWS Account IDs permitted to attach to the ZTGW Gateway Load Balancer Endpoint Service."
  type        = list(string)
  default     = []
}
