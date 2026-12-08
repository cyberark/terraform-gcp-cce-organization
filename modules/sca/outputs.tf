# ============================================================================
# SCA SERVICE MODULE - Outputs
# ============================================================================

# This module creates no WIF resources, so the output passes through the
# terraform-gcp-cce-commons shared resources for the CCE registration.
output "sca" {
  description = "Grouped outputs for the SCA service (see the version field)"
  value = {
    version                       = local.service_version
    project_number                = var.shared_resources.project_number
    workload_identity_pool_id     = var.shared_resources.workload_identity_pool_id
    workload_identity_provider_id = var.shared_resources.workload_identity_provider_id
    target_service_account_email  = var.shared_resources.target_service_account_email
    identity_trusted_username     = var.shared_resources.identity_trusted_username
  }
}

output "import_ids" {
  description = "Import ID of the existing SCA organization role binding, keyed \"this\"; empty when it is not adopted."
  value = {
    for key in var.existing ? ["this"] : [] : key => {
      role_binding = "${var.organization_id} ${var.shared_resources.custom_role_id} serviceAccount:${var.shared_resources.target_service_account_email}"
    }
  }
}
