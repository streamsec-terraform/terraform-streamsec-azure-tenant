data "azurerm_client_config" "current" {}

data "azurerm_subscription" "current" {}

data "streamsec_host" "this" {}

data "azuread_application_published_app_ids" "well_known" {}

data "azuread_service_principal" "msgraph" {
  client_id = data.azuread_application_published_app_ids.well_known.result["MicrosoftGraph"]
}

data "azurerm_subscriptions" "all" {}

data "azurerm_management_group" "this" {
  for_each = toset(local.management_group_ids)
  name     = each.value
}

data "azapi_resource_list" "remediations" {
  for_each = toset([
    for id in distinct(concat(flatten(values(local.group_subscription_ids)), local.subscription_ids)) : id
    if local.read_remediations && !contains(local.enabled_subscription_ids, id) && !contains(local.excluded_ids, id)
  ])
  type                   = "Microsoft.PolicyInsights/remediations@2021-10-01"
  parent_id              = "/subscriptions/${each.key}"
  response_export_values = { names = "reverse(sort_by(value, &to_string(properties.createdOn)))[].name" }
}

data "azapi_resource_list" "records" {
  for_each               = toset(local.new_connection ? [] : local.held_subscription_ids)
  type                   = "Microsoft.Resources/deployments@2022-09-01"
  parent_id              = "/subscriptions/${each.key}"
  response_export_values = { records = "value[?starts_with(name, 'streamsec-${local.short_id}')].{name: name, location: location, parameters: properties.parameters}" }
}

