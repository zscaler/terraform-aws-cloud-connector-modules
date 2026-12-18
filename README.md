<a href="https://terraform.io">
    <img src="https://raw.githubusercontent.com/hashicorp/terraform-website/master/public/img/logo-text.svg" alt="Terraform logo" title="Terraform" height="50" width="250" />
</a>
<a href="https://www.zscaler.com/">
    <img src="https://www.zscaler.com/themes/custom/zscaler/logo.svg" alt="Zscaler logo" title="Zscaler" height="50" width="250" />
</a>

Zscaler Cloud Connector AWS Terraform Modules
===========================================================================================================

# **README for AWS Terraform**
This README serves as a quick start guide to deploy Zscaler Cloud Connector resources in an AWS cloud using Terraform. To learn more about
the resources created when deploying Cloud Connector with Terraform, see [Deployment Templates for Zscaler Cloud Connector](https://help.zscaler.com/cloud-branch-connector/deployment-templates-zscaler-cloud-connector).

## **AWS Deployment Scripts for Terraform**

Use this repository to create the deployment resources required to deploy and operate Cloud Connector in a new or existing virtual private
cloud (VPC). The [examples](examples/) directory contains complete automation scripts for both greenfield/POV and brownfield/production use.

## **Prerequisites**

The AWS Terraform scripts leverage Terraform v1.1.9 which includes full binary and provider support for macOS M1 chips, but any Terraform
version 0.13.7 should be generally supported.

-   provider registry.terraform.io/hashicorp/aws v5.49.x (minimum 5.32.0)
-   provider registry.terraform.io/hashicorp/random v3.3.x
-   provider registry.terraform.io/hashicorp/local v2.2.x
-   provider registry.terraform.io/hashicorp/null v3.1.x
-   provider registry.terraform.io/providers/hashicorp/tls v3.4.x

### **AWS requirements**

1.  A valid AWS account with Administrator Access to deploy required resources
2.  AWS ACCESS KEY ID
3.  AWS SECRET ACCESS KEY
4.  AWS Region (E.g. us-west-2)
5.  Subscribe and accept the terms of using Amazon Linux 2 (for base deployments with workloads + bastion) at [this link](https://aws.amazon.com/marketplace/pp/prodview-zc4x2k7vt6rpu)
6.  Subscribe and accept the terms of using Zscaler Cloud Connector image at [this link](https://aws.amazon.com/marketplace/pp/prodview-cvzx4oiv7oljm)

### **Zscaler requirements**

7.  A valid Zscaler Cloud Connector provisioning URL generated from the Zscaler Cloud & Branch Connector Admin Portal
8.  Zscaler Cloud Connector Credentials (api key, username, password) are stored in AWS Secrets Manager

### **Terraform client requirements**
9. If executing Terraform via the "zsec" wrapper bash script, it is advised that you run from a MacOS or Linux workstation. Minimum installed application requirements to successfully from the script are:
- AWS CLI (to generate temporary session token if required)
- bash
- curl
- unzip
- dig
<br>
<br>

## **Greenfield Deployments** 

Use this if you are building an entire cluster from the ground up. These templates include a bastion host and test workloads and are designed for greenfield/POV testing. 

###  **Starter Deployment Template**

Use the [**Starter Deployment Template**](examples/base_1cc/) to deploy your Cloud Connector in a new VPC.

### **Starter Deployment Template with ZPA**

Use the [**Starter Deployment Template with ZPA**](examples/base_1cc_zpa) to deploy your Cloud Connector in a new VPC. Route 53 endpoints redirect DNS resolver capability for ZPA.

### **Starter Deployment Template with Gateway Load Balancer (GWLB)**

Use the [**Starter Deployment Template with GWLB**](examples/base_cc_gwlb) to deploy your Cloud Connectors in a new VPC and to load balance traffic across multiple Cloud Connectors. Zscaler\'s recommended deployment method is Gateway Load Balancer (GWLB). GWLB distributes traffic across multiple Cloud Connectors and achieves high availability.

### **Starter Deployment Template with Gateway Load Balancer (GWLB) and ZPA**

Use the [**Starter Deployment Template with GWLB**](examples/base_cc_gwlb_zpa) to deploy your Cloud Connectors in a new VPC and to load balance traffic across multiple Cloud Connectors. Zscaler\'s recommended deployment method is Gateway Load Balancer (GWLB). GWLB distributes traffic across multiple Cloud Connectors and achieves high availability. Route 53 endpoints redirect DNS resolver capability for ZPA.

### **Starter Deployment Template with Auto Scaling and Gateway Load Balancer (GWLB)**

Use the [**Starter Deployment Template with ASG and GWLB**](examples/base_cc_gwlb_asg) to deploy your Cloud Connectors in a new VPC and to load balance traffic across multiple Cloud Connectors. Zscaler\'s recommended deployment method is Gateway Load Balancer (GWLB). GWLB distributes traffic across multiple Cloud Connectors and achieves high availability. For added resiliency and elasticity, Cloud Connectors are deployed via a Launch Template configured Auto Scaling group.

### **Starter Deployment Template with Auto Scaling, Gateway Load Balancer (GWLB) and ZPA**

Use the [**Starter Deployment Template with ASG, GWLB and ZPA**](examples/base_cc_gwlb_asg_zpa) to deploy your Cloud Connectors in a new VPC and to load balance traffic across multiple Cloud Connectors. Zscaler\'s recommended deployment method is Gateway Load Balancer (GWLB). GWLB distributes traffic across multiple Cloud Connectors and achieves high availability. For added resiliency and elasticity, Cloud Connectors are deployed via a Launch Template configured Auto Scaling group. Route 53 endpoints redirect DNS resolver capability for ZPA.

### **Starter Deployment Template with Gateway Load Balancer (GWLB) and Transit Gateway Hub-and-Spoke**

Use the [**Starter Deployment Template with GWLB**](examples/base_cc_gwlb) (with `tgw_enabled = true`) to deploy a Transit Gateway hub-and-spoke inspection topology. This mode creates three VPCs: a **Hub VPC** hosting the Cloud Connectors and Gateway Load Balancer, and two **Spoke VPCs** containing workload instances. All spoke egress traffic is forwarded via an AWS Transit Gateway to the Hub VPC for centralized inspection by Cloud Connector before exiting to the internet.

This deployment mode is part of the `base_cc_gwlb` example and is toggled via `tgw_enabled = true`. When selecting option **7** in the `zsec` guided deployment script, the TGW variables (hub CIDR, spoke CIDRs, TGW name) are prompted interactively.

**Key variables:** `tgw_enabled`, `tgw_name`, `hub_vpc_cidr`, `spoke_1_vpc_cidr`, `spoke_2_vpc_cidr`. See the [base_cc_gwlb README](examples/base_cc_gwlb/README.md) for full documentation and traffic flow diagrams.

## **Brownfield Deployment**

Brownfield deployment templates are most applicable for production deployments and have more customization options than a \"base\"
deployment. They also do not include a bastion or workload hosts deployed. See [Modules](https://github.com/zscaler/terraform-aws-cloud-connector-modules/tree/main/examples) for the Terraform configurations for brownfield deployment.

### **Custom Deployment Template with Gateway Load Balancer (GWLB)**

Use the [**Custom Deployment template with GWLB**](examples/cc_gwlb) to deploy your Cloud Connector in a new or existing VPC and load balance traffic across multiple Cloud Connectors. Zscaler\'s recommended deployment method is Gateway Load Balancer (GWLB). GWLB distributes traffic across multiple Cloud Connectors and achieves high availability. Optional ZPA/Route 53 add-on capabilities.

### **Custom Deployment Template with Auto Scaling and Gateway Load Balancer (GWLB)**

Use the [**Custom Deployment template with GWLB**](examples/cc_gwlb_asg) to deploy your Cloud Connector in a new or existing VPC and load balance traffic across multiple Cloud Connectors. Zscaler\'s recommended deployment method is Gateway Load Balancer (GWLB). GWLB distributes traffic across multiple Cloud Connectors and achieves high availability. For added resiliency and elasticity, Cloud Connectors are deployed via a Launch Template configured Auto Scaling group. Optional ZPA/Route 53 add-on capabilities.

---

## **Zero Trust Gateway (ZTGW) Deployments**

Zscaler Managed Zero Trust Gateway (ZTGW) delivers cloud-managed outbound security directly through native AWS Gateway Load Balancer Endpoints without customer-managed EC2 virtual appliances, launch templates, or auto-scaling groups.

### **ZTGW Architecture**
* **Fully Managed:** The Zero Trust Gateway dataplane cluster and GWLB are provisioned and operated by Zscaler inside Zscaler's cloud infrastructure.
* **Native Terraform Provider:** Powered by the official `zscaler/ztc` provider (`resource "ztc_zero_trust_gateway"`).
* **Consumer VPC Integration:** Customer VPCs connect via local Gateway Load Balancer VPC Endpoints with automated route table steerage (`0.0.0.0/0`).

### **ZTGW Modules**
| Module | Path | Purpose |
| :--- | :--- | :--- |
| **`gateway-aws`** | [`modules/terraform-ztgw-gateway-aws`](modules/terraform-ztgw-gateway-aws) | Provisions ZTGW via native ZTC provider and outputs the Endpoint Service name. |
| **`gwlb-consumer-aws`** | [`modules/terraform-ztgw-gwlb-consumer-aws`](modules/terraform-ztgw-gwlb-consumer-aws) | Wires customer VPC GWLB Endpoints across physical AZs and steers default routes. |

### **ZTGW Examples**
| Directory | Mode | Description |
| :--- | :--- | :--- |
| [`examples/ztgw/end-to-end`](examples/ztgw/end-to-end) | **Full (Recommended)** | Complete automated deployment of ZTGW + customer VPC endpoints in a single apply. |
| [`examples/ztgw/gateway-only`](examples/ztgw/gateway-only) | **ZTGW Only** | Dedicated reference for InfoSec teams creating central gateways. |
| [`examples/ztgw/consumer-brownfield`](examples/ztgw/consumer-brownfield) | **Consumer Only** | For Application teams connecting existing VPCs (**Zero Zscaler keys required**). |
| [`examples/ztgw/poc-sandbox`](examples/ztgw/poc-sandbox) | **POC Sandbox** | Self-contained test lab with dedicated VPC, subnets, and private AWS SSM-managed EC2. |

> ⏱️ **Note on Creation Time:** Provisioning a managed ZTGW instance in AWS takes approximately **15–16 minutes**. During this window, Zscaler's backend orchestrator provisions the Zero Trust Gateway cluster in Zscaler's Dataplane VPC across physical Availability Zones (`use1-az1`, `use1-az2`), establishes secure tunnels to ZIA, and verifies AWS Gateway Load Balancer health checks before promoting the VPC Endpoint Service to `Available`.

