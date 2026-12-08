# ============================================================================
# SECRETS HUB SERVICE MODULE - Resources
# Organization-level GCP authentication for Secrets Hub via AWS WIF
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

# Always created, so existing state keeps its address; when adopting (var.existing),
# no name uses it, and it shows as the only "+ create" of this module in the adoption plan
resource "random_id" "sh_suffix" {
  byte_length = 4
}

data "google_project" "project" {
  project_id = var.project_id
}

locals {
  aws_account_id = regex(":([0-9]{12}):", var.secrets_hub.global_role_arn)[0]

  # last path segment only - AWS drops the role path from the assumed-role ARN
  aws_role_arn_parts = split("/", var.secrets_hub.global_role_arn)
  aws_role_name      = local.aws_role_arn_parts[length(local.aws_role_arn_parts) - 1]
  external_id        = "${var.secrets_hub.TenantId}-${data.google_project.project.number}"
  role_with_ext_id   = "${local.aws_role_name}/${local.external_id}"

  # Adopted resources (var.existing) keep their names; new ones use the random suffix.
  # The default provider_id is also the adoption fallback in modules/adopt/main.tf; keep them in sync.
  gsm_role_id        = var.existing != null ? var.existing.role_id : "secretshub_gsm_access_${random_id.sh_suffix.hex}"
  service_account_id = var.existing != null ? var.existing.service_account_id : "secretshub-sa-${random_id.sh_suffix.hex}"
  pool_id            = var.existing != null ? var.existing.pool_id : "secretshub-wip-${random_id.sh_suffix.hex}"
  provider_id        = var.existing != null ? var.existing.provider_id : "secretshub-aws-provider"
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
# 1. Org-level custom role with Secret Manager permissions
# ---------------------------------------------------------------------------
resource "google_organization_iam_custom_role" "sh_gsm_role" {
  role_id     = local.gsm_role_id
  org_id      = var.organization_id
  title       = "Secrets Hub GSM Access"
  description = "Secret Manager permissions used by Secrets Hub across the organization"

  permissions = [
    "resourcemanager.projects.get",
    "secretmanager.secrets.list",
    "secretmanager.secrets.get",
    "secretmanager.secrets.create",
    "secretmanager.secrets.update",
    "secretmanager.secrets.delete",
    "secretmanager.versions.list",
    "secretmanager.versions.get",
    "secretmanager.versions.access",
    "secretmanager.versions.add",
  ]
}

# ---------------------------------------------------------------------------
# 2. Service Account in the hub project
# ---------------------------------------------------------------------------
resource "google_service_account" "sh_sa" {
  account_id   = local.service_account_id
  display_name = "Secrets Hub Service Account"
  project      = var.project_id

  depends_on = [google_project_service.iam]
}

# ---------------------------------------------------------------------------
# 3. Grant the SA the custom role at the organization level
# ---------------------------------------------------------------------------
resource "google_organization_iam_member" "sh_sa_org_binding" {
  org_id = var.organization_id
  role   = google_organization_iam_custom_role.sh_gsm_role.id
  member = "serviceAccount:${google_service_account.sh_sa.email}"
}

# ---------------------------------------------------------------------------
# 4a. Workload Identity Pool
# ---------------------------------------------------------------------------
resource "google_iam_workload_identity_pool" "sh_pool" {
  workload_identity_pool_id = local.pool_id
  project                   = var.project_id
  display_name              = "SecretsHubPool"
  description               = "Trusts the Secrets Hub AWS role as an external identity"

  depends_on = [google_project_service.iam]
}

# ---------------------------------------------------------------------------
# 4b. Workload Identity Pool Provider (AWS)
#     attribute_mapping extracts role_name/external_id from the assumed-role ARN
#     attribute_condition enforces exact match on role + external ID
# ---------------------------------------------------------------------------
resource "google_iam_workload_identity_pool_provider" "sh_provider" {
  workload_identity_pool_id          = google_iam_workload_identity_pool.sh_pool.workload_identity_pool_id
  workload_identity_pool_provider_id = local.provider_id
  project                            = var.project_id

  aws {
    account_id = local.aws_account_id
  }

  attribute_mapping = {
    "attribute.aws_role" = "assertion.arn.extract('assumed-role/{role_with_external_id}')"
    "google.subject"     = "assertion.arn.extract('assumed-role/{role_with_external_id}')"
  }

  attribute_condition = "attribute.aws_role == '${local.role_with_ext_id}'"
}

# ---------------------------------------------------------------------------
# 4c. Allow only the specific role+external_id to impersonate the SA
# ---------------------------------------------------------------------------
resource "google_service_account_iam_member" "sh_wif_binding" {
  service_account_id = google_service_account.sh_sa.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principalSet://iam.googleapis.com/projects/${data.google_project.project.number}/locations/global/workloadIdentityPools/${google_iam_workload_identity_pool.sh_pool.workload_identity_pool_id}/attribute.aws_role/${local.role_with_ext_id}"
}