locals {
  template_version = "2.0.0"
  graph_permissions = [
    "Directory.Read.All",
    "AuditLog.Read.All",
    "Policy.Read.All",
    "UserAuthenticationMethod.Read.All",
    "IdentityRiskEvent.Read.All",
    "IdentityRiskyUser.Read.All",
    "SecurityEvents.Read.All",
    "SecurityIncident.Read.All",
  ]
  graph_app_roles = { for permission in local.graph_permissions : permission => data.azuread_service_principal.msgraph.app_role_ids[permission] }

  tenant_id           = data.azurerm_client_config.current.tenant_id
  hub_subscription_id = lower(data.azurerm_subscription.current.subscription_id)
  short_id            = streamsec_azure_connection.this.short_id
  new_connection      = terraform_data.connection_created.input == plantimestamp()

  by_subscriptions     = var.scope == "subscriptions"
  subscription_ids     = [for id in var.subscription_ids : lower(id)]
  excluded_ids         = [for id in var.excluded_subscription_ids : lower(id)]
  management_group_ids = var.scope == "tenant" ? [local.tenant_id] : var.scope == "management_groups" ? var.management_group_ids : []
  scope_ids = concat(
    [for id in local.management_group_ids : "/providers/Microsoft.Management/managementGroups/${id}"],
    [for id in local.subscription_ids : "/subscriptions/${id}" if local.by_subscriptions],
  )

  enabled_subscription_ids = [for subscription in data.azurerm_subscriptions.all.subscriptions : lower(subscription.subscription_id) if subscription.state == "Enabled"]
  group_subscription_ids = {
    for group in local.management_group_ids : group => [
      for id in data.azurerm_management_group.this[group].all_subscription_ids : trimprefix(lower(id), "/subscriptions/")
    ]
  }
  first_group = {
    for id in distinct(flatten(values(local.group_subscription_ids))) : id => [
      for group in local.management_group_ids : group if contains(local.group_subscription_ids[group], id)
    ][0]
  }
  subscriptions_by_group = {
    for group in local.management_group_ids : group => [for id, first in local.first_group : id if first == group]
  }
  excluded_by_group = {
    for group in local.management_group_ids : group => [for id in local.excluded_ids : id if contains(local.group_subscription_ids[group], id)]
  }
  remediation_names = { for id, remediations in data.azapi_resource_list.remediations : id => try(remediations.output.names, []) }
  activity_groups = {
    for group, ids in local.subscriptions_by_group : group => [
      for id in ids : id if contains(local.enabled_subscription_ids, id) || anytrue([for name in lookup(local.remediation_names, id, []) : name == "streamsec-${local.short_id}-activity"])
    ]
  }

  own_app             = var.own_app != null
  principal_object_id = local.own_app ? module.own_app[0].object_id : module.stream_app[0].object_id

  main_hub = var.realtime != "off" || var.entra_logs != null
  locations = {
    for key, location in merge({ main = var.location }, { for key, region in var.regions : key => region.location }) :
    key => lower(replace(location, " ", ""))
  }
  name_suffixes = {
    for key in keys(local.locations) : key => substr(sha1("${local.hub_subscription_id}/${local.short_id}/${key}"), 0, 13)
  }
  own_hubs = {
    for key, hub in merge({ main = var.realtime == "own" ? var.own_hub : null }, { for key, region in var.regions : key => region.own_hub }) :
    key => hub == null ? null : {
      namespace_id          = hub.namespace_id
      name                  = hub.name
      authorization_rule_id = coalesce(hub.authorization_rule_id, "${hub.namespace_id}/authorizationRules/RootManageSharedAccessKey")
    }
  }
  hubs = {
    for key, hub in merge(
      { main = { service_plan_id = var.service_plan_id, function_virtual_network_subnet_id = var.function_virtual_network_subnet_id } },
      { for key, region in var.regions : key => { service_plan_id = region.service_plan_id, function_virtual_network_subnet_id = region.function_virtual_network_subnet_id } },
    ) : key => hub if key != "main" || local.main_hub
  }
  flow_logs = {
    for key, flow_logs in merge({ main = var.flow_logs }, { for key, region in var.regions : key => region.flow_logs }) : key => flow_logs if flow_logs != null
  }
  user_tags       = { for key, value in var.tags : key => value if lower(key) != "streamsec-connection" }
  connection_tags = merge(local.user_tags, { "streamsec-connection" = local.short_id })
  hub_tags        = { for key in keys(local.hubs) : key => key == "main" ? local.connection_tags : local.user_tags }

  activity_policy   = var.realtime == "stream" && !local.by_subscriptions
  resource_policies = var.key_vault_logs || var.storage_blob_logs || var.storage_file_logs
  read_remediations = !local.new_connection && (local.activity_policy || local.resource_policies)
  list_keys_hubs    = [for key in keys(local.hubs) : key if local.resource_policies || (key == "main" && local.activity_policy)]

  policy_scopes = merge(
    {
      for group in local.management_group_ids : group => {
        management_group_id       = "/providers/Microsoft.Management/managementGroups/${group}"
        subscriptions             = [for id in local.subscriptions_by_group[group] : id if !contains(local.excluded_ids, id)]
        excluded_subscription_ids = local.excluded_by_group[group]
      }
    },
    { for scope in(local.by_subscriptions ? ["subscriptions"] : []) : scope => { management_group_id = null, subscriptions = local.subscription_ids, excluded_subscription_ids = [] } },
  )
  policy_targets = merge([
    for hub_key in keys(local.hubs) : {
      for scope_key, scope in local.policy_scopes : (local.by_subscriptions ? hub_key : "${scope_key}/${hub_key}") => merge(scope, { region_key = hub_key })
    }
  ]...)
  destinations = { for key, target in local.policy_targets : key => substr(sha1(jsonencode({ hub = local.own_hubs[target.region_key], location = local.locations[target.region_key] })), 0, 8) }
  resource_policy_scopes = toset(flatten([
    for target in values(local.policy_targets) : target.management_group_id == null ? [for id in target.subscriptions : "/subscriptions/${id}"] : [target.management_group_id]
    if local.resource_policies
  ]))
  resource_policy_actions = one(one([for resource in jsondecode(file("${path.module}/modules/activity-logs/policy.json")).resources : resource.properties if resource.type == "Microsoft.Authorization/roleDefinitions"]).permissions).actions
  resource_policy_role_ids = {
    for scope, role in azurerm_role_definition.resource_policy : scope => "${startswith(scope, "/subscriptions/") ? scope : ""}/providers/Microsoft.Authorization/roleDefinitions/${role.role_definition_id}"
  }
  candidate_remediations = merge(concat(
    [for key, target in local.policy_targets : { for id, remediation in module.key_vault_logs[key].remediations : "key_vault/${target.region_key}/${id}" => merge(remediation, { subscription_id = id, destination = local.destinations[key] }) } if var.key_vault_logs],
    [for key, target in local.policy_targets : { for id, remediation in module.storage_blob_logs[key].remediations : "storage_blob/${target.region_key}/${id}" => merge(remediation, { subscription_id = id, destination = local.destinations[key] }) } if var.storage_blob_logs],
    [for key, target in local.policy_targets : { for id, remediation in module.storage_file_logs[key].remediations : "storage_file/${target.region_key}/${id}" => merge(remediation, { subscription_id = id, destination = local.destinations[key] }) } if var.storage_file_logs],
  )...)
  held_remediation_names = {
    for key, remediation in local.candidate_remediations : key => try([
      for name in local.remediation_names[remediation.subscription_id] : name
      if startswith(name, "${remediation.name}-${local.short_id}-") && length(name) == length("${remediation.name}-${local.short_id}-") + 8
    ][0], null)
  }
  remediations = {
    for key, remediation in local.candidate_remediations : key => {
      subscription_id      = remediation.subscription_id
      policy_assignment_id = remediation.policy_assignment_id
      name                 = contains(local.enabled_subscription_ids, remediation.subscription_id) ? "${remediation.name}-${local.short_id}-${remediation.destination}" : local.held_remediation_names[key]
    }
    if contains(local.enabled_subscription_ids, remediation.subscription_id) || local.held_remediation_names[key] != null
  }

  connection_own_hub = var.own_hub == null ? null : { namespace = basename(var.own_hub.namespace_id), name = var.own_hub.name }
  entra_categories   = var.entra_logs == null ? [] : distinct(concat(["AuditLogs", "SignInLogs"], var.entra_logs.categories))
  connection_entra   = var.entra_logs == null ? null : { categories = local.entra_categories, from_own_hub = var.entra_logs.from_own_hub }

  settings           = jsonencode({ realtime = var.realtime, own_hub = local.connection_own_hub, entra = local.connection_entra })
  own_hub_parameters = var.own_hub == null ? {} : { ownHubNamespaceId = var.own_hub.namespace_id, ownHubName = var.own_hub.name }
  desired_records = merge(
    {
      for group in local.management_group_ids : "install/${group}" => {
        name       = "streamsec-${local.short_id}"
        scope_id   = "/providers/Microsoft.Management/managementGroups/${group}"
        parameters = merge(local.own_hub_parameters, { settings = local.settings })
      }
    },
    {
      for group in local.management_group_ids : "policy/${group}" => {
        name     = "streamsec-${local.short_id}-policy"
        scope_id = "/providers/Microsoft.Management/managementGroups/${group}"
      } if var.realtime == "stream"
    },
    {
      for id in local.subscription_ids : "install/${id}" => {
        name       = "streamsec-${local.short_id}"
        scope_id   = "/subscriptions/${id}"
        parameters = { eventHubSubscription = local.main_hub ? local.hub_subscription_id : "", settings = local.settings }
      } if local.by_subscriptions
    },
    {
      for id in [local.hub_subscription_id] : "hub/${id}" => {
        name       = "streamsec-${local.short_id}-hub"
        scope_id   = "/subscriptions/${id}"
        parameters = merge(local.own_hub_parameters, { settings = local.settings })
      } if local.by_subscriptions && local.main_hub
    },
    {
      for id in local.subscription_ids : "activity/${id}" => {
        name       = "streamsec-${local.short_id}-activity"
        scope_id   = "/subscriptions/${id}"
        parameters = { settings = local.settings }
      } if local.by_subscriptions && var.realtime == "stream"
    },
  )
  held_subscription_ids = [for id in local.subscription_ids : id if local.by_subscriptions && !contains(local.enabled_subscription_ids, id)]
  record_kinds          = { "streamsec-${local.short_id}" = "install", "streamsec-${local.short_id}-hub" = "hub", "streamsec-${local.short_id}-activity" = "activity" }
  held_records = merge([
    for id, list in data.azapi_resource_list.records : {
      for record in try(list.output.records, []) : "${local.record_kinds[record.name]}/${id}" => {
        name             = record.name
        scope_id         = "/subscriptions/${id}"
        template_version = record.parameters.templateVersion.value
        location         = record.location
        parameters       = { for name, parameter in record.parameters : name => parameter.value if !contains(["connectionToken", "templateVersion"], name) }
      } if contains(keys(local.record_kinds), record.name)
    }
  ]...)
  held_activity_ids = [for key in keys(local.held_records) : trimprefix(key, "activity/") if startswith(key, "activity/")]
  records = merge(
    { for key, record in local.desired_records : key => record if !contains(local.held_subscription_ids, trimprefix(record.scope_id, "/subscriptions/")) },
    local.held_records,
  )
}

