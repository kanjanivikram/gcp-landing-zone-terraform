variable "access_policy_id" {
  description = "Existing Access Context Manager policy ID (numeric). Leave null to create one; an organization can only have one org-level policy."
  type        = string
  default     = null
}

variable "allowed_customer_ids" {
  description = "Cloud Identity customer IDs (for example C0abc1234) allowed in IAM policies via iam.allowedPolicyMemberDomains. Empty skips the policy."
  type        = list(string)
  default     = []
}

variable "allowed_locations" {
  description = "Values for the gcp.resourceLocations org policy, for example [\"in:us-locations\"]. Leave empty to skip the policy."
  type        = list(string)
  default     = ["in:us-locations"]
}

variable "audit_log_retention_days" {
  description = "How many days the central audit log bucket keeps logs. Many regulated frameworks expect at least one year."
  type        = number
  default     = 400

  validation {
    condition     = var.audit_log_retention_days >= 1 && var.audit_log_retention_days <= 3650
    error_message = "Retention must be between 1 and 3650 days."
  }
}

variable "billing_account" {
  description = "Billing account ID linked to the shared projects, in the form XXXXXX-XXXXXX-XXXXXX."
  type        = string
}

variable "boolean_org_policies" {
  description = "Boolean organization policy constraints to enforce. Remove any that your organization already sets, or import them first."
  type        = set(string)
  default = [
    # Identity and keys
    "iam.automaticIamGrantsForDefaultServiceAccounts",
    "iam.disableServiceAccountKeyCreation",
    "iam.disableServiceAccountKeyUpload",
    # Compute hardening
    "compute.disableGuestAttributesAccess",
    "compute.disableNestedVirtualization",
    "compute.disableSerialPortAccess",
    "compute.requireOsLogin",
    "compute.requireShieldedVm",
    "compute.skipDefaultNetworkCreation",
    # Data protection
    "sql.restrictAuthorizedNetworks",
    "sql.restrictPublicIp",
    "storage.publicAccessPrevention",
    "storage.uniformBucketLevelAccess",
    # AI: Vertex AI Workbench notebooks
    "ainotebooks.disableFileDownloads",
    "ainotebooks.disableRootAccess",
    "ainotebooks.disableTerminal",
    "ainotebooks.requireAutoUpgradeSchedule",
    "ainotebooks.restrictPublicIp",
  ]
}

variable "cmek_required_services" {
  description = "Services that must use CMEK (gcp.restrictNonCmekServices). Recommended for regulated orgs: bigquery, storage, aiplatform, container, sqladmin, compute. Empty skips the policy."
  type        = list(string)
  default     = []
}

variable "deletion_protection" {
  description = "Block terraform destroy on the folders and the logging project. Keep true outside of sandboxes."
  type        = bool
  default     = true
}

variable "enable_data_access_logs" {
  description = "Turn on Data Access audit logs (ADMIN_READ, DATA_READ, DATA_WRITE) for all services and route them to the central bucket."
  type        = bool
  default     = true
}

variable "enable_shared_network" {
  description = "Create a Shared VPC host project with private Google API access, default-deny egress and DNS logging."
  type        = bool
  default     = false
}

variable "enable_vpc_service_controls" {
  description = "Create a VPC Service Controls perimeter around the logging project and any projects in vpc_sc_project_numbers."
  type        = bool
  default     = true
}

variable "environment_folders" {
  description = "Names of the environment folders to create."
  type        = set(string)
  default     = ["common", "development", "nonproduction", "production"]

  validation {
    condition     = contains(var.environment_folders, "common")
    error_message = "environment_folders must include \"common\"; the shared logging project lives there."
  }
}

variable "folder_admin_group" {
  description = "Google group email granted Folder Admin on every environment folder. Leave null to skip."
  type        = string
  default     = null
}

variable "github_pipeline" {
  description = "Let one GitHub repository deploy this landing zone without keys. IDs are numeric: gh api repos/OWNER/REPO --jq '.id, .owner.id'. Null skips it."
  type = object({
    repository_id = string
    owner_id      = string
    branch        = optional(string, "main")
    environment   = optional(string, "production")
  })
  default = null
}

variable "kms_protection_level" {
  description = "Protection level for customer-managed keys: HSM (FIPS 140-2 Level 3) or SOFTWARE."
  type        = string
  default     = "HSM"

  validation {
    condition     = contains(["HSM", "SOFTWARE"], var.kms_protection_level)
    error_message = "kms_protection_level must be HSM or SOFTWARE."
  }
}

variable "kms_rotation_period" {
  description = "Automatic rotation period for customer-managed keys, in seconds with an s suffix."
  type        = string
  default     = "7776000s"
}

