# CoverOps access role

A CoverOps Marketplace kit. The IAM role the CoverOps Platform uses to read your AWS account and find savings: read-only by default, protected by an External ID. It holds the same policy the CoverOps connect wizard and CloudFormation template show. Terraform ≥ 1.6 or OpenTofu ≥ 1.6, AWS provider 6.x. Apache 2.0.

> Status: **v2.8.0, tested on 2026-12-26**: applied with `access_level = "read_write"` and `allow_disk_encryption_fix = true` (so IAM accepted every policy), re-planned with no changes and destroyed on a sandbox AWS account, nothing left behind. v2.8.0 adds nine read-only actions and one optional input, `shared_groups`, to choose which services CoverOps may read. Left alone, it shares everything, as before. The trust policy and every write action are unchanged. Run `terraform plan` before you apply it to your account.

## What it creates

| Resource | Why | Cost |
|---|---|---|
| IAM role `CoverOpsAccess`, assumable only by CoverOps and only with your External ID, 1-hour sessions | CoverOps signs in without keys you'd have to hand over | Free |
| Inline policy: read-only (default) | Lets CoverOps list resources, read metrics and read Cost Explorer, nothing more | Free |
| Inline policy: read-write (only if you choose it) | Adds the actions listed under [What read-write can change](#what-read-write-can-change), almost all **only** on resources you tag `coverops:managed=true` | Free |

**Estimated monthly cost: ₹0** (estimate). Cost Explorer API requests CoverOps makes are billed to your account by AWS at $0.01 (about ₹1) each.

## What CoverOps can read
EC2 (instances, volumes, snapshots, addresses, images, NAT gateways, reservations), your AWS Organization and its account list, RDS instances and clusters, S3 bucket names, location, tags and lifecycle rules (never object contents), load balancers, the Lambda function list (with each function's settings, but not its environment variables or code), CloudWatch metrics, Cost Explorer costs, forecasts and recommendations, Savings Plans, EKS clusters, Auto Scaling groups, and resource tags.

Since v2.6.0 it also reads what the security checks need: IAM user names, their access key IDs, ages and last use (never a secret key), whether they have MFA and a password, the password policy, security group rules, CloudTrail, Config, flow log and encryption settings, whether buckets are public, certificate names and expiry dates, GuardDuty findings, and service limits. It lists VPN connections, Global Accelerator, FSx, DMS, WorkSpaces, EMR and MemoryDB. AWS returns the user name with each WorkSpace; CoverOps does not store it.

Since v2.8.0 it also reads how much of your Savings Plans and reservations you use, and lists Transfer Family servers, Athena capacity reservations, Network Firewall firewalls (not their rules) and Route 53 Resolver endpoints. The full list is in [`policies/read_only.json`](policies/read_only.json).

Be aware: `ecs:DescribeTaskDefinition` returns the whole task definition, **including the environment variables you set in it**. If you keep secrets there in plain text, CoverOps can read them; keep secrets in Secrets Manager or SSM Parameter Store (referenced by `secrets`), which this role cannot read.

## Choosing what CoverOps may read
Servers, disks, usage figures and the bill are always shared: there is no scan without them. Everything else is shared by default, and you can leave groups out:

```hcl
  shared_groups = ["databases", "storage"] # leaves out network, apps, data, logs and security
```

| Group | What CoverOps reads | Without it |
|---|---|---|
| `core` (always) | EC2 servers, disks, snapshots and IP addresses, their usage figures, and what AWS charged. | CoverOps cannot scan an account without these. |
| `databases` | RDS, DynamoDB, ElastiCache, MemoryDB, Redshift and DMS: size, settings and usage. Never the data inside. | Idle and oversized databases are not found. |
| `storage` | S3 bucket settings, EFS, FSx, Transfer Family and AWS Backup. Never the files inside. | Old backups and buckets without clean-up rules are not found. |
| `network` | Load balancers, VPN, endpoints, transit gateways, Network Firewall, CloudFront and Route 53. | Load balancers and network links nobody uses are not found. |
| `apps` | EKS, ECS, ECR, Lambda, App Runner, Elastic Beanstalk, Amplify and Lightsail. Never your code. | Empty clusters and unused app hosting are not found. |
| `data` | SageMaker, OpenSearch, Kafka, Amazon MQ, Kinesis, EMR, Athena capacity and WorkSpaces. | Idle AI endpoints and data clusters are not found. |
| `logs` | Log group settings and alarm settings. Never the log lines. | Logs kept forever and orphaned alarms are not found. |
| `security` | User and key ages, open ports, public buckets, encryption, certificates and audit trails. Never keys or secret values. | Security checks do not run. |

The choice is in the role's own policy, so AWS refuses the reads you leave out. With `access_level = "read_write"` it also removes the tagged write actions of those groups. A few read-write permissions stay whatever you choose: Auto Scaling groups, resizing, volume restore, off-hours schedules, and the reads `cloudwatch:DescribeAlarms` and `s3:GetBucketAbac`.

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
  source = "github.com/Cover-Ops/terraform-aws-coverops-role?ref=v2.8.0"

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
| `shared_groups` | Which services CoverOps may read besides `core`: any of `databases`, `storage`, `network`, `apps`, `data`, `logs`, `security` | all of them |
| `allow_disk_encryption_fix` | Let CoverOps turn on default disk encryption for a region after you approve it (`read_write` only) | `false` |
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
`terraform test` checks the policies without AWS credentials, resources or cost: the trust policy requires the External ID, `read_only` holds nothing but `Describe*`, `Get*` and `List*`, every `read_write` statement that can change something is limited by a tag condition or a CoverOps-named resource, the disk-encryption policy appears only when asked for, and a service group you leave out is not in the policy. Needs Terraform 1.7+ (the module itself runs on 1.6).

## Good to know
- Apply it once per AWS account you connect. IAM is global, so the region doesn't matter.
- Without the External ID, anyone who learned the role's ARN could ask CoverOps to use it. Keep the one CoverOps gives you; don't reuse it across organisations.
- Choose `read_write` only if you want CoverOps to act for you, and tag only the resources it may touch. Put it on a second role: call the module again with `role_name = "CoverOpsWrite"` and leave `CoverOpsAccess` read-only, so you can remove write access without losing the scan.
- Remove access any time: `terraform destroy`, or delete the role in IAM.

## Support
Open an issue on GitHub, or write to CoverOps support from the platform.

## Trademarks
Not affiliated with, endorsed by or sponsored by the owners of AWS, Terraform, OpenTofu and GitHub. These names are used only to describe what the kit works with; any trademarks belong to their owners.