################################################################################
# Connection
################################################################################

resource "streamsec_azure_connection" "this" {
  display_name     = var.display_name
  tenant_id        = local.tenant_id
  scope            = var.scope
  subscription_ids = local.by_subscriptions ? local.subscription_ids : null
  realtime         = var.realtime
  own_hub          = local.connection_own_hub
  entra            = local.connection_entra
  collector        = length(local.hubs) > 0 || length(local.flow_logs) > 0

  lifecycle {
    precondition {
      condition     = (var.scope == "management_groups") == (length(var.management_group_ids) > 0)
      error_message = "management_group_ids lists the groups with scope = \"management_groups\", and only then."
    }
    precondition {
      condition     = local.by_subscriptions == (length(var.subscription_ids) > 0)
      error_message = "subscription_ids lists the subscriptions with scope = \"subscriptions\", and only then."
    }
    precondition {
      condition     = !local.by_subscriptions || length(var.excluded_subscription_ids) == 0
      error_message = "excluded_subscription_ids goes with the tenant and management_groups scopes; with scope = \"subscriptions\", list only the subscriptions to read."
    }
    precondition {
      condition     = (var.realtime == "own") == (var.own_hub != null)
      error_message = "own_hub names your Event Hub with realtime = \"own\", and only then."
    }
    precondition {
      condition     = !try(var.entra_logs.from_own_hub, false) || var.realtime == "own"
      error_message = "entra_logs.from_own_hub goes with realtime = \"own\"."
    }
    precondition {
      condition     = try(var.own_app.client_id, null) == null ? var.own_app_client_secret == null : var.own_app_client_secret != null
      error_message = "own_app_client_secret goes with own_app.client_id, an existing app registration, and only then."
    }
    precondition {
      condition     = alltrue([for permission in var.graph_permissions_granted : contains(local.graph_permissions, permission)])
      error_message = "Each of graph_permissions_granted is one of the Microsoft Graph permissions Stream Security needs: ${join(", ", local.graph_permissions)}."
    }
    precondition {
      condition     = length(var.graph_permissions_granted) == 0 || var.own_app == null || try(var.own_app.client_id, null) != null
      error_message = "graph_permissions_granted lists permissions an existing app already has. A new app registration (own_app without client_id) has none, so leave graph_permissions_granted empty."
    }
    precondition {
      condition     = length(distinct([for key in keys(local.hubs) : local.locations[key]])) == length(local.hubs)
      error_message = "Each region of regions is a location of its own, other than location, which already has the main Event Hub."
    }
    precondition {
      condition     = !local.resource_policies || length(local.hubs) > 0
      error_message = "key_vault_logs, storage_blob_logs and storage_file_logs send to Stream Security's Event Hubs: set realtime to \"stream\" or \"own\", or add regions."
    }
    precondition {
      condition     = !local.by_subscriptions || !local.resource_policies || alltrue([for id in local.subscription_ids : id == local.hub_subscription_id])
      error_message = "With scope = \"subscriptions\", Key Vault and Storage logs work only in the azurerm provider's subscription, where their policies are defined. To send them from more subscriptions, use scope = \"management_groups\"."
    }
    precondition {
      condition     = var.scope != "management_groups" || length(local.hubs) == 0 || contains(flatten(values(local.group_subscription_ids)), local.hub_subscription_id)
      error_message = "With scope = \"management_groups\", the Event Hubs go in a subscription under one of the groups: point the azurerm provider at one."
    }
    precondition {
      condition     = !local.by_subscriptions || !local.main_hub || contains(local.subscription_ids, local.hub_subscription_id)
      error_message = "With scope = \"subscriptions\", the Event Hub goes in one of subscription_ids: point the azurerm provider at one of them."
    }
  }
}

