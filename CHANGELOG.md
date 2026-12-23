# Changelog

## Unreleased

### Added

- Optional Shared VPC: no default route, default-deny egress policy, private DNS for Google APIs, flow logs and DNS query logs
- Optional security alerts: 13 alerts on the central audit bucket, including CIS 2.5 to 2.12
- Optional workload projects with labels, budgets, Shared VPC attachment and perimeter membership
- Optional GitHub pipeline with Workload Identity Federation, separate plan and apply identities, and an encrypted state bucket
- `vpc_sc_trusted_identities`, and a warning when the perimeter is enforced with nobody trusted
- 40 unit tests, and a script that checks the tests catch weakened controls
- Example deploy workflow with drift detection

### Fixed

- An enforced perimeter would have blocked the organization's log sink, so audit logs would have stopped arriving. The sink's writer identity now has an ingress rule. Dry-run deployments weren't affected.

### Changed

- The Google provider moved from version 7 to 8. None of the resources used here are in the [version 8 breaking changes](https://registry.terraform.io/providers/hashicorp/google/latest/docs/guides/version_8_upgrade). Run `terraform init -upgrade` once
- `checkov` findings now fail the build
- GitHub Actions are pinned to commit SHAs

## 2026-12-22

First version deployed to real Google Cloud: environment folders, 20 organization policies, central audit logging with a customer-managed key, and a VPC Service Controls perimeter in dry-run.
