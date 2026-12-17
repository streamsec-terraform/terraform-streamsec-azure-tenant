mock_provider "azurerm" {
  source          = "./tests/mocks/azurerm"
  override_during = plan
}
mock_provider "azuread" {
  source          = "./tests/mocks/azuread"
  override_during = plan
}
mock_provider "time" {
  override_during = plan
}

run "access_module" {
  command = plan

  module {
    source = "./modules/access"
  }

  variables {
    principal_object_id = "5e7c0000-0000-4000-8000-00000000000b"
    graph_object_id     = "6a6a0000-0000-4000-8000-000000000001"
    graph_app_roles = {
      "Directory.Read.All" = "00000001-0000-4000-8000-000000000001"
      "AuditLog.Read.All"  = "00000002-0000-4000-8000-000000000002"
    }
    reader_scopes = [
      "/providers/Microsoft.Management/managementGroups/mg-platform",
      "/subscriptions/aaaaaaaa-0000-4000-8000-000000000002",
    ]
  }

  assert {
    condition     = keys(azuread_app_role_assignment.graph) == ["AuditLog.Read.All", "Directory.Read.All"]
    error_message = "Each Graph permission is not granted."
  }
  assert {
    condition = alltrue([
      for grant in values(azuread_app_role_assignment.graph) :
      grant.principal_object_id == "5e7c0000-0000-4000-8000-00000000000b" && grant.resource_object_id == "6a6a0000-0000-4000-8000-000000000001"
    ])
    error_message = "Graph permissions are not granted to the app on Microsoft Graph."
  }
  assert {
    condition     = azuread_app_role_assignment.graph["AuditLog.Read.All"].app_role_id == "00000002-0000-4000-8000-000000000002"
    error_message = "A Graph permission is granted with the wrong app role."
  }
  assert {
    condition     = keys(azurerm_role_assignment.reader) == ["/providers/Microsoft.Management/managementGroups/mg-platform", "/subscriptions/aaaaaaaa-0000-4000-8000-000000000002"]
    error_message = "Reader is not granted at each scope."
  }
  assert {
    condition = alltrue([
      for grant in values(azurerm_role_assignment.reader) :
      grant.role_definition_name == "Reader" && grant.principal_id == "5e7c0000-0000-4000-8000-00000000000b" && grant.principal_type == "ServicePrincipal"
    ])
    error_message = "The app is not granted Reader."
  }
}

run "stream_app_module" {
  command = plan

  module {
    source = "./modules/stream-app"
  }

  variables {
    app_id = "5e7c0000-0000-4000-8000-00000000000a"
  }

  assert {
    condition     = azuread_service_principal.this[0].client_id == "5e7c0000-0000-4000-8000-00000000000a" && azuread_service_principal.this[0].use_existing != true
    error_message = "Stream Security's app is not added to the tenant, or a service principal already there is taken over, so destroy deletes it."
  }
  assert {
    condition     = output.object_id == "5e7c0000-0000-4000-8000-00000000000b"
    error_message = "The app's service principal is not returned."
  }
}

run "stream_app_module_consented" {
  command = plan

  module {
    source = "./modules/stream-app"
  }

  variables {
    app_id    = "5e7c0000-0000-4000-8000-00000000000a"
    consented = true
  }

  assert {
    condition     = length(azuread_service_principal.this) == 0 && data.azuread_service_principal.consented[0].client_id == "5e7c0000-0000-4000-8000-00000000000a"
    error_message = "The service principal of an app consented outside Terraform is managed by it, so destroy deletes it and every grant on it."
  }
  assert {
    condition     = output.object_id == "6a6a0000-0000-4000-8000-000000000001"
    error_message = "The consented app's existing service principal is not returned."
  }
}

run "own_app_module_creates_app" {
  command = plan

  module {
    source = "./modules/own-app"
  }

  variables {
    graph_client_id = "00000003-0000-0000-c000-000000000000"
    graph_app_roles = {
      "Directory.Read.All" = "00000001-0000-4000-8000-000000000001"
      "AuditLog.Read.All"  = "00000002-0000-4000-8000-000000000002"
    }
  }

  assert {
    condition     = azuread_application_registration.this[0].display_name == "Stream Security" && azuread_application_registration.this[0].sign_in_audience == "AzureADMyOrg"
    error_message = "The app is not a single-tenant app named Stream Security."
  }
  assert {
    condition     = azuread_application_api_access.graph[0].api_client_id == "00000003-0000-0000-c000-000000000000"
    error_message = "The app does not request Microsoft Graph permissions."
  }
  assert {
    condition     = toset(azuread_application_api_access.graph[0].role_ids) == toset(["00000001-0000-4000-8000-000000000001", "00000002-0000-4000-8000-000000000002"])
    error_message = "The app does not request the Graph app roles."
  }
  assert {
    condition     = time_rotating.secret[0].rotation_days == 180 && azuread_application_password.this[0].rotate_when_changed != null
    error_message = "The app's secret does not rotate every 180 days."
  }
  assert {
    condition     = output.client_id == "0a0a0000-0000-4000-8000-000000000002" && output.client_secret == "new-app-secret"
    error_message = "The new app's credentials are not returned."
  }
  assert {
    condition     = issensitive(output.client_secret)
    error_message = "The app's secret is not sensitive."
  }
  assert {
    condition     = length(data.azuread_service_principal.existing) == 0
    error_message = "An existing app is looked up when creating one."
  }
}

