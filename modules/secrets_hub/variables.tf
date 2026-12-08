# ============================================================================
# SECRETS HUB SERVICE MODULE - Variables
# ============================================================================

variable "project_id" {
  description = "GCP hub project ID. The Secrets Hub service account and Workload Identity pool are created in this project."
  type        = string
}

variable "organization_id" {
  description = "GCP organization ID (numeric). The Secrets Hub custom role is created and bound at this organization."
  type        = string

  validation {
    condition     = can(regex("^[0-9]+$", var.organization_id))
    error_message = "organization_id must be a non-empty numeric GCP organization ID (not a project ID)."
  }
}

variable "secrets_hub" {
  description = "Secrets Hub WIF configuration, fetched from the Idira tenant by the root module. global_role_arn is the Secrets Hub global AWS role ARN (identity_user_id in idsec_cce_gcp_identity_params). TenantId is the Idira tenant ID, used with the hub project number to build the WIF external ID."
  type = object({
    global_role_arn = string
    TenantId        = string
  })
  nullable = false

  # Both values are issued by the Idira tenant, never customer-supplied. These checks assert only
  # the shape this module depends on, so a bad value fails at plan time with a named error instead
  # of deploying green and silently breaking federation later.
  validation {
    condition     = can(regex("^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$", var.secrets_hub.TenantId))
    error_message = "secrets_hub.TenantId must be a valid UUID4 (e.g. 12345678-1234-4abc-9def-1234567890ab) - it is half of the WIF external ID."
  }

  validation {
    condition     = can(regex("^arn:aws:iam::[0-9]{12}:role/", var.secrets_hub.global_role_arn))
    error_message = "secrets_hub.global_role_arn must be an AWS IAM role ARN (arn:aws:iam::<12-digit-account>:role/<name>)."
  }
}

variable "existing" {
  description = "Names of already-deployed Secrets Hub resources to adopt. When set, these names are used instead of generated ones and their import IDs are output as import_ids."
  type = object({
    service_account_id = string
    pool_id            = string
    provider_id        = string
    role_id            = string
  })
  default = null
}
