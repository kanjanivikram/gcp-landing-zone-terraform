# Control mapping for regulated industries

This module puts in place technical controls that regulated organizations (banking, insurance, healthcare, public sector) are usually asked to show. The table maps each control to the framework areas it **supports**.

> Using this module does not make an organization compliant with any framework. Compliance depends on your processes, your configuration of every workload, and an assessment by a qualified auditor. Use this mapping as a starting point for your own control evidence.

## Infrastructure controls

| Control in this module | Where | PCI DSS v4.0 | HIPAA Security Rule | SOC 2 (TSC) | NIST SP 800-53 r5 |
|---|---|---|---|---|---|
| Customer-managed keys (HSM, 90-day rotation) on the audit log bucket | `central-logging` | Req. 3.6, 3.7 | 164.312(a)(2)(iv) | CC6.1, CC6.7 | SC-12, SC-28 |
| Org-wide Admin Activity, System Event and Policy Denied logs | `central-logging` | Req. 10.2 | 164.312(b) | CC7.2 | AU-2, AU-12 |
| Data Access audit logs on all services | `central-logging` | Req. 10.2.1 | 164.312(b) | CC7.2 | AU-2, AU-3 |
| Central log bucket, 400-day default retention, optional lock | `central-logging` | Req. 10.5.1 | 164.312(b) | CC7.2 | AU-9, AU-11 |
| VPC Service Controls perimeter around data and AI APIs | `vpc-service-controls` | Req. 1.3, 1.4 | 164.312(e)(1) | CC6.6 | SC-7, AC-4 |
| No service account keys, no external VM IPs, OS Login, Shielded VMs | `org-policies` | Req. 2.2, 8.3 | 164.312(d) | CC6.1, CC6.8 | IA-5, CM-7, SC-7 |
| Data residency (`gcp.resourceLocations`) | `org-policies` | — | — | CC6.1 | SA-9(5) |
| Domain-restricted sharing (`iam.allowedPolicyMemberDomains`) | `org-policies` | Req. 7.2 | 164.308(a)(4) | CC6.2, CC6.3 | AC-2, AC-6 |
| No public Cloud SQL or Cloud Storage | `org-policies` | Req. 1.4 | 164.312(e)(1) | CC6.6 | SC-7 |
| CMEK required for chosen services (`gcp.restrictNonCmekServices`) | `org-policies` | Req. 3.5 | 164.312(a)(2)(iv) | CC6.1 | SC-28 |
| Security contacts for incident notices | `terraform/main.tf` | Req. 12.10 | 164.308(a)(6) | CC7.3 | IR-6 |
| Default-deny egress, private Google API access, flow logs (optional) | `shared-network` | Req. 1.2, 1.3, 1.4 | 164.312(e)(1) | CC6.6 | SC-7, SC-7(5) |
| Alerts on changes to owners, logging, firewalls, keys and the perimeter (optional) | `security-alerts` | Req. 10.4, 10.7 | 164.308(a)(1)(ii)(D) | CC7.2, CC7.3 | AU-6, SI-4 |
| Separate read-only and deploy identities, no stored keys (optional) | `github-pipeline` | Req. 6.5, 7.2, 8.6 | 164.308(a)(4) | CC6.1, CC8.1 | AC-5, AC-6, CM-3 |

## CIS Google Cloud Platform Foundation Benchmark v5.0.0

These are the benchmark items this repository sets or helps with. Items about individual VMs, databases and clusters belong to the workloads and aren't listed.

| CIS item | How | Coverage |
|---|---|---|
| 1.11 KMS keys rotate within 90 days | `central-logging`, `github-pipeline` | Keys created here |
| 1.17 Essential Contacts is set for the organization | `security_contact_email` | Full, once set |
| 2.1 Cloud Audit Logging covers all services and users | `central-logging` | Full |
| 2.3 Log sinks exist for all log entries | `central-logging` | Audit logs only. Application logs stay in their projects |
| 2.5 to 2.12 Alerts for ownership, audit config, custom roles, firewalls, routes, networks, bucket IAM and Cloud SQL | `security-alerts` | Full, once the layer is on |
| 2.13 Cloud DNS logging is on for all VPC networks | `shared-network` | The Shared VPC |
| 3.1 The default network doesn't exist | `org-policies` | New projects. Delete it from existing ones yourself |
| 3.6, 3.7 SSH and RDP are restricted from the internet | `shared-network`, `org-policies` | The Shared VPC opens them only to Identity-Aware Proxy, and VMs can't have external IPs |
| 3.8 VPC Service Controls protects the services | `vpc-service-controls` | Full, once enforced |
| 3.10 VPC Flow Logs are on for every subnet | `shared-network` | The Shared VPC |

## AI governance controls

AI systems in regulated industries handle prompts, training data and model outputs that can contain personal or financial data. These controls support the record-keeping, data-protection and security expectations in AI frameworks.

| Control in this module | Where | NIST AI RMF 1.0 function | ISO/IEC 42001 Annex A | EU AI Act (high-risk systems) |
|---|---|---|---|---|
| Vertex AI (`aiplatform.googleapis.com`) inside the VPC-SC perimeter | `vpc-service-controls` | MANAGE | A.7 (data for AI systems) | Art. 15 (cybersecurity) |
| Data Access audit logs capture who called which model and dataset | `central-logging` | GOVERN, MEASURE | A.6 (AI system life cycle: event logs) | Art. 12 (record-keeping) |
| Data residency keeps prompts, embeddings and models in approved regions | `org-policies` | MAP | A.7 | Art. 10 (data governance) |
| Workbench notebooks: no public IP, no root, no terminal or file download | `org-policies` | MANAGE | A.6 | Art. 15 |
| CMEK option for Vertex AI datasets, models and endpoints | `org-policies` | MANAGE | A.7 | Art. 15 |

## Controls you still need

These sit outside a landing zone and belong in your workload, process or tooling layer:

- **Security Command Center** (Premium or Enterprise) for threat detection and posture findings
- **Sensitive Data Protection** (DLP) scans on training data and prompt logs
- **Model Armor** to screen prompts and responses for prompt injection, jailbreaks and sensitive data
- **Access reviews** and break-glass procedures for privileged roles
- **Incident response runbooks** and tabletop exercises
- **Model risk management**: model inventory, validation and monitoring for drift and bias
