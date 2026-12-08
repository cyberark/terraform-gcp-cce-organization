# ============================================================================
# ONE-TIME IMPORT BLOCKS - copy this file into the directory that calls your module
# ============================================================================
#
# These blocks hand the existing resources over to the module "gcp_org_cce" in main.tf.
#
#   1. Copy this file as-is into the directory that calls the module. If your module
#      block is not named "gcp_org_cce", replace every "gcp_org_cce" in this file with your module block's name.
#   2. Run `terraform plan`: every existing resource shows "will be imported" and nothing
#      is replaced. Then run `terraform apply`.
#   3. Delete this file. The resources are now in the Terraform state, so these blocks have
#      no further effect (Terraform treats an import of a resource already in state as a
#      no-op). Keep `adopt_existing` in the module call.
#
# You do not need to edit the IDs: the module computes them from adopt_existing and outputs
# them as import_ids. Each block runs only when its part is adopted; blocks for services that
# are not enabled or not adopted (adopt_existing.services) do nothing, so you can keep all of them.
#
# Importing only part of the resources: list only the services that already exist in
# adopt_existing.services, and the module creates the others. To create a single resource
# instead of importing it (for example a service account that was deleted), delete its
# block below: the module then creates it under the adopted name.
#
# Requires Terraform >= 1.7 (for_each in import blocks); the module requires >= 1.8.5.
# ============================================================================

# ---- CCE onboarding (adopt_existing.onboarding_id) --------------------------
# Delete this block only if you do not adopt an onboarding.

import {
  for_each = module.gcp_org_cce.import_ids.onboarding
  to       = module.gcp_org_cce.idsec_cce_gcp_organization.add_organization[0]
  id       = each.value
}

# ---- CCE organization scanning ("cce" in adopt_existing.services) -----------

import {
  for_each = module.gcp_org_cce.import_ids.cce
  to       = module.gcp_org_cce.module.cce[0].google_project_service.cloudresourcemanager
  id       = each.value.cloudresourcemanager_api
}

import {
  for_each = module.gcp_org_cce.import_ids.cce
  to       = module.gcp_org_cce.module.cce[0].google_project_service.iamcredentials
  id       = each.value.iamcredentials_api
}

import {
  for_each = module.gcp_org_cce.import_ids.cce
  to       = module.gcp_org_cce.module.cce[0].google_project_service.iam
  id       = each.value.iam_api
}

import {
  for_each = module.gcp_org_cce.import_ids.cce
  to       = module.gcp_org_cce.module.cce[0].google_organization_iam_custom_role.org_scan_custom_role
  id       = each.value.role
}

import {
  for_each = module.gcp_org_cce.import_ids.cce
  to       = module.gcp_org_cce.module.cce[0].google_service_account.org_scan_service_account
  id       = each.value.service_account
}

import {
  for_each = module.gcp_org_cce.import_ids.cce
  to       = module.gcp_org_cce.module.cce[0].google_organization_iam_binding.role_binding_to_org_scan_service_account
  id       = each.value.role_binding
}

import {
  for_each = module.gcp_org_cce.import_ids.cce
  to       = module.gcp_org_cce.module.cce[0].google_iam_workload_identity_pool.idira_wif_pool
  id       = each.value.pool
}

import {
  for_each = module.gcp_org_cce.import_ids.cce
  to       = module.gcp_org_cce.module.cce[0].google_iam_workload_identity_pool_provider.idira_identity
  id       = each.value.provider
}

import {
  for_each = module.gcp_org_cce.import_ids.cce
  to       = module.gcp_org_cce.module.cce[0].google_service_account_iam_binding.token_creator
  id       = each.value.token_creator
}

import {
  for_each = module.gcp_org_cce.import_ids.cce
  to       = module.gcp_org_cce.module.cce[0].google_service_account_iam_binding.workload_identity_user
  id       = each.value.workload_identity_user
}

# ---- SIA ("sia" in adopt_existing.services) ---------------------------------

import {
  for_each = module.gcp_org_cce.import_ids.sia
  to       = module.gcp_org_cce.module.sia[0].google_project_service.cloudresourcemanager
  id       = each.value.cloudresourcemanager_api
}

import {
  for_each = module.gcp_org_cce.import_ids.sia
  to       = module.gcp_org_cce.module.sia[0].google_project_service.iamcredentials
  id       = each.value.iamcredentials_api
}

import {
  for_each = module.gcp_org_cce.import_ids.sia
  to       = module.gcp_org_cce.module.sia[0].google_project_service.iam
  id       = each.value.iam_api
}

import {
  for_each = module.gcp_org_cce.import_ids.sia
  to       = module.gcp_org_cce.module.sia[0].google_organization_iam_custom_role.sia_role
  id       = each.value.role
}

import {
  for_each = module.gcp_org_cce.import_ids.sia
  to       = module.gcp_org_cce.module.sia[0].google_service_account.sia_sa
  id       = each.value.service_account
}

import {
  for_each = module.gcp_org_cce.import_ids.sia
  to       = module.gcp_org_cce.module.sia[0].google_organization_iam_member.sia_sa_role_binding
  id       = each.value.role_binding
}

import {
  for_each = module.gcp_org_cce.import_ids.sia
  to       = module.gcp_org_cce.module.sia[0].google_iam_workload_identity_pool.sia_pool
  id       = each.value.pool
}

import {
  for_each = module.gcp_org_cce.import_ids.sia
  to       = module.gcp_org_cce.module.sia[0].google_iam_workload_identity_pool_provider.sia_provider
  id       = each.value.provider
}