resource "terraform_data" "connection_created" {
  input            = plantimestamp()
  triggers_replace = streamsec_azure_connection.this.id

  lifecycle {
    ignore_changes = [input]
  }
}

################################################################################
# Sign-in and access
################################################################################

module "stream_app" {
  source = "./modules/stream-app"
  count  = local.own_app ? 0 : 1

  app_id    = streamsec_azure_connection.this.app_id
  consented = var.stream_app_consented
}

module "own_app" {
  source = "./modules/own-app"
  count  = local.own_app ? 1 : 0

  client_id       = var.own_app.client_id
  client_secret   = var.own_app_client_secret
  display_name    = var.own_app.display_name
  rotation_days   = var.own_app.rotation_days
  graph_client_id = data.azuread_application_published_app_ids.well_known.result["MicrosoftGraph"]
  graph_app_roles = local.graph_app_roles
}

module "access" {
  source = "./modules/access"

  principal_object_id = local.principal_object_id
  graph_object_id     = data.azuread_service_principal.msgraph.object_id
  graph_app_roles     = { for permission, role_id in local.graph_app_roles : permission => role_id if !contains(var.graph_permissions_granted, permission) }
  reader_scopes       = local.scope_ids
}

################################################################################
# Event Hubs and collectors
################################################################################

