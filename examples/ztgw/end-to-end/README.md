# Zscaler ZTGW on AWS — End-to-End Deployment

This example deploys a complete, production-ready Zscaler Managed Zero Trust Gateway (ZTGW) and wires customer AWS VPC workloads in a single automated `terraform apply`.

---

## ⏱️ Provisioning Time

> **Expected Creation Time:** Approximately **15–16 minutes**.
>
> During `terraform apply`, Zscaler backend provisions redundant Zero Trust Gateway dataplane appliances and an AWS Gateway Load Balancer inside Zscaler's cloud infrastructure. The Terraform provider polls the API every 15 seconds until the gateway reaches `HEALTHY` status and the AWS VPC Endpoint Service is active.
>
> Terraform will display:
> ```text
> module.ztgw_gateway[0].ztc_zero_trust_gateway.this: Still creating... [Xm elapsed]
> ```
> This is normal and expected behavior.

---

## What This Example Creates

1. **Zscaler Managed ZTGW:** High-availability Zero Trust Gateway dataplane cluster + AWS Gateway Load Balancer inside Zscaler's cloud infrastructure across physical AZs (`use1-az1`, `use1-az2`).
2. **PrivateLink Endpoint Service:** Automatically whitelists your customer 12-digit AWS Account ID.
3. **AWS GWLB Endpoint (`aws_vpc_endpoint`):** Deploys PrivateLink endpoint interfaces in your customer VPC subnets.
4. **Workload Route Table Steering:** Steers outbound traffic (`0.0.0.0/0`) from your workload subnets into the ZTGW endpoint.

---

## Usage

```bash
# 1. Copy reference variables:
cp terraform.tfvars.example terraform.tfvars

# 2. Fill in your AWS and Zscaler environment values:
#    - customer_aws_account_id
#    - customer_vpc_id
#    - endpoint_subnet_ids
#    - workload_route_table_ids
#    - client_id, client_secret, vanity_domain, cloud

# 3. Initialize and deploy:
terraform init
terraform plan
terraform apply
```
