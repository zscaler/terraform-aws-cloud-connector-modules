# Zscaler ZTGW on AWS — POC Sandbox Lab

This directory contains a complete, 1-click self-contained **POC Sandbox Lab** for AWS. It provisions a dedicated test VPC, an AWS Systems Manager (SSM) managed private EC2 instance, the GWLB Endpoint, and steers all outbound egress (`0.0.0.0/0`) through Zscaler ZTGW.

Zero pre-existing customer networking is required.

---

## Architecture

```text
┌────────────────────────── CUSTOMER AWS ACCOUNT ──────────────────────────┐
│                                                                          │
│   VPC (ztgw-sandbox-vpc)                                                 │
│   ├── Endpoint Subnet (10.10.1.0/24 in use1-az1)                         │
│   │   └── GWLB Endpoint (vpce-...)                                       │
│   │                                                                      │
│   └── Workload Subnet (10.10.2.0/24 in use1-az1)                         │
│       ├── Workload Route Table: 0.0.0.0/0 ──► vpce-...                   │
│       │                                                                  │
│       └── Test Workload EC2 Instance (Amazon Linux 2023)                 │
│           • Private-only (Zero public IP, 0.0.0.0/0 ingress)             │
│           • Managed by AWS Systems Manager (SSM)                         │
│           • Connect via: aws ssm start-session --target <id>             │
└─────────────────────────────────────┬────────────────────────────────────┘
                                      │ AWS PrivateLink
                                      ▼
┌────────────────────────── ZSCALER MANAGED DATAPLANE ─────────────────────┐
│   VPC Endpoint Service ──► AWS GWLB ──► Zero Trust Gateway Dataplane      │
│                                     ──► Zscaler Security Cloud (ZIA)     │
└──────────────────────────────────────────────────────────────────────────┘
```

---

## Quick Start

```bash
# 1. Copy reference variables:
cp terraform.tfvars.example terraform.tfvars

# 2. Add your endpoint_service_name (obtained from examples/ztgw/gateway-only):
#    endpoint_service_name = "com.amazonaws.vpce.us-east-1.vpce-svc-0..."

# 3. Deploy:
terraform init
terraform apply
```

---

## How to Test and Verify Traffic

1. Connect to the private test VM via AWS SSM (no SSH keys or bastion required):
   ```bash
   $(terraform output -raw ssm_connect_command)
   ```
2. Run curl to check your public egress IP:
   ```bash
   curl -v https://ipinfo.io
   ```
   *The response will show Zscaler's public egress IP and organization, proving that traffic was intercepted and inspected by Zscaler ZTGW.*

---

## Clean Up

When you are done testing, run:
```bash
terraform destroy
```
*Wipes the entire test VPC, EC2 instance, and endpoints in ~2 minutes.*
