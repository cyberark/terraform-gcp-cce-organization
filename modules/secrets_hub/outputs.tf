# ============================================================================
# SECRETS HUB SERVICE MODULE - Outputs
# ============================================================================

output "secrets_hub" {
  description = "Grouped outputs for secrets_hub service (version 0.0.1)"
  value = {
    version                    = "0.0.1"
    projectNumber              = data.google_project.project.number
    serviceAccountEmail        = google_service_account.sh_sa.email
    workloadIdentityPoolId     = google_iam_workload_identity_pool.sh_pool.workload_identity_pool_id
    workloadIdentityProviderId = google_iam_workload_identity_pool_provider.sh_provider.workload_identity_pool_provider_id
  }
}

output "secrets_hub_config" {
  description = "Key configuration values of the deployed Secrets Hub resources for correctness validation."
  value = {
    # Exact permission set on the custom org role - should match the module's hardcoded list.
    role_permissions = sort(google_organization_iam_custom_role.sh_gsm_role.permissions)
    # WIF pool lifecycle state - must be ACTIVE (not DELETED) after apply.
    wif_pool_state = google_iam_workload_identity_pool.sh_pool.state
    # AWS account ID of the Secrets Hub global role, taken from the idsec tenant at apply time.
    wif_provider_aws_account_id = google_iam_workload_identity_pool_provider.sh_provider.aws[0].account_id
    # Trust is pinned to the exact role name + <TenantId>-<projectNumber> external ID.
    wif_provider_attribute_condition = google_iam_workload_identity_pool_provider.sh_provider.attribute_condition
    wif_binding_member               = google_service_account_iam_member.sh_wif_binding.member
    org_binding_role                 = google_organization_iam_member.sh_sa_org_binding.role
    org_binding_member               = google_organization_iam_member.sh_sa_org_binding.member
  }
}

output "import_ids" {
  description = "Import IDs of the existing Secrets Hub resources, keyed \"this\"; empty when the resources are not adopted."
  value = {
    for key in var.existing == null ? [] : ["this"] : key => {
      cloudresourcemanager_api = "${var.project_id}/cloudresourcemanager.googleapis.com"
      iamcredentials_api       = "${var.project_id}/iamcredentials.googleapis.com"
      iam_api                  = "${var.project_id}/iam.googleapis.com"
      role                     = local.role_path
      service_account          = local.sa_name
      role_binding             = "${var.organization_id} ${local.role_path} serviceAccount:${local.sa_email}"
      pool                     = local.pool_name
      provider                 = "${local.pool_name}/providers/${local.provider_id}"
      wif_binding              = "${local.sa_name} roles/iam.workloadIdentityUser principalSet://iam.googleapis.com/projects/${data.google_project.project.number}/locations/global/workloadIdentityPools/${local.pool_id}/attribute.aws_role/${local.role_with_ext_id}"
    }
  }
}
