# Tenant

The whole tenant except some subscriptions, with Entra ID, Key Vault, Storage blob and flow logs, and the volume scanner.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.7 |
| <a name="requirement_azurerm"></a> [azurerm](#requirement\_azurerm) | >= 4.23 |
| <a name="requirement_streamsec"></a> [streamsec](#requirement\_streamsec) | >= 1.17.0 |

## Providers

No providers.

## Modules

| Name | Source | Version |
|------|--------|---------|
| <a name="module_stream_security"></a> [stream\_security](#module\_stream\_security) | ../../ | n/a |
| <a name="module_volume_scanner"></a> [volume\_scanner](#module\_volume\_scanner) | ../../modules/volume-scanner | n/a |

## Resources

No resources.

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_display_name"></a> [display\_name](#input\_display\_name) | The name of the connection in Stream Security. | `string` | `"Contoso"` | no |
| <a name="input_excluded_subscription_ids"></a> [excluded\_subscription\_ids](#input\_excluded\_subscription\_ids) | Subscriptions Stream Security does not scan. | `list(string)` | `[]` | no |
| <a name="input_flow_logs_storage_account_name"></a> [flow\_logs\_storage\_account\_name](#input\_flow\_logs\_storage\_account\_name) | The storage account the flow logs of location are written to. | `string` | n/a | yes |
| <a name="input_flow_logs_storage_account_resource_group_name"></a> [flow\_logs\_storage\_account\_resource\_group\_name](#input\_flow\_logs\_storage\_account\_resource\_group\_name) | The resource group of the flow logs storage account. | `string` | n/a | yes |
| <a name="input_location"></a> [location](#input\_location) | The Azure region of Stream Security's Event Hub, collector and volume scanner. | `string` | `"eastus"` | no |
| <a name="input_subscription_id"></a> [subscription\_id](#input\_subscription\_id) | The subscription Stream Security's Event Hub and collector go in. | `string` | n/a | yes |
| <a name="input_workspace_id"></a> [workspace\_id](#input\_workspace\_id) | The Stream Security workspace ID, the same as the streamsec provider's workspace\_id. | `string` | n/a | yes |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_connection_id"></a> [connection\_id](#output\_connection\_id) | The Stream Security ID of the connection. |
<!-- END_TF_DOCS -->
