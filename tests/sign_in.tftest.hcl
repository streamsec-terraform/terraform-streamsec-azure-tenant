mock_provider "azurerm" {
  source          = "./tests/mocks/azurerm"
  override_during = plan
}
mock_provider "azuread" {
  source          = "./tests/mocks/azuread"
  override_during = plan
}
mock_provider "azapi" {
  override_during = plan
}
mock_provider "streamsec" {
  source          = "./tests/mocks/streamsec"
  override_during = plan
}
mock_provider "time" {
  override_during = plan
}

variables {
  display_name = "Contoso"
  location     = "eastus"
}

run "stream_app" {
  command = plan

  assert {
    condition     = length(module.stream_app) == 1 && length(module.own_app) == 0
    error_message = "By default Stream Security signs in with its own multitenant app."
  }
  assert {
    condition     = local.principal_object_id == "5e7c0000-0000-4000-8000-00000000000b"
    error_message = "Access is not granted to Stream Security's app in this tenant."
  }
  assert {
    condition     = streamsec_azure_connection_ack.this.own_app_client_id == null && streamsec_azure_connection_ack.this.own_app_client_secret == null
    error_message = "With Stream Security's app, no app credentials are sent."
  }
  assert {
    condition = tolist(keys(local.graph_app_roles)) == sort([
      "Directory.Read.All",
      "AuditLog.Read.All",
      "Policy.Read.All",
      "UserAuthenticationMethod.Read.All",
      "IdentityRiskEvent.Read.All",
      "IdentityRiskyUser.Read.All",
      "SecurityEvents.Read.All",
      "SecurityIncident.Read.All",
    ])
    error_message = "The Graph permissions are not the eight Stream Security asks for."
  }
  assert {
    condition     = local.graph_app_roles["SecurityIncident.Read.All"] == "00000008-0000-4000-8000-000000000008"
    error_message = "A Graph permission does not resolve to Microsoft Graph's app role."
  }
  assert {
    condition     = module.access.graph_permissions == keys(local.graph_app_roles)
    error_message = "Not every Graph permission is granted to an app without consent."
  }
}

run "stream_app_already_consented" {
  command = plan

  variables {
    stream_app_consented      = true
    graph_permissions_granted = ["Directory.Read.All", "AuditLog.Read.All"]
  }

  override_data {
    target = module.stream_app[0].data.azuread_service_principal.consented[0]
    values = {
      object_id = "5e7c0000-0000-4000-8000-00000000000c"
    }
  }

  assert {
    condition     = local.principal_object_id == "5e7c0000-0000-4000-8000-00000000000c"
    error_message = "The service principal of an app consented outside Terraform is managed by it, so destroy deletes it and every grant on it."
  }

  assert {
    condition = tolist(module.access.graph_permissions) == sort([
      "Policy.Read.All",
      "UserAuthenticationMethod.Read.All",
      "IdentityRiskEvent.Read.All",
      "IdentityRiskyUser.Read.All",
      "SecurityEvents.Read.All",
      "SecurityIncident.Read.All",
    ])
    error_message = "A Graph permission the app already has is granted again, which Azure refuses, or a missing one is not granted."
  }
}

run "graph_permissions_granted_unknown" {
  command = plan

  variables {
    graph_permissions_granted = ["Mail.Read"]
  }

  expect_failures = [streamsec_azure_connection.this]
}

run "graph_permissions_granted_with_new_app" {
  command = plan

  variables {
    own_app                   = {}
    graph_permissions_granted = ["Directory.Read.All"]
  }

  expect_failures = [streamsec_azure_connection.this]
}

run "own_app_created" {
  command = plan

  variables {
    own_app = {}
  }

  override_resource {
    target          = module.own_app[0].azuread_service_principal.this[0]
    override_during = plan
    values = {
      object_id = "0c0c0000-0000-4000-8000-000000000001"
    }
  }

  assert {
    condition     = length(module.stream_app) == 0 && length(module.own_app) == 1
    error_message = "own_app does not replace Stream Security's app."
  }
  assert {
    condition     = local.principal_object_id == "0c0c0000-0000-4000-8000-000000000001"
    error_message = "Access is not granted to the new app."
  }
  assert {
    condition     = streamsec_azure_connection_ack.this.own_app_client_id == "0a0a0000-0000-4000-8000-000000000002"
    error_message = "The new app's client ID is not sent."
  }
  assert {
    condition     = streamsec_azure_connection_ack.this.own_app_client_secret == "new-app-secret"
    error_message = "The new app's secret is not sent."
  }
  assert {
    condition = tolist(module.access.graph_permissions) == sort([
      "Directory.Read.All",
      "AuditLog.Read.All",
      "Policy.Read.All",
      "UserAuthenticationMethod.Read.All",
      "IdentityRiskEvent.Read.All",
      "IdentityRiskyUser.Read.All",
      "SecurityEvents.Read.All",
      "SecurityIncident.Read.All",
    ])
    error_message = "The new app is not granted exactly the eight Graph permissions."
  }
}

run "own_app_existing" {
  command = plan

  variables {
    own_app               = { client_id = "0d0d0000-0000-4000-8000-000000000001" }
    own_app_client_secret = "existing-secret"
  }

  override_data {
    target = module.own_app[0].data.azuread_service_principal.existing[0]
    values = {
      object_id = "0d0d0000-0000-4000-8000-000000000009"
    }
  }

  assert {
    condition     = local.principal_object_id == "0d0d0000-0000-4000-8000-000000000009"
    error_message = "Access is not granted to the existing app's service principal."
  }
  assert {
    condition     = streamsec_azure_connection_ack.this.own_app_client_id == "0d0d0000-0000-4000-8000-000000000001"
    error_message = "The existing app's client ID is not sent."
  }
  assert {
    condition     = streamsec_azure_connection_ack.this.own_app_client_secret == "existing-secret"
    error_message = "The existing app's secret is not sent."
  }
  assert {
    condition     = module.access.graph_permissions == keys(local.graph_app_roles)
    error_message = "The existing app does not get every Microsoft Graph permission."
  }
}
