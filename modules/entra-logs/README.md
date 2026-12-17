# entra-logs

The `streamsec-entra` Entra ID diagnostic setting, and Monitoring Reader for Stream Security's app on Entra ID diagnostic settings. Used by the root module.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.7 |
| <a name="requirement_azurerm"></a> [azurerm](#requirement\_azurerm) | >= 4.0 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_azurerm"></a> [azurerm](#provider\_azurerm) | >= 4.0 |

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [azurerm_monitor_aad_diagnostic_setting.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/monitor_aad_diagnostic_setting) | resource |
| [azurerm_role_assignment.monitoring_reader](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/role_assignment) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_categories"></a> [categories](#input\_categories) | The Entra ID log categories the `streamsec-entra` setting sends. | `list(string)` | n/a | yes |
| <a name="input_eventhub"></a> [eventhub](#input\_eventhub) | The Event Hub the `streamsec-entra` setting sends to, and the namespace authorization rule it sends with. null: no setting, your own Event Hub already gets the Entra logs. | <pre>object({<br/>    name                  = string<br/>    authorization_rule_id = string<br/>  })</pre> | `null` | no |
| <a name="input_principal_object_id"></a> [principal\_object\_id](#input\_principal\_object\_id) | The object ID of the service principal Stream Security signs in with; it gets Monitoring Reader on Entra ID's diagnostic settings, to report their state. | `string` | n/a | yes |

## Outputs

No outputs.
<!-- END_TF_DOCS -->
