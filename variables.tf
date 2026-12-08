# ============================================================================
# ROOT MODULE - Variables
# ============================================================================

variable "project_id" {
  description = "GCP hub project ID. The service accounts and Workload Identity pools for every enabled service are created in this project."
  type        = string

  validation {
    condition     = can(regex("^([a-z0-9.-]+:)?[a-z][a-z0-9-]{4,28}[a-z0-9]$", var.project_id))
    error_message = "project_id must be a GCP project ID (6-30 characters: lowercase letters, digits and hyphens, starting with a letter), not a project number."
  }
}

variable "organization_id" {
  description = "Google Cloud organization ID (numeric, for example 123456789012). Find it with `gcloud organizations list`."
  type        = string

  validation {
    condition     = can(regex("^[0-9]+$", var.organization_id))
    error_message = "organization_id must be a numeric GCP organization ID (not a project ID)."
  }
}

variable "sia" {
  description = "SIA (Secure Infrastructure Access) configuration. Set enable = true to onboard SIA. The SIA identity parameters are fetched from the Idira tenant at apply time."
  type = object({
    enable = optional(bool, false)
  })
  nullable = false
  default = {
    enable = false
  }
}

variable "cds" {
  description = "Cloud Discovery configuration. Set enable = true to onboard Cloud Discovery. The Cloud Discovery identity parameters are fetched from the Idira tenant at apply time."
  type = object({
    enable = optional(bool, false)
  })
  nullable = false
  default = {
    enable = false
  }
}

variable "sca" {
  description = "SCA (Secure Cloud Access) configuration. When enable = true, shared_resources must be set to the sca output of terraform-gcp-cce-commons."
  type = object({
    enable = optional(bool, false)
    shared_resources = optional(object({
      version                       = optional(string)
      project_id                    = string
      project_number                = string
      organization_id               = string
      custom_role_id                = string
      workload_identity_pool_id     = string
      workload_identity_provider_id = string
      target_service_account_email  = string
      identity_trusted_username     = string
    }), null)
  })
  nullable = false
  default = {
    enable           = false
    shared_resources = null
  }

  validation {
    condition     = !var.sca.enable || var.sca.shared_resources != null
    error_message = "When SCA is enabled (sca.enable = true), sca.shared_resources must be set to the sca output of terraform-gcp-cce-commons."
  }
}

variable "adopt_existing" {
  description = <<-EOT
    Adopt resources that already exist (typically an organization onboarded to CCE programmatically), so the
    module reuses their names instead of generating new ones. The module does not import anything itself:
    copy the import blocks from examples/import into your root configuration, run apply once, then delete them.
    services lists the services whose GCP resources are adopted (cce, sia, cds, sca, secrets_hub); it defaults
    to cce and every enabled service. Enabled services that are not adopted are created with new names.
    onboarding_id is the CCE onboarding ID to adopt; omit it to create a new onboarding. When set, services
    must include cce and every onboarded service. cce holds the CCE scan service account email and WIF pool ID
    that were registered with the onboarding; CCE does not return them, so they are required when cce is adopted.
    CDS names are never read from CCE or derived: supply the ones to import in names.cds (service_account_id,
    pool_id, provider_id, identity_username, role_id). The isolated user name is used exactly as given. With an
    onboarding, all five are required. Without an onboarding every name is optional: what you supply is
    imported and the rest is created (partial import).
    For cce and sia, names come from, in order: names (exact names, for resources that do not follow the
    module naming convention), the names CCE stored for the onboarding, and the naming convention applied to
    the resource suffix. overrides.sia_suffix replaces the suffix parsed from the stored names.
    CCE does not store the custom role IDs or the CCE provider ID, so set those in names when they do not
    follow the convention (the Secrets Hub role ID is built from the suffix of its service account, or from
    overrides.secrets_hub_suffix); the plan fails and lists any name it cannot resolve.
    Keep this block in place after adoption: resource names keep resolving from it.
  EOT
  type = object({
    enabled       = optional(bool, false)
    onboarding_id = optional(string)
    services      = optional(list(string))
    cce = optional(object({
      target_service_account_email = string
      workload_identity_pool_id    = string
    }))
    overrides = optional(object({
      sia_suffix         = optional(string)
      secrets_hub_suffix = optional(string)
    }), {})
    names = optional(object({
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
    }), {})
  })
  default = {}

  validation {
    condition     = try(length(var.adopt_existing.onboarding_id) > 0, var.adopt_existing.onboarding_id == null)
    error_message = "adopt_existing.onboarding_id must be a non-empty onboarding ID, or omitted to create a new onboarding."
  }

  validation {
    condition     = alltrue([for s in coalesce(var.adopt_existing.services, []) : contains(["cce", "sia", "cds", "sca", "secrets_hub"], s)])
    error_message = "adopt_existing.services may only contain cce, sia, cds, sca and secrets_hub."
  }

  validation {
    condition = var.adopt_existing.cce == null || (
      can(regex("^[^@]+@[^@]+$", var.adopt_existing.cce.target_service_account_email)) &&
      try(length(var.adopt_existing.cce.workload_identity_pool_id) > 0, false)
    )
    error_message = "adopt_existing.cce must be set to the existing CCE scan service account email and WIF pool ID."
  }
}

variable "secrets_hub" {
  description = "Secrets Hub configuration. Set enable = true to onboard Secrets Hub. The Secrets Hub identity parameters are fetched from the Idira tenant at apply time."
  type = object({
    enable = optional(bool, false)
  })
  nullable = false
  default = {
    enable = false
  }
}
