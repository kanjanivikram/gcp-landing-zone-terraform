# GCP Landing Zone (Terraform)

A small, opinionated starting point for a Google Cloud organization: environment folders, organization policy guardrails, and a central bucket that collects every project's audit logs.

It follows the same ideas as Google Cloud's enterprise foundations blueprint, cut down to something you can read in ten minutes and apply in one sitting.

## Architecture

```mermaid
flowchart TB
  org["Organization"]
  org --> common["common/"]
  org --> dev["development/"]
  org --> nonprod["nonproduction/"]
  org --> prod["production/"]
  common --> logproj["logging project"]
  logproj --> bucket[("org-audit-logs bucket")]
  org -. "org sink (include children)" .-> bucket
  pol["Org policies"] -. enforced on .-> org
```

## What it creates

| Area | Resources |
|---|---|
| Hierarchy | One folder per environment (`common`, `development`, `nonproduction`, `production` by default), with optional Folder Admin for a Google group |
| Logging | A shared logging project in `common`, a log bucket with configurable retention, and an organization-level sink that routes Admin Activity, System Event, Policy Denied and Access Transparency logs from every project into it |
| Guardrails | Org policies that block service account key creation, default networks, public Cloud SQL IPs and automatic Editor grants to default service accounts, and that require OS Login, uniform bucket-level access and approved resource locations |

## Prerequisites

- A Google Cloud organization and a billing account
- Terraform 1.9 or later
- The identity that runs Terraform needs, at the organization level:
  - Folder Creator (`roles/resourcemanager.folderCreator`)
  - Project Creator (`roles/resourcemanager.projectCreator`)
  - Organization Policy Administrator (`roles/orgpolicy.policyAdmin`)
  - Logging Admin (`roles/logging.admin`)
  - Billing Account User (`roles/billing.user`) on the billing account
  - Folder IAM Admin (`roles/resourcemanager.folderIamAdmin`) if you set `folder_admin_group`

## Usage

```hcl
module "landing_zone" {
  source = "github.com/kanjanivikram/gcp-landing-zone-terraform"

  org_id          = "123456789012"
  billing_account = "000000-000000-000000"
  project_prefix  = "acme"
}
```

A runnable example lives in [`examples/basic`](examples/basic):

```bash
cd examples/basic
cp terraform.tfvars.example terraform.tfvars   # fill in your values
gcloud auth application-default login
terraform init
terraform plan
```

> Org policies apply to the whole organization. Try this in a sandbox organization first, and review the plan before you apply it anywhere real.

## Inputs

| Name | Description | Type | Default |
|---|---|---|---|
| `org_id` | Numeric organization ID | `string` | required |
| `billing_account` | Billing account for the logging project | `string` | required |
| `project_prefix` | Prefix for shared project IDs | `string` | required |
| `environment_folders` | Folders to create; must include `common` | `set(string)` | `common`, `development`, `nonproduction`, `production` |
| `folder_admin_group` | Group granted Folder Admin on each folder | `string` | `null` |
| `boolean_org_policies` | Boolean constraints to enforce | `set(string)` | six security constraints, see `variables.tf` |
| `allowed_locations` | Values for `gcp.resourceLocations`; empty list skips it | `list(string)` | `["in:us-locations"]` |
| `log_location` | Location of the audit log bucket | `string` | `"us"` |
| `audit_log_retention_days` | Retention for the audit log bucket | `number` | `365` |

## Outputs

| Name | Description |
|---|---|
| `folder_ids` | Map of folder name to `folders/NNN` |
| `logging_project_id` | Shared logging project ID |
| `audit_log_bucket_id` | Central audit log bucket ID |
| `audit_sink_writer_identity` | Service account the org sink writes with |
| `enforced_org_policies` | Constraints this module enforces |

## Design notes

- **Audit logs go to a log bucket rather than Cloud Storage or BigQuery.** It is the simplest option to query with Log Analytics, and you can add a BigQuery-linked dataset later.
- **Data Access audit logs are not included** in the sink filter, because they can be very large. Turn them on per service once you know which ones you need.
- **`for_each` everywhere** so you can add or remove a folder or policy without renumbering anything in state.

## Roadmap

- [ ] Shared VPC host projects per environment
- [ ] VPC Service Controls perimeter for the logging project
- [ ] Budget alerts per folder
- [ ] Workload Identity Federation for CI instead of service account keys

## License

Apache 2.0
