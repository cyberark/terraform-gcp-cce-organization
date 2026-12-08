# Example: SCA organization onboarding

Use this example to connect your Google Cloud organization to the Idira platform using the Connect Cloud Environments (CCE) service for the purpose of setting up secure access to its cloud services. Every project under the organization is included.

## What this example creates

The resources for the Secure Cloud Access (SCA) service are created by the [terraform-gcp-cce-commons](https://registry.terraform.io/modules/cyberark/cce-commons/gcp) module, and its `sca` output is passed to the terraform-gcp-cce-organization module as `sca.shared_resources`.

### In Google Cloud

APIs enabled in the deployment project:

* `cloudresourcemanager.googleapis.com`
* `iamcredentials.googleapis.com`
* `iam.googleapis.com`
* `sts.googleapis.com`

**For SCA (created by terraform-gcp-cce-commons):**

* Organization-level custom IAM role: `sca_custom_role_<suffix>` with the SCA permissions defined in terraform-gcp-cce-commons
* Service account in the deployment project: `sca-account-<suffix>`
* Workload identity pool in the deployment project: `sca-wif-pool-<suffix>`
* OIDC workload identity pool provider: `sca-identity-<suffix>`, which trusts the SCA identity issuer of your Idira tenant
* `roles/iam.serviceAccountTokenCreator` and `roles/iam.workloadIdentityUser` on the service account, scoped to the single isolated SCA system user subject and not to the whole pool. The subject is `SCA_ISOLATED_SYSTEM_USER_FOR_GCP_<TENANT><ORG>`, where `<TENANT>` is the last 4 characters of the Idira tenant ID in uppercase and `<ORG>` is the last 4 characters of the organization ID

**For SCA (created by this module):**

* Organization-level IAM member binding that grants the SCA service account the SCA custom role. This is the only SCA resource this module creates; it passes the other shared resources through to CCE

**For CCE scan:**

* Organization-level custom IAM role: `org_resource_viewer_<suffix>` with org-wide resource listing and folder/tag viewing permissions
* Service account in the deployment project: `cce-scan-sa-<suffix>`
* Workload identity pool in the deployment project: `cce-wif-pool-<wif_suffix>` (OIDC-backed)
* OIDC workload identity pool provider: `cce-wif-provider-<wif_suffix>`, which trusts the CCE service

### In Idira

* Your Google Cloud organization, added to CCE using the `idsec_cce_gcp_organization` resource
* The SCA service, added to the organization (service version `0.0.1`)

## Prerequisites

* Terraform >= 1.8.5
* Google Cloud credentials configured via Application Default Credentials (`gcloud auth application-default login`)
* An Idira tenant with SCA enabled, and credentials for the Idsec Terraform Provider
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

2. In the `examples/sca` folder, copy the `terraform.tfvars.example` file and name the copy `terraform.tfvars`. The file contains the `project_id` and `organization_id` variables. If your configuration already has a `terraform.tfvars` file, add these two variables to it instead. Then replace the values:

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

## Remove SCA

To remove only SCA, set `sca = { enable = false }` in the `gcp_org_cce` module block and run `terraform apply`. Then set `sca = { enable = false }` in the `gcp_commons` module block and run `terraform apply` again to delete the shared SCA resources. Other services connected with the same configuration stay connected.

## Remove your organization

Run `terraform destroy` only if you want to remove your Google Cloud organization completely. It removes your organization from CCE and deletes all the Google Cloud resources created for the connected services, including the shared SCA resources.

## Next steps

* Review the [main module documentation](../../README.md) for all configuration options
* See the [sia](../sia/), [cds](../cds/) and [secrets_hub](../secrets_hub/) examples for the other services
