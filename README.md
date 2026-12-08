# CCE Google Cloud organization onboarding module

This Terraform module connects Google Cloud organizations to the Idira platform using the Connect Cloud Environments (CCE) service.
CCE helps customers easily adopt Idira services and establish secure trust relationships with their Google Cloud environments at the organization level.

## Overview

This module automates the creation of the required Google Cloud IAM resources at the **organization level** and establishes trust relationships with Idira services, enabling org-wide integration in a single deployment.

The module currently supports the following services:

- **SIA (Secure Infrastructure Access)** - Provides just-in-time privileged access to Google Cloud compute instances across the entire organization
- **Cloud Discovery** - Provides read access to IAM bindings, roles, and the resource tree across the entire organization
- **SCA (Secure Cloud Access)** - Provides just-in-time access to Google Cloud resources across the entire organization
- **Secrets Hub** - Syncs secrets to Google Cloud Secret Manager across the entire organization

The service accounts and workload identity pools for CCE and the supported services are created in a single Google Cloud project, the deployment project (`project_id`). The custom IAM roles are created at the organization level.

## Features

- **Org-level IAM setup**: Creates a custom IAM role and binding at the organization level for each enabled service, so the service can reach all projects under the org
- **Automated Google Cloud IAM setup**: Creates and configures a service account, custom role, and workload identity pool per service
- **Modular service enablement**: Enable SIA, Cloud Discovery, SCA, and Secrets Hub independently. The CCE scan resources are always created when at least one service is enabled
- **Organization in CCE**: Adds the Google Cloud organization to CCE in your Idira tenant via the `idsec_cce_gcp_organization` resource
- **Security best practices**: Authenticates via Workload Identity Federation using short-lived tokens — no service account keys are created or stored
- **Re-runnable**: Re-running `terraform apply` with unchanged inputs makes no changes
- **Input validation**: Inputs are validated at plan time, so malformed values fail before any resource is created

If no service is enabled, the module creates no Google Cloud resources and does not add the organization to CCE. It still reads the identity parameters from the Idira tenant, so the Idsec Terraform Provider must be configured.

## Architecture

```
terraform-gcp-cce-organization (root module)
├── modules/sia                   — org-scope Google Cloud IAM + Workload Identity Federation resources for SIA
├── modules/cds                   — org-scope Google Cloud IAM + Workload Identity Federation resources for Cloud Discovery
├── modules/sca                   — org-level binding of the SCA custom role (resources from terraform-gcp-cce-commons)
├── modules/secrets_hub           — org-scope Google Cloud IAM + Workload Identity Federation resources for Secrets Hub
├── modules/cce                   — CCE org scanning service account + workload identity pool (OIDC)
├── time_sleep.wait_for_modules   — 90-second wait for the Google Cloud IAM resources to propagate
└── idsec_cce_gcp_organization    — adds the organization and the enabled services to CCE
```

The 90-second wait runs after all service modules and before the organization is added to CCE. Google Cloud IAM bindings and workload identity pools are eventually consistent, and adding the organization before they propagate fails.

This module creates the following resources. `<suffix>` is a random 8-character hexadecimal string generated per service at the first apply.

### For SIA (Secure Infrastructure Access)

