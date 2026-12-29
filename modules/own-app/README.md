# own-app

The app registration Stream Security signs in with when the root module's `own_app` is set: a new one with a rotating secret, or an existing one. Used by the root module.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.7 |
| <a name="requirement_azuread"></a> [azuread](#requirement\_azuread) | >= 2.53.1 |
| <a name="requirement_time"></a> [time](#requirement\_time) | >= 0.11 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_azuread"></a> [azuread](#provider\_azuread) | >= 2.53.1 |
| <a name="provider_time"></a> [time](#provider\_time) | >= 0.11 |

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [azuread_application_api_access.graph](https://registry.terraform.io/providers/hashicorp/azuread/latest/docs/resources/application_api_access) | resource |
| [azuread_application_password.this](https://registry.terraform.io/providers/hashicorp/azuread/latest/docs/resources/application_password) | resource |
| [azuread_application_registration.this](https://registry.terraform.io/providers/hashicorp/azuread/latest/docs/resources/application_registration) | resource |
| [azuread_service_principal.this](https://registry.terraform.io/providers/hashicorp/azuread/latest/docs/resources/service_principal) | resource |
| [time_rotating.secret](https://registry.terraform.io/providers/hashicorp/time/latest/docs/resources/rotating) | resource |
| [azuread_service_principal.existing](https://registry.terraform.io/providers/hashicorp/azuread/latest/docs/data-sources/service_principal) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_client_id"></a> [client\_id](#input\_client\_id) | The client ID of an existing app registration to sign in with. null: create a new app registration. | `string` | `null` | no |
| <a name="input_client_secret"></a> [client\_secret](#input\_client\_secret) | The client secret of the existing app registration in `client_id`. | `string` | `null` | no |
| <a name="input_display_name"></a> [display\_name](#input\_display\_name) | The display name of the new app registration and of its secret. | `string` | `"Stream Security"` | no |
| <a name="input_graph_app_roles"></a> [graph\_app\_roles](#input\_graph\_app\_roles) | Microsoft Graph application permission name to app role ID, requested by the new app registration. | `map(string)` | n/a | yes |
| <a name="input_graph_client_id"></a> [graph\_client\_id](#input\_graph\_client\_id) | The client ID of Microsoft Graph, the API the new app registration requests permissions on. | `string` | n/a | yes |
| <a name="input_rotation_days"></a> [rotation\_days](#input\_rotation\_days) | The number of days between rotations of the new app registration's secret. | `number` | `180` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_client_id"></a> [client\_id](#output\_client\_id) | The client ID of the app Stream Security signs in with. |
| <a name="output_client_secret"></a> [client\_secret](#output\_client\_secret) | The client secret of the app Stream Security signs in with. |
| <a name="output_object_id"></a> [object\_id](#output\_object\_id) | The object ID of the app's service principal in this tenant. |
<!-- END_TF_DOCS -->
