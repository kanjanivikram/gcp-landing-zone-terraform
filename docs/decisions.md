# Design decisions

Why the landing zone is built this way, and what each choice costs.

## 1. One central log bucket, no BigQuery export

Audit logs go to a single Cloud Logging bucket with Log Analytics turned on. Security teams query it with SQL, and the alerts read it too. A BigQuery export would mean a second copy to encrypt, lock and pay for.

The cost: anyone who wants to join audit logs with other BigQuery data has to add a linked dataset.

## 2. The perimeter starts in dry-run and names who gets in

A new perimeter almost always blocks something nobody thought of, so it logs violations first.

Two callers are never optional. An aggregated sink writes to the logging project from outside the perimeter, and [Google requires an ingress rule for its writer identity](https://docs.cloud.google.com/logging/docs/export/aggregated_sinks). Without the rule, enforcing the perimeter stops the audit trail. Terraform also runs from outside. Both get their own ingress rule, limited to named identities.

Enforcing adds the blocking rules and keeps the dry-run ones next to them, with the same content. Swapping one for the other doesn't work: the Terraform provider empties the dry-run block instead of removing it, and Google's API refuses that. Keeping both also gives you a place to try the next change before it blocks anything.

The cost: a trusted identity can reach every API in the perimeter. IAM still decides what it can do there, so keep the list short.

## 3. Deny egress in a firewall policy

VPC firewall rules can be overridden by a rule with a lower priority number, and many teams can add them. A network firewall policy evaluated before the VPC rules can't be bypassed that way. Traffic between private ranges is passed on to the VPC rules, so teams still control their own services.

There is no Cloud NAT. Workloads get container images through Artifact Registry on the restricted VIP.

The cost: anything that needs the public internet, such as a third-party API, needs a deliberate exception. Secure Web Proxy is the usual answer.

## 4. Two pipeline identities, tied to numeric IDs

Pull requests use an identity that can only read. Applies use another one, and Google accepts it only for the `main` branch inside a protected GitHub environment. Each identity has its own provider and its own mapped attribute, so a pull request token can never match the apply binding.

Trust is tied to GitHub's numeric repository and owner IDs. A deleted account name can be registered again by someone else; an ID can't.

The cost: two providers and two service accounts to look after.

## 5. Unit tests with mocked providers

Deploying a landing zone takes an organization, about 10 minutes and some money. Mocked tests run in under a minute on every pull request, so a weakened control is caught before review.

Mocks don't prove that Google Cloud accepts the configuration. New layers still need one real deployment to a test folder, and the README says which ones have had it.

## 6. New layers are off by default

Someone who already uses this module can take the next version without getting a new network or a new project. The core landing zone stays small enough to read in one sitting.