run "own_app_module_existing_app" {
  command = plan

  module {
    source = "./modules/own-app"
  }

  variables {
    client_id       = "0d0d0000-0000-4000-8000-000000000001"
    client_secret   = "existing-secret"
    graph_client_id = "00000003-0000-0000-c000-000000000000"
    graph_app_roles = {}
  }

  assert {
    condition = alltrue([
      length(azuread_application_registration.this) == 0,
      length(azuread_application_api_access.graph) == 0,
      length(azuread_service_principal.this) == 0,
      length(azuread_application_password.this) == 0,
      length(time_rotating.secret) == 0,
    ])
    error_message = "The existing app is changed."
  }
  assert {
    condition     = output.client_id == "0d0d0000-0000-4000-8000-000000000001" && output.client_secret == "existing-secret"
    error_message = "The existing app's credentials are not passed through."
  }
  assert {
    condition     = data.azuread_service_principal.existing[0].client_id == "0d0d0000-0000-4000-8000-000000000001"
    error_message = "The existing app's service principal is not looked up."
  }
}

run "entra_logs_module" {
  command = plan

  module {
    source = "./modules/entra-logs"
  }

  variables {
    categories          = ["AuditLogs", "SignInLogs", "RiskyUsers"]
    principal_object_id = "c1c10000-0000-4000-8000-000000000001"
    eventhub = {
      name                  = "lightlytics-cloud-events"
      authorization_rule_id = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/resourceGroups/streamsec-ab12/providers/Microsoft.EventHub/namespaces/evhns-streamsec-main/authorizationRules/streamsec-send"
    }
  }

  assert {
    condition     = azurerm_monitor_aad_diagnostic_setting.this[0].name == "streamsec-entra"
    error_message = "The Entra ID setting is not named streamsec-entra, which Stream Security reads."
  }
  assert {
    condition     = azurerm_monitor_aad_diagnostic_setting.this[0].eventhub_name == "lightlytics-cloud-events" && endswith(azurerm_monitor_aad_diagnostic_setting.this[0].eventhub_authorization_rule_id, "/authorizationRules/streamsec-send")
    error_message = "The Entra ID setting does not send to the Event Hub with the send rule."
  }
  assert {
    condition     = toset([for log in azurerm_monitor_aad_diagnostic_setting.this[0].enabled_log : log.category]) == toset(["AuditLogs", "SignInLogs", "RiskyUsers"])
    error_message = "The Entra ID setting does not send exactly the categories."
  }
  assert {
    condition     = azurerm_role_assignment.monitoring_reader.name == "9cb10d1a-a2fd-5adf-ae20-10a793cffb3e"
    error_message = "The Monitoring Reader assignment is not named as Stream Security names it, so both would collide."
  }
  assert {
    condition = alltrue([
      azurerm_role_assignment.monitoring_reader.scope == "/providers/microsoft.aadiam",
      azurerm_role_assignment.monitoring_reader.role_definition_id == "/providers/Microsoft.Authorization/roleDefinitions/43d0d8ad-25c7-4714-9337-8ba259a9fe05",
      azurerm_role_assignment.monitoring_reader.principal_id == "c1c10000-0000-4000-8000-000000000001",
    ])
    error_message = "The app cannot read the Entra ID diagnostic settings."
  }
}

run "entra_logs_module_own_hub" {
  command = plan

  module {
    source = "./modules/entra-logs"
  }

  variables {
    categories          = ["AuditLogs", "SignInLogs"]
    principal_object_id = "c1c10000-0000-4000-8000-000000000001"
  }

  assert {
    condition     = length(azurerm_monitor_aad_diagnostic_setting.this) == 0
    error_message = "An Entra ID setting is created though the own Event Hub already has the logs."
  }
  assert {
    condition     = azurerm_role_assignment.monitoring_reader.scope == "/providers/microsoft.aadiam"
    error_message = "The app cannot check the Entra ID diagnostic settings."
  }
}
