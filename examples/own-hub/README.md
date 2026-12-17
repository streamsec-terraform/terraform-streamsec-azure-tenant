# Own Event Hub

Activity and Entra ID logs that already go to your Event Hub. Stream Security's collector reads it with its own consumer group.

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
| <a name="input_display_name"></a> [display\_name](#input\_display\_name) | The name of the connection in Stream Security. | `string` | `"Contoso"` | no |
| <a name="input_location"></a> [location](#input\_location) | The Azure region of the collector that reads your Event Hub. | `string` | `"eastus"` | no |
| <a name="input_own_hub_name"></a> [own\_hub\_name](#input\_own\_hub\_name) | The Event Hub in that namespace. | `string` | n/a | yes |
| <a name="input_own_hub_namespace_id"></a> [own\_hub\_namespace\_id](#input\_own\_hub\_namespace\_id) | The resource ID of the Event Hubs namespace your activity and Entra ID logs already go to. | `string` | n/a | yes |
| <a name="input_subscription_id"></a> [subscription\_id](#input\_subscription\_id) | The subscription Stream Security's collector goes in. | `string` | n/a | yes |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_connection_id"></a> [connection\_id](#output\_connection\_id) | The Stream Security ID of the connection. |
<!-- END_TF_DOCS -->
