# Example: Cloud Discovery organization onboarding

Use this example to connect your Google Cloud organization to the Idira platform using the Connect Cloud Environments (CCE) service for the purpose of viewing the entitlements of its cloud services. Every project under the organization is included.

## What this example creates

### In Google Cloud

APIs enabled in the deployment project:

* `cloudresourcemanager.googleapis.com`
* `iamcredentials.googleapis.com`
* `iam.googleapis.com`

**For Cloud Discovery:**

* Organization-level custom IAM role: `cds_role_<suffix>` with permissions:
  - `resourcemanager.organizations.getIamPolicy`
  - `resourcemanager.folders.getIamPolicy`
  - `resourcemanager.projects.getIamPolicy`
  - `iam.roles.list`
* Service account in the deployment project: `cds-sa-<suffix>`, bound to the custom role through an organization-level IAM member binding
* Workload identity pool in the deployment project: `cds-pool-<suffix>`
* Workload identity pool provider: `cds-oidc-<suffix>`. It is OIDC-backed and trusts the Cloud Discovery identity application, so Cloud Discovery obtains short-lived Google Cloud credentials (no long-lived keys)
* Workload identity bindings to the service account, scoped to the single isolated Cloud Discovery system user subject and not to the whole pool. They grant `roles/iam.workloadIdentityUser` and `roles/iam.serviceAccountTokenCreator`. The subject is `CDS_ISOLATED_SYSTEM_USER_FOR_GCP_<TENANT>_<ORG>`, where `<TENANT>` is the last 12 characters of the Idira tenant ID in uppercase and `<ORG>` is the last 12 characters of the organization ID

**For CCE scan:**

* Organization-level custom IAM role: `org_resource_viewer_<suffix>` with org-wide resource listing and folder/tag viewing permissions
* Service account in the deployment project: `cce-scan-sa-<suffix>`
* Workload identity pool in the deployment project: `cce-wif-pool-<wif_suffix>` (OIDC-backed)
* OIDC workload identity pool provider: `cce-wif-provider-<wif_suffix>`, which trusts the CCE service

### In Idira

* Your Google Cloud organization, added to CCE using the `idsec_cce_gcp_organization` resource
* The Cloud Discovery service, added to the organization

## Prerequisites

* Terraform >= 1.8.5
* Google Cloud credentials configured via Application Default Credentials (`gcloud auth application-default login`)
* An Idira tenant with Cloud Discovery enabled, and credentials for the Idsec Terraform Provider
* The principal running Terraform needs the permissions listed in [Google Cloud required permissions](../../README.md#google-cloud-required-permissions) in the root README

## Usage

1. Configure the Idsec Terraform Provider with your Idira tenant credentials. See the [Idsec Terraform Provider documentation](https://registry.terraform.io/providers/cyberark/idsec/latest/docs).

    ```bash
    export IDSEC_AUTH_METHOD="identity"
    export IDSEC_SUBDOMAIN="your-tenant-subdomain"
    export IDSEC_USERNAME="user@cyberark.cloud"
    export IDSEC_SECRET='your-password'
    ```

    Or, for a service user:

    ```bash
    export IDSEC_AUTH_METHOD="identity_service_user"
    export IDSEC_SUBDOMAIN="your-tenant-subdomain"
    export IDSEC_SERVICE_USER="service-user@cyberark.cloud"
    export IDSEC_SERVICE_TOKEN='your-service-token'
    ```

2. In the `examples/cds` folder, copy the `terraform.tfvars.example` file and name the copy `terraform.tfvars`. The file contains the `project_id` and `organization_id` variables. If your configuration already has a `terraform.tfvars` file, add these two variables to it instead. Then replace the values:

    * `project_id`: replace `my-deployment-project-id` with your deployment project ID.
    * `organization_id`: replace `organization-id` with your numeric Google Cloud organization ID. To find it, run `gcloud organizations list`.

3. In the same folder, run:

    ```bash
    terraform init
    terraform plan
    terraform apply
    ```

## Example output

```
Outputs:

organization_onboarding_id = "a1b2c3d4-e5f6-7890-abcd-ef1234567890"
```

## Remove Cloud Discovery

To remove only Cloud Discovery, use the same configuration and state you connected with, set `cds = { enable = false }` in `main.tf` and run `terraform apply`. Other services connected with the same configuration stay connected.

## Remove your organization

Run `terraform destroy` only if you want to remove your Google Cloud organization completely. It removes your organization from CCE and deletes all the Google Cloud resources created for the connected services, not only those created for Cloud Discovery.

## Next steps

* Review the [main module documentation](../../README.md) for all configuration options
* See the [sia](../sia/), [sca](../sca/) and [secrets_hub](../secrets_hub/) examples for the other services
