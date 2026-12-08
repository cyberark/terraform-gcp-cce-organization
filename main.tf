# ============================================================================
# ROOT MODULE - Resources
# ============================================================================

terraform {
  required_version = ">= 1.8.5"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 5.0"
    }
    idsec = {
      source  = "cyberark/idsec"
      version = "0.16.0"
    }
    time = {
      source  = "hashicorp/time"
      version = ">= 0.9.0"
    }
  }
}

# Fetch the per-service WIF identity parameters and the tenant ID from the Idira tenant
data "idsec_cce_gcp_identity_params" "get_wif_data" {}

# Look up the hub project number from the hub project ID
data "google_project" "current" {
  project_id = var.project_id
}

locals {
  adopt            = var.adopt_existing.enabled
  adopt_onboarding = local.adopt && var.adopt_existing.onboarding_id != null
  adopt_services = local.adopt ? coalesce(
    var.adopt_existing.services,
    concat(["cce"], var.sia.enable ? ["sia"] : [], var.cds.enable ? ["cds"] : [], var.sca.enable ? ["sca"] : [], var.secrets_hub.enable ? ["secrets_hub"] : []),
  ) : []
}

# Existing onboarding being adopted (adopt_existing.onboarding_id)
data "idsec_cce_gcp_organization" "existing" {
  count = local.adopt_onboarding ? 1 : 0
  id    = var.adopt_existing.onboarding_id
}

# Validates the adoption and resolves the existing resource names
module "adopt" {
  source = "./modules/adopt"
  count  = local.adopt ? 1 : 0
  onboarding = local.adopt_onboarding ? {
    id              = var.adopt_existing.onboarding_id
    onboarding_type = data.idsec_cce_gcp_organization.existing[0].onboarding_type
    service_names   = [for s in data.idsec_cce_gcp_organization.existing[0].services_data : s.name]
    parameters      = data.idsec_cce_gcp_organization.existing[0].parameters
  } : null
  enabled_services = concat(var.sia.enable ? ["dpa"] : [], var.cds.enable ? ["cds"] : [], var.sca.enable ? ["sca"] : [], var.secrets_hub.enable ? ["secrets_hub"] : [])
  adopt_services   = local.adopt_services
  cce              = var.adopt_existing.cce
  overrides        = var.adopt_existing.overrides
  names            = var.adopt_existing.names
}

locals {
  adopted      = local.adopt ? module.adopt[0].resolved : null
  existing_cce = try(local.adopted.cce, null)
  existing_sia = try(local.adopted.sia, null)
  existing_cds = try(local.adopted.cds, null)
  existing_sh  = try(local.adopted.secrets_hub, null)

  cce_wif_data               = data.idsec_cce_gcp_identity_params.get_wif_data.identity_params["cloud_onboarding"]
  sia_wif_data               = var.sia.enable ? data.idsec_cce_gcp_identity_params.get_wif_data.identity_params["dpa"] : null
  cds_wif_data               = var.cds.enable ? data.idsec_cce_gcp_identity_params.get_wif_data.identity_params["cds"] : null
  secrets_hub_wif_data       = var.secrets_hub.enable ? data.idsec_cce_gcp_identity_params.get_wif_data.identity_params["secrets_hub"] : null
  at_least_1_service_enabled = var.sia.enable || var.cds.enable || var.sca.enable || var.secrets_hub.enable

  services_list = flatten([
    var.sia.enable ? [{
      service_name = "dpa"
      version      = "0.0.1"
      resources = {
        serviceAccountId = module.sia[0].service_account_id
        poolId           = module.sia[0].workload_identity_pool_id
        providerId       = module.sia[0].workload_identity_pool_provider_id
      }
    }] : [],
    var.cds.enable ? [{
      service_name = "cds"
      version      = "0.0.1"
      resources = {
        projectNumber              = module.cds[0].cds.projectNumber
        serviceAccountEmail        = module.cds[0].cds.serviceAccountEmail
        workloadIdentityPoolId     = module.cds[0].cds.workloadIdentityPoolId
        workloadIdentityProviderId = module.cds[0].cds.workloadIdentityProviderId
        identityUsername           = module.cds[0].cds.identityUsername
      }
    }] : [],
    var.sca.enable ? [{
      service_name = "sca"
      version      = module.sca[0].sca.version
      resources = {
        projectNumber              = module.sca[0].sca.project_number
        workloadIdentityPoolId     = module.sca[0].sca.workload_identity_pool_id
        workloadIdentityProviderId = module.sca[0].sca.workload_identity_provider_id
        targetServiceAccountEmail  = module.sca[0].sca.target_service_account_email
        identityTrustedUsername    = module.sca[0].sca.identity_trusted_username
      }
    }] : [],
    var.secrets_hub.enable ? [{
      service_name = "secrets_hub"
      version      = module.secrets_hub[0].secrets_hub.version
      resources = {
        projectNumber              = module.secrets_hub[0].secrets_hub.projectNumber
        serviceAccountEmail        = module.secrets_hub[0].secrets_hub.serviceAccountEmail
        workloadIdentityPoolId     = module.secrets_hub[0].secrets_hub.workloadIdentityPoolId
        workloadIdentityProviderId = module.secrets_hub[0].secrets_hub.workloadIdentityProviderId
      }
    }] : [],
  ])
}

