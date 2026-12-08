# ============================================================================
# CLOUD DISCOVERY (CDS) SERVICE MODULE - Outputs
# ============================================================================

output "cds" {
  description = "Grouped outputs for the Cloud Discovery service (version 0.0.1)"
  value = {
    version                    = "0.0.1"
    projectId                  = var.project_id
    projectNumber              = data.google_project.project.number
    organizationId             = var.organization_id
    serviceAccountEmail        = google_service_account.cds_sa.email
    customRoleId               = google_organization_iam_custom_role.cds_role.id
    workloadIdentityPoolId     = google_iam_workload_identity_pool.cds_pool.workload_identity_pool_id
    workloadIdentityProviderId = google_iam_workload_identity_pool_provider.cds_provider.workload_identity_pool_provider_id
    identityUsername           = local.identity_username
  }
}

output "import_ids" {
  description = "Import IDs of the existing CDS resources, keyed by resource name. A resource that was not supplied has no entry, so the module creates it."
  value = merge(
    local.adopted ? {
      cloudresourcemanager_api = "${var.project_id}/cloudresourcemanager.googleapis.com"
      iamcredentials_api       = "${var.project_id}/iamcredentials.googleapis.com"
      iam_api                  = "${var.project_id}/iam.googleapis.com"
    } : {},
    local.import_sa ? { service_account = "projects/${var.project_id}/serviceAccounts/${local.sa_email}" } : {},
    local.import_pool ? { pool = local.pool_name } : {},
    local.import_provider ? { provider = "${local.pool_name}/providers/${local.provider_id}" } : {},
    local.import_role ? { role = local.role_path } : {},
    local.import_binding ? { role_binding = "${var.organization_id} ${local.role_path} serviceAccount:${local.sa_email}" } : {},
    local.import_sa_wif ? {
      workload_identity_user = "projects/${var.project_id}/serviceAccounts/${local.sa_email} roles/iam.workloadIdentityUser ${local.wif_principal}"
      token_creator          = "projects/${var.project_id}/serviceAccounts/${local.sa_email} roles/iam.serviceAccountTokenCreator ${local.wif_principal}"
    } : {},
  )
}
