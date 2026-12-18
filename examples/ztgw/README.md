# Zscaler Zero Trust Gateway (ZTGW) Deployments (AWS)

This directory contains automated deployers, examples, and architectures for deploying **Zscaler Managed Zero Trust Gateway (ZTGW)** in Amazon Web Services (AWS) using the official `zscaler/ztc` Terraform provider.

---

## 🚀 Three Ways to Deploy

You can deploy ZTGW using any of the following three workflows, depending on your team's tooling and preferences:

| Method | Best For | Required Tools | Command |
| :--- | :--- | :--- | :--- |
| **1. Direct Terraform CLI** | **Standard Infrastructure-as-Code, CI/CD & GitOps** | Pure Terraform (`>= 1.8.0`) | `terraform init`<br>`terraform apply` |
| **2. Interactive CLI (`./ztgw`)** | **Guided Local Experience (Automatic Resource Discovery)** | Python 3 + Terraform | `./ztgw configure`<br>`./ztgw apply` |
| **3. Pure-Bash CLI (`./zsec`)** | **Zero-Dependency Environments** | Bash 3.2+ + Terraform | `./zsec configure`<br>`./zsec up` |

---

### Method 1: Direct Native Terraform CLI (Standard / Production)
Best for CI/CD pipelines (GitLab CI, GitHub Actions, Jenkins), Terraform Cloud, or engineers who prefer running standard Terraform commands directly:

```bash
# 1. Navigate to your desired scenario folder:
cd end-to-end/             # Full deployment (Gateway + Customer VPC)
# or cd gateway-only/       # Gateway only (Outputs Endpoint Service Name)
# or cd consumer-brownfield/ # Customer VPC only (Zero Zscaler API keys)

# 2. Create your variable definitions:
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your VPC ID, Subnet IDs, and Zscaler credentials

# 3. Initialize and Apply:
terraform init
terraform plan
terraform apply
```

> ⏱️ **Provisioning Time:** Creating a new ZTGW instance in AWS takes approximately **15–16 minutes**. The Terraform provider will poll the Zscaler API every 15 seconds until the gateway reports `HEALTHY` and the AWS PrivateLink endpoint service is active. Terraform will display:
> `module.ztgw_gateway[0].ztc_zero_trust_gateway.this: Still creating... [Xm elapsed]`
> This is normal and expected behavior.

> **Tip (Zero Secret Prompts):** You can export your Zscaler OneAPI credentials in your shell or CI/CD environment variables to authenticate automatically without writing secrets to disk:
> ```bash
> export ZSCALER_CLIENT_ID="your-client-id"
> export ZSCALER_CLIENT_SECRET="your-client-secret"
> export ZSCALER_VANITY_DOMAIN="your-tenant-vanity"
> export ZSCALER_CLOUD="beta"  # or zscaler, zscalerone, zscalertwo, zscalerthree
> ```

---

## 🤖 CI/CD & Ephemeral Infrastructure Authentication

In automated CI/CD pipelines (GitHub Actions, GitLab CI, Jenkins) or ephemeral cloud runners (EC2 self-hosted runners, EKS pods), customers do **not** configure AWS SSO profiles or static credentials. 

Our Terraform modules natively support **100% keyless, profile-free authentication**:

### 1. How Cloud Authentication Works in CI/CD (AWS)
Terraform's official `hashicorp/aws` provider automatically uses the AWS standard credential resolution chain:
* **GitHub Actions / GitLab CI (OIDC):** The runner requests an ephemeral token via OIDC and assumes an IAM role (`aws-actions/configure-aws-credentials`). It exports temporary `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, and `AWS_SESSION_TOKEN` in memory.
* **EC2 Self-Hosted Runners:** Attach an **IAM Instance Profile** to the runner VM. The AWS provider automatically reads credentials from the instance metadata service (IMDSv2).
* **Kubernetes / EKS Runners:** Use **EKS IAM Roles for Service Accounts (IRSA)** or EKS Pod Identity.

### 2. How Zscaler OneAPI Authentication Works in CI/CD
The `zscaler/ztc` Terraform provider natively reads environment variables directly from process memory. You do not need to write credentials into `terraform.tfvars`:
* Set `ZSCALER_CLIENT_ID` (as a masked CI/CD secret variable).
* Set `ZSCALER_CLIENT_SECRET` (as a masked CI/CD secret variable).
* Set `ZSCALER_VANITY_DOMAIN` and `ZSCALER_CLOUD`.

### 3. Example CI/CD Pipeline (GitHub Actions)

```yaml
name: Deploy ZTGW to AWS
on: [workflow_dispatch]

permissions:
  id-token: write   # Required for AWS OIDC keyless authentication
  contents: read

