# activity-logs

Sends subscriptions' activity logs to an Event Hub: by an Azure Policy at each management group, built from the ARM install's `policy.json`, or by a `streamsec-activity-<short_id>` diagnostic setting in each subscription. Used by the root module.

Each group's assignment remediates with its own system-assigned identity, which gets the custom role `Stream Security activity-log policy <short_id> <group>` at the group, with the description and actions of the role in `policy.json`.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.7 |
| <a name="requirement_azapi"></a> [azapi](#requirement\_azapi) | >= 2.0 |
| <a name="requirement_azurerm"></a> [azurerm](#requirement\_azurerm) | >= 4.0 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_azapi"></a> [azapi](#provider\_azapi) | >= 2.0 |
| <a name="provider_azurerm"></a> [azurerm](#provider\_azurerm) | >= 4.0 |

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [azapi_resource_action.remediation](https://registry.terraform.io/providers/azure/azapi/latest/docs/resources/resource_action) | resource |
| [azurerm_management_group_policy_assignment.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/management_group_policy_assignment) | resource |
| [azurerm_monitor_diagnostic_setting.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/monitor_diagnostic_setting) | resource |
| [azurerm_policy_definition.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/policy_definition) | resource |
| [azurerm_role_assignment.list_keys](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/role_assignment) | resource |
| [azurerm_role_assignment.policy](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/role_assignment) | resource |
| [azurerm_role_definition.policy](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/role_definition) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_eventhub_authorization_rule_id"></a> [eventhub\_authorization\_rule\_id](#input\_eventhub\_authorization\_rule\_id) | The namespace authorization rule the activity settings send with. | `string` | n/a | yes |
| <a name="input_eventhub_name"></a> [eventhub\_name](#input\_eventhub\_name) | The Event Hub the activity settings send to. | `string` | n/a | yes |
| <a name="input_excluded_subscription_ids"></a> [excluded\_subscription\_ids](#input\_excluded\_subscription\_ids) | Management group ID to the subscriptions under it that are left out of its policy and remediation. Each list holds only subscriptions under that group: Azure refuses an exclusion outside the assignment's scope. | `map(list(string))` | `{}` | no |
| <a name="input_list_keys_role_definition_id"></a> [list\_keys\_role\_definition\_id](#input\_list\_keys\_role\_definition\_id) | The resource ID of a role that can list the keys of the authorization rule. Each policy assignment's system-assigned identity gets it on the rule, and at its group the custom role `Stream Security activity-log policy <short_id> <group>`, with the actions in policy.json. | `string` | `null` | no |
| <a name="input_location"></a> [location](#input\_location) | The region of the policy assignment and of its deployments. | `string` | n/a | yes |
| <a name="input_management_groups"></a> [management\_groups](#input\_management\_groups) | Management group ID to the IDs of the subscriptions under it. The policy is assigned at each group and remediates these subscriptions once, on the apply that first lists them; later subscriptions get the setting from the policy. | `map(list(string))` | `{}` | no |
| <a name="input_short_id"></a> [short\_id](#input\_short\_id) | The connection's short ID; names the policy assignment `streamsec-<short_id>`, which Stream Security reads the left-out subscriptions from. | `string` | n/a | yes |
| <a name="input_subscription_ids"></a> [subscription\_ids](#input\_subscription\_ids) | Subscriptions that get the `streamsec-activity-<short_id>` setting directly, without a policy. | `list(string)` | `[]` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_not_scopes"></a> [not\_scopes](#output\_not\_scopes) | Management group ID to the subscriptions its policy assignment leaves out. |
| <a name="output_remediated_subscription_ids"></a> [remediated\_subscription\_ids](#output\_remediated\_subscription\_ids) | The subscriptions Terraform runs the activity-log remediation in. |
<!-- END_TF_DOCS -->
