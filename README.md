# Stream Security - Azure tenant integration with Terraform

Connects a Microsoft Entra ID tenant to Stream Security: grants Stream Security read access to the tenant, management groups or subscriptions, sends their activity logs (and optionally Entra ID, Key Vault, Storage and flow logs) to it, and writes the install records Stream Security reads to confirm the connection.

## Usage

```hcl
provider "azurerm" {
  subscription_id     = "00000000-0000-0000-0000-000000000000"
  storage_use_azuread = true
  features {}
}

# Reads STREAMSEC_HOST, STREAMSEC_WORKSPACE_ID and STREAMSEC_API_TOKEN from the environment.
provider "streamsec" {}

module "stream_security" {
  source  = "streamsec-terraform/azure-tenant/streamsec"
  version = "~> 2.0"

  display_name = "Contoso"
  location     = "eastus"
}
```

It needs Terraform 1.7 or later. The azurerm, azuread and azapi providers sign in as whoever runs Terraform (Azure CLI or `ARM_*` environment variables). azurerm 4.x needs a subscription, `subscription_id` in its provider block or the `ARM_SUBSCRIPTION_ID` environment variable: the Event Hubs and the collectors go in it. Set `storage_use_azuread = true` in the azurerm provider block (or `ARM_STORAGE_USE_AZUREAD=true`): each collector's storage account allows no shared key, and azurerm 4.x reads its queue and static website properties from the storage data plane with a shared key unless told to use Entra ID, so the apply fails with 403 KeyBasedAuthenticationNotPermitted. With Entra ID those reads need `Microsoft.Storage/storageAccounts/queueServices/read` and `blobServices/read`, which Owner and Contributor have; no storage data role is needed.

[`examples/`](examples) has a configuration for each case: [`basic`](examples/basic), [`tenant`](examples/tenant), [`management-groups`](examples/management-groups), [`subscriptions`](examples/subscriptions), [`own-hub`](examples/own-hub) and [`multi-region`](examples/multi-region).

## What Stream Security reads

| `scope` | Stream Security gets Reader at | Subscriptions it scans |
|---------|--------------------------------|------------------------|
| `tenant` (default) | the Tenant Root Group | every subscription, except `excluded_subscription_ids`; new ones too while `auto_onboard` is true |
| `management_groups` | each group in `management_group_ids` | every subscription under them, except `excluded_subscription_ids`; new ones too while `auto_onboard` is true. The azurerm provider's subscription must be under one of them when an Event Hub is created. |
| `subscriptions` | each subscription in `subscription_ids` | those subscriptions. The azurerm provider's subscription must be one of them when an Event Hub is created. |

## Sign-in

By default Stream Security signs in with its own multitenant app: the module adds the app's service principal to the tenant and deletes it, with every consent on it, on destroy or on a move to `own_app`. If the service principal was already there before Terraform, for example through Stream Security's consent link, set `stream_app_consented = true`: the module then reads it and leaves it, also on destroy. Without it the apply fails with `already exists` and leaves the service principal as it is; set `stream_app_consented` then, and don't import the service principal, as Terraform would delete an imported one on destroy. Once Terraform has added the service principal, turning `stream_app_consented` on stops the plan. With `own_app = {}` it signs in with a new single-tenant app registration instead, with a secret rotated every 180 days; with `own_app = { client_id = "..." }` and `own_app_client_secret`, with an existing one. Terraform sends that app's client ID and secret to Stream Security.

Either app gets these Microsoft Graph application permissions, consented by Terraform: Directory.Read.All, AuditLog.Read.All, Policy.Read.All, UserAuthenticationMethod.Read.All, IdentityRiskEvent.Read.All, IdentityRiskyUser.Read.All, SecurityEvents.Read.All and SecurityIncident.Read.All. If the app already has some of them with admin consent, such as Stream Security's app consented through its consent link, list those in `graph_permissions_granted`: Azure refuses a grant that already exists, so Terraform grants only the others and leaves those as they are. List only grants made outside Terraform: listing a permission that Terraform granted makes the next apply delete that grant, which revokes the permission. Listing grants never removes the service principal, so it also works after an apply that could not grant them. A new app registration (`own_app = {}`) has no grants yet, so `graph_permissions_granted` stays empty with it.

