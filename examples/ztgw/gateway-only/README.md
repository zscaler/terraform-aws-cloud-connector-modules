# AWS ZTGW Gateway-Only Example

This example is designed for **InfoSec and Central Platform teams** who need to provision a managed Zscaler Zero Trust Gateway in AWS via Zscaler OneAPI without managing individual customer application VPCs.

## What this module does:
1. Provisions the Zscaler Zero Trust Gateway cluster and Gateway Load Balancer inside Zscaler's Dataplane account in the specified region.
2. Whitelists customer 12-digit AWS account IDs on the resulting VPC Endpoint Service.
3. Outputs the `endpoint_service_name` handle (e.g. `com.amazonaws.vpce.us-east-1.vpce-svc-0...`).

### Physical Availability Zone IDs (Crucial for AWS)
AWS randomly maps logical zone letters (`us-east-1a`, `us-east-1b`) to physical hardware across different accounts. Because Zscaler's Gateway Load Balancer operates in specific physical data centers, you **must provide physical Zone IDs** (e.g. `use1-az1` and `use1-az2`) in `availability_zones`:

```hcl
availability_zones = [
  "use1-az1",
  "use1-az2"
]
```

To discover your account's physical Zone IDs, run:
```bash
aws ec2 describe-availability-zones --region us-east-1 --query "AvailabilityZones[*].[ZoneName,ZoneId]" --output table
```

## ⏱️ Provisioning Time
> **Expected Creation Time:** Approximately **15–16 minutes**.
>
> Terraform will poll every 15 seconds while Zscaler backend orchestrates the Zero Trust Gateway cluster and AWS GWLB. During this time, Terraform will display:
> `module.ztgw_gateway.ztc_zero_trust_gateway.this: Still creating... [Xm elapsed]`
> This is normal and expected behavior.

## Usage
```bash
cp terraform.tfvars.example terraform.tfvars
# Fill in credentials and account IDs
terraform init
terraform apply
```

Hand off the output `endpoint_service_name` to your application/cloud teams to connect their VPCs via `examples/aws/consumer-brownfield`.
