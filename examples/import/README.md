# Import example: adopt an existing Google Cloud organization connection

Use this example when your Google Cloud organization is **already connected to CCE programmatically** (through the API or a script) and you want to manage it with this module from now on, **without recreating or renaming anything**.

**Note**: Only programmatic connections can be adopted. Connections created in the Connect Cloud Environments UI cannot.

The import is made up of two parts:

| File | What it is | Keep it? |
|------|-----------|----------|
| `main.tf` | The module call that includes `adopt_existing`, which tells the module which resources already exist and what they are called. | **Yes, permanently.** |
| `imports.tf` | One-time `import` blocks that hand the existing resources over to the module. | **No.** Delete it after the first successful `apply`. |

## How it works

The module does not import anything by itself, which keeps it compatible with Terraform 1.8. From `adopt_existing` it resolves the existing names, uses them instead of generating new ones, and outputs the import ID of every adopted resource as `import_ids`. Each block in `imports.tf` reads its ID from that output, and runs only when its part is adopted (its `for_each` is empty otherwise).

## Before you start

You need:

* **Terraform** >= 1.8.5, **Google Cloud credentials** (`gcloud auth application-default login`) and **Idira tenant credentials** for the Idsec Terraform Provider — same as the [sia](../sia/) example.
* **The onboarding ID**: the ID given to the Google Cloud organization in the Idira platform when it was connected through CCE. Find it in the Connect Cloud Environments UI, or using the CCE API.
* **The CCE scan service account email and workload identity pool ID** of that connected Google Cloud organization. CCE does not return them, so look them up in the deployment project (replace `my-deployment-project-id` with your own deployment project ID):

    ```bash
    gcloud iam service-accounts list --project my-deployment-project-id --filter="email~^cce-scan-sa-"
    gcloud iam workload-identity-pools list --project my-deployment-project-id --location global --filter="name~cce-wif-pool-"
    ```

