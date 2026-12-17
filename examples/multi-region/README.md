# Multi-region

Event Hubs in more regions for Key Vault and Storage logs, one of them yours, and the flow logs of one region. Copy `terraform.tfvars.example` to `terraform.tfvars` and fill it in.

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
| <a name="input_location"></a> [location](#input\_location) | The Azure region of the main Event Hub, which also receives activity logs. | `string` | `"francecentral"` | no |
| <a name="input_regions"></a> [regions](#input\_regions) | The other regions with Key Vaults and Storage Accounts, by a short key. Each gets an Event Hub and collector, or reads yours in own\_hub, and can collect its flow logs. | <pre>map(object({<br/>    location = string<br/>    own_hub = optional(object({<br/>      namespace_id = string<br/>      name         = string<br/>    }))<br/>    flow_logs = optional(object({<br/>      storage_account_name                = string<br/>      storage_account_resource_group_name = string<br/>    }))<br/>  }))</pre> | n/a | yes |
| <a name="input_subscription_id"></a> [subscription\_id](#input\_subscription\_id) | The subscription Stream Security's Event Hubs and collector go in. | `string` | n/a | yes |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_connection_id"></a> [connection\_id](#output\_connection\_id) | The Stream Security ID of the connection. |
<!-- END_TF_DOCS -->