## Real-time logs

| `realtime` | Activity logs | Collector |
|------------|---------------|-----------|
| `stream` (default) | sent to Stream Security's Event Hub `lightlytics-cloud-events` in `location`, by a `streamsec-activity-<short_id>` diagnostic setting in each subscription | reads that Event Hub |
| `own` | already sent by you to your Event Hub in `own_hub` | reads your Event Hub with its own `streamsec` consumer group |
| `off` | not sent | none, unless Entra ID logs, `regions` or flow logs need one |

With the `tenant` and `management_groups` scopes, an Azure Policy assignment `streamsec-<short_id>` at each group creates the `streamsec-activity-<short_id>` setting: in existing subscriptions on apply, and in subscriptions that join later. Excluded subscriptions are left out. With the `subscriptions` scope, Terraform creates the setting in each subscription. Each remediation, here and for Key Vault and Storage logs, runs once, on the first apply that finds its subscription enabled: Azure allows no changes in a disabled subscription. A subscription that moves to another group, or whose groups are reordered, is not remediated again. In a disabled subscription Terraform keeps the remediations this connection already ran there, so the plan does not change, and holds back new ones, such as for a new Event Hub or log policy, until the subscription is enabled again. To find them, every plan after the first reads the remediations of each disabled subscription in scope, except excluded ones. If that read fails in a subscription, for example because the `Microsoft.PolicyInsights` resource provider is not registered there, add the subscription to `excluded_subscription_ids`. Turning a log policy off and on again, or removing a region and adding it back, while a subscription is disabled makes the next apply run that remediation there, which Azure refuses until the subscription is enabled or excluded. With the `subscriptions` scope, list enabled subscriptions only, as Azure refuses the setting and the install records in a disabled one; a listed subscription disabled later is left as it is. While it is disabled, `realtime` can't change from `stream`, as Azure refuses to remove its setting. To keep its install records as they are, every plan after the first reads the deployments of each disabled listed subscription, and a settings change, such as to `entra_logs`, reaches its records on the first apply after it is enabled again.

Each policy assignment, here and for Key Vault and Storage logs, has its own system-assigned identity. Terraform grants it the role `Stream Security list Event Hub keys <short_id>` on the Event Hub's authorization rule, and at the assignment's scope a role that lets a remediation create diagnostic settings that send to that Event Hub: for activity logs, the custom role `Stream Security activity-log policy <short_id> <group>` at each group, with only the actions the install wizard's policy uses (`modules/activity-logs/policy.json`); for Key Vault and Storage logs, the custom role `Stream Security resource-log policy <short_id> <group or subscription ID>`, one at each management group or subscription they are assigned at and shared by the three policies, with the same actions. Each policy names its custom role in `roleDefinitionIds`, not Monitoring Contributor or Contributor.

Stream Security's resources go in the resource group `streamsec-<short_id>`, and the main Event Hubs namespace is tagged `streamsec-connection = <short_id>`, which is how Stream Security finds it. Each entry of `regions` adds an Event Hub and collector in another region, or a collector reading your Event Hub in that entry's `own_hub`.

## Entra ID logs

`entra_logs = {}` creates the `streamsec-entra` diagnostic setting, which sends AuditLogs and SignInLogs, plus any `categories`, to the main Event Hub (yours with `realtime = "own"`). ProvisioningLogs is not supported. With `realtime = "off"`, Stream Security's Event Hub is still created, for the Entra ID logs only. The app also gets Monitoring Reader on the Entra ID diagnostic settings, so Stream Security can check the setting. With `from_own_hub = true` your Event Hub already gets the logs and no setting is created.

## Key Vault, Storage and flow logs

`key_vault_logs`, `storage_blob_logs` and `storage_file_logs` each assign an Azure Policy per region, which sends the logs of every Key Vault or Storage Account in that region to the region's Event Hub. The policies are assigned at each management group (`tenant` and `management_groups` scopes) or in each subscription (`subscriptions` scope), and existing resources are remediated on apply. A setting that sends elsewhere does not count, so when a region's Event Hub changes (`own_hub`, or `realtime` between `"stream"` and `"own"`) or its location changes, the next apply remediates again and the settings move to the new Event Hub or reach the resources in the new location. Excluded subscriptions are left out. They need an Event Hub: `realtime = "stream"` or `"own"`, or `regions`.

