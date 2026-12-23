# Deploy from GitHub without keys

`deploy.yml` plans on every pull request, applies when you merge to `main`, and checks for drift every weekday. It signs in with Workload Identity Federation, so GitHub holds no Google Cloud key.

This workflow hasn't been run against real Google Cloud yet. Try it on a test folder first.

Use a private repository. Plan output shows folder names, project IDs and email addresses.

## Set it up

You run the first deployment from your own machine, because the pipeline can't create the identity it signs in with.

**1. Turn on the layer.** Get your repository's numeric IDs and add them to `terraform.tfvars`:

```bash
gh api repos/OWNER/REPO --jq '.id, .owner.id'
```

```hcl
github_pipeline = {
  repository_id = "123456789"
  owner_id      = "987654321"
}
```

**2. Apply once and read the outputs.**

```bash
terraform apply
terraform output github_pipeline
```

**3. Move the state to the new bucket.** Rename `backend.tf.example` to `backend.tf`, set `bucket` to the `state_bucket` output, then run `terraform init -migrate-state`.

**4. Add these repository variables** in GitHub under Settings > Secrets and variables > Actions > Variables:

| Variable | Value |
|---|---|
| `PLAN_PROVIDER`, `APPLY_PROVIDER` | `workload_identity_providers` output |
| `PLAN_SERVICE_ACCOUNT`, `APPLY_SERVICE_ACCOUNT` | `service_accounts` output |
| `LANDING_ZONE_TFVARS` | The contents of `terraform.tfvars`, with `quota_project` set to the `project_id` output |

**5. Create the `production` environment** under Settings > Environments. Limit it to the `main` branch and add required reviewers. If your GitHub plan has no required reviewers for private repositories, require pull request reviews on `main` instead.

**6. Add the workflow.** Copy `deploy.yml` to `.github/workflows/`, set `TF_DIR` to your environment folder, and open a pull request. The plan shows up in the job summary.

## Who can do what

| | Pull request, drift check | Merge to `main` |
|---|---|---|
| Identity | `terraform-plan` | `terraform-apply` |
| Google Cloud roles | Viewer and reader roles only | Admin roles for the services the landing zone manages, no Owner or Editor |
| State bucket | Read | Read and write |
| Accepted from | This repository | This repository, `main` branch, `production` environment |
