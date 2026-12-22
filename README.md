# GCP Landing Zone for Regulated Industries (Terraform)

[![terraform-ci](https://github.com/kanjanivikram/gcp-landing-zone-terraform/actions/workflows/terraform-ci.yml/badge.svg)](https://github.com/kanjanivikram/gcp-landing-zone-terraform/actions/workflows/terraform-ci.yml)

A secure-by-default Google Cloud organization foundation for teams in banking, insurance, healthcare and other regulated sectors, including those running AI workloads on Vertex AI. It sets up environment folders, encryption with customer-managed keys, complete audit logging, a data-exfiltration perimeter and around twenty organization policy guardrails.

It follows the ideas of Google Cloud's enterprise foundations blueprint and Secure Cloud Foundations, kept small enough to read in one sitting.

## Architecture

![Landing zone architecture: organization controls, four environment folders, a VPC Service Controls perimeter and a central CMEK-encrypted audit log bucket](docs/images/landing-zone-architecture.svg)

1. The platform team applies this module with Terraform at the organization level.
2. Organization policies, IAM and audit configuration are inherited by every folder and project.
3. An organization-level sink collects audit logs from every project, including projects created later.
4. Logs land in one bucket with 400-day retention and an optional permanent lock. Log Analytics queries them with SQL.
5. Cloud KMS encrypts the bucket with an HSM key that rotates every 90 days.
6. Essential Contacts sends security, technical, legal and suspension notices to the security team.
7. A caller outside the perimeter tries to reach a restricted API. Dry-run mode logs the attempt; enforced mode blocks it, even with valid credentials.

Dashed boxes are your own workload projects. The module doesn't create them: list their project numbers in `vpc_sc_project_numbers` to bring them inside the perimeter.

## What it creates

| Area | What you get |
|---|---|
| Hierarchy | One folder per environment, with optional Folder Admin for a Google group |
| Encryption | A Cloud KMS key ring with an HSM-backed key (FIPS 140-2 Level 3) on 90-day rotation that encrypts the central audit logs |
| Audit logging | An org-level sink that sends Admin Activity, System Event, Policy Denied, Access Transparency and **Data Access** logs from every project to one CMEK-encrypted bucket, queryable with Log Analytics, with optional bucket lock for tamper-proof retention |
| Exfiltration control | A **VPC Service Controls** perimeter around Vertex AI, BigQuery, Cloud Storage, Cloud SQL, GKE, Secret Manager, Sensitive Data Protection, KMS and Logging. It starts in dry-run so you can review violations before enforcing |
| Guardrails | Org policies that block service account keys, external VM IPs, default networks, public Cloud SQL and public buckets, and that require OS Login, Shielded VMs, approved locations and (optionally) CMEK and domain-restricted sharing |
| AI guardrails | Vertex AI kept inside the perimeter; Vertex AI Workbench notebooks blocked from public IPs, root access, terminals and file downloads, and forced to auto-upgrade |
| Incident readiness | Essential Contacts so security, legal and suspension notices reach the right group |

## Why this matters for AI in regulated industries

- **Prompts and outputs are data.** Data Access audit logs on Vertex AI record who called which model, which supports record-keeping duties such as Article 12 of the EU AI Act.
- **Models must not leak data.** The VPC-SC perimeter stops data in BigQuery or Cloud Storage from being copied to a project outside your organization, even by someone holding valid credentials.
- **Keys stay with you.** With `cmek_required_services`, Vertex AI, BigQuery and Cloud Storage refuse to create resources unless they use your key.
- **Data stays in region.** `gcp.resourceLocations` keeps training data, embeddings and endpoints in approved regions.

See [`docs/compliance-mapping.md`](docs/compliance-mapping.md) for how each control maps to PCI DSS v4.0, HIPAA, SOC 2, NIST SP 800-53, the NIST AI RMF, ISO/IEC 42001 and the EU AI Act.

## Prerequisites

- A Google Cloud organization and billing account
- Terraform 1.9 or later
- At the organization level, the identity running Terraform needs: Folder Creator, Project Creator, Organization Policy Administrator, Logging Admin, Security Admin (for audit config), Access Context Manager Admin, Essential Contacts Admin, and Billing Account User on the billing account

## Usage

```hcl
module "landing_zone" {
  source = "github.com/kanjanivikram/gcp-landing-zone-terraform"

  org_id          = "123456789012"
  billing_account = "000000-000000-000000"
  project_prefix  = "acme"

  allowed_customer_ids   = ["C0abc1234"]
  security_contact_email = "gcp-security@acme.example"
  vpc_sc_project_numbers = ["111111111111"] # e.g. your GKE / Vertex AI project
  cmek_required_services = [
    "aiplatform.googleapis.com",
    "bigquery.googleapis.com",
    "storage.googleapis.com",
  ]
}
```

A runnable example is in [`examples/basic`](examples/basic).

## Rollout plan for a real organization

1. Apply in a sandbox organization and read the plan carefully.
2. Leave `vpc_sc_dry_run = true` and watch the dry-run violation logs for two to four weeks.
3. Add ingress and egress rules for legitimate flows, then set `vpc_sc_dry_run = false`.
4. Turn on `cmek_required_services` once every workload has keys.
5. In production only, set `lock_audit_log_bucket = true`. This cannot be undone.

> Org policies and VPC Service Controls apply to the whole organization. If your organization already has an Access Context Manager policy, pass its ID in `access_policy_id`.

## Inputs

| Name | Description | Default |
|---|---|---|
| `org_id` | Numeric organization ID | required |
| `billing_account` | Billing account for shared projects | required |
| `project_prefix` | Prefix for shared project IDs | required |
| `environment_folders` | Folders to create; must include `common` | 4 folders |
| `folder_admin_group` | Group granted Folder Admin | `null` |
| `kms_protection_level` / `kms_rotation_period` | Key protection and rotation | `HSM` / 90 days |
| `log_location` | Audit bucket and key ring location | `us` |
| `audit_log_retention_days` | Audit log retention | `400` |
| `lock_audit_log_bucket` | Permanently lock retention | `false` |
| `enable_data_access_logs` | Data Access logs for all services | `true` |
| `enable_vpc_service_controls` | Create the perimeter | `true` |
| `access_policy_id` | Existing access policy to reuse | `null` |
| `vpc_sc_dry_run` | Log-only perimeter | `true` |
| `vpc_sc_project_numbers` | Workload projects inside the perimeter | `[]` |
| `vpc_sc_restricted_services` | APIs protected by the perimeter | 9 services |
| `boolean_org_policies` | Boolean constraints to enforce | 18 constraints |
| `allowed_locations` | `gcp.resourceLocations` values | `["in:us-locations"]` |
| `allowed_customer_ids` | Domain-restricted sharing | `[]` |
| `cmek_required_services` | Services that must use CMEK | `[]` |
| `security_contact_email` | Essential Contacts address | `null` |

## Outputs

`folder_ids`, `logging_project_id`, `audit_log_bucket_id`, `audit_log_kms_key_id`, `audit_sink_writer_identity`, `access_policy_id`, `service_perimeter_name`, `enforced_org_policies`.

## CI

Every push runs `terraform fmt`, `terraform validate` on the module and the example, `tflint`, and a **checkov** security and compliance scan. See [`SECURITY.md`](SECURITY.md).

## Related

- [gke-autopilot-terraform](https://github.com/kanjanivikram/gke-autopilot-terraform): a hardened GKE Autopilot cluster for regulated AI workloads that slots into this perimeter.

## License

Apache 2.0