resource "azurerm_resource_group" "this" {
  count    = length(local.hubs) > 0 ? 1 : 0
  name     = "streamsec-${local.short_id}"
  location = var.location
  tags     = local.connection_tags
}

module "hub" {
  source   = "./modules/realtime-hub"
  for_each = local.hubs

  name_suffix                        = local.name_suffixes[each.key]
  resource_group_name                = azurerm_resource_group.this[0].name
  location                           = local.locations[each.key]
  own_hub                            = local.own_hubs[each.key]
  api_url                            = data.streamsec_host.this.host
  api_token                          = streamsec_azure_connection.this.collector_token
  service_plan_id                    = each.value.service_plan_id
  function_virtual_network_subnet_id = each.value.function_virtual_network_subnet_id
  function_public_access_enabled     = var.function_public_access_enabled
  tags                               = local.hub_tags[each.key]
}

resource "azurerm_role_definition" "list_keys" {
  count       = length(local.list_keys_hubs) > 0 ? 1 : 0
  name        = "Stream Security list Event Hub keys ${local.short_id}"
  description = "Lets Stream Security's policies point diagnostic settings at its Event Hubs"
  scope       = azurerm_resource_group.this[0].id

  permissions {
    actions = ["Microsoft.EventHub/namespaces/authorizationRules/listkeys/action"]
  }

  assignable_scopes = distinct(concat(
    [azurerm_resource_group.this[0].id],
    [for key in local.list_keys_hubs : regex("(?i)^/subscriptions/[^/]+/resourceGroups/[^/]+", local.own_hubs[key].namespace_id) if local.own_hubs[key] != null],
  ))
}

