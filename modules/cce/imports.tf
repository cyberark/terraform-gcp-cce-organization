# ============================================================================
# CCE SERVICE MODULE - Import IDs of adopted resources (set when var.existing is set)
# Consumed by the import blocks in examples/import, which callers copy into
# their root configuration.
# ============================================================================

locals {
  scan_sa_email = "${local.scan_sa_id}@${var.project_id}.iam.gserviceaccount.com"
  scan_sa_path  = "projects/${var.project_id}/serviceAccounts/${local.scan_sa_email}"
  pool_name     = "projects/${var.project_id}/locations/global/workloadIdentityPools/${local.wif_pool_id}"
  role_path     = "organizations/${var.organization_id}/roles/${local.org_role_id}"
}
