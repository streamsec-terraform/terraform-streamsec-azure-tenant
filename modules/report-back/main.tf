locals {
  schemas = {
    management_group = "https://schema.management.azure.com/schemas/2019-08-01/managementGroupDeploymentTemplate.json#"
    subscription     = "https://schema.management.azure.com/schemas/2018-05-01/subscriptionDeploymentTemplate.json#"
  }
}

resource "azapi_resource" "this" {
  for_each  = var.records
  type      = "Microsoft.Resources/deployments@2022-09-01"
  name      = each.value.name
  parent_id = each.value.scope_id
  location  = coalesce(each.value.location, var.location)

  body = {
    properties = {
      mode = "Incremental"
      template = {
        "$schema"      = startswith(each.value.scope_id, "/providers/Microsoft.Management/") ? local.schemas.management_group : local.schemas.subscription
        contentVersion = "${coalesce(each.value.template_version, var.template_version)}.0"
        parameters = {
          for name in concat(["connectionToken", "templateVersion"], keys(each.value.parameters)) : name => { type = "string" }
        }
        resources = []
      }
      parameters = merge(
        { for name, value in each.value.parameters : name => { value = value } },
        {
          connectionToken = { value = var.connection_token }
          templateVersion = { value = coalesce(each.value.template_version, var.template_version) }
        },
      )
    }
  }
}
