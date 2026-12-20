# stream-app

Adds Stream Security's multitenant app to the tenant. Used by the root module.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.7 |
| <a name="requirement_azuread"></a> [azuread](#requirement\_azuread) | >= 2.53.1 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_azuread"></a> [azuread](#provider\_azuread) | >= 2.53.1 |
| <a name="provider_terraform"></a> [terraform](#provider\_terraform) | n/a |

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [azuread_service_principal.this](https://registry.terraform.io/providers/hashicorp/azuread/latest/docs/resources/service_principal) | resource |
| [terraform_data.consented](https://registry.terraform.io/providers/hashicorp/terraform/latest/docs/resources/data) | resource |
| [azuread_service_principal.consented](https://registry.terraform.io/providers/hashicorp/azuread/latest/docs/data-sources/service_principal) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_app_id"></a> [app\_id](#input\_app\_id) | The client ID of Stream Security's multitenant app, from the connection. | `string` | n/a | yes |
| <a name="input_consented"></a> [consented](#input\_consented) | Whether the app's service principal was already in the tenant before Terraform, for example through its consent link. Terraform then reads it and leaves it, also on destroy. Otherwise Terraform adds it, fails if one is already there, and deletes it on destroy. | `bool` | `false` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_object_id"></a> [object\_id](#output\_object\_id) | The object ID of Stream Security's service principal in this tenant. |
<!-- END_TF_DOCS -->