module "sia" {
  source          = "./modules/sia"
  count           = var.sia.enable ? 1 : 0
  project_id      = var.project_id
  organization_id = var.organization_id
  existing        = local.existing_sia
  dpa_service = {
    identity_app_id  = local.sia_wif_data["identity_app_id"]
    identity_user_id = local.sia_wif_data["identity_user_id"]
  }
}

module "cds" {
  source          = "./modules/cds"
  count           = var.cds.enable ? 1 : 0
  project_id      = var.project_id
  organization_id = var.organization_id
  existing        = local.existing_cds
  cds = {
    identity_app_issuer   = local.cds_wif_data["identity_app_issuer"]
    identity_app_audience = local.cds_wif_data["identity_app_audience"]
    TenantId              = data.idsec_cce_gcp_identity_params.get_wif_data.tenant_id
  }
}

# SCA WIF resources are created by terraform-gcp-cce-commons; modules/sca only binds the
# SCA custom role at organization scope and passes the shared resources through
module "sca" {
  source           = "./modules/sca"
  count            = var.sca.enable ? 1 : 0
  organization_id  = var.organization_id
  shared_resources = var.sca.shared_resources
  existing         = local.adopt && contains(local.adopt_services, "sca")
}

# The idsec provider returns the Secrets Hub global role ARN as identity_user_id (and its AWS account as identity_app_id)
module "secrets_hub" {
  source          = "./modules/secrets_hub"
  count           = var.secrets_hub.enable ? 1 : 0
  project_id      = var.project_id
  organization_id = var.organization_id
  existing        = local.existing_sh
  secrets_hub = {
    global_role_arn = local.secrets_hub_wif_data["identity_user_id"]
    TenantId        = data.idsec_cce_gcp_identity_params.get_wif_data.tenant_id
  }
}

module "cce" {
  source            = "./modules/cce"
  count             = local.at_least_1_service_enabled ? 1 : 0
  project_id        = var.project_id
  organization_id   = var.organization_id
  project_number    = data.google_project.current.number
  identity_issuer   = local.cce_wif_data["identity_app_issuer"]
  identity_audience = local.cce_wif_data["identity_app_audience"]
  existing          = local.existing_cce
}

# Wait 90 seconds for the module-created GCP resources (IAM bindings and Workload
# Identity pools are eventually consistent) to propagate before registering the
# organization with CCE. Registering before they are ready fails.
resource "time_sleep" "wait_for_modules" {
  count = local.at_least_1_service_enabled ? 1 : 0

  create_duration = "90s"

  depends_on = [module.sia, module.cce, module.cds, module.sca, module.secrets_hub]
}

# Register the GCP organization with CCE. deployment_project_id is the hub project.
resource "idsec_cce_gcp_organization" "add_organization" {
  count                 = local.at_least_1_service_enabled ? 1 : 0
  deployment_project_id = var.project_id
  organization_id       = var.organization_id
  project_number        = data.google_project.current.number

  # Adopting an onboarding that was created through the programmatic API: the provider refuses to update it
  # unless this is set, and the apply then converts it, after which it can be managed only through Terraform.
  onboarding_type = local.adopt_onboarding ? "terraform_provider" : null

  services = local.services_list

  cce_resources = {
    workload_identity_pool_id     = module.cce[0].workload_identity_pool_id
    workload_identity_provider_id = module.cce[0].workload_identity_provider_id
    target_service_account_email  = module.cce[0].target_service_account_email
  }

  depends_on = [module.sia, module.cce, module.cds, module.sca, module.secrets_hub, time_sleep.wait_for_modules]
}
