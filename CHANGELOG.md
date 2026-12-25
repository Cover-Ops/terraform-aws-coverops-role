# Changelog

Semantic versions. Every release lists its sandbox test result.

## 2.8.0 (2026-12-26)
- Read-only policy adds nine read-only actions:
  - `ce:GetSavingsPlansUtilization` and `ce:GetReservationUtilization`: how much of the Savings Plans and reservations you pay for is used.
  - `transfer:ListServers` and `transfer:DescribeServer`: Transfer Family servers, which bill by the hour for each protocol, and the ones nobody uses.
  - `athena:ListCapacityReservations` and `athena:GetCapacityAssignmentConfiguration`: Athena capacity you reserved and whether a workgroup uses it.
  - `network-firewall:ListFirewalls` and `network-firewall:DescribeFirewall`: Network Firewall endpoints and their cost. Firewall rules are not read.
  - `route53resolver:ListResolverEndpoints`: Route 53 Resolver endpoints, which bill by the hour, and the ones with no queries.
- New optional input `shared_groups`: choose which services CoverOps may read (`databases`, `storage`, `network`, `apps`, `data`, `logs`, `security`). Servers, disks and the bill are always shared. The default is every group, so existing configurations keep all their permissions.
- The read-write policy carries the same nine reads. Its write actions, conditions and resources, the disk encryption policy and the trust policy are unchanged.
- Inputs are checked before AWS sees them. `trusted_principal` must be one IAM role or user ARN: an account-root ARN or a wildcard would trust far more than CoverOps. `external_id` must be 16-1224 characters, as CoverOps makes them. `role_name`, `role_path` and `permissions_boundary` (your own or an AWS managed policy) follow IAM's formats, and `owner` may not be blank.
- `allow_disk_encryption_fix = true` with `access_level = "read_only"` now stops the plan instead of silently doing nothing.
- `terraform test` suite (plan only, no credentials, no cost). README: `role_path` and `permissions_boundary` were missing from the inputs table.
- Sandbox test: **passed 2026-12-26** (read_write with the optional policy: apply, re-plan with no changes, destroy, nothing left).

## 2.7.0 (2026-12-22)
- Read-write policy adds what the security fixes need, each only on resources tagged `coverops:managed=true`: `ec2:RevokeSecurityGroupIngress`, `ec2:AuthorizeSecurityGroupIngress` (the undo), `ec2:ModifyInstanceMetadataOptions` and `s3:PutBucketPublicAccessBlock`. For a bucket, AWS checks the tag only after you turn on ABAC for that bucket; without it AWS refuses the change. `s3:GetBucketAbac` is a read, to see whether it is on.
- New optional input `allow_disk_encryption_fix`, **off by default**: a separate policy that lets CoverOps turn on default disk encryption for a region after you approve it. AWS cannot limit this by tag.
- The read-only policy and the trust policy are unchanged.
- Sandbox test: **passed 2026-12-22** (read_write with the optional policy: apply, re-plan with no changes, destroy, nothing left). Each new action was also refused by AWS on an untagged resource.

## 2.6.0 (2026-12-22)
- Read-only policy adds 44 read-only actions for security checks (CIS AWS Foundations Benchmark), GuardDuty findings, Compute Optimizer advice, health checks and seven more services (VPN, Global Accelerator, FSx, DMS, WorkSpaces, EMR, MemoryDB): `access-analyzer:ListAnalyzers`, `acm:DescribeCertificate`, `acm:ListCertificates`, `cloudtrail:DescribeTrails`, `cloudtrail:GetTrailStatus`, `compute-optimizer:GetEC2InstanceRecommendations`, `config:DescribeConfigurationRecorderStatus`, `dms:DescribeReplicationInstances`, `dms:DescribeReplicationTasks`, `ec2:DescribeFlowLogs`, `ec2:DescribeInstanceStatus`, `ec2:DescribeSecurityGroups`, `ec2:DescribeVpcs`, `ec2:DescribeVpnConnections`, `ec2:GetEbsEncryptionByDefault`, `elasticmapreduce:ListClusters`, `elasticmapreduce:ListInstances`, `fsx:DescribeFileSystems`, `globalaccelerator:ListAccelerators`, `globalaccelerator:ListEndpointGroups`, `globalaccelerator:ListListeners`, `guardduty:GetDetector`, `guardduty:GetFindings`, `guardduty:ListDetectors`, `guardduty:ListFindings`, `iam:GetAccessKeyLastUsed`, `iam:GetAccountPasswordPolicy`, `iam:GetAccountSummary`, `iam:GetLoginProfile`, `iam:ListAccessKeys`, `iam:ListAttachedUserPolicies`, `iam:ListMFADevices`, `iam:ListUserPolicies`, `iam:ListUsers`, `kms:GetKeyRotationStatus`, `memorydb:DescribeClusters`, `rds:DescribePendingMaintenanceActions`, `s3:GetAccountPublicAccessBlock`, `s3:GetBucketAcl`, `s3:GetBucketPolicyStatus`, `s3:GetBucketPublicAccessBlock`, `servicequotas:GetServiceQuota`, `workspaces:DescribeWorkspaces`, `workspaces:DescribeWorkspacesConnectionStatus`. Every one is `List*`, `Get*` or `Describe*`. The read-write policy carries the same reads; its write scope and the trust policy are unchanged.
- These reads show CoverOps IAM user names, access key IDs and ages, security settings and GuardDuty findings. They never return a secret key, a password or the contents of a bucket.
- Sandbox test: **pending**.

