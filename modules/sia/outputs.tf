# ============================================================================
# SIA SERVICE MODULE - Outputs
# ============================================================================

output "service_account_id" {
  description = "The SIA service account ID (account_id, not the email)"
  value       = google_service_account.sia_sa.account_id
}

output "workload_identity_pool_id" {
  description = "The SIA Workload Identity Pool ID"
  value       = google_iam_workload_identity_pool.sia_pool.workload_identity_pool_id
}

output "workload_identity_pool_provider_id" {
  description = "The SIA Workload Identity Pool Provider ID"
  value       = google_iam_workload_identity_pool_provider.sia_provider.workload_identity_pool_provider_id
}

output "sia_config" {
  description = "Key configuration values of the deployed SIA resources for correctness validation."
  value = {
    # Exact permission set on the custom org role — should match the module's hardcoded list.
    role_permissions = sort(google_organization_iam_custom_role.sia_role.permissions)
    # WIF pool lifecycle state — must be ACTIVE (not DELETED) after apply.
    wif_pool_state = google_iam_workload_identity_pool.sia_pool.state
    # AWS account ID of the SIA service, fetched from the Idira tenant at apply
    # time via idsec_cce_gcp_identity_params. Non-empty proves the WIF provider
    # trusts the real SIA identity.
    wif_provider_aws_account_id = google_iam_workload_identity_pool_provider.sia_provider.aws[0].account_id
  }
}

output "import_ids" {
  description = "Import IDs of the existing SIA resources, keyed \"this\"; empty when the resources are not adopted."
  value = {
    for key in var.existing == null ? [] : ["this"] : key => {
      cloudresourcemanager_api = "${var.project_id}/cloudresourcemanager.googleapis.com"
      iamcredentials_api       = "${var.project_id}/iamcredentials.googleapis.com"
      iam_api                  = "${var.project_id}/iam.googleapis.com"
      role                     = local.role_path
      service_account          = "projects/${var.project_id}/serviceAccounts/${local.sa_email}"
      role_binding             = "${var.organization_id} ${local.role_path} serviceAccount:${local.sa_email}"
      pool                     = local.pool_name
      provider                 = "${local.pool_name}/providers/${local.provider_id}"
      wif_binding              = "projects/${var.project_id}/serviceAccounts/${local.sa_email} roles/iam.workloadIdentityUser principalSet://iam.googleapis.com/projects/${data.google_project.project.number}/locations/global/workloadIdentityPools/${local.pool_id}/*"
    }
  }
}
