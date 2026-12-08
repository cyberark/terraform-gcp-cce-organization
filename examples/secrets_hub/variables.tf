# ============================================================================
# EXAMPLE secrets_hub - Variables
# ============================================================================

variable "project_id" {
  description = "Google Cloud deployment project ID. The service accounts and workload identity pools are created in this project."
  type        = string
}

variable "organization_id" {
  description = "Google Cloud organization ID (numeric, for example 123456789012)"
  type        = string
}
