# Management groups

The management groups you list, read with a new app registration of your own, without onboarding subscriptions that join them later.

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

## Resources

No resources.

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_display_name"></a> [display\_name](#input\_display\_name) | The name of the connection in Stream Security. | `string` | `"Contoso platform"` | no |
| <a name="input_location"></a> [location](#input\_location) | The Azure region of Stream Security's Event Hub and collector. | `string` | `"eastus"` | no |
| <a name="input_management_group_ids"></a> [management\_group\_ids](#input\_management\_group\_ids) | The management groups Stream Security reads, by name. | `list(string)` | n/a | yes |
| <a name="input_subscription_id"></a> [subscription\_id](#input\_subscription\_id) | The subscription Stream Security's Event Hub and collector go in. It must be under one of the management groups. | `string` | n/a | yes |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_connection_id"></a> [connection\_id](#output\_connection\_id) | The Stream Security ID of the connection. |
<!-- END_TF_DOCS -->
