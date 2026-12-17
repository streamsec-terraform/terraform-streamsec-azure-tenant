# report-back

The install records: empty ARM deployments whose public parameters Stream Security reads to confirm the install. Used by the root module.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.7 |
| <a name="requirement_azapi"></a> [azapi](#requirement\_azapi) | >= 2.0 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_azapi"></a> [azapi](#provider\_azapi) | >= 2.0 |

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [azapi_resource.this](https://registry.terraform.io/providers/azure/azapi/latest/docs/resources/resource) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_connection_token"></a> [connection\_token](#input\_connection\_token) | The code Stream Security matches an install record to its connection with. Not a credential: anyone with Reader on the scope can read it. Hidden from plan output. | `string` | n/a | yes |
| <a name="input_location"></a> [location](#input\_location) | The region of the deployments; Stream Security reads it as the install's region. | `string` | n/a | yes |
| <a name="input_records"></a> [records](#input\_records) | The install records, by a stable key: the deployment name, the resource ID of the management group or subscription it goes in, its public parameters besides connectionToken and templateVersion, and, for a record kept as Azure has it, the template version it was deployed with instead of template\_version and its region instead of location. | <pre>map(object({<br/>    name             = string<br/>    scope_id         = string<br/>    parameters       = optional(map(string), {})<br/>    template_version = optional(string)<br/>    location         = optional(string)<br/>  }))</pre> | n/a | yes |
| <a name="input_template_version"></a> [template\_version](#input\_template\_version) | The ARM install's template version these records stand for. | `string` | n/a | yes |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_deployments"></a> [deployments](#output\_deployments) | Each install record's deployment name, the management group or subscription it is in, its region, and its parameters besides connectionToken, by record key. |
<!-- END_TF_DOCS -->
