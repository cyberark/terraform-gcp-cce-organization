# ============================================================================
# EXAMPLE sca - Resources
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
  }
}

provider "google" {
  # Credentials come from Application Default Credentials:
  # gcloud auth application-default login
}

provider "idsec" {
  # Configured through the IDSEC_* environment variables. See README.md.
}

# Create the SCA shared resources (custom role, service account, WIF pool and provider).
module "gcp_commons" {
  source          = "cyberark/cce-commons/gcp"
  version         = "0.1.1"
  project_id      = var.project_id
  organization_id = var.organization_id
  sca = {
    enable = true
  }
}

# Connect a Google Cloud organization to Connect Cloud Environments (CCE) with SCA enabled.
module "gcp_org_cce" {
  source          = "cyberark/cce-organization/gcp"
  version         = "0.1.1"
  project_id      = var.project_id
  organization_id = var.organization_id
  sca = {
    enable           = true
    shared_resources = module.gcp_commons.sca
  }
}
