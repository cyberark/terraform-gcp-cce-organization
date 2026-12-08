# ============================================================================
# CCE SERVICE MODULE - Variables
# ============================================================================

variable "project_id" {
  description = "GCP hub project ID. The CCE scan service account and Workload Identity pool are created in this project."
  type        = string
}

variable "organization_id" {
  description = "GCP organization ID (numeric). The CCE scan custom role is created and bound at this organization."
  type        = string
}

variable "project_number" {
  description = "GCP hub project number (required for WIF IAM bindings)"
  type        = string
}

variable "identity_issuer" {
  description = "OIDC issuer URL for cloud onboarding WIF (from idsec_cce_gcp_identity_params)"
  type        = string
}

variable "identity_audience" {
  description = "OIDC audience for cloud onboarding WIF (from idsec_cce_gcp_identity_params)"
  type        = string
}

variable "existing" {
  description = "Names of already-deployed CCE resources to adopt. When set, these names are used instead of generated ones and the resources are imported."
  type = object({
    service_account_id = string
    pool_id            = string
    provider_id        = string
    role_id            = string
  })
  default = null
}
