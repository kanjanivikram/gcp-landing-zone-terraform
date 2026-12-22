# Security policy

## Reporting a vulnerability

Please do not open a public issue for security problems. Use GitHub's **Report a vulnerability** button on the Security tab of this repository to send a private advisory. You'll get a reply within 5 working days.

## Supported versions

Only the latest commit on `main` gets fixes.

## How this repository is checked

| Check | Tool | When |
|---|---|---|
| Formatting | `terraform fmt` | Every push and pull request |
| Schema validation | `terraform validate` (landing zone, modules and environments) | Every push and pull request |
| Lint | `tflint` | Every push and pull request |
| IaC security and compliance scan | `checkov` | Every push and pull request |

## Safe use

- Apply to a sandbox organization first. Org policies and VPC Service Controls affect every project.
- Keep `vpc_sc_dry_run = true` until you've reviewed the dry-run violation logs.
- `lock_audit_log_bucket = true` is permanent. Turn it on only in production.
- Never commit `terraform.tfvars` or state files. `.gitignore` excludes them.
- Store state in a CMEK-encrypted Cloud Storage backend with versioning and restricted access.
