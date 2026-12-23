#!/usr/bin/env bash
# Do the tests notice when a control gets weaker? This breaks one control at a
# time, runs that module's tests, and fails if they still pass.
# Run "terraform init -backend=false" in terraform/ and each module first.
set -euo pipefail
cd "$(dirname "$0")/.."

backup="$(mktemp)"
target=""
restore() { if [[ -n "$target" ]]; then cp "$backup" "$target"; target=""; fi; }
trap restore EXIT

missed=0
sabotage() {
  local what="$1" dir="$2" edit="$3" output

  target="$dir/main.tf"
  cp "$target" "$backup"
  perl -0pi -e "$edit" "$target"
  if cmp -s "$target" "$backup"; then
    echo "BROKEN  $what: the edit no longer matches the code"
    missed=1
  else
    output="$(terraform -chdir="$dir" test -no-color 2>&1 || true)"
    if grep -q "Test assertion failed" <<< "$output"; then
      echo "CAUGHT  $what"
    else
      echo "MISSED  $what"
      tail -n 20 <<< "$output"
      missed=1
    fi
  fi
  restore
}

m=terraform/modules
sabotage "guardrails exist but aren't enforced"      $m/org-policies         's/enforce = "TRUE"/enforce = "FALSE"/'
sabotage "VMs can get external IPs"                  $m/org-policies         's/deny_all = "TRUE"/allow_all = "TRUE"/'
sabotage "log sink skips child projects"             $m/central-logging      's/include_children = true/include_children = false/g'
sabotage "audit key never rotates on time"           $m/central-logging      's/rotation_period\s*= \S+/rotation_period = "31536000s"/'
sabotage "enforced perimeter blocks the audit logs"  $m/vpc-service-controls 's/service    = "logging.googleapis.com"/service    = "storage.googleapis.com"/'
sabotage "dry-run perimeter blocks for real"         $m/vpc-service-controls 's/for_each = var.dry_run \? \[\] : \[1\]/for_each = [1]/'
sabotage "enforcing drops the dry-run rules"         $m/vpc-service-controls 's/use_explicit_dry_run_spec = true/use_explicit_dry_run_spec = var.dry_run/'
sabotage "default internet route is kept"            $m/shared-network       's/(delete_default_routes_on_create\s*)= true/$1= false/'
sabotage "all egress is allowed"                     $m/shared-network       's/action          = "deny"/action          = "allow"/'
sabotage "Google APIs bypass the perimeter"          $m/shared-network       's/199\.36\.153\.4\/30/199.36.153.8\/30/'
sabotage "SSH is open to the internet"               $m/shared-network       's/35\.235\.240\.0\/20/0.0.0.0\/0/'
sabotage "alerts only watch the logging project"     $m/security-alerts      's/  bucket_name = var.bucket_id\n//'
sabotage "firewall alert disappears"                 $m/security-alerts      's/CIS 2\.8/none/'
sabotage "any branch can apply"                      $m/github-pipeline      's/ && assertion\.ref == [^&]+&&/ &&/'
sabotage "any repository can sign in"                $m/github-pipeline      's/assertion\.repository_id == [^&]+&& //'
sabotage "pull requests share the apply attribute"   $m/github-pipeline      's/"attribute\.\$\{each\.key\}_repository"/"attribute.repository"/'
sabotage "pull requests can write state"             $m/github-pipeline      's/storage\.objectViewer/storage.objectAdmin/'
sabotage "state bucket keeps no history"             $m/github-pipeline      's/versioning \{\n    enabled = true/versioning {\n    enabled = false/'
sabotage "workload gets a default network"           $m/workload-project     's/(auto_create_network\s*)= false/$1= true/'
sabotage "workload is left out of the perimeter"     terraform               's/ if var\.workload_projects\[name\]\.inside_perimeter\]/ if false]/'

if [[ $missed -ne 0 ]]; then
  echo "At least one weakened control went unnoticed."
  exit 1
fi
echo "Every weakened control was caught."
