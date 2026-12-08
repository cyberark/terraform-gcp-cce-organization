# ============================================================================
# SCA SERVICE MODULE - Variables
# ============================================================================

variable "organization_id" {
  description = "GCP organization ID (numeric). The SCA custom role is bound at this organization."
  type        = string
}

variable "existing" {
  description = "The organization role binding already exists and is being adopted; exposes its import ID in the import_ids output."
  type        = bool
  default     = false
}

variable "shared_resources" {
  description = "SCA shared resources created by terraform-gcp-cce-commons (its sca output)."
  type = object({
    version                       = optional(string)
    project_id                    = string
    project_number                = string
    organization_id               = string
    custom_role_id                = string
    workload_identity_pool_id     = string
    workload_identity_provider_id = string
    target_service_account_email  = string
    identity_trusted_username     = string
  })
  nullable = false

  validation {
    condition = alltrue([
      for key, value in var.shared_resources : value != null && value != "" if key != "version"
    ])
    error_message = "All shared_resources fields (from terraform-gcp-cce-commons sca output) must be set."
  }

  validation {
    condition     = can(regex("^organizations/[0-9]+/roles/[a-zA-Z0-9_.]+$", var.shared_resources.custom_role_id))
    error_message = "shared_resources.custom_role_id must be an organization custom role ID (organizations/<org_id>/roles/<role_id>)."
  }

  validation {
    condition     = endswith(var.shared_resources.target_service_account_email, ".iam.gserviceaccount.com")
    error_message = "shared_resources.target_service_account_email must be a service account email (*.iam.gserviceaccount.com)."
  }
}
