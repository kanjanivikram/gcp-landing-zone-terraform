# GCP Landing Zone for Regulated Industries (Terraform)

[![terraform-ci](https://github.com/kanjanivikram/gcp-landing-zone-terraform/actions/workflows/terraform-ci.yml/badge.svg)](https://github.com/kanjanivikram/gcp-landing-zone-terraform/actions/workflows/terraform-ci.yml)

A secure-by-default Google Cloud organization foundation for teams in banking, insurance, healthcare and other regulated sectors, including those running AI workloads on Vertex AI. It sets up environment folders, encryption with customer-managed keys, complete audit logging, a data-exfiltration perimeter and 20 organization policy guardrails. Four more layers are ready to switch on: a Shared VPC with no route to the internet, security alerts, workload projects with budgets, and a GitHub pipeline that deploys without stored keys.

It follows the ideas of Google Cloud's enterprise foundations blueprint and Secure Cloud Foundations, kept small enough to read in one sitting.

## Architecture

![Landing zone architecture: organization controls, four environment folders, a VPC Service Controls perimeter, a central CMEK-encrypted audit log bucket, and optional network, alerting and pipeline layers](docs/images/landing-zone-architecture.svg)

1. The platform team applies this module with Terraform at the organization level.
2. Organization policies, IAM and audit configuration are inherited by every folder and project.
3. An organization-level sink collects audit logs from every project, including projects created later.
4. Logs land in one bucket with 400-day retention and an optional permanent lock. Log Analytics queries them with SQL.
5. Cloud KMS encrypts the bucket with an HSM key that rotates every 90 days.
6. Essential Contacts sends security, technical, legal and suspension notices to the security team.
7. A caller outside the perimeter tries to reach a restricted API. Dry-run mode logs the attempt; enforced mode blocks it, even with valid credentials.

8. Optional: 13 alerts read the central bucket and email the security team when someone changes owners, logging, firewalls, keys, guardrails or the perimeter.
9. Optional: a Shared VPC gives workloads private addresses and one way out, to Google APIs through the restricted VIP.
10. Optional: GitHub Actions plans on pull requests and applies from `main`. It signs in with Workload Identity Federation, so there's no key to leak.

Dashed boxes are your own workloads. Create their projects with `workload_projects`, or list existing ones in `vpc_sc_project_numbers` to bring them inside the perimeter.

## What it creates

| Area | What you get |
|---|---|
| Hierarchy | One folder per environment, with optional Folder Admin for a Google group |
| Encryption | A Cloud KMS key ring with an HSM-backed key (FIPS 140-2 Level 3) on 90-day rotation that encrypts the central audit logs |
| Audit logging | A sink at the organization (or test folder) that sends Admin Activity, System Event, Policy Denied, Access Transparency and **Data Access** logs from every project to one CMEK-encrypted bucket, queryable with Log Analytics, with optional bucket lock for tamper-proof retention |
| Exfiltration control | A **VPC Service Controls** perimeter around Vertex AI, BigQuery, Cloud Storage, Cloud SQL, GKE, Artifact Registry, Secret Manager, Sensitive Data Protection, KMS, Logging and Monitoring. It starts in dry-run so you can review violations before enforcing. Once enforced, only the audit log sink and the identities you name get in from outside |
| Guardrails | Org policies that block service account keys, external VM IPs, default networks, public Cloud SQL and public buckets, and that require OS Login, Shielded VMs, approved locations and (optionally) CMEK and domain-restricted sharing |
| AI guardrails | Vertex AI kept inside the perimeter; Vertex AI Workbench notebooks blocked from public IPs, root access, terminals and file downloads, and forced to auto-upgrade |
| Incident readiness | Essential Contacts so security, legal and suspension notices reach the right group |

### Optional layers

All four are off by default. Each one turns on when you set its variable.

| Layer | Variable | What you get |
|---|---|---|
| Shared VPC | `enable_shared_network`, `shared_network_subnets` | A host project whose network has no default route. A firewall policy denies and logs all other egress, and is evaluated before any firewall rule a team adds. Private DNS sends `googleapis.com`, `gcr.io` and `pkg.dev` to `restricted.googleapis.com`. SSH and RDP come in only through Identity-Aware Proxy. Flow logs and DNS query logs are on |
| Security alerts | `security_alert_email` | 13 alerts on the central bucket, so one set covers every project. Eight of them are CIS Google Cloud benchmark controls 2.5 to 2.12. Each email says who made the change, where, and what to do next. Google logs perimeter changes on the organization only, so that one alert stays silent when the landing zone sits in a folder |
| Workload projects | `workload_projects` | Projects in the right folder with labels, a budget that warns at 50%, 90% and 100%, a Shared VPC attachment and a place in the perimeter |
| GitHub pipeline | `github_pipeline` | A CI/CD project with one identity for plan and another for apply, plus an encrypted, versioned state bucket. Only `main`, running in a protected GitHub environment, can apply. See [`examples/github-actions`](examples/github-actions) |

### What has been tested

Everything below ran in a temporary test folder on Google Cloud in December 2026, with Google provider 8, and was destroyed afterwards. Every pull request also runs validation, lint, a security scan and unit tests.

| Part | What happened on real Google Cloud |
|---|---|
| Folders, organization policies, central logging | 167 resources, and a second plan showed no changes. An EU bucket and a service account key were refused. Audit logs arrived in the central bucket |
| VPC Service Controls | Dry-run, enforced, and back. Enforced, an outsider with a valid role could no longer read the logs, and audit logs, Terraform and the pipeline identities kept working |
| Shared VPC, workload projects | Deployed and destroyed |
| GitHub pipeline | The plan identity can plan and can't write state or change IAM. The apply identity changed every project. Signing in from GitHub itself wasn't tested |
| Security alerts | 10 of 13 fired when triggered on purpose, within about 4 minutes. The other three: Cloud SQL wasn't deployed, a service account key was refused before it existed, and perimeter changes can't fire in a folder deployment |
| With the [GKE platform](https://github.com/kanjanivikram/gke-autopilot-terraform) inside | The model server kept running behind the enforced perimeter. Its attempt to copy data to a bucket outside worked in dry-run and was blocked once enforced |

## Why this matters for AI in regulated industries

- **Prompts and outputs are data.** Data Access audit logs on Vertex AI record who called which model, which supports record-keeping duties such as Article 12 of the EU AI Act.
- **Models must not leak data.** The VPC-SC perimeter stops data in BigQuery or Cloud Storage from being copied to a project outside your organization, even by someone holding valid credentials.
- **Keys stay with you.** With `cmek_required_services`, Vertex AI, BigQuery and Cloud Storage refuse to create resources unless they use your key.
- **Data stays in region.** `gcp.resourceLocations` keeps training data, embeddings and endpoints in approved regions.

See [`docs/compliance-mapping.md`](docs/compliance-mapping.md) for how each control maps to the CIS Google Cloud benchmark, PCI DSS v4.0, HIPAA, SOC 2, NIST SP 800-53, the NIST AI RMF, ISO/IEC 42001 and the EU AI Act.

## What's in this repo

| Folder | What it holds |
|---|---|
| `terraform/` | All the Terraform. The files at this level wire the modules into one landing zone |
| `terraform/modules/folders` | Environment folders and an optional Folder Admin group |
| `terraform/modules/central-logging` | Logging project, HSM key, encrypted audit bucket, log sink, Data Access logs |
| `terraform/modules/org-policies` | Organization policy guardrails |
| `terraform/modules/vpc-service-controls` | Access policy and service perimeter |
| `terraform/modules/shared-network` | Optional: Shared VPC, firewall policy, private DNS |
| `terraform/modules/security-alerts` | Optional: log metrics and alert policies |
| `terraform/modules/workload-project` | Optional: one workload project with a budget |
| `terraform/modules/github-pipeline` | Optional: keyless deploy identities and the state bucket |
| `terraform/environments/sandbox` | **What you deploy.** A full landing zone inside one test folder |
| `terraform/tests`, `terraform/modules/*/tests` | Unit tests. They need no cloud account |
| `scripts/sabotage-tests.sh` | Weakens 20 controls one at a time and checks that a test fails each time |
| `examples/github-actions` | A deploy workflow for your own repository |
| `docs/` | Diagram, [design decisions](docs/decisions.md) and [compliance mapping](docs/compliance-mapping.md) |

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

The billing account also needs room for new projects. The core creates one project, the Shared VPC and the GitHub pipeline add one each, and so does every workload project. New billing accounts often allow only 5 linked projects. [Ask for more](https://support.google.com/code/contact/billing_quota_increase) before you turn everything on.

Two optional layers need more roles. The Shared VPC needs Compute Shared VPC Admin on the organization or test folder. The GitHub pipeline needs Security Admin on the organization and Billing Account Administrator, because it grants roles in both places. Budgets need Billing Account Costs Manager.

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

# Only if you turn on the optional layers
gcloud services enable billingbudgets.googleapis.com compute.googleapis.com dns.googleapis.com \
  monitoring.googleapis.com storage.googleapis.com --project "$QUOTA_PROJECT"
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

### If the deploy stops

| Error | What to do |
|---|---|
| `Cloud billing quota exceeded` | The billing account has no room for another project. Unlink one or ask for a higher quota. Terraform has already deleted the half-made project and its ID can't be used again, so ask for a new one: `terraform apply -replace='module.landing_zone.module.central_logging.random_id.suffix'`. Use the module named in the error |
| `dial tcp ... connection refused` or `cannot assign requested address`, in Cloud Shell | Cloud Shell limits how many connections open at once. Run it again with `terraform apply -parallelism=4` |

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
3. Add whoever runs Terraform to `vpc_sc_trusted_identities`, then set `vpc_sc_dry_run = false`. Skip the first part and your next `terraform plan` gets blocked; Terraform warns you if you do. The audit log sink and the GitHub pipeline are let through for you.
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
| `vpc_sc_restricted_services` | APIs protected by the perimeter | 11 services |
| `vpc_sc_accessible_services` | Other APIs that workloads inside the perimeter may call | The 4 that GKE needs |
| `vpc_sc_trusted_identities` | Users, groups and service accounts let in from outside the perimeter | `[]` |
| `boolean_org_policies` | Boolean constraints to enforce | 18 constraints |
| `allowed_locations` | `gcp.resourceLocations` values | `["in:us-locations"]` |
| `allowed_customer_ids` | Domain-restricted sharing | `[]` |
| `cmek_required_services` | Services that must use CMEK | `[]` |
| `security_contact_email` | Essential Contacts address | `null` |
| `enable_shared_network` | Add the Shared VPC | `false` |
| `shared_network_subnets` | Subnets by name: region, CIDR and secondary ranges | `{}` |
| `security_alert_email` | Add the alerts and send them here | `null` |
| `workload_projects` | Projects by name: environment, APIs, budget, labels | `{}` |
| `github_pipeline` | Numeric repository and owner IDs, branch, environment | `null` |

## Outputs

`folder_ids`, `logging_project_id`, `audit_log_bucket_id`, `audit_log_kms_key_id`, `audit_sink_writer_identity`, `access_policy_id`, `service_perimeter_name`, `enforced_org_policies`, `shared_network`, `security_alerts`, `workload_project_ids`, `github_pipeline`.

## How it's checked

Every pull request runs three jobs:

- `terraform fmt`, `terraform validate` on every module and environment, and `tflint` with the Google Cloud rules
- 43 unit tests with `terraform test` and mocked providers. Then `scripts/sabotage-tests.sh` breaks 20 controls one at a time (opens SSH to the internet, lets any branch apply, stops the log sink at the perimeter) and fails if the tests don't notice
- a `checkov` scan. Each exception sits next to its resource as a comment with the reason

Run the tests yourself:

```bash
cd terraform/modules/shared-network
terraform init -backend=false
terraform test
```

GitHub Actions are pinned to commit SHAs, and Dependabot proposes updates every month. See [`SECURITY.md`](SECURITY.md) and [`CONTRIBUTING.md`](CONTRIBUTING.md).

## Related

- [gke-autopilot-terraform](https://github.com/kanjanivikram/gke-autopilot-terraform): a hardened GKE Autopilot cluster for regulated AI workloads that slots into this perimeter.

## License

Apache 2.0
