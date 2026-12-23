# Zscaler Zero Trust Gateway (ZTGW) / AWS GWLB Consumer Integration Module

This module attaches customer AWS VPC workloads to a Zscaler Managed Zero Trust Gateway (ZTGW) using AWS Gateway Load Balancer Endpoints (`type = "GatewayLoadBalancer"`). It establishes cross-account PrivateLink interfaces in the customer's specified subnets and steers workload egress traffic into the Zscaler Security Cloud.

---

## Architecture Overview

```text
┌────────────────────────────────────────────────────────┐
│              CUSTOMER AWS ACCOUNT & VPC                │
│                                                        │
│   [Workload EC2 / EKS Pods / Lambda in VPC]            │
│                       │                                │
│                       ▼                                │
│           [Workload Route Table]                       │
│           0.0.0.0/0 ──► vpce-xxxx                      │
│                       │                                │
│                       ▼                                │
│        [AWS GWLB Endpoint Interface (GWLBe)]           │
└───────────────────────┼────────────────────────────────┘
                        │ AWS PrivateLink
                        ▼
┌────────────────────────────────────────────────────────┐
│           ZSCALER MANAGED CLOUD DATAPLANE              │
│                                                        │
│         [AWS Gateway Load Balancer (GWLB)]             │
│                       │                                │
│                       ▼                                │
│      [Zscaler Zero Trust Gateway Dataplane]            │
│                       │                                │
│                       ▼                                │
│            [Zscaler Security Cloud]                    │
│               (ZIA / ZPA / ZDX)                        │
└────────────────────────────────────────────────────────┘
```

---

## Brownfield vs. Greenfield Routing Architecture

### Why In-Place Route Steering Is Used for Brownfield VPCs
In existing (brownfield) customer VPCs, subnets are already explicitly associated with route tables in AWS EC2, and each association has an active `RouteTableAssociationId` (e.g. `rtbassoc-0d9f...`).

* **AWS EC2 API Constraint:** AWS EC2 strictly permits only **one** explicit association per subnet. If Terraform attempts to create a new `aws_route_table_association` on a subnet that already has an explicit association, AWS rejects the call with:
  ```text
  Resource.AlreadyAssociated: the specified association conflicts with an existing association
  ```
  AWS requires `ReplaceRouteTableAssociation`, which Terraform's `aws_route_table_association` resource cannot execute against associations created outside of its own state file.
* **The Solution (In-Place Steering):** For brownfield VPCs, this module uses **In-Place Route Steering** (`workload_route_table_ids`). It leaves existing subnet associations completely untouched and simply adds the `0.0.0.0/0 -> vpce-...` route directly to the specified route table.
* **Teardown Safety:** To prevent stranding route tables on `terraform destroy`, the interactive deployers (`./ztgw` and `./zsec`) automatically capture the pre-existing default route target (e.g. `igw-...` or `nat-...`) in `.ztgw-config.json` and prompt to restore it automatically upon teardown.

### Greenfield Dedicated Route Table
For greenfield deployments where subnets are created by Terraform without pre-existing associations, set:
```hcl
create_dedicated_route_table = true
workload_subnet_ids          = ["subnet-aaa", "subnet-bbb"]
```
This provisions a dedicated `ztgw-rtb` route table, leaving all other VPC route tables untouched.

---

## Required AWS Consumer IAM Permissions

To run this module, the executing AWS IAM principal (SSO role, IAM role, or IAM user) requires the following permissions:

| Service | Actions Required | Purpose |
| :--- | :--- | :--- |
| **VPC Endpoints** | `ec2:CreateVpcEndpoint`<br>`ec2:DescribeVpcEndpoints`<br>`ec2:DeleteVpcEndpoint`<br>`ec2:DescribeVpcEndpointServices` | Create and manage the GWLB Endpoint interfaces |
| **Route Tables** | `ec2:DescribeRouteTables`<br>`ec2:CreateRoute`<br>`ec2:DeleteRoute`<br>`ec2:ReplaceRoute` | Manage egress routes pointing `0.0.0.0/0` to the endpoint |
| **Dedicated RTB** | `ec2:CreateRouteTable`<br>`ec2:DeleteRouteTable`<br>`ec2:AssociateRouteTable`<br>`ec2:DisassociateRouteTable` | Only needed if `create_dedicated_route_table = true` |
| **Tagging** | `ec2:CreateTags`<br>`ec2:DeleteTags` | Tag created AWS resources |

