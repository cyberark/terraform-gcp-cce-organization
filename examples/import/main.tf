terraform {
  required_version = ">= 1.8.5"
}

# Bring anan Google Cloud organization that is already connected to CCE (for example programmatically,
# through the API) under this module, without recreating or renaming anything.
#
# adopt_existing tells the module which resources already exist and what they are called.
# The one-time import blocks in imports.tf then take them over on the next apply.
# Keep this block after the import: the module keeps resolving the resource names from it.
module "gcp_org_cce" {
  source          = "cyberark/cce-organization/gcp"
  version         = "0.1.0"
  project_id      = var.project_id
  organization_id = var.organization_id

  # Enable every service that is onboarded, plus any service you want to add.
  sia = {
    enable = var.enable_sia
  }
  cds = {
    enable = var.enable_cds
  }
  secrets_hub = {
    enable = var.enable_secrets_hub
  }

  adopt_existing = {
    enabled = true

    # CCE connection to adopt. Omit to create a new connection for the adopted resources.
    onboarding_id = var.onboarding_id

    # Services whose Google Cloud resources already exist. Defaults to cce and every enabled service;
    # an enabled service that is not listed is created by the module with new names.
    services = var.adopt_services

    # The CCE scan service account and workload identity pool registered with the connection (CCE does not return them).
    # Needed only when `cce` is adopted; without them the module creates its own CCE scan resources.
    cce = var.cce_service_account_email == null || var.cce_workload_identity_pool_id == null ? null : {
      target_service_account_email = var.cce_service_account_email
      workload_identity_pool_id    = var.cce_workload_identity_pool_id
    }

    # Only for names that do not follow the module naming convention, for example:
    # names = {
    #   cce = { role_id = "my_cce_scan_role", provider_id = "my-cce-provider" }
    #   sia = { role_id = "my_sia_role" }
    # }

    # CDS names are never read from CCE or derived: supply them. With an onboarding_id all five are required;
    # without one, supply only what already exists and the module creates the rest.
    names = {
      cds = var.enable_cds ? {
        service_account_id = var.cds_service_account_id
        pool_id            = var.cds_pool_id
        provider_id        = var.cds_provider_id
        identity_username  = var.cds_identity_username
        role_id            = var.cds_role_id
      } : {}
    }
  }
}
