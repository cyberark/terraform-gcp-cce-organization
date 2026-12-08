# ============================================================================
# CDS SERVICE MODULE - Import IDs of adopted resources (set when var.existing is set)
# Consumed by the import blocks in examples/import, which callers copy into
# their root configuration.
#
# Partial import: every resource has its own key, present only when everything
# that resource depends on was supplied. A resource that is not supplied has no
# import ID, so its import block does nothing and the module creates it under
# the regular Terraform name.
# ============================================================================

locals {
  sa_email      = "${local.sa_id}@${var.project_id}.iam.gserviceaccount.com"
  pool_name     = "projects/${var.project_id}/locations/global/workloadIdentityPools/${local.pool_id}"
  role_path     = "organizations/${var.organization_id}/roles/${local.role_id}"
  wif_principal = "principal://iam.googleapis.com/projects/${data.google_project.project.number}/locations/global/workloadIdentityPools/${local.pool_id}/subject/${local.identity_username}"

  adopted = var.existing != null

  # What each resource needs to have been supplied (a binding that points at a resource the module creates
  # under a generated name cannot already exist)
  import_pool     = local.adopted && local.pool_supplied
  import_provider = local.import_pool && local.provider_supplied
  import_sa       = local.adopted && local.sa_supplied
  import_role     = local.adopted && local.role_supplied
  import_binding  = local.import_sa && local.import_role
  import_sa_wif   = local.import_sa && local.import_pool && local.user_supplied
}
