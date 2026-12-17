# realtime-hub

An Event Hub and the collector function that reads it, or a collector that reads an existing Event Hub through its own consumer group. Used by the root module, once per region.

The collector's storage account allows no shared key, so with azurerm 4.x the azurerm provider needs `storage_use_azuread = true`.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.7 |
| <a name="requirement_azapi"></a> [azapi](#requirement\_azapi) | >= 2.0 |
| <a name="requirement_azurerm"></a> [azurerm](#requirement\_azurerm) | >= 4.23 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_azapi"></a> [azapi](#provider\_azapi) | >= 2.0 |
| <a name="provider_azurerm"></a> [azurerm](#provider\_azurerm) | >= 4.23 |

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [azapi_resource.consumer_group](https://registry.terraform.io/providers/azure/azapi/latest/docs/resources/resource) | resource |
| [azurerm_eventhub.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/eventhub) | resource |
| [azurerm_eventhub_namespace.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/eventhub_namespace) | resource |
| [azurerm_eventhub_namespace_authorization_rule.send](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/eventhub_namespace_authorization_rule) | resource |
| [azurerm_linux_function_app.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/linux_function_app) | resource |
| [azurerm_role_assignment.receiver](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/role_assignment) | resource |
| [azurerm_role_assignment.storage](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/role_assignment) | resource |
| [azurerm_service_plan.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/service_plan) | resource |
| [azurerm_storage_account.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/storage_account) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_api_token"></a> [api\_token](#input\_api\_token) | The connection's collector token. | `string` | n/a | yes |
| <a name="input_api_url"></a> [api\_url](#input\_api\_url) | Stream Security's host the collector reports to. | `string` | n/a | yes |
| <a name="input_function_public_access_enabled"></a> [function\_public\_access\_enabled](#input\_function\_public\_access\_enabled) | Whether the collector function app accepts public network traffic. | `bool` | `false` | no |
| <a name="input_function_virtual_network_subnet_id"></a> [function\_virtual\_network\_subnet\_id](#input\_function\_virtual\_network\_subnet\_id) | The ID of a subnet to integrate the collector with. | `string` | `null` | no |
| <a name="input_location"></a> [location](#input\_location) | The region of the hub and its collector. | `string` | n/a | yes |
| <a name="input_name_suffix"></a> [name\_suffix](#input\_name\_suffix) | Lowercase letters and digits that make the globally unique names (namespace, storage account, function app) unique. | `string` | n/a | yes |
| <a name="input_own_hub"></a> [own\_hub](#input\_own\_hub) | Your existing Event Hub for the collector to read, instead of a new namespace and hub. null: create Stream Security's namespace, the `lightlytics-cloud-events` hub and the `streamsec-send` rule. | <pre>object({<br/>    namespace_id          = string<br/>    name                  = string<br/>    authorization_rule_id = string<br/>  })</pre> | `null` | no |
| <a name="input_resource_group_name"></a> [resource\_group\_name](#input\_resource\_group\_name) | The resource group the hub and its collector go in. | `string` | n/a | yes |
| <a name="input_service_plan_id"></a> [service\_plan\_id](#input\_service\_plan\_id) | The ID of an existing Linux service plan for the collector. null: a new Y1 (consumption) Linux plan. | `string` | `null` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags for the resources this module creates. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_eventhub_authorization_rule_id"></a> [eventhub\_authorization\_rule\_id](#output\_eventhub\_authorization\_rule\_id) | The namespace authorization rule diagnostic settings send with. |
| <a name="output_eventhub_name"></a> [eventhub\_name](#output\_eventhub\_name) | The name of the Event Hub the collector reads. |
<!-- END_TF_DOCS -->
