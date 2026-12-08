variable "project_id" {
  description = "Google Cloud deployment project ID that holds the existing CCE resources"
  type        = string
}

variable "organization_id" {
  description = "Google Cloud organization ID (numeric, for example 123456789012)"
  type        = string
}

variable "enable_sia" {
  description = "Enable SIA. Must be true when the onboarding has the `dpa` service."
  type        = bool
  default     = true
}

variable "enable_cds" {
  description = "Enable CDS. Must be true when the onboarding has the `cds` service."
  type        = bool
  default     = false
}

variable "enable_secrets_hub" {
  description = "Enable Secrets Hub. Must be true when the onboarding has the `secrets_hub` service."
  type        = bool
  default     = false
}

variable "onboarding_id" {
  description = "ID of the existing CCE organization onboarding, or null to create a new onboarding"
  type        = string
  default     = null
}

variable "adopt_services" {
  description = "Services whose Google Cloud resources already exist (`cce`, `sia`, `cds`, `sca`, `secrets_hub`), or `null` for `cce` and every enabled service"
  type        = list(string)
  default     = null
}

variable "cce_service_account_email" {
  description = "Email of the existing CCE scan service account (cce-scan-sa-<id>@<project>.iam.gserviceaccount.com). Required, together with cce_workload_identity_pool_id, when `cce` is adopted (the default whenever onboarding_id is set); leave null otherwise."
  type        = string
  default     = null
}

variable "cce_workload_identity_pool_id" {
  description = "ID of the existing CCE workload identity pool (cce-wif-pool-<suffix>). Required, together with cce_service_account_email, when cce is adopted; leave null otherwise."
  type        = string
  default     = null
}

variable "cds_service_account_id" {
  description = "ID of the existing CDS service account (the part before @), for example cds-account-b0083989. Required when CDS is adopted."
  type        = string
  default     = null
}

variable "cds_pool_id" {
  description = "ID of the existing CDS workload identity pool, for example cds-wif-pool-b0083989. Required when CDS is adopted."
  type        = string
  default     = null
}

variable "cds_provider_id" {
  description = "ID of the existing CDS workload identity pool provider, for example cds-identity-b0083989. Required when CDS is adopted."
  type        = string
  default     = null
}

variable "cds_identity_username" {
  description = "The CDS isolated identity user name exactly as registered with CCE (CDS_ISOLATED_SYSTEM_USER_FOR_GCP_...). Used as given. Required when CDS is adopted."
  type        = string
  default     = null
}

variable "cds_role_id" {
  description = "ID of the existing CDS custom role. Required when an onboarding is adopted; without an onboarding, leave it null to have the module create the role."
  type        = string
  default     = null
}
