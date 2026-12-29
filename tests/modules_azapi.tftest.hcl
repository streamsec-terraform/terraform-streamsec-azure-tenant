mock_provider "azurerm" {
  source          = "./tests/mocks/azurerm"
  override_during = plan
}
mock_provider "azapi" {
  override_during = plan
}

run "realtime_hub_module" {
  command = plan

  module {
    source = "./modules/realtime-hub"
  }

  variables {
    name_suffix         = "0123456789abc"
    resource_group_name = "streamsec-ab12"
    location            = "eastus"
    api_url             = "acme.streamsec.io"
    api_token           = "collector-token"
    tags                = { "streamsec-connection" = "ab12", team = "security" }
  }

  assert {
    condition = alltrue([
      azurerm_eventhub_namespace.this[0].name == "evhns-streamsec-0123456789abc",
      azurerm_eventhub_namespace.this[0].sku == "Standard",
      azurerm_eventhub_namespace.this[0].capacity == 1,
      azurerm_eventhub_namespace.this[0].auto_inflate_enabled == true,
      azurerm_eventhub_namespace.this[0].maximum_throughput_units == 4,
      azurerm_eventhub_namespace.this[0].minimum_tls_version == "1.2",
    ])
    error_message = "The namespace is not sized and secured as the ARM install's."
  }
  assert {
    condition     = azurerm_eventhub.this[0].name == "lightlytics-cloud-events" && azurerm_eventhub.this[0].partition_count == 4 && azurerm_eventhub.this[0].message_retention == 1
    error_message = "The Event Hub is not lightlytics-cloud-events, which Stream Security reads."
  }
  assert {
    condition = alltrue([
      azurerm_eventhub_namespace_authorization_rule.send[0].name == "streamsec-send",
      azurerm_eventhub_namespace_authorization_rule.send[0].manage,
      azurerm_eventhub_namespace_authorization_rule.send[0].listen,
      azurerm_eventhub_namespace_authorization_rule.send[0].send,
    ])
    error_message = "The send rule is not streamsec-send, which Stream Security points Entra ID logs at."
  }
  assert {
    condition     = length(azapi_resource.consumer_group) == 0 && azurerm_linux_function_app.this.app_settings["EVENTHUB_CONSUMER_GROUP"] == "$Default"
    error_message = "The collector does not read Stream Security's Event Hub with the default consumer group."
  }
  assert {
    condition     = azurerm_storage_account.this.name == "ststreamsec0123456789abc" && azurerm_storage_account.this.shared_access_key_enabled == false
    error_message = "The collector's storage account allows shared keys."
  }
  assert {
    condition     = azurerm_service_plan.this[0].sku_name == "Y1" && azurerm_service_plan.this[0].os_type == "Linux"
    error_message = "The collector does not run on a Linux consumption plan."
  }
  assert {
    condition = azurerm_linux_function_app.this.app_settings == tomap({
      EventHubConnectionString__fullyQualifiedNamespace = "evhns-streamsec-0123456789abc.servicebus.windows.net"
      EVENTHUB_NAME                                     = "lightlytics-cloud-events"
      EVENTHUB_CONSUMER_GROUP                           = "$Default"
      API_URL                                           = "acme.streamsec.io"
      API_TOKEN                                         = "collector-token"
      WEBSITE_RUN_FROM_PACKAGE                          = "https://prod-lightlytics-azure-functions.s3.amazonaws.com/StreamSecurityCollector-2.0.0.zip"
    })
    error_message = "The collector's settings are not the ARM install's."
  }
  assert {
    condition     = azurerm_linux_function_app.this.storage_uses_managed_identity && azurerm_linux_function_app.this.identity[0].type == "SystemAssigned" && azurerm_linux_function_app.this.https_only
    error_message = "The collector does not use its managed identity."
  }
  assert {
    condition     = azurerm_linux_function_app.this.site_config[0].application_stack[0].python_version == "3.12" && azurerm_linux_function_app.this.site_config[0].ftps_state == "Disabled"
    error_message = "The collector does not run on Python 3.12 without FTP."
  }
  assert {
    condition     = azurerm_linux_function_app.this.public_network_access_enabled == false
    error_message = "The collector is public by default."
  }
  assert {
    condition     = azurerm_linux_function_app.this.client_certificate_enabled && azurerm_linux_function_app.this.client_certificate_mode == "Required"
    error_message = "The collector does not require client certificates."
  }
  assert {
    condition     = azurerm_role_assignment.storage.role_definition_name == "Storage Blob Data Owner" && azurerm_role_assignment.storage.scope == azurerm_storage_account.this.id
    error_message = "The collector cannot use its storage account."
  }
  assert {
    condition     = azurerm_role_assignment.receiver.role_definition_name == "Azure Event Hubs Data Receiver" && azurerm_role_assignment.receiver.scope == azurerm_eventhub.this[0].id
    error_message = "The collector cannot read the Event Hub."
  }
  assert {
    condition = alltrue([
      for tags in [azurerm_eventhub_namespace.this[0].tags, azurerm_storage_account.this.tags, azurerm_linux_function_app.this.tags] : tags["streamsec-connection"] == "ab12"
    ])
    error_message = "The namespace, storage account and collector are not tagged with the connection."
  }
  assert {
    condition     = output.eventhub_name == "lightlytics-cloud-events" && output.eventhub_authorization_rule_id == azurerm_eventhub_namespace_authorization_rule.send[0].id
    error_message = "Diagnostic settings are not pointed at the send rule."
  }
}

