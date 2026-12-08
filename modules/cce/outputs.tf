# ============================================================================
# CCE SERVICE MODULE - Outputs
# ============================================================================

output "onboarding_id" {
  description = "The onboarding ID generated for this deployment"
  value       = random_uuid.onboarding.result
}

output "workload_identity_pool_id" {
  description = "Workload Identity Pool ID for CCE organization scanning"
  value       = google_iam_workload_identity_pool.idira_wif_pool.workload_identity_pool_id
}

output "workload_identity_provider_id" {
  description = "Workload Identity Pool Provider ID for CCE organization scanning"
  value       = google_iam_workload_identity_pool_provider.idira_identity.workload_identity_pool_provider_id
}

output "target_service_account_email" {
  description = "CCE organization scan service account email"
  value       = google_service_account.org_scan_service_account.email
}

output "import_ids" {
  description = "Import IDs of the existing CCE resources, keyed \"this\"; empty when the resources are not adopted."
  value = {
    for key in var.existing == null ? [] : ["this"] : key => {
      cloudresourcemanager_api = "${var.project_id}/cloudresourcemanager.googleapis.com"
      iamcredentials_api       = "${var.project_id}/iamcredentials.googleapis.com"
      iam_api                  = "${var.project_id}/iam.googleapis.com"
      role                     = local.role_path
      service_account          = local.scan_sa_path
      role_binding             = "${var.organization_id} ${local.role_path}"
      pool                     = local.pool_name
      provider                 = "${local.pool_name}/providers/${local.wif_provider_id}"
      token_creator            = "${local.scan_sa_path} roles/iam.serviceAccountTokenCreator"
      workload_identity_user   = "${local.scan_sa_path} roles/iam.workloadIdentityUser"
    }
  }
}