---

<!-- BEGINNING OF PRE-COMMIT-TERRAFORM DOCS HOOK -->
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.8.0 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | >= 5.0 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_aws"></a> [aws](#provider\_aws) | >= 5.0 |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_vpc_id"></a> [vpc\_id](#input\_vpc\_id) | The customer VPC ID where GWLB endpoints are deployed. | `string` | n/a | yes |
| <a name="input_endpoint_service_name"></a> [endpoint\_service\_name](#input\_endpoint\_service\_name) | The AWS VPC Endpoint Service name generated by Zscaler (e.g. `com.amazonaws.vpce.us-east-1.vpce-svc-...`). | `string` | n/a | yes |
| <a name="input_endpoint_subnet_ids"></a> [endpoint\_subnet\_ids](#input\_endpoint\_subnet\_ids) | Subnet IDs where the GWLB endpoint interfaces are created (minimum 1 per AZ). | `list(string)` | n/a | yes |
| <a name="input_workload_route_table_ids"></a> [workload\_route\_table\_ids](#input\_workload\_route\_table\_ids) | Route Table IDs whose egress traffic is steered to ZTGW (in-place steering). | `list(string)` | `[]` | no |
| <a name="input_az_to_route_table_ids"></a> [az\_to\_route\_table\_ids](#input\_az\_to\_route\_table\_ids) | Deterministic mapping of Availability Zone ID (e.g. `use1-az1`) to route table ID for multi-AZ HA. | `map(string)` | `{}` | no |
| <a name="input_overwrite_existing_routes"></a> [overwrite\_existing\_routes](#input\_overwrite\_existing\_routes) | Whether to automatically clear pre-existing default (`0.0.0.0/0`) routes to prevent collisions. | `bool` | `false` | no |
| <a name="input_create_dedicated_route_table"></a> [create\_dedicated\_route\_table](#input\_create\_dedicated\_route\_table) | Whether to create an isolated route table for ZTGW and associate workload subnets. | `bool` | `false` | no |
| <a name="input_workload_subnet_ids"></a> [workload\_subnet\_ids](#input\_workload\_subnet\_ids) | Workload subnet IDs to associate with the dedicated route table. | `list(string)` | `[]` | no |
| <a name="input_intercept_cidr_block"></a> [intercept\_cidr\_block](#input\_intercept\_cidr\_block) | Destination CIDR block to route to ZTGW (default `0.0.0.0/0`). | `string` | `"0.0.0.0/0"` | no |
| <a name="input_deploy_key"></a> [deploy\_key](#input\_deploy\_key) | Resource tagging prefix (e.g. `ztgw-consumer`). | `string` | `"ztgw-consumer"` | no |
| <a name="input_global_tags"></a> [global\_tags](#input\_global\_tags) | Map of custom user tags to merge with resource tags. | `map(string)` | `{}` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Optional additional tags for AWS resources. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_endpoint_id"></a> [endpoint\_id](#output\_endpoint\_id) | Primary AWS GWLB VPC Endpoint ID (`vpce-...`). |
| <a name="output_endpoint_arn"></a> [endpoint\_arn](#output\_endpoint\_arn) | Primary AWS GWLB VPC Endpoint ARN. |
| <a name="output_network_interface_ids"></a> [network\_interface\_ids](#output\_network\_interface\_ids) | ENI IDs created across endpoint subnets. |
| <a name="output_route_ids"></a> [route\_ids](#output\_route\_ids) | Map of route table ID to created route ID. |
| <a name="output_dedicated_route_table_id"></a> [dedicated\_route\_table\_id](#output\_dedicated\_route\_table\_id) | Dedicated ZTGW Route Table ID (if enabled). |
<!-- END OF PRE-COMMIT-TERRAFORM DOCS HOOK -->
