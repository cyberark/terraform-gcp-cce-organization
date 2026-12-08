# ============================================================================
# ADOPT MODULE - Variables
# ============================================================================

variable "onboarding" {
  description = "The existing CCE onboarding, as read from the idsec_cce_gcp_organization data source, or null when no onboarding is adopted."
  type = object({
    id              = string
    onboarding_type = string
    service_names   = list(string)
    parameters      = any
  })
  default = null

  validation {
    condition     = var.onboarding == null || contains(["programmatic", "terraform_provider"], try(var.onboarding.onboarding_type, ""))
    error_message = "Only programmatic onboardings can be adopted; onboarding ${try(var.onboarding.id, "")} has onboarding_type \"${try(var.onboarding.onboarding_type, "")}\"."
  }
}

variable "enabled_services" {
  description = "CCE service names enabled on the calling module (dpa, cds, sca, secrets_hub)."
  type        = list(string)
}

variable "adopt_services" {
  description = "Module services whose existing GCP resources are adopted (cce, sia, cds, sca, secrets_hub)."
  type        = list(string)
}

variable "cce" {
  description = "CCE scan service account email and WIF pool ID, required when cce is adopted."
  type = object({
    target_service_account_email = string
    workload_identity_pool_id    = string
  })
  default = null
}

variable "overrides" {
  description = "Per-service hex suffix that replaces the one parsed from the onboarding parameters, for SIA names that follow the naming convention. CDS names are never derived: supply them in names.cds."
  type = object({
    sia_suffix         = optional(string)
    secrets_hub_suffix = optional(string)
  })
  default = {}
}

variable "names" {
  description = "Exact names of existing resources, for names CCE does not store that do not follow the naming convention. Take precedence over every other source. CDS has no other source: with an onboarding service_account_id, pool_id, provider_id, identity_username and role_id are all required; without one every name is optional and a name that is not supplied is created."
  type = object({
    cce = optional(object({
      provider_id = optional(string)
      role_id     = optional(string)
    }), {})
    sia = optional(object({
      service_account_id = optional(string)
      pool_id            = optional(string)
      provider_id        = optional(string)
      role_id            = optional(string)
    }), {})
    cds = optional(object({
      service_account_id = optional(string)
      pool_id            = optional(string)
      provider_id        = optional(string)
      identity_username  = optional(string)
      role_id            = optional(string)
    }), {})
    secrets_hub = optional(object({
      service_account_id = optional(string)
      pool_id            = optional(string)
      provider_id        = optional(string)
      role_id            = optional(string)
    }), {})
  })
  default = {}
}