jobs:
  deploy:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: hashicorp/setup-terraform@v3
        with:
          terraform_version: "1.9.5"

      # 1. Keyless AWS Authentication via OIDC (No static keys or profiles)
      - name: Configure AWS Credentials
        uses: aws-actions/configure-aws-credentials@v4
        with:
          role-to-assume: arn:aws:iam::123456789012:role/ztgw-cicd-runner-role
          aws-region: us-east-1

      # 2. Deploy with Zscaler credentials passed in memory
      - name: Terraform Apply
        working-directory: examples/ztgw/end-to-end
        env:
          ZSCALER_CLIENT_ID: ${{ secrets.ZSCALER_CLIENT_ID }}
          ZSCALER_CLIENT_SECRET: ${{ secrets.ZSCALER_CLIENT_SECRET }}
          ZSCALER_VANITY_DOMAIN: "acme"
          ZSCALER_CLOUD: "zscaler"
        run: |
          terraform init
          terraform apply -auto-approve -var="customer_aws_account_id=123456789012" -var="customer_vpc_id=vpc-0123..."
```

---

### Method 2: Guided Interactive CLI (`./ztgw`)
Best for local testing and interactive resource discovery (automatically discovers VPCs, physical AZs, subnets, and route tables):
```bash
./ztgw configure   # Interactive wizard creates terraform.tfvars
./ztgw plan        # Dry-run plan & validation
./ztgw apply       # Provisions ZTGW, waits for HEALTHY, and connects VPC
./ztgw output      # Displays connection handles (Endpoint Service, GWLB ID)
./ztgw destroy     # Clean teardown with automatic route restoration check
```

---

### Method 3: Pure-Bash CLI (`./zsec`)
Best for bastion hosts, environments without Python, or where a zero-dependency shell script is required:
```bash
./zsec configure   # Interactive bash wizard
./zsec plan        # Runs terraform plan
./zsec up          # Applies configuration
./zsec destroy     # Teardown
```

---

## 🔐 Required IAM Permissions & Roles

To automate the deployment of ZTGW and consumer VPC resources, the executing AWS IAM Role / Profile and Zscaler OneAPI credentials require the following permissions:

### 1. AWS Consumer IAM Policy (Least-Privilege JSON)
Attach this policy to the customer AWS IAM Role, CI/CD runner role, or EC2 instance profile:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "ZTGWConsumerVpcEndpoints",
      "Effect": "Allow",
      "Action": [
        "ec2:CreateVpcEndpoint",
        "ec2:DescribeVpcEndpoints",
        "ec2:DeleteVpcEndpoint",
        "ec2:DescribeVpcEndpointServices"
      ],
      "Resource": "*"
    },
    {
      "Sid": "ZTGWConsumerRouteManagement",
      "Effect": "Allow",
      "Action": [
        "ec2:DescribeRouteTables",
        "ec2:CreateRoute",
        "ec2:DeleteRoute",
        "ec2:ReplaceRoute"
      ],
      "Resource": "*"
    },
    {
      "Sid": "ZTGWConsumerDiscoveryAndTagging",
      "Effect": "Allow",
      "Action": [
        "ec2:DescribeVpcs",
        "ec2:DescribeSubnets",
        "ec2:DescribeAvailabilityZones",
        "ec2:CreateTags",
        "ec2:DeleteTags"
      ],
      "Resource": "*"
    }
  ]
}
```

### 2. Zscaler OneAPI Administrator Credentials & Vanity Domain
To provision Zero Trust Gateways via Terraform, you need your organization's **Vanity Domain**, a **Client ID**, and a **Client Secret**.

#### Step 1: Finding Your `vanity_domain` and `cloud`
1. Log into your Zscaler / Zidentity Admin Portal.
2. In the top-right navigation bar, click on your **User Profile Avatar** (Account menu).
3. The dropdown profile panel displays your account and cloud details:
   * **Login ID:** Displays `user@<vanity_domain>.zslogin.net` (e.g., `admin@ztgw-prod.zslogin.net` → your `vanity_domain` is `ztgw-prod`).
   * **Internet & SaaS Cloud:** Displays `<cloud>.net` (e.g., `zscalerthree.net` → your `cloud` is `zscalerthree`; `zsloginbeta.net` → your `cloud` is `beta`).
   * Alternatively, look at your browser address bar: if your portal URL is `https://acme.zslogin.net`, your vanity domain is `acme`.

#### Step 2: Generating `client_id` and `client_secret`
1. In the left navigation menu, go to **Admin** → **API** → **API Clients**.
2. Click **Add API Client** in the top right.
3. In the **Client** tab:
   * **Name:** Enter a descriptive name (e.g., `ztgw-terraform-deployer`).
   * **Description:** (Optional) e.g., `API credentials for ZTGW Terraform automation`.
   * **Client ID:** Leave empty to let the system generate one automatically.
   * **Status:** Toggle the switch to **Enabled** (checked).
   * **Grant Types:** Select **Client Credentials**.
   * **Client Authentication:** Select **Secret**.
   * Under **Secret**, click **+ Add** (or the secret generation field), select an expiration period (e.g. 30 Days, 1 Year), and **click the copy icon** to copy and securely store your **Client Secret** immediately.
