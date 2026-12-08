output "organization_onboarding_id" {
  description = "The ID of the adopted (or new) Google Cloud organization connection to CCE"
  value       = module.gcp_org_cce.organization_onboarding_id
}