variable "lock_audit_log_bucket" {
  description = "Lock the audit log bucket so its retention can never be reduced or the bucket deleted. Irreversible; enable only in production."
  type        = bool
  default     = false
}

variable "log_location" {
  description = "Location of the audit log bucket and its key ring, for example \"us\" or \"us-central1\"."
  type        = string
  default     = "us"
}

variable "org_id" {
  description = "Numeric ID of the Google Cloud organization."
  type        = string

  validation {
    condition     = can(regex("^[0-9]+$", var.org_id))
    error_message = "org_id must be the numeric organization ID."
  }
}

variable "parent_folder_id" {
  description = "Deploy under this folder (numeric ID) instead of the whole organization. Use it to test safely, or to give one business unit its own landing zone."
  type        = string
  default     = null

  validation {
    condition     = var.parent_folder_id == null || can(regex("^[0-9]+$", var.parent_folder_id))
    error_message = "parent_folder_id must be the numeric folder ID."
  }
}

variable "project_prefix" {
  description = "Short prefix for shared project IDs, for example \"acme\"."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,14}$", var.project_prefix))
    error_message = "Use 2-15 lowercase letters, digits or hyphens, starting with a letter."
  }

  validation {
    condition     = !startswith("${var.project_prefix}-", "demo-")
    error_message = "Google Cloud rejects project IDs that start with \"demo-\". Pick another prefix."
  }
}

variable "security_alert_email" {
  description = "Group email that receives alerts when someone changes IAM owners, audit logging, firewalls, guardrails, keys or the perimeter. Null skips the alerts."
  type        = string
  default     = null
}

variable "security_contact_email" {
  description = "Email (ideally a group) that receives security, technical and legal notifications from Google Cloud. Leave null to skip."
  type        = string
  default     = null
}

variable "shared_network_subnets" {
  description = "Subnets of the Shared VPC, keyed by name. Used when enable_shared_network is true."
  type = map(object({
    region           = string
    cidr             = string
    secondary_ranges = optional(map(string), {})
  }))
  default = {}
}

variable "vpc_sc_accessible_services" {
  description = "Google APIs that workloads inside the perimeter may call although the perimeter doesn't protect them. The defaults are what GKE needs: sign-in tokens for Workload Identity, image streaming and autoscaling. They hold none of your data."
  type        = list(string)
  default = [
    "autoscaling.googleapis.com",
    "containerfilesystem.googleapis.com",
    "iamcredentials.googleapis.com",
    "sts.googleapis.com",
  ]
}

variable "vpc_sc_dry_run" {
  description = "Run the perimeter in dry-run mode: violations are logged but not blocked. Switch to false after reviewing the logs."
  type        = bool
  default     = true
}

variable "vpc_sc_project_numbers" {
  description = "Project numbers of workload projects to place inside the perimeter, for example the GKE or AI project."
  type        = list(string)
  default     = []
}

variable "vpc_sc_restricted_services" {
  description = "Google APIs protected by the perimeter. Networks inside it can call these and vpc_sc_accessible_services, and nothing else."
  type        = list(string)
  default = [
    "aiplatform.googleapis.com",
    "artifactregistry.googleapis.com",
    "bigquery.googleapis.com",
    "cloudkms.googleapis.com",
    "container.googleapis.com",
    "dlp.googleapis.com",
    "logging.googleapis.com",
    "monitoring.googleapis.com",
    "secretmanager.googleapis.com",
    "sqladmin.googleapis.com",
    "storage.googleapis.com",
  ]
}

variable "vpc_sc_trusted_identities" {
  description = "Who may reach the perimeter from outside, for example [\"group:gcp-platform@example.com\"]. Add whoever runs Terraform before you enforce. The GitHub pipeline is added for you."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for i in var.vpc_sc_trusted_identities : can(regex("^(user|group|serviceAccount):.+@.+$", i))])
    error_message = "Write each identity as user:EMAIL, group:EMAIL or serviceAccount:EMAIL."
  }
}

variable "workload_projects" {
  description = "Workload projects to create, keyed by project name. Each one lands in its environment folder with labels, a budget and, by default, a place in the perimeter and the Shared VPC."
  type = map(object({
    environment      = string
    apis             = optional(set(string), [])
    monthly_budget   = optional(number)
    labels           = optional(map(string), {})
    inside_perimeter = optional(bool, true)
    shared_network   = optional(bool, true)
  }))
  default = {}

  validation {
    condition     = alltrue([for p in var.workload_projects : contains(var.environment_folders, p.environment)])
    error_message = "Every workload project's environment must be one of environment_folders."
  }
}