4. In the **Resources** tab:
   * Under **Scopes**, expand the **`CLOUD_CONNECTOR`** section (e.g., `CLOUD_CONNECTOR - <Account> - <Cloud>`).
   * Select **Role:Super Admin** (or an existing Administrator role with ZTGW write permissions).
5. Click **Save**.
6. On the API Clients list, locate your new client and copy the generated **Client ID**.

#### Step 3: Recommended Credential Handling
For security, export these values in your shell environment rather than storing plaintext secrets on disk in `terraform.tfvars`:
```bash
export ZSCALER_CLIENT_ID="your-client-id"
export ZSCALER_CLIENT_SECRET="your-client-secret"
export ZSCALER_VANITY_DOMAIN="your-tenant-vanity"
export ZSCALER_CLOUD="zscalerthree"  # or zscaler, beta, zscalerone, zscalertwo
```
The Terraform provider automatically reads these environment variables from process memory.

---

## 📂 Deployment Scenarios & Examples

| Directory | Scenario | Best For | Documentation |
| :--- | :--- | :--- | :--- |
| **[`end-to-end/`](./end-to-end/)** | **Full Deployment (Recommended)** | Provisions managed ZTGW in Zscaler and connects your customer VPC in a single automated step. | [Read Guide](./end-to-end/README.md) |
| **[`gateway-only/`](./gateway-only/)** | **ZTGW Only (Central)** | InfoSec teams provisioning central gateways across physical AZs (`use1-az1`, `use1-az2`) without managing customer VPCs. Outputs `endpoint_service_name`. | [Read Guide](./gateway-only/README.md) |
| **[`consumer-brownfield/`](./consumer-brownfield/)** | **Consumer Only** | Application/Cloud teams connecting existing VPCs using an existing Endpoint Service Name. **Requires ZERO Zscaler API credentials**. | [Read Guide](./consumer-brownfield/README.md) |
| **[`poc-sandbox/`](./poc-sandbox/)** | **POC Sandbox Lab** | Self-contained testing lab with dedicated test VPC, subnets, AWS SSM-managed private EC2 instance, and full GWLB consumer plumbing. | [Read Guide](./poc-sandbox/README.md) |

---

## 🧪 When and Why to Use the POC Sandbox Lab

The **[`poc-sandbox/`](./poc-sandbox/)** is specifically designed for proof-of-concept (POV) evaluations, architectural validation, and automated testing. Here is why you should use it instead of brownfield deployments:

* **Zero Pre-Existing Infrastructure Needed:** Enterprise network teams often take days or weeks to allocate test subnets. `poc-sandbox` provisions its own dedicated VPC, subnets, and route tables from scratch in 2 minutes.
* **Zero SSH Keys, Bastion Hosts, or Public IP Exposure:** The workload VM is **100% private** with zero public IPs and zero inbound security group rules. You connect securely via **AWS Systems Manager (SSM) Session Manager**:
  ```bash
  aws ssm start-session --target $(terraform output -raw workload_instance_id)
  ```
* **Instant End-to-End Traffic Verification:** Running `curl -v https://ipinfo.io` inside the VM immediately returns Zscaler's public egress IP, proving that outbound traffic was intercepted and inspected by Zscaler Security Cloud (ZIA).
* **Zero Production Risk & Safe Isolation:** Operates in an isolated VPC so it never modifies customer route tables or risks production traffic.
* **Clean 2-Minute Teardown:** Running `terraform destroy` wipes the entire test lab with zero orphaned resources.

---

## 📦 Underlying Terraform Modules

These examples are powered by two native Terraform modules:

1. **[`modules/terraform-ztgw-gateway-aws`](../../modules/terraform-ztgw-gateway-aws)**:
   * Interacts with Zscaler OneAPI via the official `ztc_zero_trust_gateway` provider resource.
   * Manages physical Availability Zone mapping (`use1-az1`, `use1-az2`), health polling, and account whitelisting.
   * [Module README & Schema](../../modules/terraform-ztgw-gateway-aws/README.md)

2. **[`modules/terraform-ztgw-gwlb-consumer-aws`](../../modules/terraform-ztgw-gwlb-consumer-aws)**:
   * Creates the AWS Gateway Load Balancer Endpoint (`aws_vpc_endpoint`).
   * Configures subnet route tables to steer outbound traffic (`0.0.0.0/0`) into the endpoint.
   * Built with 100% native Terraform (zero `local-exec` provisioners, zero `aws` CLI dependencies).
   * [Module README & Schema](../../modules/terraform-ztgw-gwlb-consumer-aws/README.md)
