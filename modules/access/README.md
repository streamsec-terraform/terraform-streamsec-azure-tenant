# access

Grants an app Stream Security's Microsoft Graph application permissions and Reader at each scope. Used by the root module.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.7 |
| <a name="requirement_azuread"></a> [azuread](#requirement\_azuread) | >= 2.53.1 |
| <a name="requirement_azurerm"></a> [azurerm](#requirement\_azurerm) | >= 4.0 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_azuread"></a> [azuread](#provider\_azuread) | >= 2.53.1 |
| <a name="provider_azurerm"></a> [azurerm](#provider\_azurerm) | >= 4.0 |

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [azuread_app_role_assignment.graph](https://registry.terraform.io/providers/hashicorp/azuread/latest/docs/resources/app_role_assignment) | resource |
| [azurerm_role_assignment.reader](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/role_assignment) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_graph_app_roles"></a> [graph\_app\_roles](#input\_graph\_app\_roles) | Microsoft Graph application permission name to app role ID, granted to the service principal. | `map(string)` | n/a | yes |
| <a name="input_graph_object_id"></a> [graph\_object\_id](#input\_graph\_object\_id) | The object ID of Microsoft Graph's service principal in this tenant. | `string` | n/a | yes |
| <a name="input_principal_object_id"></a> [principal\_object\_id](#input\_principal\_object\_id) | The object ID of the service principal Stream Security signs in with. | `string` | n/a | yes |
| <a name="input_reader_scopes"></a> [reader\_scopes](#input\_reader\_scopes) | Resource IDs of the management groups or subscriptions the service principal gets Reader on. | `list(string)` | n/a | yes |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_graph_permissions"></a> [graph\_permissions](#output\_graph\_permissions) | The Microsoft Graph application permissions Terraform grants the service principal. |
<!-- END_TF_DOCS -->
