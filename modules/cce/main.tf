# ============================================================================
# CCE SERVICE MODULE - Resources
# Organization scanning and Workload Identity Federation for CCE
# ============================================================================

terraform {
  required_version = ">= 1.8.5"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 5.0"
    }
    google-beta = {
      source  = "hashicorp/google-beta"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.0"
    }
  }
}

# Onboarding ID generated in Terraform (replaces the random_suffix input)
resource "random_uuid" "onboarding" {}

# Random suffix for unique WorkloadIdentityPool IDs
resource "random_id" "wif_suffix" {
  byte_length = 4
}

locals {
  # Two independent suffixes: random_suffix (first 8 characters of the onboarding UUID)
  # names the custom role and scan service account; wif_suffix names the WIF pool and provider
  random_suffix = substr(random_uuid.onboarding.result, 0, 8)

  # WIF pool and provider IDs using wif_suffix
  wif_pool_id     = var.existing != null ? var.existing.pool_id : "cce-wif-pool-${random_id.wif_suffix.hex}"
  wif_provider_id = var.existing != null ? var.existing.provider_id : "cce-wif-provider-${random_id.wif_suffix.hex}"
  # Calculate service account ID from short onboarding ID
  scan_sa_id = var.existing != null ? var.existing.service_account_id : "cce-scan-sa-${local.random_suffix}"
  # Unique role ID per deployment (GCP role_id must match [a-zA-Z0-9_]+)
  sanitized_short_id = replace(local.random_suffix, "-", "_")
  org_role_id        = var.existing != null ? var.existing.role_id : "org_resource_viewer_${local.sanitized_short_id}"
  # Shown in the role title; an adopted role that does not follow the naming convention shows its full ID
  role_title_suffix = var.existing != null ? trimprefix(local.org_role_id, "org_resource_viewer_") : local.random_suffix
}

# ============================================================================
# ENABLE PROJECT APIS
# ============================================================================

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

# ============================================================================
# CCE ORGANIZATION SCANNING SETUP
# ============================================================================

# 1. Custom role with permissions to the organization (unique per deployment via random_suffix)
resource "google_organization_iam_custom_role" "org_scan_custom_role" {
  provider    = google-beta
  role_id     = local.org_role_id
  org_id      = var.organization_id
  title       = "Org Resource Viewer (${local.role_title_suffix})"
  description = "Allows viewing organization, folders, and projects"
  permissions = [
    "resourcemanager.projects.list",
    "resourcemanager.folders.list",
    "resourcemanager.organizations.get",
    "iam.serviceAccounts.getAccessToken",
    "resourcemanager.hierarchyNodes.listTagBindings",
    "resourcemanager.tagValues.get",
    "resourcemanager.tagValues.list",
    "resourcemanager.tagKeys.get",
    "resourcemanager.tagKeys.list",
    "resourcemanager.projects.get",
    "resourcemanager.folders.get"
  ]

  depends_on = [google_project_service.iam]
}

# 2. Service account with the custom role permissions
resource "google_service_account" "org_scan_service_account" {
  account_id   = local.scan_sa_id
  display_name = "CCE Org Scan Service Account"
  project      = var.project_id

  depends_on = [google_project_service.iam]
}

# 3. Bind role to service account
resource "google_organization_iam_binding" "role_binding_to_org_scan_service_account" {
  org_id  = var.organization_id
  role    = google_organization_iam_custom_role.org_scan_custom_role.name
  members = ["serviceAccount:${google_service_account.org_scan_service_account.email}"]
}

# ============================================================================
# WORKLOAD IDENTITY FEDERATION
# ============================================================================

# 4. Create Workload Identity Pool
resource "google_iam_workload_identity_pool" "idira_wif_pool" {
  workload_identity_pool_id = local.wif_pool_id
  display_name              = "CCE Workload Identity Pool"
  description               = "Idira Cloud Onboarding Workload Identity Pool"
  project                   = var.project_id

  depends_on = [google_project_service.iam]
}

# 5. Create OIDC Identity Provider in the pool
resource "google_iam_workload_identity_pool_provider" "idira_identity" {
  workload_identity_pool_id          = google_iam_workload_identity_pool.idira_wif_pool.workload_identity_pool_id
  workload_identity_pool_provider_id = local.wif_provider_id
  display_name                       = "CCE OIDC Provider"
  description                        = "Idira Cloud Onboarding OIDC Identity Provider"
  project                            = var.project_id

  attribute_mapping = {
    "google.subject" = "assertion.sub"
  }

  oidc {
    issuer_uri        = var.identity_issuer
    allowed_audiences = [var.identity_audience]
  }
}

# 6. Grant serviceAccountTokenCreator to federated identity
#    The binding covers the whole pool (/*) and the provider has no attribute_condition,
#    so any token from the trusted issuer with the allowed audience is accepted
resource "google_service_account_iam_binding" "token_creator" {
  service_account_id = google_service_account.org_scan_service_account.name
  role               = "roles/iam.serviceAccountTokenCreator"
  members = [
    "principalSet://iam.googleapis.com/projects/${var.project_number}/locations/global/workloadIdentityPools/${local.wif_pool_id}/*"
  ]

  depends_on = [google_iam_workload_identity_pool.idira_wif_pool]
}

# 7. Grant workloadIdentityUser to federated identity
resource "google_service_account_iam_binding" "workload_identity_user" {
  service_account_id = google_service_account.org_scan_service_account.name
  role               = "roles/iam.workloadIdentityUser"
  members = [
    "principal://iam.googleapis.com/projects/${var.project_number}/locations/global/workloadIdentityPools/${local.wif_pool_id}/subject/sub"
  ]

  depends_on = [google_iam_workload_identity_pool.idira_wif_pool]
}
