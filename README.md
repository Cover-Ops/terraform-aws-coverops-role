# CoverOps access role

A CoverOps Marketplace kit. The IAM role the CoverOps Platform uses to read your AWS account and find savings: read-only by default, protected by an External ID. It holds the same policy the CoverOps connect wizard and CloudFormation template show. Terraform ≥ 1.6 or OpenTofu ≥ 1.6, AWS provider 6.x. Apache 2.0.

> Status: **v2.7.0, tested on 2026-12-22**: applied with `access_level = "read_write"` and `allow_disk_encryption_fix = true` (so IAM accepted every policy), re-planned with no changes and destroyed on a sandbox AWS account, nothing left behind. We also checked on real AWS that each new action is refused on untagged resources. v2.7.0 adds four write actions for security fixes, limited to tagged resources, and one optional policy, off by default, for default disk encryption; trust and the read-only policy are unchanged. Run `terraform plan` before you apply it to your account.

## What it creates

| Resource | Why | Cost |
|---|---|---|
| IAM role `CoverOpsAccess`, assumable only by CoverOps and only with your External ID, 1-hour sessions | CoverOps signs in without keys you'd have to hand over | Free |
| Inline policy: read-only (default) | Lets CoverOps list resources, read metrics and read Cost Explorer, nothing more | Free |
| Inline policy: read-write (only if you choose it) | Adds the actions listed under [What read-write can change](#what-read-write-can-change), almost all **only** on resources you tag `coverops:managed=true` | Free |

**Estimated monthly cost: ₹0** (estimate). Cost Explorer API requests CoverOps makes are billed to your account by AWS at $0.01 (about ₹1) each.

## What CoverOps can read
EC2 (instances, volumes, snapshots, addresses, images, NAT gateways, reservations), your AWS Organization and its account list, RDS instances and clusters, S3 bucket names, location, tags and lifecycle rules (never object contents), load balancers, the Lambda function list (with each function's settings, but not its environment variables or code), CloudWatch metrics, Cost Explorer costs, forecasts and recommendations, Savings Plans, EKS clusters, Auto Scaling groups, and resource tags.

Since v2.6.0 it also reads what the security checks need: IAM user names, their access key IDs, ages and last use (never a secret key), whether they have MFA and a password, the password policy, security group rules, CloudTrail, Config, flow log and encryption settings, whether buckets are public, certificate names and expiry dates, GuardDuty findings, and service limits. It lists VPN connections, Global Accelerator, FSx, DMS, WorkSpaces, EMR and MemoryDB. AWS returns the user name with each WorkSpace; CoverOps does not store it. The full list is in [`policies/read_only.json`](policies/read_only.json).

Be aware: `ecs:DescribeTaskDefinition` returns the whole task definition, **including the environment variables you set in it**. If you keep secrets there in plain text, CoverOps can read them; keep secrets in Secrets Manager or SSM Parameter Store (referenced by `secrets`), which this role cannot read.

## What read-write can change
Every action in [`policies/read_write.json`](policies/read_write.json) beyond the read-only list, and its limit:

| Action | Limit |
|---|---|
| `ec2:StopInstances`, `ec2:StartInstances` | Instances tagged `coverops:managed=true` |
| `ec2:ModifyInstanceAttribute` | Tagged instances, and only requests that change the instance type (resize); not user data, security groups or other attributes |
| `ec2:CreateSnapshot` | Tagged volumes; the new snapshot must be created tagged `coverops:managed=true` |
| `ec2:DeleteVolume`, `ec2:ModifyVolume` | Tagged volumes |
| `ec2:DeleteSnapshot` | Tagged snapshots |
| `ec2:ReleaseAddress` | Tagged Elastic IPs |
| `ec2:CreateTags`, `ec2:DeleteTags` | Tagged resources; and tagging a new volume or snapshot `coverops:managed=true` while CoverOps creates it |
| `ec2:CreateVolume` | Only volumes created tagged `coverops:managed=true`, from tagged snapshots (undoing a volume delete) |
| `logs:PutRetentionPolicy`, `logs:DeleteRetentionPolicy` | Tagged log groups |
| `rds:StopDBInstance`, `rds:StartDBInstance` | Tagged DB instances |
| `autoscaling:UpdateAutoScalingGroup` | Auto Scaling groups tagged `coverops:managed=true` |
| `ec2:RevokeSecurityGroupIngress`, `ec2:AuthorizeSecurityGroupIngress` | Tagged security groups (close SSH, RDP and database ports open to the internet, and undo it) |
| `ec2:ModifyInstanceMetadataOptions` | Tagged instances (require IMDSv2, and undo it) |
| `s3:PutBucketPublicAccessBlock` | Tagged buckets with [ABAC turned on](https://docs.aws.amazon.com/AmazonS3/latest/userguide/buckets-tagging-enable-abac.html). Without ABAC, S3 does not check tags and AWS refuses the change |
| `s3:GetBucketAbac` | Read only, to see whether ABAC is on |
| `ec2:EnableEbsEncryptionByDefault`, `ec2:DisableEbsEncryptionByDefault` | **Off by default.** Only with `allow_disk_encryption_fix = true`. AWS cannot limit these by tag: they switch a whole region |
| `s3:PutLifecycleConfiguration` | Only buckets **named** `coverops-managed-*` (S3 does not check tags for this action) |
| `cloudwatch:DescribeAlarms` | Read only, to undo a change that sets off an alarm |
| `scheduler:CreateSchedule`, `scheduler:DeleteSchedule`, `scheduler:GetSchedule` | Only schedules named `coverops-*` (off-hours stop/start) |
| `iam:PassRole` | Only the `CoverOpsScheduler` role |

## Mandatory tags
The role carries `Project` (default `coverops`), `Environment`, `Owner`, `CostCentre`, `ManagedBy` and `Kit`.

## Use

```hcl
module "coverops" {
  source = "github.com/Cover-Ops/terraform-aws-coverops-role?ref=v2.7.0"

  external_id = "<the External ID from Cloud accounts → Add account>"
  environment = "production"
  owner       = "platform@acme.example"
}
```

Then paste `module.coverops.role_arn` into CoverOps. Full example: [`examples/basic`](examples/basic).

## Inputs

| Name | Description | Default |
|---|---|---|
| `external_id` | The External ID CoverOps shows when you add the account | required |
| `environment` | `production`, `staging` or `development` | required |
| `owner` | Team or email that answers for this account | required |
| `access_level` | `read_only`, or `read_write` for actions on resources tagged `coverops:managed=true` | `read_only` |
| `allow_disk_encryption_fix` | Let CoverOps turn on default disk encryption for a region after you approve it. Needs `access_level = "read_write"`; on a read-only role Terraform refuses the plan rather than quietly ignoring it | `false` |
| `trusted_principal` | The CoverOps identity that assumes the role | CoverOps' control-plane role (`arn:aws:iam::007576455930:role/CoverOpsControlPlane`) |
| `role_name` | Name of the role | `CoverOpsAccess` |
| `role_path` | IAM path, if your account files vendor roles under one (e.g. `/vendors/`) | `/` |
| `permissions_boundary` | ARN of a permissions boundary your account requires on new roles | `null` |
| `project` | Value of the Project tag | `coverops` |
| `cost_centre` | Budget line for the CostCentre tag | `engineering` |
| `extra_tags` | More tags on the role | `{}` |

## Outputs
`role_arn`: paste it into CoverOps.

## Test it offline
`terraform test` checks the policies without AWS credentials, resources or cost: the trust policy requires the External ID, `read_only` holds nothing but `Describe*`, `Get*` and `List*`, every `read_write` statement that can change something is fenced by a tag condition or a CoverOps-named resource, the disk-encryption policy appears only when asked for, and a placeholder External ID or an account-root `trusted_principal` is refused. Needs Terraform 1.7+ (the module itself runs on 1.6).

## Good to know
- Apply it once per AWS account you connect. IAM is global, so the region doesn't matter.
- Without the External ID, anyone who learned the role's ARN could ask CoverOps to use it. Keep the one CoverOps gives you; don't reuse it across organisations.
- Choose `read_write` only if you want CoverOps to act for you, and tag only the resources it may touch. Put it on a second role: call the module again with `role_name = "CoverOpsWrite"` and leave `CoverOpsAccess` read-only, so you can remove write access without losing the scan.
- Remove access any time: `terraform destroy`, or delete the role in IAM.

## Support
Open an issue on GitHub, or write to CoverOps support from the platform.