run "realtime_hub_module_own_hub" {
  command = plan

  module {
    source = "./modules/realtime-hub"
  }

  variables {
    name_suffix         = "0123456789abc"
    resource_group_name = "streamsec-ab12"
    location            = "eastus"
    api_url             = "acme.streamsec.io"
    api_token           = "collector-token"
    own_hub = {
      namespace_id          = "/subscriptions/bbbbbbbb-0000-4000-8000-000000000001/resourceGroups/rg-hub/providers/Microsoft.EventHub/namespaces/evhns-corp"
      name                  = "corp-events"
      authorization_rule_id = "/subscriptions/bbbbbbbb-0000-4000-8000-000000000001/resourceGroups/rg-hub/providers/Microsoft.EventHub/namespaces/evhns-corp/authorizationRules/RootManageSharedAccessKey"
    }
  }

  assert {
    condition     = length(azurerm_eventhub_namespace.this) + length(azurerm_eventhub.this) + length(azurerm_eventhub_namespace_authorization_rule.send) == 0
    error_message = "An Event Hub is created beside the own one."
  }
  assert {
    condition     = azapi_resource.consumer_group[0].name == "streamsec" && azapi_resource.consumer_group[0].parent_id == "/subscriptions/bbbbbbbb-0000-4000-8000-000000000001/resourceGroups/rg-hub/providers/Microsoft.EventHub/namespaces/evhns-corp/eventhubs/corp-events"
    error_message = "The collector does not get its own consumer group on the own Event Hub."
  }
  assert {
    condition = alltrue([
      azurerm_linux_function_app.this.app_settings["EventHubConnectionString__fullyQualifiedNamespace"] == "evhns-corp.servicebus.windows.net",
      azurerm_linux_function_app.this.app_settings["EVENTHUB_NAME"] == "corp-events",
      azurerm_linux_function_app.this.app_settings["EVENTHUB_CONSUMER_GROUP"] == "streamsec",
    ])
    error_message = "The collector does not read the own Event Hub with the streamsec consumer group."
  }
  assert {
    condition     = azurerm_role_assignment.receiver.scope == "/subscriptions/bbbbbbbb-0000-4000-8000-000000000001/resourceGroups/rg-hub/providers/Microsoft.EventHub/namespaces/evhns-corp/eventhubs/corp-events"
    error_message = "The collector cannot read the own Event Hub."
  }
  assert {
    condition     = output.eventhub_name == "corp-events" && endswith(output.eventhub_authorization_rule_id, "/authorizationRules/RootManageSharedAccessKey")
    error_message = "Diagnostic settings are not pointed at the own Event Hub."
  }
}

