# ============================================================================
# SECRETS HUB SERVICE MODULE - Import IDs of adopted resources (set when var.existing is set)
# Consumed by the import blocks in examples/import, which callers copy into
# their root configuration.
# ============================================================================

locals {
  sa_email  = "${local.service_account_id}@${var.project_id}.iam.gserviceaccount.com"
  pool_name = "projects/${var.project_id}/locations/global/workloadIdentityPools/${local.pool_id}"
  role_path = "organizations/${var.organization_id}/roles/${local.gsm_role_id}"
  sa_name   = "projects/${var.project_id}/serviceAccounts/${local.sa_email}"
}