With the `subscriptions` scope, their policy definitions are created in the azurerm provider's subscription, and Azure assigns a definition only within the scope it is defined in. So Key Vault and Storage logs then work only when `subscription_ids` lists just that subscription. To send them from more subscriptions, use the `management_groups` scope.

`flow_logs`, and `flow_logs` in an entry of `regions`, deploy a function app in that region that reads the flow logs from the storage account they are written to.

## How Stream Security confirms the install

Once everything else exists, the module writes install records: empty ARM deployments named `streamsec-<short_id>` at each management group (or each subscription), plus `streamsec-<short_id>-policy` at each group when `realtime` is `stream`, and `streamsec-<short_id>-hub` and `streamsec-<short_id>-activity` in the subscriptions they describe with the `subscriptions` scope. Anyone with Reader can read them, so they hold no credentials: only the connection token that ties them to this connection, the template version, and which Event Hub is used. Then Terraform acknowledges the connection, and Stream Security starts reading.

To scan the tenant's VMs for vulnerabilities without agents, add [`modules/volume-scanner`](modules/volume-scanner) with this module's `connection_id` as its `account_id`; [`examples/tenant`](examples/tenant) shows both. [`modules/volume-scanner-hub-access`](modules/volume-scanner-hub-access) and [`examples/volume-scanner-hub`](examples/volume-scanner-hub) cover scanning several subscriptions from one scanner.

## Importing a connection

If the state lost this module's connection, for example after `terraform state rm`, add `import` blocks with the connection id for `module.<name>.streamsec_azure_connection.this` and `module.<name>.streamsec_azure_connection_ack.this`, then run `terraform plan`. Any Azure resource of the module the state lost too needs its own `import` block, or the apply fails as it already exists. The `terraform import` command can't evaluate this module: it reads `plantimestamp()`, which is known only during a plan. With `realtime = "off"` and only `regions` or flow logs, the first plan after the import also turns the connection's `collector` on, which updates the collectors once with the same token.

## Required roles

Whoever applies needs:

- In Entra ID, Privileged Role Administrator or Global Administrator, to grant the Microsoft Graph application permissions.
- In Azure, Owner (or Contributor and User Access Administrator) at the scope: the Tenant Root Group, each management group or each subscription, and on the azurerm provider's subscription. At the Tenant Root Group that takes a Global Administrator who has [elevated access](https://learn.microsoft.com/azure/role-based-access-control/elevate-access-global-admin).
- With `entra_logs`, Global Administrator or Security Administrator to create the Entra ID diagnostic setting, and User Access Administrator at the root scope `/` (a Global Administrator with elevated access) to grant Monitoring Reader on it.

## Upgrading from 1.x

Version 2.0 replaces the root module. The 1.x inputs `subscriptions`, `create_app_reg`, `app_reg_client_secret`, `app_reg_display_name`, `app_reg_description`, `app_reg_token_display_name` and `rotation_days` are gone, and `connection_id` replaces the `account_id` output.

To stay on 1.x, pin the module:

```hcl
module "stream_security" {
  source  = "streamsec-terraform/azure-tenant/streamsec"
  version = "~> 1.0"
  # ...
}
```

Moving a tenant connected with 1.x to 2.x is not supported: Stream Security refuses a second connection for the same tenant. So with the state of a 1.x connection, `terraform plan` on 2.x stops with "Instance cannot be destroyed" for `streamsec_azure_tenant.this`, and nothing is changed in Azure, in Stream Security or in the state. Pin `version = "~> 1.0"` again to keep managing the connection; don't work around the error with `-target` or `terraform state rm`.

The submodules used with 1.x (`modules/real-time-events`, `modules/flowlogs`, `modules/diagnostic-policy-kv`, `modules/diagnostic-policy-sa`, `modules/diagnostic-policy-sa-files` and `modules/volume-scanner*`) keep working as before: with 1.x inputs they plan the same resources. The one difference is in `modules/flowlogs`, whose function app shows its `API_TOKEN` setting as (sensitive value). For a deployment made with 1.x, the first plan shows that as an in-place update of the function app, which Terraform records in the state without calling Azure.

