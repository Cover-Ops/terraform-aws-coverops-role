# Plan-mode only: no AWS credentials, no resources, no cost.
mock_provider "aws" {}

variables {
  external_id = "f3b1c7d2-9a44-4e65-8c10-2b7e5d9af013"
  environment = "production"
  owner       = "platform@acme.example"
}

run "read_only_by_default_and_locked_to_the_external_id" {
  command = plan

  assert {
    condition     = strcontains(aws_iam_role.coverops.assume_role_policy, "f3b1c7d2-9a44-4e65-8c10-2b7e5d9af013")
    error_message = "The trust policy must require the External ID, or anyone who learns the role ARN could have it assumed."
  }

  assert {
    condition     = strcontains(aws_iam_role.coverops.assume_role_policy, "arn:aws:iam::007576455930:role/CoverOpsControlPlane")
    error_message = "The role should trust the CoverOps control-plane role by default."
  }

  assert {
    condition     = aws_iam_role.coverops.max_session_duration == 3600
    error_message = "Sessions should last at most an hour."
  }

  # The default must not be able to change anything: every action is a read.
  assert {
    condition = alltrue([
      for a in jsondecode(aws_iam_role_policy.coverops.policy).Statement[0].Action :
      can(regex("^[a-z0-9-]+:(Describe|Get|List)", a))
    ])
    error_message = "The read_only policy must contain only Describe*, Get* and List* actions."
  }

  assert {
    condition     = length(aws_iam_role_policy.disk_encryption) == 0
    error_message = "The region-wide disk encryption policy must be off unless asked for."
  }
}

run "read_write_limits_every_write_to_tagged_resources" {
  command = plan

  variables {
    access_level = "read_write"
  }

  # Every statement that is not purely reads must be fenced by a condition or a named resource,
  # never a bare "*" on all resources.
  assert {
    condition = alltrue([
      for s in jsondecode(aws_iam_role_policy.coverops.policy).Statement :
      # flatten() accepts both forms the policies use: a single action or a list of them.
      alltrue([for a in flatten([s.Action]) : can(regex("^[a-z0-9-]+:(Describe|Get|List)", a))])
      || try(s.Condition, null) != null
      || !contains(flatten([s.Resource]), "*")
    ])
    error_message = "A write statement is allowed on every resource with no condition: writes must be limited to tagged or CoverOps-named resources."
  }

  assert {
    condition     = length(aws_iam_role_policy.disk_encryption) == 0
    error_message = "read_write alone must not switch on the region-wide disk encryption policy."
  }
}

run "disk_encryption_fix_is_a_separate_opt_in_policy" {
  command = plan

  variables {
    access_level              = "read_write"
    allow_disk_encryption_fix = true
  }

  assert {
    condition     = length(aws_iam_role_policy.disk_encryption) == 1
    error_message = "allow_disk_encryption_fix = true should add exactly one extra policy."
  }
}

run "defaults_share_every_group_and_drop_nothing" {
  command = plan

  assert {
    condition     = jsondecode(aws_iam_role_policy.coverops.policy) == jsondecode(file("${path.module}/policies/read_only.json"))
    error_message = "With shared_groups left alone, the read policy must be exactly policies/read_only.json."
  }
}

run "defaults_keep_the_whole_read_write_policy" {
  command = plan

  variables {
    access_level = "read_write"
  }

  assert {
    condition     = jsondecode(aws_iam_role_policy.coverops.policy) == jsondecode(file("${path.module}/policies/read_write.json"))
    error_message = "With shared_groups left alone, the read_write policy must be exactly policies/read_write.json."
  }
}

run "a_group_you_leave_out_is_not_in_the_policy" {
  command = plan

  variables {
    access_level  = "read_write"
    shared_groups = ["network"]
  }

  assert {
    condition = !anytrue([
      for a in flatten([for s in jsondecode(aws_iam_role_policy.coverops.policy).Statement : s.Action]) :
      can(regex("^(rds|logs|lambda|iam:List|iam:Get|guardduty|s3:List|s3:PutLifecycle)", a))
    ])
    error_message = "Databases, logs, apps, security and storage were left out, so none of their actions may be allowed."
  }

  assert {
    condition = alltrue([
      for a in ["ec2:DescribeInstances", "elasticloadbalancing:DescribeLoadBalancers"] :
      contains(jsondecode(aws_iam_role_policy.coverops.policy).Statement[0].Action, a)
    ])
    error_message = "Core and the groups you share must stay."
  }
}

run "rejects_an_unknown_group" {
  command = plan

  variables {
    shared_groups = ["database"]
  }

  expect_failures = [var.shared_groups]
}

run "an_account_root_is_not_trusted" {
  command = plan
  variables {
    trusted_principal = "arn:aws:iam::007576455930:root"
  }
  expect_failures = [var.trusted_principal]
}

run "an_aws_managed_boundary_is_accepted" {
  command = plan
  variables {
    permissions_boundary = "arn:aws:iam::aws:policy/PowerUserAccess"
  }
}