resource "azurerm_role_definition" "resource_policy" {
  for_each    = local.resource_policy_scopes
  name        = "Stream Security resource-log policy ${local.short_id} ${basename(each.key)}"
  description = "Lets Stream Security's Key Vault and Storage log policies add their diagnostic settings to new resources"
  scope       = each.key

  permissions {
    actions = local.resource_policy_actions
  }

  assignable_scopes = [each.key]
}

################################################################################
# Activity and Entra ID logs
################################################################################

module "activity_logs" {
  source = "./modules/activity-logs"
  count  = var.realtime == "stream" ? 1 : 0

  short_id                       = local.short_id
  location                       = var.location
  management_groups              = local.activity_groups
  subscription_ids               = local.subscription_ids
  excluded_subscription_ids      = local.excluded_by_group
  eventhub_authorization_rule_id = module.hub["main"].eventhub_authorization_rule_id
  eventhub_name                  = module.hub["main"].eventhub_name
  list_keys_role_definition_id   = local.activity_policy ? azurerm_role_definition.list_keys[0].role_definition_resource_id : null
}

module "entra_logs" {
  source = "./modules/entra-logs"
  count  = var.entra_logs == null ? 0 : 1

  categories          = local.entra_categories
  principal_object_id = local.principal_object_id
  eventhub = var.entra_logs.from_own_hub ? null : {
    name                  = module.hub["main"].eventhub_name
    authorization_rule_id = module.hub["main"].eventhub_authorization_rule_id
  }
}

################################################################################
# Key Vault, Storage and flow logs
################################################################################

module "key_vault_logs" {
  source   = "./modules/diagnostic-policy-kv"
  for_each = { for key, target in local.policy_targets : key => target if var.key_vault_logs }

  subscriptions                            = each.value.subscriptions
  management_group_id                      = each.value.management_group_id
  location                                 = local.locations[each.value.region_key]
  region_key                               = each.value.region_key
  eventhub_namespace_authorization_rule_id = module.hub[each.value.region_key].eventhub_authorization_rule_id
  eventhub_name                            = module.hub[each.value.region_key].eventhub_name
  excluded_subscription_ids                = each.value.excluded_subscription_ids
  list_keys_role_definition_id             = azurerm_role_definition.list_keys[0].role_definition_resource_id
  policy_identity_id                       = null
  system_identity                          = true
  policy_role_definition_ids               = local.resource_policy_role_ids
  create_remediations                      = false
  require_destination                      = true
}

module "storage_blob_logs" {
  source   = "./modules/diagnostic-policy-sa"
  for_each = { for key, target in local.policy_targets : key => target if var.storage_blob_logs }

  subscriptions                            = each.value.subscriptions
  management_group_id                      = each.value.management_group_id
  location                                 = local.locations[each.value.region_key]
  region_key                               = each.value.region_key
  eventhub_namespace_authorization_rule_id = module.hub[each.value.region_key].eventhub_authorization_rule_id
  eventhub_name                            = module.hub[each.value.region_key].eventhub_name
  excluded_subscription_ids                = each.value.excluded_subscription_ids
  list_keys_role_definition_id             = azurerm_role_definition.list_keys[0].role_definition_resource_id
  policy_identity_id                       = null
  system_identity                          = true
  policy_role_definition_ids               = local.resource_policy_role_ids
  create_remediations                      = false
  require_destination                      = true
}

module "storage_file_logs" {
  source   = "./modules/diagnostic-policy-sa-files"
  for_each = { for key, target in local.policy_targets : key => target if var.storage_file_logs }