## What Terraform leaves in Azure

Azure Policy creates these diagnostic settings, not Terraform, so Terraform never removes them:

- `streamsec-activity-<short_id>` in each subscription, with the `tenant` and `management_groups` scopes.
- `streamsec-diag-kv-<region key>` on each Key Vault, `streamsec-diag-sa-<region key>` on each Storage Account's blob service and `streamsec-diag-sa-files-<region key>` on its file service, where `<region key>` is `main` for `location` and each key of `regions`.

They stay in three cases. The 1.x modules and the Azure install wizard leave them the same way.

- `terraform destroy`: in every subscription. They point at an Event Hub that no longer exists, so they send nothing.
- A subscription added to `excluded_subscription_ids` later: the settings already in it stay, and keep sending its logs to Stream Security's Event Hub.
- `realtime` changed from `"stream"` to `"off"` with the `tenant` or `management_groups` scope: `streamsec-activity-<short_id>` stays in each subscription. It keeps sending activity logs to Stream Security's Event Hub while that exists (it stays for `entra_logs`), and nothing once it is gone.

To remove them after `terraform destroy`, run this once per region key, with the `short_id` output saved before the destroy: destroy removes the outputs. For subscriptions excluded later, set `subscriptions` to their IDs instead, for example `subscriptions="00000000-0000-0000-0000-000000000000"`.

```sh
region_key=main
short_id=$(cat short_id.txt)  # saved before terraform destroy: terraform output -raw short_id > short_id.txt
subscriptions=$(az account list --query "[].id" -o tsv)
for subscription in $subscriptions; do
  az monitor diagnostic-settings subscription delete --name "streamsec-activity-$short_id" --subscription "$subscription" --yes
  for vault in $(az keyvault list --subscription "$subscription" --query "[].id" -o tsv); do
    az monitor diagnostic-settings delete --resource "$vault" --name "streamsec-diag-kv-$region_key"
  done
  for account in $(az storage account list --subscription "$subscription" --query "[].id" -o tsv); do
    az monitor diagnostic-settings delete --resource "$account/blobServices/default" --name "streamsec-diag-sa-$region_key"
    az monitor diagnostic-settings delete --resource "$account/fileServices/default" --name "streamsec-diag-sa-files-$region_key"
  done
done
```

After changing `realtime` from `"stream"` to `"off"`, remove the activity settings only:

```sh
short_id=$(terraform output -raw short_id)
for subscription in $(az account list --query "[].id" -o tsv); do
  az monitor diagnostic-settings subscription delete --name "streamsec-activity-$short_id" --subscription "$subscription" --yes
done
```

