# PayNest Cloud Security – Terraform Reference Template

> [!WARNING]
> **Reference template only — not applied or state-reconciled.**
> The PayNest lab resources were created manually in AWS. **Do not run `terraform apply`** against this configuration until you have:
> 1. Confirmed the exact CIDRs and AZs of all existing subnets (see [aws-cli-commands.txt](../03_IaC_or_CLI/aws-cli-commands.txt)).
> 2. Decided whether to **import** the existing resources into Terraform state or deploy an **isolated environment** with distinct resource names.
> 3. Reviewed `terraform plan` output carefully.
> 4. Checked AWS pricing for all chargeable resources (such as the Application Load Balancer).

---

## Overview

This directory contains the starter Infrastructure as Code (IaC) configuration representing the foundational network, security group, and load-balancing tier of the PayNest Cloud Security lab.

### Files

| File | Purpose |
| :--- | :--- |
| [main.tf](./main.tf) | Provider requirements, common tags, VPC, subnets, route tables, S3 Gateway endpoint, security groups, ALB, target group, HTTP listener, and outputs. |
| [variables.tf](./variables.tf) | Input variables for region, availability zones, and VPC/subnet CIDR allocations. |
| [README.md](./README.md) | Documentation, resource inventory, inputs/outputs reference, and safe usage workflow. |

### Requirements

- **Terraform:** `>= 1.5.0`
- **AWS Provider (`hashicorp/aws`):** `~> 5.0`
- **AWS Credentials:** Configured locally (for example, `AWS_PROFILE=cloudsecurity-lab` in `us-east-1`), without storing secrets or credentials in this folder.

---

## Resource Inventory

### Covered in This Template

- **Networking & Routing**
  - `aws_vpc.paynest` (`paynest-lab`): VPC with DNS support and DNS hostnames enabled.
  - `aws_internet_gateway.paynest` (`paynest-lab-igw`): Internet Gateway attached to the VPC.
  - `aws_subnet.public_a`, `aws_subnet.public_b`: Two public subnets across `az_a` and `az_b` with `map_public_ip_on_launch = true`.
  - `aws_subnet.private_a`, `aws_subnet.private_b`: Two private subnets across `az_a` and `az_b`.
  - `aws_route_table.public` (`paynest-lab-rtb-public`): Public route table with a `0.0.0.0/0` default route to the IGW, associated with both public subnets.
  - `aws_route_table.private_a`, `aws_route_table.private_b`: Per-AZ private route tables associated with their respective private subnets.
  - `aws_vpc_endpoint.s3` (`paynest-lab-vpce-s3`): Gateway VPC endpoint for S3 attached to both private route tables.
- **Security Groups**
  - `aws_security_group.alb` (`PayNest-ALB-SG`): Allows inbound TCP `80` and `443` from `0.0.0.0/0`; restricts outbound traffic to TCP `80` targeting `PayNest-App-SG`.
  - `aws_security_group.app` (`PayNest-App-SG`): Currently allows open outbound traffic (`0.0.0.0/0`, protocol `-1`) to avoid breaking SSM/service connectivity until interface VPC endpoints and endpoint security groups are added.
  - `aws_vpc_security_group_ingress_rule.app_from_alb`: Standalone ingress rule allowing TCP `80` from `PayNest-ALB-SG` into `PayNest-App-SG` (defined separately to prevent a cyclic dependency between the two security groups).
- **Load Balancing**
  - `aws_lb.paynest` (`paynest-alb`): Internet-facing Application Load Balancer deployed across `public_a` and `public_b`.
  - `aws_lb_target_group.app` (`PayNest-App-TG`): Instance-based HTTP target group on port `80` with `/` (`200`) health checks.
  - `aws_lb_listener.http`: HTTP listener on port `80` forwarding traffic to `PayNest-App-TG`.

All tagged resources inherit `local.common_tags` (`Project = "PayNest-CloudSecurity"`, `Owner = "LabOwner"`, `Environment = "Lab"`).

### Not Yet Included (Planned / Out of Scope)

This starter template does **not** yet provision:
- Private application EC2 instance (`PayNest-App-Server`) and target group attachment
- IAM instance profile / roles (see [04_IAM_Policies/](../04_IAM_Policies/))
- AWS Systems Manager (SSM) interface VPC endpoints and endpoint security groups
- S3 data bucket or RDS database tier
- CloudTrail, GuardDuty, or AWS Config
- The five misconfiguration demonstrations

Add those resources only after their exact configurations, security rules, and costs are confirmed.

---

## Inputs

> [!NOTE]
> The subnet CIDRs in [variables.tf](./variables.tf) are **proposed examples** inside `10.20.0.0/16`. Replace them with the actual CIDRs from your VPC before importing or applying.

| Variable | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `aws_region` | `string` | `"us-east-1"` | Target AWS region. |
| `vpc_cidr` | `string` | `"10.20.0.0/16"` | CIDR block for the PayNest VPC. |
| `public_a_cidr` | `string` | `"10.20.1.0/24"` | Example CIDR for public subnet in `az_a`. |
| `private_a_cidr` | `string` | `"10.20.2.0/24"` | Example CIDR for private subnet in `az_a`. |
| `public_b_cidr` | `string` | `"10.20.3.0/24"` | Example CIDR for public subnet in `az_b`. |
| `private_b_cidr` | `string` | `"10.20.4.0/24"` | Example CIDR for private subnet in `az_b`. |
| `az_a` | `string` | `"us-east-1a"` | Availability Zone A. |
| `az_b` | `string` | `"us-east-1b"` | Availability Zone B. |

## Outputs

| Output | Value | Description |
| :--- | :--- | :--- |
| `vpc_id` | `aws_vpc.paynest.id` | ID of the PayNest VPC. |
| `alb_dns_name` | `aws_lb.paynest.dns_name` | DNS name of the public Application Load Balancer. |
| `target_group_arn` | `aws_lb_target_group.app.arn` | ARN of the application target group (`PayNest-App-TG`). |

---

## Usage & Verification Workflow

### 1. Format, Initialize, and Validate

Run these non-destructive checks from the `02_Terraform/` directory:

```bash
terraform fmt -check
terraform init
terraform validate
```

### 2. Reconcile Existing Resources vs. Isolated Deployment

- **If managing the existing manual lab:** Gather the live VPC, subnet, route table, IGW, endpoint, security group, ALB, target group, and listener IDs/ARNs using the read-only commands in [aws-cli-commands.txt](../03_IaC_or_CLI/aws-cli-commands.txt), update the CIDR variables to match, and import each resource into Terraform state before running `terraform plan`.
- **If creating a separate sandbox:** Update resource `Name` tags, security group names, and ALB/target group names (`paynest-alb`, `PayNest-App-TG`) to avoid naming collisions, then inspect `terraform plan` before applying.

### 3. Planned Hardening Follow-Ups

- Restrict `PayNest-App-SG` egress once SSM and AWS service interface endpoints (and their security groups) are in place.
- Add an HTTPS (`443`) listener with an ACM certificate and HTTP-to-HTTPS redirect when TLS termination is configured on the ALB (note that `PayNest-ALB-SG` already permits inbound port `443`).
