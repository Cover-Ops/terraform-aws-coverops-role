variable "external_id" {
  description = "The External ID CoverOps shows when you add the account. Unique to your organisation."
  type        = string
  validation {
    # The External ID is the only thing stopping someone who learns the role ARN from asking
    # CoverOps to use it, so a placeholder or a guessable string must not get as far as IAM.
    # The length is checked outside the pattern: RE2 refuses a repeat count over 1000.
    condition     = length(var.external_id) >= 16 && length(var.external_id) <= 1224 && can(regex("^[A-Za-z0-9+=,.@:/_-]+$", var.external_id))
    error_message = "Paste the External ID from CoverOps: 16-1224 characters from letters, digits and + = , . @ : / _ -."
  }
}

variable "access_level" {
  description = "read_only, or read_write for actions on resources you tag coverops:managed=true."
  type        = string
  default     = "read_only"
  validation {
    condition     = contains(["read_only", "read_write"], var.access_level)
    error_message = "access_level is read_only or read_write."
  }
}

variable "shared_groups" {
  description = "Which services CoverOps may read, besides servers, disks and the bill (core), which are always shared. Leave one out and AWS refuses CoverOps there."
  type        = set(string)
  default     = ["databases", "storage", "network", "apps", "data", "logs", "security"]
  validation {
    condition     = length(setsubtract(var.shared_groups, ["core", "databases", "storage", "network", "apps", "data", "logs", "security"])) == 0
    error_message = "shared_groups takes only: databases, storage, network, apps, data, logs, security."
  }
}

variable "allow_disk_encryption_fix" {
  description = "Let CoverOps turn on default disk encryption for a region after you approve it (read_write only). AWS cannot limit this by tag."
  type        = bool
  default     = false
}

variable "trusted_principal" {
  description = "The CoverOps identity that assumes the role."
  type        = string
  default     = "arn:aws:iam::007576455930:role/CoverOpsControlPlane"
  validation {
    # Whoever is named here can read the whole account. A root ARN or a wildcard would hand it
    # to every identity in that account, so only a named role or user is accepted.
    condition     = can(regex("^arn:aws[a-z-]*:iam::[0-9]{12}:(role|user)/[^*?]+$", var.trusted_principal))
    error_message = "Give one IAM role or user ARN, e.g. arn:aws:iam::007576455930:role/CoverOpsControlPlane. An account root ARN or a wildcard would trust far more than CoverOps."
  }
}

variable "role_name" {
  description = "Name of the IAM role."
  type        = string
  default     = "CoverOpsAccess"
  validation {
    condition     = can(regex("^[A-Za-z0-9+=,.@_-]{1,64}$", var.role_name))
    error_message = "Use 1-64 characters from letters, digits and + = , . @ _ - (what IAM allows in a role name)."
  }
}

variable "role_path" {
  description = "IAM path for the role, if your account files vendor roles under one (e.g. /vendors/)."
  type        = string
  default     = "/"
  validation {
    condition     = can(regex("^/([A-Za-z0-9+=,.@_-]+/)*$", var.role_path))
    error_message = "An IAM path starts and ends with / , e.g. / or /vendors/."
  }
}

variable "permissions_boundary" {
  description = "ARN of a permissions boundary your account requires on new roles, or null."
  type        = string
  default     = null
  validation {
    condition     = var.permissions_boundary == null || can(regex("^arn:aws[a-z-]*:iam::([0-9]{12}|aws):policy/", coalesce(var.permissions_boundary, "x")))
    error_message = "Give an IAM policy ARN, e.g. arn:aws:iam::<account id>:policy/VendorBoundary, or leave it null."
  }
}

variable "environment" {
  description = "Which environment this account is: production, staging or development."
  type        = string
  validation {
    condition     = contains(["production", "staging", "development"], var.environment)
    error_message = "Use production, staging or development."
  }
}

variable "owner" {
  description = "Who answers for this account: a team or a person's email. Goes in the Owner tag."
  type        = string
  validation {
    condition     = length(trimspace(var.owner)) > 0
    error_message = "Name an owner; an empty Owner tag tells nobody who answers for this account."
  }
}

variable "project" {
  description = "Value of the Project tag."
  type        = string
  default     = "coverops"
}

variable "cost_centre" {
  description = "Cost centre or budget line for the CostCentre tag, e.g. engineering."
  type        = string
  default     = "engineering"
}

variable "extra_tags" {
  description = "More tags to add to the role."
  type        = map(string)
  default     = {}
}
