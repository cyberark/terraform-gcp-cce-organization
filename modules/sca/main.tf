# ============================================================================
# SCA SERVICE MODULE - Resources
# The custom role, service account and WIF resources are created by
# terraform-gcp-cce-commons; this module binds the role at organization scope.
# ============================================================================

terraform {
  required_version = ">= 1.8.5"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 5.0"
    }
  }
}

locals {
  # Version of the SCA service this module registers in CCE. terraform-gcp-cce-commons exposes the version of
  # the SCA resources it created in the `version` field of its sca output, and the two must match.
  service_version = "0.0.1"
}

# ---------------------------------------------------------------------------
# Bind the SCA custom role to the SCA service account at the organization level
# ---------------------------------------------------------------------------
resource "google_organization_iam_member" "sca_sa_org_binding" {
  org_id = var.organization_id
  role   = var.shared_resources.custom_role_id
  member = "serviceAccount:${var.shared_resources.target_service_account_email}"

  lifecycle {
    precondition {
      condition     = var.shared_resources.version == local.service_version
      error_message = "SCA version mismatch: this module registers SCA version ${local.service_version}, but shared_resources.version is '${coalesce(var.shared_resources.version, "not set")}'. Update terraform-gcp-cce-commons to the release that provides SCA version ${local.service_version} and pass its sca output."
    }

    precondition {
      condition     = var.shared_resources.organization_id == var.organization_id
      error_message = "shared_resources were created for a different organization."
    }
  }
}
