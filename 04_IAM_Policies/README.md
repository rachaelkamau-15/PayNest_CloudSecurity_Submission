# PayNest Cloud Security – IAM Policy Templates

> [!WARNING]
> **Reference templates only — not proof of attachment.**
> These JSON documents are least-privilege IAM policy templates for the PayNest lab. They do not constitute evidence that the policies have been created or attached to live roles/users. Record real attachment verification in [Evidence].
> **Never store AWS access keys, secret keys, passwords, or session tokens in this folder.**

---

## Files

| File | Purpose | Placeholder / Action Required |
| :--- | :--- | :--- |
| [PayNest-EC2-SSM-Policy.json](./PayNest-EC2-SSM-Policy.json) | Customer-managed policy example for AWS Systems Manager (SSM) Session Manager connectivity. | Prefer AWS-managed `AmazonSSMManagedInstanceCore` unless a custom subset is required. |
| [Custom-IAM-Policies.json](./Custom-IAM-Policies.json) | Least-privilege S3 bucket access example for the PayNest application tier. | Replace `REPLACE_WITH_PAYNEST_BUCKET_NAME` with the exact lab bucket name before use. |
| [README.md](./README.md) | Policy overview, security notes, and verification workflow. | — |

---

## Policy Details

### 1. [PayNest-EC2-SSM-Policy.json](./PayNest-EC2-SSM-Policy.json)

Grants the core EC2 SSM Agent and Session Manager messaging permissions (`Resource: "*"`):
- **Instance registration:** `ssm:UpdateInstanceInformation`
- **Session Manager channels:** `ssmmessages:CreateControlChannel`, `ssmmessages:CreateDataChannel`, `ssmmessages:OpenControlChannel`, `ssmmessages:OpenDataChannel`
- **EC2 Messages polling:** `ec2messages:AcknowledgeMessage`, `ec2messages:DeleteMessage`, `ec2messages:FailMessage`, `ec2messages:GetEndpoint`, `ec2messages:GetMessages`, `ec2messages:SendReply`

**Guidance:**
- For a standard EC2 managed instance (`PayNest-App-Server`), AWS's managed policy **`AmazonSSMManagedInstanceCore`** is generally preferred because AWS maintains it as SSM Agent requirements evolve.
- Avoid attaching **both** this custom policy and `AmazonSSMManagedInstanceCore` to the same role without a specific reason.
- Compare the included actions against current AWS Systems Manager documentation before deploying in production, and attach the policy to an IAM role with an `ec2.amazonaws.com` trust policy via an instance profile.
- Ensure the private subnet has network connectivity to SSM (either via SSM interface VPC endpoints or controlled outbound HTTPS as noted in [02_Terraform/README.md](../02_Terraform/README.md)).

### 2. [Custom-IAM-Policies.json](./Custom-IAM-Policies.json)

Provides scoped, least-privilege access to a single S3 bucket using two separate statements:
- **`ListOnlyThePayNestLabDataBucket`:** Allows `s3:ListBucket` on `arn:aws:s3:::REPLACE_WITH_PAYNEST_BUCKET_NAME` (bucket-level ARN).
- **`ReadAndWriteObjectsOnlyInPayNestLabDataBucket`:** Allows `s3:GetObject` and `s3:PutObject` on `arn:aws:s3:::REPLACE_WITH_PAYNEST_BUCKET_NAME/*` (object-level ARN).

**Guidance:**
- Replace **`REPLACE_WITH_PAYNEST_BUCKET_NAME`** in both `Resource` ARNs with the exact S3 bucket name before creating or attaching the policy.
- Destructive actions (such as `s3:DeleteObject`) and wildcard bucket ARNs (`arn:aws:s3:::*`) are intentionally excluded.
- If the target bucket uses SSE-KMS with a customer-managed KMS key, grant `kms:Decrypt` and `kms:GenerateDataKey` scoped to that specific key ARN separately.

---

## Validation & Verification

Before creating or attaching a policy in AWS (`AWS_PROFILE=cloudsecurity-lab`), validate the JSON syntax and check policy findings with IAM Access Analyzer:

```bash
# Validate local JSON formatting
python3 -m json.tool 04_IAM_Policies/Custom-IAM-Policies.json >/dev/null
python3 -m json.tool 04_IAM_Policies/PayNest-EC2-SSM-Policy.json >/dev/null

# Validate policy structure and security/best-practice checks via AWS IAM Access Analyzer
aws accessanalyzer validate-policy \
  --policy-type IDENTITY_POLICY \
  --policy-document file://04_IAM_Policies/Custom-IAM-Policies.json \
  --profile cloudsecurity-lab \
  --region us-east-1
```

After attaching a policy to a role (for example, the EC2 instance role), confirm the live attachment state:

```bash
aws iam list-attached-role-policies \
  --role-name <PAYNEST_EC2_ROLE_NAME> \
  --profile cloudsecurity-lab
```
