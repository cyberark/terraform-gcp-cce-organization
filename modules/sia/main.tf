# ============================================================================
# SIA SERVICE MODULE - Resources
# SIA was previously called DPA (Dynamic Privileged Access). Resource and
# variable names keep "dpa" for backward compatibility with existing state.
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

# Random suffix for unique resource IDs (8 hex characters)
resource "random_id" "dpa_suffix" {
  byte_length = 4
}

# ---------------------------------------------------------------------------
# Locals
# ---------------------------------------------------------------------------
locals {
  role_name          = var.existing != null ? var.existing.role_id : "idira_sia_role_${random_id.dpa_suffix.hex}"
  service_account_id = var.existing != null ? var.existing.service_account_id : "idira-sia-sa-${random_id.dpa_suffix.hex}"
  pool_id            = var.existing != null ? var.existing.pool_id : "idira-sia-wip-${random_id.dpa_suffix.hex}"
  provider_id        = var.existing != null ? var.existing.provider_id : "idira-sia-provider"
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
# 1. Custom IAM Role at the organization level
# ---------------------------------------------------------------------------
resource "google_organization_iam_custom_role" "sia_role" {
  role_id     = local.role_name
  org_id      = var.organization_id
  title       = "Idira SIA Discovery Service Role"
  description = "Allows Idira SIA to list and view GCP compute instances and projects"

  permissions = [
    "resourcemanager.projects.list",
    "resourcemanager.projects.get",
    "compute.instances.list",
    "compute.instances.get",
  ]

  lifecycle {
    precondition {
      condition     = var.organization_id != null && var.organization_id != ""
      error_message = "Organization ID is required for the organization-scope SIA module."
    }
  }
}

# ---------------------------------------------------------------------------
# 2. Service Account in the project
# ---------------------------------------------------------------------------
resource "google_service_account" "sia_sa" {
  account_id   = local.service_account_id
  display_name = "Idira SIA Service Account"
  project      = var.project_id

  depends_on = [google_project_service.iam]
}

# ---------------------------------------------------------------------------
# 3. Bind the service account to the custom role at the organization level
# ---------------------------------------------------------------------------
resource "google_organization_iam_member" "sia_sa_role_binding" {
  org_id = var.organization_id
  role   = google_organization_iam_custom_role.sia_role.id
  member = "serviceAccount:${google_service_account.sia_sa.email}"
}

# ---------------------------------------------------------------------------
# 4a. Workload Identity Pool
# ---------------------------------------------------------------------------
resource "google_iam_workload_identity_pool" "sia_pool" {
  workload_identity_pool_id = local.pool_id
  project                   = var.project_id
  display_name              = "IdiraSiaPool"
  description               = "Workload identity pool for Idira SIA"

  depends_on = [google_project_service.iam]
}

# ---------------------------------------------------------------------------
# 4b. Workload Identity Pool Provider (AWS)
# ---------------------------------------------------------------------------
resource "google_iam_workload_identity_pool_provider" "sia_provider" {
  workload_identity_pool_id          = google_iam_workload_identity_pool.sia_pool.workload_identity_pool_id
  workload_identity_pool_provider_id = local.provider_id
  project                            = var.project_id

  aws {
    account_id = var.dpa_service.identity_app_id
  }

  attribute_mapping = {
    "google.subject"     = "assertion.arn.extract('assumed-role/{role_name}/')"
    "attribute.role_arn" = "'arn:aws:iam::' + assertion.account + ':role/' + assertion.arn.extract('assumed-role/{role_name}/')"
  }

  attribute_condition = "attribute.role_arn == '${var.dpa_service.identity_user_id}'"
}

# ---------------------------------------------------------------------------
# 4c. Bind the service account to the WIF pool
#     The binding covers the whole pool (/*). Access is restricted to the
#     SIA AWS role by the provider's attribute_condition above.
# ---------------------------------------------------------------------------
data "google_project" "project" {
  project_id = var.project_id
}

resource "google_service_account_iam_member" "sia_wif_binding" {
  service_account_id = google_service_account.sia_sa.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principalSet://iam.googleapis.com/projects/${data.google_project.project.number}/locations/global/workloadIdentityPools/${google_iam_workload_identity_pool.sia_pool.workload_identity_pool_id}/*"
}
