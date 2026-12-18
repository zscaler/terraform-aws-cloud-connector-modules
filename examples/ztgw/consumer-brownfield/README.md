# AWS ZTGW Consumer-Brownfield Example

This example is designed for **Application, Cloud, and DevOps teams** who need to connect an **EXISTING customer AWS VPC** to an already-provisioned ZTGW Endpoint Service.

## Key Highlights:
* **Zero Zscaler API Keys:** You do not need Zscaler admin credentials or OneAPI access.
* **Non-Disruptive:** Connects to an existing VPC, creates local Gateway Load Balancer VPC Endpoint interfaces, and steers designated route tables.
* **Route Conflict Safety (`overwrite_existing_routes`):** If your workload route table already has an active `0.0.0.0/0` default route (e.g. pointing to an IGW or NAT Gateway), setting `overwrite_existing_routes = true` clears the conflicting target before provisioning, preventing `RouteAlreadyExists` errors.
* **Multi-AZ High Availability (`az_to_route_table_ids`):** Supports deterministic mapping of workload route tables to the endpoint interface in that specific physical Availability Zone, eliminating cross-AZ latency and data transfer costs.

## Usage
```bash
cp terraform.tfvars.example terraform.tfvars
# Fill in your VPC ID, Endpoint Subnet ID, Route Table ID, and the endpoint_service_name
terraform init
terraform apply
```

### Multi-AZ High Availability Configuration Example
```hcl
aws_region            = "us-east-1"
customer_vpc_id       = "vpc-0123456789abcdef0"
endpoint_service_name = "com.amazonaws.vpce.us-east-1.vpce-svc-0xxxxxxxxxxxxxxxxx"

# Dedicated endpoint subnets (one per AZ):
endpoint_subnet_ids = [
  "subnet-0aaa1111222233334",  # use1-az1
  "subnet-0bbb1111222233334"   # use1-az2
]

# Deterministic route steering per physical AZ:
az_to_route_table_ids = {
  "use1-az1" = "rtb-0123456789abcdef0",
  "use1-az2" = "rtb-0fedcba9876543210"
}

overwrite_existing_routes = true
```
