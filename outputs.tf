output "organization_onboarding_id" {
  value       = length(idsec_cce_gcp_organization.add_organization) > 0 ? idsec_cce_gcp_organization.add_organization[0].id : null
  description = "The ID given to the Google Cloud organization in the Idira platform when it was connected through CCE. Returns null when no service is connected."
}

output "import_ids" {
  description = <<-EOT
    Import IDs of the resources being adopted (adopt_existing), consumed by the import blocks in
    examples/import. One map per part of the module (onboarding, cce, sia, cds, sca, secrets_hub); each
    holds a single "this" entry with the import IDs, or is empty when that part is not adopted, so its
    import blocks do nothing. The cds map is different: it is keyed by resource, and holds only the
    resources the customer supplied, so the others are created.
  EOT
  value = {
    onboarding  = { for key in try(local.adopted.onboarding_id, null) == null ? [] : ["this"] : key => local.adopted.onboarding_id }
    cce         = try(module.cce[0].import_ids, {})
    sia         = try(module.sia[0].import_ids, {})
    cds         = try(module.cds[0].import_ids, {})
    sca         = try(module.sca[0].import_ids, {})
    secrets_hub = try(module.secrets_hub[0].import_ids, {})
  }
}