import {
  for_each = module.gcp_org_cce.import_ids.sia
  to       = module.gcp_org_cce.module.sia[0].google_service_account_iam_member.sia_wif_binding
  id       = each.value.wif_binding
}

# ---- CDS ("cds" in adopt_existing.services) ---------------------------------
# Partial import: import_ids.cds holds an entry only for each resource you supplied in
# adopt_existing.names.cds, so the block for a resource you did not supply does nothing and the
# module creates that resource. The project APIs are always imported.

import {
  for_each = { for k, v in module.gcp_org_cce.import_ids.cds : k => v if k == "cloudresourcemanager_api" }
  to       = module.gcp_org_cce.module.cds[0].google_project_service.cloudresourcemanager
  id       = each.value
}

import {
  for_each = { for k, v in module.gcp_org_cce.import_ids.cds : k => v if k == "iamcredentials_api" }
  to       = module.gcp_org_cce.module.cds[0].google_project_service.iamcredentials
  id       = each.value
}

import {
  for_each = { for k, v in module.gcp_org_cce.import_ids.cds : k => v if k == "iam_api" }
  to       = module.gcp_org_cce.module.cds[0].google_project_service.iam
  id       = each.value
}

import {
  for_each = { for k, v in module.gcp_org_cce.import_ids.cds : k => v if k == "role" }
  to       = module.gcp_org_cce.module.cds[0].google_organization_iam_custom_role.cds_role
  id       = each.value
}

import {
  for_each = { for k, v in module.gcp_org_cce.import_ids.cds : k => v if k == "service_account" }
  to       = module.gcp_org_cce.module.cds[0].google_service_account.cds_sa
  id       = each.value
}

import {
  for_each = { for k, v in module.gcp_org_cce.import_ids.cds : k => v if k == "role_binding" }
  to       = module.gcp_org_cce.module.cds[0].google_organization_iam_member.cds_sa_org_binding
  id       = each.value
}

import {
  for_each = { for k, v in module.gcp_org_cce.import_ids.cds : k => v if k == "pool" }
  to       = module.gcp_org_cce.module.cds[0].google_iam_workload_identity_pool.cds_pool
  id       = each.value
}

import {
  for_each = { for k, v in module.gcp_org_cce.import_ids.cds : k => v if k == "provider" }
  to       = module.gcp_org_cce.module.cds[0].google_iam_workload_identity_pool_provider.cds_provider
  id       = each.value
}

import {
  for_each = { for k, v in module.gcp_org_cce.import_ids.cds : k => v if k == "workload_identity_user" }
  to       = module.gcp_org_cce.module.cds[0].google_service_account_iam_member.cds_workload_identity_user
  id       = each.value
}

import {
  for_each = { for k, v in module.gcp_org_cce.import_ids.cds : k => v if k == "token_creator" }
  to       = module.gcp_org_cce.module.cds[0].google_service_account_iam_member.cds_token_creator
  id       = each.value
}

# ---- SCA ("sca" in adopt_existing.services) ---------------------------------
# Only the organization role binding; the SCA shared resources belong to terraform-gcp-cce-commons.

import {
  for_each = module.gcp_org_cce.import_ids.sca
  to       = module.gcp_org_cce.module.sca[0].google_organization_iam_member.sca_sa_org_binding
  id       = each.value.role_binding
}

# ---- Secrets Hub ("secrets_hub" in adopt_existing.services) -----------------

import {
  for_each = module.gcp_org_cce.import_ids.secrets_hub
  to       = module.gcp_org_cce.module.secrets_hub[0].google_project_service.cloudresourcemanager
  id       = each.value.cloudresourcemanager_api
}

import {
  for_each = module.gcp_org_cce.import_ids.secrets_hub
  to       = module.gcp_org_cce.module.secrets_hub[0].google_project_service.iamcredentials
  id       = each.value.iamcredentials_api
}

import {
  for_each = module.gcp_org_cce.import_ids.secrets_hub
  to       = module.gcp_org_cce.module.secrets_hub[0].google_project_service.iam
  id       = each.value.iam_api
}

import {
  for_each = module.gcp_org_cce.import_ids.secrets_hub
  to       = module.gcp_org_cce.module.secrets_hub[0].google_organization_iam_custom_role.sh_gsm_role
  id       = each.value.role
}

import {
  for_each = module.gcp_org_cce.import_ids.secrets_hub
  to       = module.gcp_org_cce.module.secrets_hub[0].google_service_account.sh_sa
  id       = each.value.service_account
}

import {
  for_each = module.gcp_org_cce.import_ids.secrets_hub
  to       = module.gcp_org_cce.module.secrets_hub[0].google_organization_iam_member.sh_sa_org_binding
  id       = each.value.role_binding
}

import {
  for_each = module.gcp_org_cce.import_ids.secrets_hub
  to       = module.gcp_org_cce.module.secrets_hub[0].google_iam_workload_identity_pool.sh_pool
  id       = each.value.pool
}

import {
  for_each = module.gcp_org_cce.import_ids.secrets_hub
  to       = module.gcp_org_cce.module.secrets_hub[0].google_iam_workload_identity_pool_provider.sh_provider
  id       = each.value.provider
}

import {
  for_each = module.gcp_org_cce.import_ids.secrets_hub
  to       = module.gcp_org_cce.module.secrets_hub[0].google_service_account_iam_member.sh_wif_binding
  id       = each.value.wif_binding
}
