# Security policy

## Reporting a vulnerability

Please do not open a public issue for security problems. Use GitHub's **Report a vulnerability** button on the Security tab of this repository to send a private advisory. You'll get a reply within 5 working days.

## Supported versions

Only the latest commit on `main` gets fixes.

## How this repository is checked

Every pull request and every push to `main` runs these. Any failure turns the build red.

| Check | Tool |
|---|---|
| Formatting | `terraform fmt` |
| Schema validation of the landing zone, modules and environments | `terraform validate` |
| Lint, with the Google Cloud rules | `tflint` |
| 40 unit tests with mocked providers | `terraform test` |
| Do the tests catch a weakened control? | `scripts/sabotage-tests.sh` |
| Infrastructure and workflow security scan | `checkov`, with results in the Security tab |

GitHub Actions are pinned to full commit SHAs and run with a read-only token. Only the scan job may write, and only to the Security tab. Dependabot proposes version updates every month.

## Safe use

- Apply to a sandbox organization first. Org policies and VPC Service Controls affect every project.
- Keep `vpc_sc_dry_run = true` until you've reviewed the dry-run violation logs.
- `lock_audit_log_bucket = true` is permanent. Turn it on only in production.
- Before you set `vpc_sc_dry_run = false`, add whoever runs Terraform to `vpc_sc_trusted_identities`.
- Run the deploy pipeline from a private repository. Plan output shows folder names, project IDs and email addresses.
- The pipeline's apply identity can change IAM, policies and the perimeter. Protect `main` and the `production` environment as you would protect an organization admin.
- Never commit `terraform.tfvars` or state files. `.gitignore` excludes them.
- Store state in a CMEK-encrypted Cloud Storage backend with versioning and restricted access.
