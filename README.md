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
| Audit logging | A sink at the organization (or test folder) that sends Admin Activity, System Event, Policy Denied, Access Transparency and **Data Access** logs from every project to one CMEK-encrypted bucket, queryable with Log Analytics, with optional bucket lock for tamper-proof retention |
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

## What's in this repo

| Folder | What it holds |
|---|---|
| `terraform/` | All the Terraform. The files at this level wire the modules into one landing zone |
| `terraform/modules/folders` | Environment folders and an optional Folder Admin group |
| `terraform/modules/central-logging` | Logging project, HSM key, encrypted audit bucket, log sink, Data Access logs |
| `terraform/modules/org-policies` | Organization policy guardrails |
| `terraform/modules/vpc-service-controls` | Access policy and service perimeter |
| `terraform/environments/sandbox` | **What you deploy.** A full landing zone inside one test folder |
| `docs/` | Diagram and compliance mapping |

## Deploy it

Start in a test folder. Everything then applies to that folder only, so the rest of your organization stays as it is.

You need a Google Cloud organization, a billing account, the `gcloud` CLI and Terraform 1.9 or later. [Cloud Shell](https://shell.cloud.google.com) works too, but [install Terraform](https://developer.hashicorp.com/terraform/install) there first.

**1. Check your roles**

| Where | Roles |
|---|---|
| Organization | Folder Admin, Project Creator, Organization Policy Administrator, Access Context Manager Admin |
| Test folder (or the organization, for a full rollout) | Logging Config Writer, Security Admin, Essential Contacts Admin |
| Billing account | Billing Account User |

Organization Administrator can set the IAM policies that Security Admin covers, but it doesn't include the logging or Access Context Manager roles.

**2. Get the code, sign in and turn on the APIs**

```bash
git clone https://github.com/kanjanivikram/gcp-landing-zone-terraform
cd gcp-landing-zone-terraform/terraform/environments/sandbox
gcloud auth application-default login   # skip this in Cloud Shell

QUOTA_PROJECT=YOUR_EXISTING_PROJECT_ID
gcloud services enable accesscontextmanager.googleapis.com cloudbilling.googleapis.com \
  cloudkms.googleapis.com cloudresourcemanager.googleapis.com essentialcontacts.googleapis.com \
  iam.googleapis.com logging.googleapis.com orgpolicy.googleapis.com serviceusage.googleapis.com \
  --project "$QUOTA_PROJECT"
```

**3. Create the test folder and write your settings**

```bash
ORG_ID=123456789012
gcloud resource-manager folders create --display-name=landing-zone-test --organization=$ORG_ID

cp terraform.tfvars.example terraform.tfvars   # then fill in your IDs
```

Pick any `project_prefix` except `demo`. Google Cloud rejects project IDs that start with `demo-`.

**4. Deploy**

```bash
terraform init
terraform plan
terraform apply
```

This takes about 10 minutes. Most of it is waiting on purpose: a new project's Cloud KMS API and logging service account aren't ready right away.

**5. Test it**

```bash
LOGGING_PROJECT=$(terraform output -raw logging_project_id)

# Must fail with "violates constraint constraints/gcp.resourceLocations"
gcloud storage buckets create gs://$LOGGING_PROJECT-eu --location=europe-west1 --project=$LOGGING_PROJECT

# Must list audit logs from the whole folder. The first ones take about 5 minutes
gcloud logging read 'logName:"cloudaudit"' --project=$LOGGING_PROJECT \
  --bucket=org-audit-logs --location=us --view=_AllLogs --limit=5

# Must say "No changes"
terraform plan
```

**6. Delete everything**

```bash
terraform destroy
gcloud resource-manager folders delete FOLDER_ID
```

Google Cloud keeps the deleted logging project for 30 days before it erases it. Each deployment gets a new project ID, so you can deploy again right away.

### Roll it out to the whole organization

First list the policies you already have, because Terraform can't create a policy that exists:

```bash
gcloud org-policies list --organization=$ORG_ID
```

New Google Cloud organizations usually start with a few of these set. Either leave those out of `boolean_org_policies`, or bring them under Terraform with `terraform import`. If you import them, `terraform destroy` deletes them too.

Then make the environment:

```bash
cp -r terraform/environments/sandbox terraform/environments/organization
```

- remove `parent_folder_id` from `main.tf`, `variables.tf` and `terraform.tfvars`
- set `deletion_protection = true`
- rename `backend.tf.example` to `backend.tf` and point it at your state bucket

### Use it from your own Terraform

```hcl
module "landing_zone" {
  source = "github.com/kanjanivikram/gcp-landing-zone-terraform//terraform"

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

You can also call one module on its own, for example `//terraform/modules/org-policies`.

## Rollout plan for a real organization

1. Apply to a test folder, then read the organization-level plan carefully.
2. Leave `vpc_sc_dry_run = true` and watch the dry-run violation logs for two to four weeks.
3. Add ingress and egress rules for legitimate flows, then set `vpc_sc_dry_run = false`.
4. Turn on `cmek_required_services` once every workload has keys.
5. In production only, set `lock_audit_log_bucket = true`. This cannot be undone.

> Without `parent_folder_id`, org policies and VPC Service Controls apply to the whole organization. If your organization already has an Access Context Manager policy, pass its ID in `access_policy_id`.

## Inputs

| Name | Description | Default |
|---|---|---|
| `org_id` | Numeric organization ID | required |
| `billing_account` | Billing account for shared projects | required |
| `project_prefix` | Prefix for shared project IDs | required |
| `parent_folder_id` | Deploy under this folder instead of the whole organization | `null` |
| `deletion_protection` | Block destroy of the folders and logging project | `true` |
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

Every push runs `terraform fmt`, `terraform validate` on the landing zone, every module and every environment, `tflint`, and a **checkov** security and compliance scan. See [`SECURITY.md`](SECURITY.md).

## Related

- [gke-autopilot-terraform](https://github.com/kanjanivikram/gke-autopilot-terraform): a hardened GKE Autopilot cluster for regulated AI workloads that slots into this perimeter.

## License

Apache 2.0
