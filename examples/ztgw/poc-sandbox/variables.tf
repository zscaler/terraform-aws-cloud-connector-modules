variable "aws_region" {
  description = "Target AWS region."
  type        = string
  default     = "us-east-1"
}

variable "endpoint_service_name" {
  description = "The AWS Gateway Load Balancer Endpoint Service Name provided by Zscaler (or output from gateway-only)."
  type        = string
}

variable "deploy_key" {
  description = "Naming prefix for sandbox resources."
  type        = string
  default     = "ztgw-sandbox"
}

variable "physical_az_id" {
  description = "Physical Availability Zone ID containing Zscaler GWLB dataplane (e.g. use1-az1, use1-az2)."
  type        = string
  default     = "use1-az1"
}

variable "vpc_cidr" {
  description = "CIDR block for the sandbox VPC."
  type        = string
  default     = "10.10.0.0/16"
}

variable "endpoint_subnet_cidr" {
  description = "CIDR block for the GWLB Endpoint subnet."
  type        = string
  default     = "10.10.1.0/24"
}

variable "workload_subnet_cidr" {
  description = "CIDR block for the test Workload VM subnet."
  type        = string
  default     = "10.10.2.0/24"
}

variable "instance_type" {
  description = "EC2 instance type for the test workload."
  type        = string
  default     = "t3.micro"
}

variable "create_iam_role" {
  description = "Whether to create IAM role and instance profile for AWS Systems Manager (SSM). Set to false if you lack IAM permissions."
  type        = bool
  default     = true
}

variable "existing_iam_instance_profile_name" {
  description = "Optional existing IAM instance profile name to attach to the workload EC2 instance when create_iam_role is false."
  type        = string
  default     = null
}