run "realtime_hub_module_existing_plan_and_network" {
  command = plan

  module {
    source = "./modules/realtime-hub"
  }

  variables {
    name_suffix                        = "0123456789abc"
    resource_group_name                = "streamsec-ab12"
    location                           = "eastus"
    api_url                            = "acme.streamsec.io"
    api_token                          = "collector-token"
    service_plan_id                    = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/resourceGroups/rg-apps/providers/Microsoft.Web/serverFarms/asp-shared"
    function_virtual_network_subnet_id = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/resourceGroups/rg-network/providers/Microsoft.Network/virtualNetworks/vnet-apps/subnets/functions"
    function_public_access_enabled     = true
  }

  assert {
    condition     = length(azurerm_service_plan.this) == 0 && azurerm_linux_function_app.this.service_plan_id == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/resourceGroups/rg-apps/providers/Microsoft.Web/serverFarms/asp-shared"
    error_message = "The collector does not run on the given plan."
  }
  assert {
    condition     = azurerm_linux_function_app.this.virtual_network_subnet_id == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/resourceGroups/rg-network/providers/Microsoft.Network/virtualNetworks/vnet-apps/subnets/functions"
    error_message = "The collector is not joined to the given subnet."
  }
  assert {
    condition     = azurerm_linux_function_app.this.public_network_access_enabled == true
    error_message = "function_public_access_enabled is not applied."
  }
}

run "report_back_module" {
  command = plan

  module {
    source = "./modules/report-back"
  }

  variables {
    connection_token = "Kq7Zp2Xw"
    template_version = "2.0.0"
    location         = "eastus"
    records = {
      "install/mg-platform" = {
        name     = "streamsec-ab12"
        scope_id = "/providers/Microsoft.Management/managementGroups/mg-platform"
      }
      "install/aaaaaaaa-0000-4000-8000-000000000002" = {
        name       = "streamsec-ab12"
        scope_id   = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000002"
        parameters = { eventHubSubscription = "aaaaaaaa-0000-4000-8000-000000000001" }
      }
      "install/aaaaaaaa-0000-4000-8000-000000000003" = {
        name             = "streamsec-ab12"
        scope_id         = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000003"
        parameters       = { eventHubSubscription = "aaaaaaaa-0000-4000-8000-000000000001" }
        template_version = "1.9.0"
      }
    }
  }

  assert {
    condition = alltrue([
      for record in values(azapi_resource.this) :
      record.type == "Microsoft.Resources/deployments@2022-09-01" && record.location == "eastus" && record.body.properties.mode == "Incremental" && record.body.properties.template.resources == []
    ])
    error_message = "Install records are not empty ARM deployments."
  }
  assert {
    condition     = azapi_resource.this["install/mg-platform"].name == "streamsec-ab12" && azapi_resource.this["install/mg-platform"].parent_id == "/providers/Microsoft.Management/managementGroups/mg-platform"
    error_message = "The group record is not at the management group."
  }
  assert {
    condition     = azapi_resource.this["install/mg-platform"].body.properties.template["$schema"] == "https://schema.management.azure.com/schemas/2019-08-01/managementGroupDeploymentTemplate.json#"
    error_message = "The group record does not use the management group template schema."
  }
  assert {
    condition     = azapi_resource.this["install/aaaaaaaa-0000-4000-8000-000000000002"].body.properties.template["$schema"] == "https://schema.management.azure.com/schemas/2018-05-01/subscriptionDeploymentTemplate.json#"
    error_message = "The subscription record does not use the subscription template schema."
  }
  assert {
    condition     = azapi_resource.this["install/mg-platform"].body.properties.parameters.connectionToken.value == "Kq7Zp2Xw"
    error_message = "The record does not carry the connection token Stream Security matches."
  }
  assert {
    condition     = azapi_resource.this["install/mg-platform"].body.properties.parameters.templateVersion.value == "2.0.0" && azapi_resource.this["install/mg-platform"].body.properties.template.contentVersion == "2.0.0.0"
    error_message = "The record does not carry the template version."
  }
  assert {
    condition     = keys(azapi_resource.this["install/mg-platform"].body.properties.parameters) == ["connectionToken", "templateVersion"]
    error_message = "The group record carries parameters beyond the connection token and version."
  }
  assert {
    condition     = azapi_resource.this["install/aaaaaaaa-0000-4000-8000-000000000002"].body.properties.parameters.eventHubSubscription.value == "aaaaaaaa-0000-4000-8000-000000000001"
    error_message = "The subscription record does not carry its own parameters."
  }
  assert {
    condition = alltrue([
      for parameter in values(azapi_resource.this["install/aaaaaaaa-0000-4000-8000-000000000002"].body.properties.template.parameters) : parameter.type == "string"
    ])
    error_message = "A record parameter is not a plain string, so Stream Security cannot read it."
  }
  assert {
    condition     = azapi_resource.this["install/aaaaaaaa-0000-4000-8000-000000000003"].body.properties.parameters.templateVersion.value == "1.9.0" && azapi_resource.this["install/aaaaaaaa-0000-4000-8000-000000000003"].body.properties.template.contentVersion == "1.9.0.0"
    error_message = "A record kept as Azure has it is redeployed with the current template version, which Azure refuses in a disabled subscription."
  }
  assert {
    condition     = output.deployments["install/mg-platform"] == { name = "streamsec-ab12", scope_id = "/providers/Microsoft.Management/managementGroups/mg-platform", location = "eastus", parameters = { templateVersion = "2.0.0" } }
    error_message = "The records are not reported with their names, scopes and parameters, or the connection token is reported."
  }
}