The remediations stay too: `streamsec-<short_id>-activity`, and `remediate-kv-diag-<region key>-<short_id>-<destination>`, `remediate-sa-diag-<region key>-<short_id>-<destination>` and `remediate-sa-file-<region key>-<short_id>-<destination>`, in each subscription. They are records of finished tasks and do nothing.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.7 |
| <a name="requirement_azapi"></a> [azapi](#requirement\_azapi) | >= 2.0 |
| <a name="requirement_azuread"></a> [azuread](#requirement\_azuread) | >= 2.53.1 |
| <a name="requirement_azurerm"></a> [azurerm](#requirement\_azurerm) | >= 4.23 |
| <a name="requirement_streamsec"></a> [streamsec](#requirement\_streamsec) | >= 1.18.0 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_azapi"></a> [azapi](#provider\_azapi) | >= 2.0 |
| <a name="provider_azuread"></a> [azuread](#provider\_azuread) | >= 2.53.1 |
| <a name="provider_azurerm"></a> [azurerm](#provider\_azurerm) | >= 4.23 |
| <a name="provider_streamsec"></a> [streamsec](#provider\_streamsec) | >= 1.18.0 |
| <a name="provider_terraform"></a> [terraform](#provider\_terraform) | n/a |

## Modules

| Name | Source | Version |
|------|--------|---------|
| <a name="module_access"></a> [access](#module\_access) | ./modules/access | n/a |
| <a name="module_activity_logs"></a> [activity\_logs](#module\_activity\_logs) | ./modules/activity-logs | n/a |
| <a name="module_entra_logs"></a> [entra\_logs](#module\_entra\_logs) | ./modules/entra-logs | n/a |
| <a name="module_flow_logs"></a> [flow\_logs](#module\_flow\_logs) | ./modules/flowlogs | n/a |
| <a name="module_hub"></a> [hub](#module\_hub) | ./modules/realtime-hub | n/a |
| <a name="module_key_vault_logs"></a> [key\_vault\_logs](#module\_key\_vault\_logs) | ./modules/diagnostic-policy-kv | n/a |
| <a name="module_own_app"></a> [own\_app](#module\_own\_app) | ./modules/own-app | n/a |
| <a name="module_report_back"></a> [report\_back](#module\_report\_back) | ./modules/report-back | n/a |
| <a name="module_storage_blob_logs"></a> [storage\_blob\_logs](#module\_storage\_blob\_logs) | ./modules/diagnostic-policy-sa | n/a |
| <a name="module_storage_file_logs"></a> [storage\_file\_logs](#module\_storage\_file\_logs) | ./modules/diagnostic-policy-sa-files | n/a |
| <a name="module_stream_app"></a> [stream\_app](#module\_stream\_app) | ./modules/stream-app | n/a |

## Resources

| Name | Type |
|------|------|
| [azapi_resource_action.remediation](https://registry.terraform.io/providers/azure/azapi/latest/docs/resources/resource_action) | resource |
| [azurerm_resource_group.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/resource_group) | resource |
| [azurerm_role_definition.list_keys](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/role_definition) | resource |
| [azurerm_role_definition.resource_policy](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/role_definition) | resource |
| [streamsec_azure_connection.this](https://registry.terraform.io/providers/streamsec-terraform/streamsec/latest/docs/resources/azure_connection) | resource |
| [streamsec_azure_connection_ack.this](https://registry.terraform.io/providers/streamsec-terraform/streamsec/latest/docs/resources/azure_connection_ack) | resource |
| [streamsec_azure_tenant.this](https://registry.terraform.io/providers/streamsec-terraform/streamsec/latest/docs/resources/azure_tenant) | resource |
| [terraform_data.connection_created](https://registry.terraform.io/providers/hashicorp/terraform/latest/docs/resources/data) | resource |
| [azapi_resource_list.records](https://registry.terraform.io/providers/azure/azapi/latest/docs/data-sources/resource_list) | data source |
| [azapi_resource_list.remediations](https://registry.terraform.io/providers/azure/azapi/latest/docs/data-sources/resource_list) | data source |
| [azuread_application_published_app_ids.well_known](https://registry.terraform.io/providers/hashicorp/azuread/latest/docs/data-sources/application_published_app_ids) | data source |
| [azuread_service_principal.msgraph](https://registry.terraform.io/providers/hashicorp/azuread/latest/docs/data-sources/service_principal) | data source |
| [azurerm_client_config.current](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/client_config) | data source |
| [azurerm_management_group.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/management_group) | data source |
| [azurerm_subscription.current](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/subscription) | data source |
| [azurerm_subscriptions.all](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/subscriptions) | data source |
| [streamsec_host.this](https://registry.terraform.io/providers/streamsec-terraform/streamsec/latest/docs/data-sources/host) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_auto_onboard"></a> [auto\_onboard](#input\_auto\_onboard) | Whether Stream Security scans subscriptions that join the tenant or management groups later. | `bool` | `true` | no |
| <a name="input_display_name"></a> [display\_name](#input\_display\_name) | The name of this tenant's connection in Stream Security. | `string` | n/a | yes |
| <a name="input_entra_logs"></a> [entra\_logs](#input\_entra\_logs) | Entra ID logs, sent by the `streamsec-entra` setting to the main Event Hub. null: off. AuditLogs and SignInLogs are always sent; `categories` adds any of NonInteractiveUserSignInLogs, ServicePrincipalSignInLogs, ManagedIdentitySignInLogs, RiskyUsers, UserRiskEvents, RiskyServicePrincipals, ServicePrincipalRiskEvents, ADFSSignInLogs, NetworkAccessTrafficLogs and EnrichedOffice365AuditLogs. `from_own_hub = true` (with `realtime = "own"`): your Event Hub already gets them, so no setting is made. | <pre>object({<br/>    categories   = optional(list(string), [])<br/>    from_own_hub = optional(bool, false)<br/>  })</pre> | `null` | no |
| <a name="input_excluded_subscription_ids"></a> [excluded\_subscription\_ids](#input\_excluded\_subscription\_ids) | Subscriptions under the tenant or management groups that Stream Security doesn't scan. They are also left out of the activity-log policy. Not used with `scope = "subscriptions"`: list only the subscriptions to read there. | `list(string)` | `[]` | no |
| <a name="input_flow_logs"></a> [flow\_logs](#input\_flow\_logs) | Collects the flow logs of `location` with a function app in that region: the storage account its flow logs are written to. null: no flow logs. For other regions, set `regions[*].flow_logs`. | <pre>object({<br/>    storage_account_name                = string<br/>    storage_account_resource_group_name = string<br/>    network_traffic_container_name      = optional(string, "insights-logs-flowlogflowevent")<br/>    service_plan_id                     = optional(string)<br/>    function_virtual_network_subnet_id  = optional(string)<br/>  })</pre> | `null` | no |
| <a name="input_function_public_access_enabled"></a> [function\_public\_access\_enabled](#input\_function\_public\_access\_enabled) | Whether the collector and flow-log function apps accept public network traffic. | `bool` | `false` | no |
| <a name="input_function_virtual_network_subnet_id"></a> [function\_virtual\_network\_subnet\_id](#input\_function\_virtual\_network\_subnet\_id) | The ID of a subnet in `location` to integrate the main collector with. | `string` | `null` | no |
| <a name="input_graph_permissions_granted"></a> [graph\_permissions\_granted](#input\_graph\_permissions\_granted) | Microsoft Graph application permissions the app already has with admin consent, through Stream Security's consent link or granted by hand. Terraform grants only the others, as Azure refuses a grant that already exists, and leaves these as they are. List only grants made outside Terraform: listing one that Terraform made deletes it on the next apply, which revokes the permission. Not used with a new app registration (`own_app = {}`), which has no grants yet. | `list(string)` | `[]` | no |
| <a name="input_key_vault_logs"></a> [key\_vault\_logs](#input\_key\_vault\_logs) | Whether an Azure Policy sends every Key Vault's AuditEvent logs to the Event Hub of its region. | `bool` | `false` | no |
| <a name="input_location"></a> [location](#input\_location) | The region of Stream Security's Event Hub and collector, in the current subscription of the azurerm provider, and of the install records. | `string` | n/a | yes |
| <a name="input_management_group_ids"></a> [management\_group\_ids](#input\_management\_group\_ids) | The IDs (names) of the management groups Stream Security reads, with `scope = "management_groups"`. Stream Security reads every subscription under them. | `list(string)` | `[]` | no |
| <a name="input_own_app"></a> [own\_app](#input\_own\_app) | Sign in with your own app registration instead of Stream Security's app. null: Stream Security's app. `{}`: a new app registration, with a secret rotated every `rotation_days`. `{ client_id = ... }` with `own_app_client_secret`: an existing app registration. Either way the app gets the Microsoft Graph application permissions Stream Security needs. | <pre>object({<br/>    client_id     = optional(string)<br/>    display_name  = optional(string, "Stream Security")<br/>    rotation_days = optional(number, 180)<br/>  })</pre> | `null` | no |
| <a name="input_own_app_client_secret"></a> [own\_app\_client\_secret](#input\_own\_app\_client\_secret) | The client secret of the existing app registration in `own_app.client_id`. | `string` | `null` | no |
| <a name="input_own_hub"></a> [own\_hub](#input\_own\_hub) | Your Event Hub, with `realtime = "own"`: the resource ID of its namespace, its name, and the namespace authorization rule (Manage, Send and Listen) that diagnostic settings send with. The rule defaults to the namespace's RootManageSharedAccessKey. | <pre>object({<br/>    namespace_id          = string<br/>    name                  = string<br/>    authorization_rule_id = optional(string)<br/>  })</pre> | `null` | no |
| <a name="input_realtime"></a> [realtime](#input\_realtime) | Where the subscriptions' activity logs go: `stream` (Stream Security's Event Hub, created in `location`), `own` (your Event Hub in `own_hub`; Stream Security's collector reads it) or `off`. | `string` | `"stream"` | no |
| <a name="input_regions"></a> [regions](#input\_regions) | Extra regions, by a short key (lowercase letters, digits and hyphens, up to 13 characters, not `main`), each in a location of its own other than `location`. Each gets an Event Hub and a collector in the current subscription of the azurerm provider, or a collector reading your Event Hub in `own_hub`. Key Vault and Storage logs of a region go to its Event Hub. `flow_logs` collects the region's flow logs, as the top-level `flow_logs` does for `location`. | <pre>map(object({<br/>    location = string<br/>    own_hub = optional(object({<br/>      namespace_id          = string<br/>      name                  = string<br/>      authorization_rule_id = optional(string)<br/>    }))<br/>    service_plan_id                    = optional(string)<br/>    function_virtual_network_subnet_id = optional(string)<br/>    flow_logs = optional(object({<br/>      storage_account_name                = string<br/>      storage_account_resource_group_name = string<br/>      network_traffic_container_name      = optional(string, "insights-logs-flowlogflowevent")<br/>      service_plan_id                     = optional(string)<br/>      function_virtual_network_subnet_id  = optional(string)<br/>    }))<br/>  }))</pre> | `{}` | no |
| <a name="input_scope"></a> [scope](#input\_scope) | What Stream Security reads: `tenant` (the Tenant Root Group and every subscription under it), `management_groups` (the groups in `management_group_ids`) or `subscriptions` (the subscriptions in `subscription_ids`). | `string` | `"tenant"` | no |
| <a name="input_service_plan_id"></a> [service\_plan\_id](#input\_service\_plan\_id) | The ID of an existing Linux service plan in `location` for the main collector. null: a new Y1 (consumption) Linux plan. | `string` | `null` | no |
| <a name="input_storage_blob_logs"></a> [storage\_blob\_logs](#input\_storage\_blob\_logs) | Whether an Azure Policy sends every Storage Account's blob StorageRead, StorageWrite and StorageDelete logs to the Event Hub of its region. | `bool` | `false` | no |
| <a name="input_storage_file_logs"></a> [storage\_file\_logs](#input\_storage\_file\_logs) | Whether an Azure Policy sends every Storage Account's file StorageRead, StorageWrite and StorageDelete logs to the Event Hub of its region. | `bool` | `false` | no |
| <a name="input_stream_app_consented"></a> [stream\_app\_consented](#input\_stream\_app\_consented) | Whether the service principal of Stream Security's app was already in the tenant before Terraform, for example through Stream Security's consent link. true: Terraform reads it and leaves it, also on destroy. false: Terraform adds it, and deletes it, with every consent on it, on destroy or on a move to `own_app`; if one is already there, the apply fails with `already exists` and leaves it as it is. Can't be turned on once Terraform has added the service principal. Not used with `own_app`. | `bool` | `false` | no |
| <a name="input_subscription_ids"></a> [subscription\_ids](#input\_subscription\_ids) | The IDs of the subscriptions Stream Security reads, with `scope = "subscriptions"`. The current subscription of the azurerm provider must be one of them when an Event Hub is created. | `list(string)` | `[]` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags for the Azure resources this module creates. A `streamsec-connection` tag, in any case, is dropped: the module sets it on the main Event Hubs namespace only, where Stream Security looks for it. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_connection_id"></a> [connection\_id](#output\_connection\_id) | The Stream Security ID of this tenant's connection, used as `account_id` by modules/volume-scanner. Known once Stream Security has bound the connection. |
| <a name="output_short_id"></a> [short\_id](#output\_short\_id) | The connection's short ID, in the names of its install records and resource group (`streamsec-<short_id>`). |
<!-- END_TF_DOCS -->
