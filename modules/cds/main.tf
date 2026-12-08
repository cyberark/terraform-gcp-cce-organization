# ============================================================================
# CLOUD DISCOVERY (CDS) SERVICE MODULE - Resources
# ============================================================================

terraform {
  required_version = ">= 1.8.5"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.0"
    }
  }
}

resource "random_id" "cds_suffix" {
  byte_length = 4
}

locals {
  # A name the customer supplied (adopted resource) is used as given; every other name is generated
  # (partial import: the resources that were not supplied are created under the regular Terraform names)
  sa_supplied       = try(var.existing.service_account_id, null) != null
  pool_supplied     = try(var.existing.pool_id, null) != null
  provider_supplied = try(var.existing.provider_id, null) != null
  user_supplied     = try(var.existing.identity_username, null) != null

  sa_id       = local.sa_supplied ? var.existing.service_account_id : "cds-sa-${random_id.cds_suffix.hex}"
  pool_id     = local.pool_supplied ? var.existing.pool_id : "cds-pool-${random_id.cds_suffix.hex}"
  provider_id = local.provider_supplied ? var.existing.provider_id : "cds-oidc-${random_id.cds_suffix.hex}"

  # Custom role ids only allow [a-zA-Z0-9_] (GCP role_id must match [a-zA-Z0-9_]+)
  role_supplied = try(var.existing.role_id, null) != null
  role_id       = local.role_supplied ? var.existing.role_id : "cds_role_${random_id.cds_suffix.hex}"
  # Shown in the role title; an adopted role that does not follow the naming convention shows its full ID
  suffix = trimprefix(local.role_id, "cds_role_")

  # Supplied: used as given (manual onboardings register the full organization ID).
  # Otherwise the last 12 characters of the tenant ID (uppercased) and of the organization ID,
  # e.g. CDS_ISOLATED_SYSTEM_USER_FOR_GCP_ABCDEF012345_123456789012
  identity_username = local.user_supplied ? var.existing.identity_username : "CDS_ISOLATED_SYSTEM_USER_FOR_GCP_${upper(substr(var.cds.TenantId, -12, 12))}_${substr(var.organization_id, -12, 12)}"

  # Org-level permissions that Cloud Discovery and its onboarding validator need
  org_role_permissions = [
    "resourcemanager.organizations.getIamPolicy",
    "resourcemanager.folders.getIamPolicy",
    "resourcemanager.projects.getIamPolicy",
    "iam.roles.list",
  ]
}

# ---------------------------------------------------------------------------
# Enable Project APIs
# ---------------------------------------------------------------------------
resource "google_project_service" "cloudresourcemanager" {
  project            = var.project_id
  service            = "cloudresourcemanager.googleapis.com"
  disable_on_destroy = false
}

resource "google_project_service" "iamcredentials" {
  project            = var.project_id
  service            = "iamcredentials.googleapis.com"
  disable_on_destroy = false
}

resource "google_project_service" "iam" {
  project            = var.project_id
  service            = "iam.googleapis.com"
  disable_on_destroy = false
}

# ---------------------------------------------------------------------------
# 1. Custom IAM role at the organization level
# ---------------------------------------------------------------------------
resource "google_organization_iam_custom_role" "cds_role" {
  role_id     = local.role_id
  org_id      = var.organization_id
  title       = "CDS Data Acquisition Role (${local.suffix})"
  description = "Allows CDS to read IAM bindings, roles, and the resource tree across the organization"
  permissions = local.org_role_permissions

  lifecycle {
    precondition {
      condition     = var.organization_id != null && var.organization_id != ""
      error_message = "Organization ID is required."
    }
  }
}

# ---------------------------------------------------------------------------
# 2. Service Account in the hub project
# ---------------------------------------------------------------------------
resource "google_service_account" "cds_sa" {
  account_id   = local.sa_id
  display_name = "CDS Data Acquisition Service Account"
  project      = var.project_id

  depends_on = [google_project_service.iam]
}

# ---------------------------------------------------------------------------
# 3. Bind the service account to the custom role at the organization level
# ---------------------------------------------------------------------------
resource "google_organization_iam_member" "cds_sa_org_binding" {
  org_id = var.organization_id
  role   = google_organization_iam_custom_role.cds_role.id
  member = "serviceAccount:${google_service_account.cds_sa.email}"
}

# ---------------------------------------------------------------------------
# 4a. Workload Identity Pool
# ---------------------------------------------------------------------------
resource "google_iam_workload_identity_pool" "cds_pool" {
  workload_identity_pool_id = local.pool_id
  project                   = var.project_id
  display_name              = "CDSPool"
  description               = "Trusts the CDS Identity OIDC application as an external identity"

  depends_on = [google_project_service.iam]
}

# ---------------------------------------------------------------------------
# 4b. Workload Identity Pool Provider (Identity OIDC)
# ---------------------------------------------------------------------------
resource "google_iam_workload_identity_pool_provider" "cds_provider" {
  workload_identity_pool_id          = google_iam_workload_identity_pool.cds_pool.workload_identity_pool_id
  workload_identity_pool_provider_id = local.provider_id
  project                            = var.project_id
  display_name                       = "CDS OIDC Provider"
  description                        = "CDS Identity Workload Identity Federation OIDC provider"

  attribute_mapping = {
    "google.subject" = "assertion.sub"
  }

  oidc {
    issuer_uri        = var.cds.identity_app_issuer
    allowed_audiences = [var.cds.identity_app_audience]
  }
}

# ---------------------------------------------------------------------------
# 4c. Bind the service account to the WIF pool, scoped to the specific
#     isolated identity_username subject (not the whole pool)
# ---------------------------------------------------------------------------
data "google_project" "project" {
  project_id = var.project_id
}

resource "google_service_account_iam_member" "cds_workload_identity_user" {
  service_account_id = google_service_account.cds_sa.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principal://iam.googleapis.com/projects/${data.google_project.project.number}/locations/global/workloadIdentityPools/${local.pool_id}/subject/${local.identity_username}"

  depends_on = [google_iam_workload_identity_pool_provider.cds_provider]
}

resource "google_service_account_iam_member" "cds_token_creator" {
  service_account_id = google_service_account.cds_sa.name
  role               = "roles/iam.serviceAccountTokenCreator"
  member             = "principal://iam.googleapis.com/projects/${data.google_project.project.number}/locations/global/workloadIdentityPools/${local.pool_id}/subject/${local.identity_username}"

  depends_on = [google_iam_workload_identity_pool_provider.cds_provider]
}