* **The connected services.** Enable each of them on the module (`sia` is called `dpa` in CCE). You can also enable new services; the module creates them (see [Import selected services](#import-selected-services)).



## Steps

1. **Add the files to your configuration:**

    1. Copy `main.tf`, `variables.tf`, `outputs.tf` and `imports.tf` from the downloaded module into your Terraform configuration.  
    If you already have a block for this module:  
          1. Copy only the `imports.tf`  
          1. Add the service settings and the `adopt_existing` block from `main.tf` to your existing block.
    1. In `main.tf`, set `source = "cyberark/cce-organization/gcp"`. The example uses a relative path (`../../`) that works only inside this repository.
    1. `imports.tf` refers to the module by the name `gcp_org_cce`. If your module block has a different name, replace every `gcp_org_cce` in `imports.tf` with that name.

2. **Fill in your values:** copy `terraform.tfvars.example` to `terraform.tfvars` and edit it.

3. **Plan and review:**

    ```bash
    terraform init
    terraform plan
    ```

    Every existing resource shows **`will be imported`**. Check that the summary has `0 to destroy` and that no Google Cloud resource is replaced:

    ```
    Plan: 17 to import, 4 to add, 1 to change, 0 to destroy.
    ```

    (A connection with SIA: the onboarding, 7 CCE and 9 SIA resources. Adopting Secrets Hub adds its 9 resources.)

    - *to add*: `random_id`, `random_uuid` and `time_sleep` have no cloud counterpart and are always created; their values are not used for adopted resources. Services you newly enabled are also created here.
    - *to change*: the CCE onboarding (`idsec_cce_gcp_organization`) shows an in-place update that writes its configuration into the Terraform state. Its values are the ones it already has.

4. **Apply:**


    ```bash
    terraform apply
    ```
    
    > `apply` converts the connection from `programmatic` to `terraform_provider` in CCE (the module sets `onboarding_type` for you when `onboarding_id` is set), after which it can be managed only through Terraform. 
    `plan` alone changes nothing in CCE (checked with Idsec Terraform Provider `0.16.0`). The module checks everything it can before that happens, and fails without importing anything when adoption cannot succeed. See [What `plan` checks](#what-plan-checks).


5. **Delete `imports.tf`.** The resources are in the Terraform state now, so the import blocks have no further effect. Run `terraform plan` once more: it should show `No changes`.

6. **Keep `adopt_existing`** in the module call. The module keeps resolving the existing resource names from it; removing it makes the module generate new names and replace the resources.

## What `plan` checks

Before anything is imported, `plan` checks that:

- The connection is programmatic.
- Every connected service is enabled in your module call (for example `enable_sia = true`). A service that is not enabled would be removed from the connection.
- `adopt_existing.services` includes `cce` and every connected service, and lists only services that are enabled.
- `adopt_existing.cce` is set when `cce` is adopted.
- Every resource name can be resolved. See [Names that do not follow the module convention](#names-that-do-not-follow-the-module-convention) and [CDS](#cds).

If a check fails, `plan` stops and nothing is imported.

## Import selected services

### Per service

`adopt_existing.services` lists the services whose resources already exist: `cce`, `sia`, `cds`, `sca`, `secrets_hub`. It defaults to `cce` plus every enabled service. Any enabled service that is **not** listed is created by the module, with new names.

For example, the organization is connected with SIA, and you want to keep it and add CDS:

```hcl
module "gcp_org_cce" {
  source          = "cyberark/cce-organization/gcp"
  project_id      = "my-deployment-project-id"
  organization_id = "organization-id"

  sia = { enable = true }
  cds = { enable = true } # new: created by the module

  adopt_existing = {
    enabled       = true
    onboarding_id = "a1b2c3d4-e5f6-7890-abcd-ef1234567890"
    services      = ["cce", "sia"] # already exist: imported
    cce = {
      target_service_account_email = "cce-scan-sa-1a2b3c4d@my-deployment-project-id.iam.gserviceaccount.com"
      workload_identity_pool_id    = "cce-wif-pool-5e6f7a8b"
    }
  }
}
```

Keep `imports.tf` unchanged: the CDS import blocks do nothing because CDS is not adopted. After `apply`, the connection has both services.

When you adopt a connection, `services` must include `cce` and every connected service, so the connection keeps pointing at its existing resources.

You can also adopt Google Cloud resources **without a connection**: omit `onboarding_id`, and the module creates a new connection for them. CCE then has no stored names to read, so give the names through `adopt_existing.overrides` (`sia_suffix`, `secrets_hub_suffix`) or `adopt_existing.names`. CDS names are always given in `adopt_existing.names.cds` (see [CDS](#cds)).

Without `onboarding_id` the module adds a **new** connection to CCE. If the organization is already connected, CCE rejects it with `409 Conflict` (`entity already exists`), so set `onboarding_id` instead.

### Per resource

To have the module create a single resource instead of importing it, for example a service account that was deleted, **delete its import block** from `imports.tf`. The module creates it under the adopted name. A resource that still exists in Google Cloud must keep its import block; otherwise creating it fails because the name is taken.

> **Do not delete the import block of a resource that exists.** For a named resource (the service account, pool, provider or role) the plan shows it as a create, and for the CDS service account it also shows its two service account bindings as `destroy` and `create`. `apply` then destroys those bindings first and fails afterwards with `409 already exists`, which leaves the service account without them until they are added back. Read the plan before applying: `to destroy` next to a resource you meant to import is the sign. A binding or a project API is different: creating one that already exists succeeds and changes nothing.

## Names that do not follow the module convention

Names are resolved in this order:

1. `adopt_existing.names`, if you set it;
2. the names CCE stored for the connection (the service accounts, workload identity pools and providers of SIA, CDS and Secrets Hub);
3. the module naming convention, from the resource suffix (for example `idira-sia-sa-<suffix>` gives `idira_sia_role_<suffix>`, and `secretshub-sa-<suffix>` gives `secretshub_gsm_access_<suffix>`), or from `adopt_existing.overrides.<service>_suffix`.

CCE does not store the custom role IDs or the CCE workload identity pool provider ID. If yours do not follow the convention, set them in `names`; `plan` fails and lists every name it cannot resolve (for example `sia.role_id`):

```hcl
  adopt_existing = {
    # ...
    names = {
      cce = { provider_id = "my-cce-provider", role_id = "my_cce_scan_role" }
      sia = { role_id = "my_sia_role" }
      secrets_hub = { role_id = "my_secrets_hub_role" }
    }
  }
```

This section is about the CCE and SIA names; CDS names are described in [CDS](#cds). Only names are adopted as-is. Settings such as role titles, descriptions, permissions, and display names are managed by the module: where an existing resource differs, `plan` shows an in-place update to the module's values.

## CDS

CDS names are **never read from CCE and never derived** from a naming convention. A CDS connection made with the manual guide, the Infra Manager module or this module names its resources differently, so you supply the names of the resources you want to import in `adopt_existing.names.cds`:

| Name | Required | Used for |
|------|----------|----------|
| `service_account_id` | Yes | CDS service account (the part before `@`) |
| `pool_id` | Yes | Workload identity pool |
| `provider_id` | Yes | Workload identity pool provider |
| `identity_username` | Yes | The CDS isolated user (`CDS_ISOLATED_SYSTEM_USER_FOR_GCP_...`). Used **exactly as given** for the service account bindings and as the `identityUsername` sent to CCE, so a manual connection that registered the full organization ID keeps it. |
| `role_id` | Yes, with a connection | CDS custom role |

**With a connection** (`onboarding_id` is set), you supply **all five**, including the custom role that CCE does not manage, and `plan` fails without any of them. **Without a connection, every name is optional.** See [CDS partial import](#cds-partial-import).

The three project APIs are always imported. The two service account bindings are imported when the service account, the pool and the username are all supplied.

The custom role's organization binding is built from the role and the service account, so it needs no input of its own. Once imported, the module manages the role like every other resource: where your role differs from the module's (title, description, permissions), `plan` shows an in-place update to the module's values, never a replacement.

Manual connections (names from the onboarding guide, for `UNIQUE_ID` `b0083989`):

```hcl
names = {
  cds = {
    service_account_id = "cds-account-b0083989"
    pool_id            = "cds-wif-pool-b0083989"
    provider_id        = "cds-identity-b0083989"
    identity_username  = "CDS_ISOLATED_SYSTEM_USER_FOR_GCP_0A73F3FDB008_592221633989"
    role_id            = "CDSCustomRoleb0083989"
  }
}
```

Infra Manager (`cds/0.0.1`) module, where the names carry the short onboarding ID and a random suffix:

```hcl
names = {
  cds = {
    service_account_id = "cds-sa-8dd9b91c3f-d3a4972a"
    pool_id            = "cds-pool-8dd9b91c3f-d3a4972a"
    provider_id        = "cds-oidc-8dd9b91c3f-d3a4972a"
    identity_username  = "CDS_ISOLATED_SYSTEM_USER_FOR_GCP_0A73F3FDB008_592221633989"
    role_id            = "cds_role_8dd9b91c3f_d3a4972a"
  }
}
```

Keep `imports.tf` unchanged: a block does nothing for a resource you did not supply.

### CDS partial import

Without an onboarding ID you can supply only some of the names. What you supply is imported under that exact name; every other CDS resource is **created** under the regular Terraform name.

```hcl
names = {
  cds = {
    service_account_id = "cds-account-b0083989" # imported
    # pool, provider, role: not supplied, so the module creates them
  }
}
```

Some resources only exist together:

| Resource | Imported only when you also supplied |
|----------|--------------------------------------|
| Provider | The pool (`provider_id` needs `pool_id`; `plan` fails otherwise) |
| Org binding | The role and the service account |
| Service account bindings | The service account, the pool and `identity_username` |

A binding that points at a resource the module creates cannot exist yet, so it is created too.

## Cleanup

```bash
terraform destroy
```

This destroys the adopted resources and removes the connection from CCE, like any resource managed by the module.