  subscriptions                            = each.value.subscriptions
  management_group_id                      = each.value.management_group_id
  location                                 = local.locations[each.value.region_key]
  region_key                               = each.value.region_key
  eventhub_namespace_authorization_rule_id = module.hub[each.value.region_key].eventhub_authorization_rule_id
  eventhub_name                            = module.hub[each.value.region_key].eventhub_name
  excluded_subscription_ids                = each.value.excluded_subscription_ids
  list_keys_role_definition_id             = azurerm_role_definition.list_keys[0].role_definition_resource_id
  policy_identity_id                       = null
  system_identity                          = true
  policy_role_definition_ids               = local.resource_policy_role_ids
  create_remediations                      = false
  require_destination                      = true
}

resource "azapi_resource_action" "remediation" {
  for_each    = local.remediations
  type        = "Microsoft.PolicyInsights/remediations@2021-10-01"
  resource_id = "/subscriptions/${each.value.subscription_id}/providers/Microsoft.PolicyInsights/remediations/${each.value.name}"
  method      = "PUT"
  when        = "apply"

  body = {
    properties = {
      policyAssignmentId    = each.value.policy_assignment_id
      resourceDiscoveryMode = "ReEvaluateCompliance"
    }
  }

  lifecycle {
    ignore_changes = [body]
  }

  depends_on = [module.key_vault_logs, module.storage_blob_logs, module.storage_file_logs]
}

module "flow_logs" {
  source   = "./modules/flowlogs"
  for_each = local.flow_logs

  storage_account_name                = each.value.storage_account_name
  storage_account_resource_group_name = each.value.storage_account_resource_group_name
  network_traffic_container_name      = each.value.network_traffic_container_name
  location                            = local.locations[each.key]
  resource_group_name                 = "streamsec-${local.short_id}-flowlogs-${each.key}"
  function_name                       = "func-streamsec-flowlogs-${local.name_suffixes[each.key]}"
  service_plan_id                     = each.value.service_plan_id
  function_virtual_network_subnet_id  = each.value.function_virtual_network_subnet_id
  function_public_access_enabled      = var.function_public_access_enabled
  read_tenant_token                   = false
  api_token                           = streamsec_azure_connection.this.collector_token
  tags                                = local.user_tags
}

################################################################################
# Install records and acknowledgement
################################################################################

module "report_back" {
  source = "./modules/report-back"

  records          = local.records
  connection_token = streamsec_azure_connection.this.connection_token
  template_version = local.template_version
  location         = var.location

  depends_on = [
    module.stream_app,
    module.own_app,
    module.access,
    azurerm_resource_group.this,
    module.hub,
    azurerm_role_definition.list_keys,
    module.activity_logs,
    module.entra_logs,
    module.key_vault_logs,
    module.storage_blob_logs,
    module.storage_file_logs,
    azapi_resource_action.remediation,
    module.flow_logs,
  ]
}

resource "streamsec_azure_connection_ack" "this" {
  connection_id             = streamsec_azure_connection.this.id
  own_app_client_id         = local.own_app ? module.own_app[0].client_id : null
  own_app_client_secret     = local.own_app ? module.own_app[0].client_secret : null
  realtime                  = var.realtime
  own_hub                   = local.connection_own_hub
  entra                     = local.connection_entra
  management_groups         = local.management_group_ids
  excluded_subscription_ids = local.excluded_ids
  auto_onboard              = var.auto_onboard

  depends_on = [module.report_back]

  lifecycle {
    precondition {
      condition     = var.realtime == "stream" || length(local.held_activity_ids) == 0
      error_message = "realtime stays \"stream\" while a listed subscription with the streamsec-activity-${local.short_id} setting is disabled, as Azure refuses to remove the setting there: ${join(", ", local.held_activity_ids)}. Enable it again first."
    }
  }
}
