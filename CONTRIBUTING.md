# Contributing

Open an issue first for anything larger than a fix, so we can agree on the approach.

## Before you open a pull request

You need Terraform 1.9 or later, `tflint` and `checkov`. None of the checks need a Google Cloud account.

```bash
terraform fmt -recursive
checkov -d . --framework terraform github_actions --quiet --compact

# For each module you changed, and for terraform/ itself
terraform -chdir=terraform/modules/shared-network init -backend=false
terraform -chdir=terraform/modules/shared-network test
```

`pre-commit install` runs the format check and the scan on every commit.

## Rules

- A new security control needs a test that fails when the control is weakened. Add the matching line to `scripts/sabotage-tests.sh`.
- A `checkov:skip` comment needs a reason that a reviewer can check.
- New layers are off by default.
- If you add a variable, update the inputs table in the README.
- Say in the pull request whether you deployed the change to a test folder.
