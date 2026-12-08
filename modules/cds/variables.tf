# ============================================================================
# CLOUD DISCOVERY (CDS) SERVICE MODULE - Variables
# ============================================================================

variable "project_id" {
  description = "GCP hub project ID. The Cloud Discovery service account and Workload Identity pool are created in this project."
  type        = string
}

variable "organization_id" {
  description = "GCP organization ID (numeric). The Cloud Discovery custom role is created and bound at this organization."
  type        = string
}

variable "cds" {
  description = "Cloud Discovery WIF configuration. identity_app_issuer and identity_app_audience are fetched from idsec_cce_gcp_identity_params. TenantId is the Idira tenant ID, used to build the isolated WIF subject that Cloud Discovery federates as."
  type = object({
    identity_app_issuer   = string
    identity_app_audience = string
    TenantId              = string
  })
  nullable = false

  # All fields are issued by the Idira tenant, never customer-supplied.
  validation {
    condition     = can(regex("^https://", var.cds.identity_app_issuer))
    error_message = "cds.identity_app_issuer must be an https:// OIDC issuer URL."
  }

  validation {
    condition     = length(var.cds.identity_app_audience) > 0
    error_message = "cds.identity_app_audience must be non-empty."
  }

  validation {
    condition     = can(regex("^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$", var.cds.TenantId))
    error_message = "cds.TenantId must be a UUID - it's required to build the isolated WIF subject username."
  }
}

variable "existing" {
  description = <<-EOT
    Already-deployed CDS resources to adopt, exactly as the customer supplied them. Every field is optional: a
    resource whose name is supplied is imported under that name, and one that is not is created under a generated
    name (partial import). identity_username is used as given, not rebuilt from the tenant and organization IDs.
    The root module requires all of them (service_account_id, pool_id, provider_id, identity_username and role_id)
    when an onboarding is adopted.
  EOT
  type = object({
    service_account_id = optional(string)
    pool_id            = optional(string)
    provider_id        = optional(string)
    identity_username  = optional(string)
    role_id            = optional(string)
  })
  default = null

  validation {
    condition     = var.existing == null || try(var.existing.provider_id, null) == null || try(var.existing.pool_id, null) != null
    error_message = "existing.provider_id needs existing.pool_id: a Workload Identity provider lives inside its pool, so it cannot exist when the pool is created under a generated name."
  }
}

