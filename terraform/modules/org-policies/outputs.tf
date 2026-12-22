output "constraints" {
  description = "Constraints set by this module."
  value = sort(concat(
    tolist(var.boolean_constraints),
    ["compute.vmExternalIpAccess"],
    length(var.allowed_locations) > 0 ? ["gcp.resourceLocations"] : [],
    length(var.allowed_customer_ids) > 0 ? ["iam.allowedPolicyMemberDomains"] : [],
    length(var.cmek_required_services) > 0 ? ["gcp.restrictNonCmekServices"] : [],
  ))
}
