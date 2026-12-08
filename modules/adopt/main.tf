# ============================================================================
# ADOPT MODULE - Resolves the names of existing resources being adopted
# No resources: validates the adoption and resolves the names the service
# modules reuse for the adopted services. Each name comes from, in order:
#   1. adopt_existing.names (set by the user)
#   2. the name CCE stored for the onboarding
#   3. the module naming convention, from the resource suffix
# ============================================================================

terraform {
  required_version = ">= 1.8.5"
}

locals {
  stored_dpa = try(var.onboarding.parameters.dpa, {})
  stored_sh  = try(var.onboarding.parameters.secrets_hub, {})

  # CCE service names (dpa, cds, sca, secrets_hub) of the adopted module services
  adopted_service_names = [for s in var.adopt_services : s == "sia" ? "dpa" : s if s != "cce"]
  module_services       = concat(["cce"], [for s in var.enabled_services : s == "dpa" ? "sia" : s])

  # CCE: the scan service account and WIF pool come from adopt_existing.cce
  adopt_cce      = contains(var.adopt_services, "cce") && var.cce != null
  cce_sa_id      = try(split("@", var.cce.target_service_account_email)[0], null)
  cce_short_id   = try(regex("^cce-scan-sa-([0-9a-f]{8})$", local.cce_sa_id)[0], null)
  cce_wif_suffix = try(regex("^cce-wif-pool-([0-9a-f]+)$", var.cce.workload_identity_pool_id)[0], null)

  cce = local.adopt_cce ? {
    service_account_id = local.cce_sa_id
    pool_id            = var.cce.workload_identity_pool_id
    provider_id = try(coalesce(
      var.names.cce.provider_id,
      local.cce_wif_suffix != null ? "cce-wif-provider-${local.cce_wif_suffix}" : null,
    ), null)
    role_id = try(coalesce(
      var.names.cce.role_id,
      local.cce_short_id != null ? "org_resource_viewer_${local.cce_short_id}" : null,
    ), null)
  } : null

  sia_stored_sa = try(local.stored_dpa.serviceAccountId, null)
  sia_suffix = try(coalesce(
    var.overrides.sia_suffix,
    try(regex("^idira-sia-sa-([0-9a-f]+)$", local.sia_stored_sa)[0], null),
  ), null)

  sia = contains(var.adopt_services, "sia") ? {
    service_account_id = try(coalesce(
      var.names.sia.service_account_id,
      local.sia_stored_sa,
      local.sia_suffix != null ? "idira-sia-sa-${local.sia_suffix}" : null,
    ), null)
    pool_id = try(coalesce(
      var.names.sia.pool_id,
      try(local.stored_dpa.poolId, null),
      local.sia_suffix != null ? "idira-sia-wip-${local.sia_suffix}" : null,
    ), null)
    provider_id = try(coalesce(
      var.names.sia.provider_id,
      try(local.stored_dpa.providerId, null),
      "idira-sia-provider",
    ), null)
    role_id = try(coalesce(
      var.names.sia.role_id,
      local.sia_suffix != null ? "idira_sia_role_${local.sia_suffix}" : null,
    ), null)
  } : null

  # CDS names are never read from CCE or derived from a naming convention (manual, Infra Manager and
  # Terraform onboardings all name them differently): the customer supplies the ones to import.
  cds = contains(var.adopt_services, "cds") ? {
    service_account_id = var.names.cds.service_account_id
    pool_id            = var.names.cds.pool_id
    provider_id        = var.names.cds.provider_id
    identity_username  = var.names.cds.identity_username
    role_id            = var.names.cds.role_id
  } : null

  # Secrets Hub: CCE stores the service account email, pool and provider; the role ID
  # follows the service account suffix (secretshub-sa-<hex> -> secretshub_gsm_access_<hex>)
  sh_stored_sa = try(split("@", local.stored_sh.serviceAccountEmail)[0], null)
  sh_named_sa  = try(coalesce(var.names.secrets_hub.service_account_id, local.sh_stored_sa), null)
  sh_suffix = try(coalesce(
    var.overrides.secrets_hub_suffix,
    try(regex("^secretshub-sa-([0-9a-f]+)$", local.sh_named_sa)[0], null),
  ), null)

  secrets_hub = contains(var.adopt_services, "secrets_hub") ? {
    service_account_id = try(coalesce(
      local.sh_named_sa,
      local.sh_suffix != null ? "secretshub-sa-${local.sh_suffix}" : null,
    ), null)
    pool_id = try(coalesce(
      var.names.secrets_hub.pool_id,
      try(local.stored_sh.workloadIdentityPoolId, null),
      local.sh_suffix != null ? "secretshub-wip-${local.sh_suffix}" : null,
    ), null)
    provider_id = try(coalesce(
      var.names.secrets_hub.provider_id,
      try(local.stored_sh.workloadIdentityProviderId, null),
      # Keep in sync with the provider_id default in modules/secrets_hub/main.tf
      "secretshub-aws-provider",
    ), null)
    role_id = try(coalesce(
      var.names.secrets_hub.role_id,
      local.sh_suffix != null ? "secretshub_gsm_access_${local.sh_suffix}" : null,
    ), null)
  } : null

  unresolved = concat(
    local.cce == null ? [] : [for name, value in local.cce : "cce.${name}" if value == null],
    local.sia == null ? [] : [for name, value in local.sia : "sia.${name}" if value == null],
    # CDS: with an onboarding the customer supplies every resource, including the ones CCE does not manage;
    # without one every name is optional (partial import: what is not supplied is created under the regular name)
    local.cds == null || var.onboarding == null ? [] : [for name, value in local.cds : "cds.${name}" if value == null],
    local.secrets_hub == null ? [] : [for name, value in local.secrets_hub : "secrets_hub.${name}" if value == null],
  )

  # Checks that only apply before the onboarding is imported (a programmatic onboarding)
  programmatic        = try(var.onboarding.onboarding_type, null) == "programmatic"
  onboarded           = try(var.onboarding.service_names, [])
  onboarded_disabled  = [for s in local.onboarded : s if !contains(var.enabled_services, s)]
  onboarded_unadopted = [for s in local.onboarded : s if !contains(local.adopted_service_names, s)]
  adopted_not_enabled = [for s in var.adopt_services : s if !contains(local.module_services, s)]
}
