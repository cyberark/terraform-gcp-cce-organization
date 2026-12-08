# ============================================================================
# SIA SERVICE MODULE - Variables
# ============================================================================

variable "project_id" {
  description = "GCP hub project ID. The SIA service account and Workload Identity pool are created in this project."
  type        = string
}

variable "organization_id" {
  description = "GCP organization ID (numeric). The SIA custom role is created and bound at this organization."
  type        = string
}

variable "dpa_service" {
  description = "SIA WIF configuration fetched from idsec_cce_gcp_identity_params (the \"dpa\" entry). The root module only calls this module when SIA is enabled."
  type = object({
    identity_app_id  = string # AWS account ID of the SIA service
    identity_user_id = string # AWS role ARN of the SIA service (global_role_arn)
  })
  nullable = false
}

variable "existing" {
  description = "Names of already-deployed SIA resources to adopt. When set, these names are used instead of generated ones and the resources are imported."
  type = object({
    service_account_id = string
    pool_id            = string
    provider_id        = string
    role_id            = string
  })
  default = null
}