## 2.5.0 (2026-12-20)
- Read-only policy adds 13 actions so CoverOps can read and price more AWS services: `apprunner:ListServices`, `elasticbeanstalk:DescribeEnvironments`, `lightsail:GetBundles`, `lightsail:GetRelationalDatabaseBundles`, `lightsail:GetInstances`, `lightsail:GetDisks`, `lightsail:GetStaticIps`, `lightsail:GetRelationalDatabases`, `lightsail:GetLoadBalancers`, `kafka:ListClustersV2`, `mq:ListBrokers`, `kinesis:ListStreams` and `kinesis:DescribeStreamSummary`. Every one is `List*`, `Get*` or `Describe*`. The read-write policy carries the same reads; its write scope and the trust policy are unchanged.
- Sandbox test: **passed 2026-12-20** (read_write: apply, re-plan with no changes, destroy, nothing left).

## 2.4.0 (2026-12-17)
- Read-only policy drops `lambda:GetFunctionConfiguration`; CoverOps never called it (`lambda:ListFunctions` already returns what it reads).
- Read-write policy: `ec2:ModifyInstanceAttribute` moves to its own statement and is allowed only when the request changes the instance type (`ec2:Attribute/InstanceType`) of an instance tagged `coverops:managed=true`. Auto-fix resize still works; changing user data, security groups or other attributes is refused.
- README lists every read-write action and its limit, and notes that `ecs:DescribeTaskDefinition` can show task environment variables.
- Sandbox test: **passed 2026-12-17** (read_write: apply, re-plan with no changes, destroy, nothing left).

## 2.3.0 (2026-12-16)
- Read-only policy adds `amplify:ListApps`, `amplify:ListBranches` and `amplify:ListJobs`, so CoverOps can price AWS Amplify Hosting apps (build minutes, data served) and find stale branches. All three are `List*`. No change to the trust policy or the write policy's scope.
- Sandbox test: **passed 2026-12-16** (apply, re-plan with no changes, destroy, nothing left).

## 2.2.0 (2026-12-09)
- Read-only policy adds read access for 13 more AWS services, so CoverOps can check them for waste: ElastiCache, OpenSearch, Redshift, DynamoDB, ECS, SageMaker, CloudFront, ECR, EFS, AWS Backup, VPC interface endpoints, Transit Gateway attachments and KMS keys. It also adds CloudWatch alarm reads, so alarms on deleted resources can be found.
- Also adds `rds:DescribeDBSnapshots`, `lambda:ListProvisionedConcurrencyConfigs`, `route53:ListHealthChecks` and `s3:GetBucketVersioning`, for old database snapshots, idle provisioned concurrency, orphaned health checks and buckets that keep every old version.
- Every new read-only action is `Describe*`, `List*` or `Get*`. No change to the trust policy.
- **The optional write policy (`read_write`) catches up with the platform's Auto-fix actions**, which 2.1.0 did not carry: resizing volumes, log retention, tags, deleting snapshots, releasing Elastic IPs, a pre-delete snapshot and S3 lifecycle on `coverops-managed-*` buckets. Each write stays limited to resources tagged `coverops:managed=true` or named for CoverOps. The read-only policy is the default and is unaffected.
- Sandbox test: **passed 2026-12-09** (apply, re-plan with no changes, destroy, nothing left).

## 2.1.0 (2026-12-06)
- Read-only policy adds `route53:ListHostedZones` and `secretsmanager:ListSecrets`: CoverOps finds empty hosted zones and secrets nobody has read in 90 days.
- Read-only policy adds `logs:ListTagsForResource`, which CoverOps already calls to see which never-expiring log groups you tagged `coverops:managed=true`.
- No change to the trust policy or to anything that writes.
- Sandbox test: **passed 2026-12-06** (apply, re-plan with no changes, destroy, nothing left).

## 2.0.0 (2026-12-04)
- **Breaking:** `trusted_principal` now defaults to the role `arn:aws:iam::007576455930:role/CoverOpsControlPlane`, not the IAM user `coverops-control-plane`. Roles made with an older version keep trusting the user until you upgrade and apply; CoverOps signs in through the role from now on.
- To keep the old principal, set `trusted_principal = "arn:aws:iam::007576455930:user/coverops-control-plane"`.
- Sandbox test: **not run yet**.

## 1.3.0 (2026-11-12)
- Read-only policy adds `logs:DescribeLogGroups`: CoverOps finds CloudWatch log groups set to never expire.
- Read-only policy adds `eks:ListNodegroups` and `eks:ListFargateProfiles`: CoverOps finds EKS clusters with nothing to run pods on.
- Sandbox test: **not run yet**.

## 1.2.0 (2026-11-12)
- Read-only policy adds `ec2:DescribeSpotPriceHistory`: without it CoverOps priced spot instances at the on-demand rate, overstating their cost.
- Read/write policy adds `ec2:CreateVolume` and `ec2:CreateTags`, only for volumes created with the tag `coverops:managed=true`: undoing a volume delete was refused before.
- Same policies as the CoverOps connect wizard, checked by a test that every call CoverOps makes is in them.
- Sandbox test: **passed 2026-11-12** (AWS ap-south-1: apply, re-plan with no changes, destroy, nothing left).

## 1.1.0 (2026-11-11)
- Follows the public module's numbering: v1.0.0 was the first public tag, so this kit release is v1.1.0.
- New inputs `role_path` and `permissions_boundary`, for accounts that file vendor roles under a path or require a boundary on new roles.
- Mandatory tags, the pinned provider range (`versions.tf`) and `examples/basic` join the public module.
- Sandbox test: **not run yet**.

## 0.1.0 (2026-11-10)
- First release as a Marketplace kit: the CoverOps access role with an External ID, read-only by default, read-write only on resources tagged `coverops:managed=true`. Same policies as the CoverOps connect wizard.
- Mandatory tags on the role: Project, Environment, Owner, CostCentre, ManagedBy, Kit.
- Sandbox test: **not run yet**.
