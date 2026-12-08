# ============================================================================
# ADOPT MODULE - Outputs
# ============================================================================

output "resolved" {
  description = <<-EOT
    The adoption, available only once it is valid and every name is resolved, so nothing is imported
    (applying it converts the onboarding to terraform_provider) when adoption cannot succeed:
    onboarding_id (null when no onboarding is adopted), and the names of the existing cce, sia, cds and
    secrets_hub resources (service_account_id, pool_id, provider_id, role_id; cds also has identity_username),
    each null when that service is not adopted.
  EOT
  value = {
    onboarding_id = try(var.onboarding.id, null)
    cce           = local.cce
    sia           = local.sia
    cds           = local.cds
    secrets_hub   = local.secrets_hub
  }

  precondition {
    condition     = length(local.adopted_not_enabled) == 0
    error_message = "adopt_existing.services [${join(", ", local.adopted_not_enabled)}] are not enabled on the module. Adopt only enabled services."
  }

  precondition {
    condition     = !contains(var.adopt_services, "cce") || local.adopt_cce
    error_message = "adopt_existing.cce must be set to the existing CCE scan service account email and WIF pool ID when cce is adopted."
  }

  precondition {
    condition     = length(local.unresolved) == 0
    error_message = "Could not resolve the names of the existing resources [${join(", ", local.unresolved)}]: CCE does not store them or they do not follow the module naming convention. Set them in adopt_existing.names (with an onboarding, cds needs service_account_id, pool_id, provider_id, identity_username and role_id)."
  }

  precondition {
    condition     = !local.programmatic || length(local.onboarded_disabled) == 0
    error_message = "Onboarding services [${join(", ", local.onboarded_disabled)}] are not enabled on the module. Enable every onboarded service so adoption does not remove any."
  }

  precondition {
    condition     = !local.programmatic || (contains(var.adopt_services, "cce") && length(local.onboarded_unadopted) == 0)
    error_message = "When adopting an onboarding, adopt_existing.services must include cce and every onboarded service (missing: [${join(", ", concat(contains(var.adopt_services, "cce") ? [] : ["cce"], [for s in local.onboarded_unadopted : s == "dpa" ? "sia" : s]))}]), so the onboarding keeps pointing at its existing resources."
  }
}