- **Google Cloud APIs enabled** (in the deployment project): `cloudresourcemanager`, `iamcredentials`, `iam`
- **Custom IAM role at org level**: `idira_sia_role_<suffix>` — `resourcemanager.projects.list`, `resourcemanager.projects.get`, `compute.instances.list`, `compute.instances.get`
- **Service account** (in the deployment project): `idira-sia-sa-<suffix>`
- **Org-level IAM member binding**: grants the service account the custom org role
- **Workload identity pool** (in the deployment project): `idira-sia-wip-<suffix>`
- **WIF Provider**: `idira-sia-provider` (AWS-backed, trusts the SIA service's AWS role)
- **WIF → SA binding**: `roles/iam.workloadIdentityUser` for the whole pool. The provider's `attribute_condition` restricts the pool to the SIA AWS role

### For Cloud Discovery

- **Google Cloud APIs enabled** (in the deployment project): `cloudresourcemanager`, `iamcredentials`, `iam`
- **Custom IAM role at org level**: `cds_role_<suffix>` — `resourcemanager.organizations.getIamPolicy`, `resourcemanager.folders.getIamPolicy`, `resourcemanager.projects.getIamPolicy`, `iam.roles.list`
- **Service account** (in the deployment project): `cds-sa-<suffix>`
- **Org-level IAM member binding**: grants the service account the custom org role
- **Workload identity pool** (in the deployment project): `cds-pool-<suffix>`
- **WIF Provider**: `cds-oidc-<suffix>` (OIDC-backed, trusts the Cloud Discovery OIDC issuer of your Idira tenant)
- **WIF → SA bindings**: scoped to Cloud Discovery's single isolated system user subject (not the whole pool), granting `roles/iam.workloadIdentityUser` and `roles/iam.serviceAccountTokenCreator`

### For SCA (Secure Cloud Access)

Created by **terraform-gcp-cce-commons** (passed in as `sca.shared_resources`):

- **Google Cloud APIs enabled** (in the deployment project): `cloudresourcemanager`, `iam`, `iamcredentials`, `sts`
- **Custom IAM role at org level**: `sca_custom_role_<suffix>` with the SCA permissions defined in terraform-gcp-cce-commons
- **Service account** (in the deployment project): `sca-account-<suffix>`
- **Workload identity pool** (in the deployment project): `sca-wif-pool-<suffix>`
- **OIDC WIF Provider**: `sca-identity-<suffix>` — trusts the SCA identity issuer of your Idira tenant
- **SA IAM bindings**: `roles/iam.serviceAccountTokenCreator` and `roles/iam.workloadIdentityUser`, both scoped to the single isolated SCA system user subject (not the whole pool)

Created by **this module** (`modules/sca`):

- **Org-level IAM member binding**: grants the SCA service account the SCA custom org role. `modules/sca` creates no other resources; it passes the shared resources through to CCE

### For Secrets Hub

- **Google Cloud APIs enabled** (in the deployment project): `cloudresourcemanager`, `iamcredentials`, `iam`
- **Custom IAM role at org level**: `secretshub_gsm_access_<suffix>` — `resourcemanager.projects.get` and the Secret Manager `secrets.list/get/create/update/delete` and `versions.list/get/access/add` permissions
- **Service account** (in the deployment project): `secretshub-sa-<suffix>`
- **Org-level IAM member binding**: grants the service account the custom org role
- **Workload identity pool** (in the deployment project): `secretshub-wip-<suffix>`
- **WIF Provider**: `secretshub-aws-provider` (AWS-backed, trusts the Secrets Hub global AWS role)
- **WIF → SA binding**: `roles/iam.workloadIdentityUser`, scoped to the Secrets Hub role and the `<tenant_id>-<project_number>` external ID (not the whole pool)

### For CCE organization scanning

Created whenever at least one service is enabled. The CCE module uses two independent suffixes: `<suffix>` is the first 8 characters of a random onboarding UUID, and `<wif_suffix>` is a separate random 8-character hexadecimal string.

- **Google Cloud APIs enabled** (in the deployment project): `cloudresourcemanager`, `iamcredentials`, `iam`
- **Custom IAM role at org level**: `org_resource_viewer_<suffix>` — org-wide resource, folder and tag listing permissions, plus `iam.serviceAccounts.getAccessToken`
- **CCE scan service account** (in the deployment project): `cce-scan-sa-<suffix>`
- **Org-level IAM binding** (authoritative for this custom role): grants the CCE scan SA the custom org role
- **Workload identity pool** (in the deployment project): `cce-wif-pool-<wif_suffix>` (OIDC-backed)
- **OIDC WIF Provider**: `cce-wif-provider-<wif_suffix>` — trusts the CCE service
- **WIF → SA bindings**: `roles/iam.serviceAccountTokenCreator` for the whole pool and `roles/iam.workloadIdentityUser` for a single subject

### Organization in CCE

- **`idsec_cce_gcp_organization`**: adds the Google Cloud organization to CCE in your Idira tenant and links all deployed resources

## Prerequisites

Before using this module, ensure you have:

1. **Idira Identity Security Platform Account**
   - API credentials (username and password, or service user and token)
   - Tenant subdomain

2. **Google Cloud requirements**
   - Application Default Credentials configured (`gcloud auth application-default login`)
   - A **deployment project ID** where the service accounts and workload identity pools will be created
   - A **Google Cloud organization ID** (numeric — find it with `gcloud organizations list`)
   - The Google Cloud principal running Terraform must have the permissions listed in [Google Cloud required permissions](#google-cloud-required-permissions)

3. **Terraform Requirements**
   - Terraform >= 1.8.5
   - Google Provider (`hashicorp/google`) >= 5.0
   - Google Beta Provider (`hashicorp/google-beta`) >= 5.0
   - Random Provider (`hashicorp/random`) >= 3.0
   - Time Provider (`hashicorp/time`) >= 0.9.0
   - Idsec Terraform Provider (`cyberark/idsec`) `0.16.0` (pinned by this module)

## Usage

The examples use placeholder values. Replace `my-deployment-project-id` with your own deployment project ID, and `organization-id` with your own numeric Google Cloud organization ID.

### SIA example

```hcl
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
  project = "my-deployment-project-id"
}

provider "idsec" {
  # Configure via environment variables:
  # IDSEC_AUTH_METHOD, IDSEC_SUBDOMAIN, IDSEC_USERNAME / IDSEC_SECRET
  # See: https://registry.terraform.io/providers/cyberark/idsec/latest/docs
}

module "cce_onboarding" {
  source          = "cyberark/cce-organization/gcp"
  project_id      = "my-deployment-project-id"
  organization_id = "organization-id"

  sia = {
    enable = true
  }
}
```

### Cloud Discovery

```hcl
module "cce_onboarding" {
  source          = "cyberark/cce-organization/gcp"
  project_id      = "my-deployment-project-id"
  organization_id = "organization-id"

  cds = {
    enable = true
  }
}
```

### Secrets Hub

```hcl
module "cce_onboarding" {
  source          = "cyberark/cce-organization/gcp"
  project_id      = "my-deployment-project-id"
  organization_id = "organization-id"

  secrets_hub = {
    enable = true
  }
}
```

## Service configuration

To remove a single service, set its `enable` to `false` and run `terraform apply`. Other services stay connected. Run `terraform destroy` only if you want to remove your Google Cloud organization completely: it removes your organization from CCE and deletes all the Google Cloud resources created for the connected services.

### SIA (Secure Infrastructure Access)

SIA provides just-in-time privileged access to Google Cloud compute instances across the entire organization.

```hcl
sia = {
  enable = true
}
```

**Note**: SIA was previously called DPA (Dynamic Privileged Access). The name "dpa" is still used internally (resource names, the `dpa_service` input of `modules/sia` and the CCE service name) for backward compatibility. The identity parameters (WIF account ID and role ARN) are fetched automatically from the Idira tenant via the `idsec_cce_gcp_identity_params` data source at apply time.

### Cloud Discovery

Cloud Discovery reads IAM bindings, roles, and the resource tree across the entire organization to power its discovery and detection flows.

```hcl
cds = {
  enable = true
}
```

**Note**: The identity parameters (OIDC issuer and audience) and the tenant ID used to build the Cloud Discovery isolated WIF subject are fetched automatically from the Idira tenant via the `idsec_cce_gcp_identity_params` data source at apply time.

### SCA (Secure Cloud Access)

SCA provides just-in-time access to Google Cloud resources across the entire organization. Create the SCA shared resources with **terraform-gcp-cce-commons** and pass its `sca` output as `shared_resources`:

```hcl
module "cce_gcp_shared" {
  source          = "cyberark/cce-commons/gcp"
  project_id      = "my-deployment-project-id"
  organization_id = "organization-id"
  sca             = { enable = true }
}

module "cce_onboarding" {
  source          = "cyberark/cce-organization/gcp"
  project_id      = "my-deployment-project-id"
  organization_id = "organization-id"

  sca = {
    enable           = true
    shared_resources = module.cce_gcp_shared.sca
  }
}
```

This module binds the SCA custom role to the SCA service account at organization level and adds the `sca` service (version `0.0.1`) to CCE.

### Secrets Hub

Secrets Hub syncs secrets from PAM to Google Cloud Secret Manager in every project under the organization.

```hcl
secrets_hub = {
  enable = true
}
```

**Note**: The Secrets Hub global AWS role ARN and the tenant ID used to build the WIF external ID are fetched automatically from the Idira tenant via the `idsec_cce_gcp_identity_params` data source at apply time.

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| `project_id` | Google Cloud deployment project ID where the service accounts and workload identity pools will be created | `string` | n/a | yes |
| `organization_id` | Google Cloud organization ID (numeric). Required for org-level IAM roles and bindings. | `string` | n/a | yes |
| `sia` | SIA configuration. See [Service configuration objects](#service-configuration-objects). | `object` | `{ enable = false }` | no |
| `cds` | Cloud Discovery configuration. See [Service configuration objects](#service-configuration-objects). | `object` | `{ enable = false }` | no |
| `sca` | SCA configuration. `shared_resources` is required when `enable` is true. See [Service configuration objects](#service-configuration-objects). | `object` | `{ enable = false, shared_resources = null }` | no |
| `secrets_hub` | Secrets Hub configuration. See [Service configuration objects](#service-configuration-objects). | `object` | `{ enable = false }` | no |

Setting a service object to `null` is the same as omitting it: the default is used.

### Service configuration objects

#### SIA configuration

```hcl
sia = {
  enable = bool # Enable SIA. Defaults to false.
}
```

#### Cloud Discovery configuration

```hcl
cds = {
  enable = bool # Enable Cloud Discovery. Defaults to false.
}
```

#### SCA configuration

```hcl
sca = {
  enable           = bool   # Enable SCA. Defaults to false.
  shared_resources = object # The sca output of terraform-gcp-cce-commons. Required when enable = true.
}
```

`shared_resources` has the fields `project_id`, `project_number`, `organization_id`, `custom_role_id`, `workload_identity_pool_id`, `workload_identity_provider_id`, `target_service_account_email` and `identity_trusted_username`. Pass the commons output as-is.

#### Secrets Hub configuration

```hcl
secrets_hub = {
  enable = bool # Enable Secrets Hub. Defaults to false.
}
```

## Outputs

| Name | Description |
|------|-------------|
| `organization_onboarding_id` | The ID given to the Google Cloud organization in the Idira platform when it was connected through CCE. Returns `null` when no service is connected. |

## Examples

See the [examples](./examples) directory for complete, working examples:

- **[sia](./examples/sia/)** — SIA-enabled org-scope deployment
- **[cds](./examples/cds/)** — Cloud Discovery-enabled org-scope deployment
- **[sca](./examples/sca/)** — SCA-enabled org-scope deployment (with terraform-gcp-cce-commons)
- **[secrets_hub](./examples/secrets_hub/)** — Secrets Hub-enabled org-scope deployment

## Google Cloud required permissions

The Google Cloud principal (user or service account) running this module requires the following permissions.

### Deployment project permissions

```
iam.serviceAccounts.create
iam.serviceAccounts.delete
iam.serviceAccounts.get
iam.workloadIdentityPools.create
iam.workloadIdentityPools.delete
iam.workloadIdentityPools.get
iam.workloadIdentityPools.getAttestationRules
iam.workloadIdentityPoolProviders.create
iam.workloadIdentityPoolProviders.delete
iam.workloadIdentityPoolProviders.get
iam.serviceAccounts.setIamPolicy
serviceusage.services.enable
serviceusage.services.get
```

### Organization-level permissions

```
resourcemanager.organizations.getIamPolicy
resourcemanager.organizations.setIamPolicy
iam.roles.create
iam.roles.delete
iam.roles.get
```

The project-level permissions are covered by `roles/owner` or a custom role combining `roles/iam.workloadIdentityPoolAdmin`, `roles/iam.serviceAccountAdmin`, and `roles/serviceusage.serviceUsageAdmin`.

The organization-level permissions are covered by granting `roles/iam.organizationRoleAdmin` (for `iam.roles.*`) together with `roles/resourcemanager.organizationAdmin` or `roles/iam.securityAdmin` (for `resourcemanager.organizations.getIamPolicy` and `setIamPolicy`). `roles/resourcemanager.organizationPolicyAdmin` manages organization policy constraints and does not include `setIamPolicy`.

## Security considerations

### General

- **No long-lived keys**: Authentication is established via Workload Identity Federation using short-lived tokens — no service account keys are created or stored
- **Least privilege**: Each service gets its own custom IAM role with only the permissions that service needs. For example, the SIA role grants only `resourcemanager.projects.list/get` and `compute.instances.list/get`
- **Org-level isolation**: Custom IAM roles use random suffixes per deployment, preventing role ID collisions across multiple deployments in the same org

### For SIA

- **Attribute condition**: The SIA WIF provider enforces an `attribute_condition` that restricts access to the exact SIA AWS role ARN, preventing impersonation by other AWS principals. The SIA WIF → SA binding covers the whole pool and relies on this condition

### For Cloud Discovery and SCA

- **Subject scoping**: The Cloud Discovery and SCA WIF → SA bindings are scoped to each service's single isolated system user subject rather than the whole pool, so only that exact identity can impersonate the service account

### For Secrets Hub

- **Secrets Hub external ID**: The Secrets Hub WIF provider accepts only the Secrets Hub global role assumed with the external ID `<tenant_id>-<project_number>`. This prevents the confused deputy problem: another Idira tenant using the same Secrets Hub role cannot reach your organization, because its tenant ID produces a different external ID
- **Secrets Hub permissions**: Permissions limited to creating, updating, and managing secrets

### For CCE organization scanning

- **CCE pool scope**: The CCE `roles/iam.serviceAccountTokenCreator` binding covers the whole CCE pool, and the CCE OIDC provider has no `attribute_condition`. Any token from the CCE issuer with the allowed audience can use the CCE scan service account. The CCE org role also includes `iam.serviceAccounts.getAccessToken`

## Troubleshooting

### Issue: `terraform validate` fails after `terraform init`

**Solution**: Ensure the `google` provider and the Idsec Terraform Provider are declared in your root configuration. The module declares its own `required_providers` but the root config must also include them for a clean `validate` pass.

### Issue: Provider authentication errors

**Solution**: Ensure your Idsec Terraform Provider is correctly configured with valid Idira credentials. See the [Idsec Terraform Provider documentation](https://registry.terraform.io/providers/cyberark/idsec/latest/docs) for all supported auth methods.

### Issue: `Error: Error applying IAM policy for organization`

**Solution**: The principal running Terraform must have `resourcemanager.organizations.setIamPolicy` at the organization level. Verify the org-level permissions listed in [Google Cloud required permissions](#google-cloud-required-permissions) are granted.

### Issue: `Error creating Role: googleapi: Error 409: Role already exists`

**Solution**: A custom role with the same ID already exists in the organization, or was deleted recently. Google Cloud keeps a deleted custom role for 7 days (it can be undeleted during that time) and does not allow its ID to be reused for up to 37 days, so waiting a few minutes does not help. Check the role's state with `gcloud iam roles describe <role_id> --organization=<organization_id>`. Then either import the existing role into the Terraform state, or force a new suffix by replacing the module's `random_id` resource (for example `terraform apply -replace='module.sia[0].random_id.dpa_suffix'`). Replacing the suffix recreates all of that service's resources under new names.

## Versioning

This module follows [Semantic Versioning](https://semver.org/).

## Licensing

This repository is subject to the following licenses:
- **Idira Privileged Access Manager**: Licensed under the [Palo Alto Networks EULA](https://www.paloaltonetworks.com/legal)
- **Terraform templates**: Licensed under the Apache License, Version 2.0 ([LICENSE](LICENSE))

## Contributing

We welcome contributions! Please see our [Contributing Guidelines](CONTRIBUTING.md) for more details.

## Support

For issues related to this Terraform module, please open an issue in this repository.

For CCE platform support, please contact Idira Technical Support.

## About Palo Alto Networks

Idira is a product of Palo Alto Networks, a global cybersecurity leader that provides powerful solutions for managing privileged access and securing cloud environments. Learn more about Idira at [www.paloaltonetworks.com/idira](https://www.paloaltonetworks.com/idira).
