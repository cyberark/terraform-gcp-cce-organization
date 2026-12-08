# ============================================================================
# EXAMPLE secrets_hub - Outputs
# ============================================================================

output "organization_onboarding_id" {
  description = "The ID given to the Google Cloud organization in the Idira platform when it was connected through CCE. Use this ID when adding accounts to the organization."
  value       = module.gcp_org_cce.organization_onboarding_id
}