run "activity_logs_module_groups" {
  command = plan

  module {
    source = "./modules/activity-logs"
  }

  variables {
    short_id = "ab12"
    location = "eastus"
    management_groups = {
      "mg-platform"  = ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"]
      "mg-workloads" = ["aaaaaaaa-0000-4000-8000-000000000003"]
    }
    excluded_subscription_ids      = { "mg-platform" = ["aaaaaaaa-0000-4000-8000-000000000002"] }
    eventhub_name                  = "lightlytics-cloud-events"
    eventhub_authorization_rule_id = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/resourceGroups/streamsec-ab12/providers/Microsoft.EventHub/namespaces/evhns-streamsec-main/authorizationRules/streamsec-send"
    list_keys_role_definition_id   = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/providers/Microsoft.Authorization/roleDefinitions/2b2b0000-0000-4000-8000-000000000001"
  }

  override_resource {
    target          = azurerm_role_definition.policy["mg-platform"]
    values          = { role_definition_id = "3c3c0000-0000-4000-8000-000000000001" }
    override_during = plan
  }
  override_resource {
    target          = azurerm_role_definition.policy["mg-workloads"]
    values          = { role_definition_id = "3c3c0000-0000-4000-8000-000000000002" }
    override_during = plan
  }

  assert {
    condition     = keys(azurerm_policy_definition.this) == ["mg-platform", "mg-workloads"] && azurerm_policy_definition.this["mg-workloads"].management_group_id == "/providers/Microsoft.Management/managementGroups/mg-workloads"
    error_message = "The activity logs policy is not defined at each group."
  }
  assert {
    condition     = azurerm_policy_definition.this["mg-platform"].name == "streamsec-send-activity-logs-ab12" && azurerm_policy_definition.this["mg-platform"].mode == "All"
    error_message = "The policy definition is not the one the ARM install defines."
  }
  assert {
    condition = alltrue([
      jsondecode(azurerm_policy_definition.this["mg-platform"].policy_rule).then.details.roleDefinitionIds == ["/providers/Microsoft.Authorization/roleDefinitions/3c3c0000-0000-4000-8000-000000000001"],
      jsondecode(azurerm_policy_definition.this["mg-workloads"].policy_rule).then.details.roleDefinitionIds == ["/providers/Microsoft.Authorization/roleDefinitions/3c3c0000-0000-4000-8000-000000000002"],
    ])
    error_message = "A group's policy does not remediate with that group's custom role."
  }
  assert {
    condition     = jsondecode(azurerm_policy_definition.this["mg-platform"].policy_rule).then.details.deployment.properties.template.resources[0].name == "streamsec-activity-ab12"
    error_message = "The policy does not make the setting streamsec-activity-<short_id>."
  }
  assert {
    condition = alltrue([
      azurerm_role_definition.policy["mg-workloads"].name == "Stream Security activity-log policy ab12 mg-workloads",
      azurerm_role_definition.policy["mg-workloads"].scope == "/providers/Microsoft.Management/managementGroups/mg-workloads",
      azurerm_role_definition.policy["mg-workloads"].assignable_scopes == tolist(["/providers/Microsoft.Management/managementGroups/mg-workloads"]),
      azurerm_role_definition.policy["mg-workloads"].description == one([for resource in jsondecode(file("modules/activity-logs/policy.json")).resources : resource.properties if resource.type == "Microsoft.Authorization/roleDefinitions"]).description,
    ])
    error_message = "A group's custom role is not named, scoped and described as the ARM install's."
  }
  assert {
    condition = alltrue([
      for group in ["mg-platform", "mg-workloads"] : azurerm_role_definition.policy[group].permissions[0].actions == tolist([
        "Microsoft.Insights/diagnosticSettings/read",
        "Microsoft.Insights/diagnosticSettings/write",
        "Microsoft.Insights/register/action",
        "Microsoft.Resources/deployments/read",
        "Microsoft.Resources/deployments/write",
        "Microsoft.Resources/deployments/validate/action",
        "Microsoft.Resources/deployments/operationstatuses/read",
      ]) && azurerm_role_definition.policy[group].permissions[0].actions == tolist(one(one([for resource in jsondecode(file("modules/activity-logs/policy.json")).resources : resource.properties if resource.type == "Microsoft.Authorization/roleDefinitions"]).permissions).actions)
    ])
    error_message = "A group's custom role does not have exactly the seven actions in policy.json."
  }
  assert {
    condition     = jsondecode(azurerm_policy_definition.this["mg-platform"].policy_rule).then.details.deployment.location == "eastus"
    error_message = "The policy's deployments are not placed in location."
  }
  assert {
    condition     = jsondecode(azurerm_policy_definition.this["mg-platform"].policy_rule).then.details.deployment.properties.parameters.eventHubName.value == "[parameters('eventHubName')]"
    error_message = "The policy does not pass its own parameters to the deployment."
  }
  assert {
    condition = alltrue([
      for text in ["[[", "variables(", "parameters('location')"] : !strcontains(azurerm_policy_definition.this["mg-platform"].policy_rule, text)
    ])
    error_message = "The policy rule still holds an ARM template expression."
  }
  assert {
    condition     = azurerm_management_group_policy_assignment.this["mg-platform"].name == "streamsec-ab12" && azurerm_management_group_policy_assignment.this["mg-platform"].display_name == "Stream Security: send activity logs"
    error_message = "The assignment is not named streamsec-<short_id>, which Stream Security reads."
  }
  assert {
    condition     = azurerm_management_group_policy_assignment.this["mg-platform"].not_scopes == tolist(["/subscriptions/aaaaaaaa-0000-4000-8000-000000000002"])
    error_message = "Excluded subscriptions are not left out of the assignment."
  }
  assert {
    condition     = length(azurerm_management_group_policy_assignment.this["mg-workloads"].not_scopes) == 0
    error_message = "A group's assignment leaves out a subscription under another group, which Azure refuses."
  }
  assert {
    condition     = keys(output.not_scopes) == ["mg-platform", "mg-workloads"] && output.not_scopes["mg-platform"] == tolist(["/subscriptions/aaaaaaaa-0000-4000-8000-000000000002"]) && length(output.not_scopes["mg-workloads"]) == 0
    error_message = "The not_scopes output is not each assignment's left-out subscriptions."
  }
  assert {
    condition = jsondecode(azurerm_management_group_policy_assignment.this["mg-platform"].parameters) == {
      eventHubAuthorizationRuleId = { value = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/resourceGroups/streamsec-ab12/providers/Microsoft.EventHub/namespaces/evhns-streamsec-main/authorizationRules/streamsec-send" }
      eventHubName                = { value = "lightlytics-cloud-events" }
    }
    error_message = "The assignment does not point at the Event Hub."
  }
  assert {
    condition     = azurerm_management_group_policy_assignment.this["mg-platform"].identity[0].type == "SystemAssigned"
    error_message = "The assignment does not remediate with an identity of its own."
  }
  assert {
    condition = alltrue([
      azurerm_role_assignment.policy["mg-workloads"].scope == "/providers/Microsoft.Management/managementGroups/mg-workloads",
      azurerm_role_assignment.policy["mg-workloads"].role_definition_id == "/providers/Microsoft.Authorization/roleDefinitions/3c3c0000-0000-4000-8000-000000000002",
      azurerm_role_assignment.policy["mg-workloads"].principal_id == azurerm_management_group_policy_assignment.this["mg-workloads"].identity[0].principal_id,
    ])
    error_message = "A group's assignment cannot write diagnostic settings at its group."
  }
  assert {
    condition = alltrue([
      endswith(azurerm_role_assignment.list_keys["mg-platform"].scope, "/authorizationRules/streamsec-send"),
      azurerm_role_assignment.list_keys["mg-platform"].role_definition_id == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/providers/Microsoft.Authorization/roleDefinitions/2b2b0000-0000-4000-8000-000000000001",
      azurerm_role_assignment.list_keys["mg-platform"].principal_id == azurerm_management_group_policy_assignment.this["mg-platform"].identity[0].principal_id,
    ])
    error_message = "A group's assignment cannot list the keys of the send rule."
  }
  assert {
    condition     = keys(azapi_resource_action.remediation) == ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000003"] && output.remediated_subscription_ids == keys(azapi_resource_action.remediation)
    error_message = "Existing subscriptions are not remediated, or an excluded one is."
  }
  assert {
    condition = alltrue([
      azapi_resource_action.remediation["aaaaaaaa-0000-4000-8000-000000000003"].type == "Microsoft.PolicyInsights/remediations@2021-10-01",
      azapi_resource_action.remediation["aaaaaaaa-0000-4000-8000-000000000003"].resource_id == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000003/providers/Microsoft.PolicyInsights/remediations/streamsec-ab12-activity",
      azapi_resource_action.remediation["aaaaaaaa-0000-4000-8000-000000000003"].method == "PUT",
      azapi_resource_action.remediation["aaaaaaaa-0000-4000-8000-000000000003"].body.properties.resourceDiscoveryMode == "ReEvaluateCompliance",
    ])
    error_message = "A subscription is not remediated by a remediation that first re-evaluates it."
  }
  assert {
    condition     = azapi_resource_action.remediation["aaaaaaaa-0000-4000-8000-000000000003"].body.properties.policyAssignmentId == azurerm_management_group_policy_assignment.this["mg-workloads"].id
    error_message = "A subscription is remediated against another group's assignment."
  }
  assert {
    condition     = azapi_resource_action.remediation["aaaaaaaa-0000-4000-8000-000000000001"].when == "apply"
    error_message = "A remediation runs again on destroy, which a disabled subscription refuses."
  }
  assert {
    condition     = length(azurerm_monitor_diagnostic_setting.this) == 0
    error_message = "Settings are created directly beside the policy, so they would conflict with it."
  }
}

run "activity_logs_module_subscriptions" {
  command = plan

  module {
    source = "./modules/activity-logs"
  }

  variables {
    short_id                       = "ab12"
    location                       = "eastus"
    subscription_ids               = ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"]
    eventhub_name                  = "lightlytics-cloud-events"
    eventhub_authorization_rule_id = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/resourceGroups/streamsec-ab12/providers/Microsoft.EventHub/namespaces/evhns-streamsec-main/authorizationRules/streamsec-send"
  }

  assert {
    condition     = length(azurerm_policy_definition.this) == 0 && length(azurerm_role_definition.policy) == 0 && length(azapi_resource_action.remediation) == 0
    error_message = "A subscriptions connection uses a policy."
  }
  assert {
    condition     = keys(azurerm_monitor_diagnostic_setting.this) == ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"]
    error_message = "Each subscription does not get an activity log setting."
  }
  assert {
    condition = alltrue([
      azurerm_monitor_diagnostic_setting.this["aaaaaaaa-0000-4000-8000-000000000002"].name == "streamsec-activity-ab12",
      azurerm_monitor_diagnostic_setting.this["aaaaaaaa-0000-4000-8000-000000000002"].target_resource_id == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000002",
      azurerm_monitor_diagnostic_setting.this["aaaaaaaa-0000-4000-8000-000000000002"].eventhub_name == "lightlytics-cloud-events",
    ])
    error_message = "The setting is not streamsec-activity-<short_id> on the subscription, to the Event Hub."
  }
  assert {
    condition     = [for log in azurerm_monitor_diagnostic_setting.this["aaaaaaaa-0000-4000-8000-000000000001"].enabled_log : log.category] == ["Administrative"]
    error_message = "The setting does not send exactly the Administrative category."
  }
}
