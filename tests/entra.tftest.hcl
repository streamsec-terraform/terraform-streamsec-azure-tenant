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

run "entra_off" {
  command = plan

  assert {
    condition     = streamsec_azure_connection.this.entra == null && streamsec_azure_connection_ack.this.entra == null
    error_message = "Entra ID logs are on by default."
  }
  assert {
    condition     = length(module.entra_logs) == 0
    error_message = "An Entra ID diagnostic setting is created by default."
  }
}

run "entra_fixed_categories" {
  command = plan

  variables {
    entra_logs = {}
  }

  assert {
    condition     = tolist(streamsec_azure_connection.this.entra.categories) == tolist(["AuditLogs", "SignInLogs"]) && streamsec_azure_connection.this.entra.from_own_hub == false
    error_message = "AuditLogs and SignInLogs are not always sent."
  }
  assert {
    condition     = streamsec_azure_connection_ack.this.entra == streamsec_azure_connection.this.entra
    error_message = "The acknowledgement does not confirm the Entra ID logs."
  }
  assert {
    condition     = length(module.entra_logs) == 1
    error_message = "The Entra ID diagnostic setting is not created."
  }
}

run "entra_extra_categories" {
  command = plan

  variables {
    entra_logs = { categories = ["SignInLogs", "RiskyUsers", "NonInteractiveUserSignInLogs"] }
  }

  assert {
    condition     = tolist(local.entra_categories) == tolist(["AuditLogs", "SignInLogs", "RiskyUsers", "NonInteractiveUserSignInLogs"])
    error_message = "Extra categories are not added to the fixed ones once."
  }
  assert {
    condition     = tolist(streamsec_azure_connection.this.entra.categories) == tolist(["AuditLogs", "SignInLogs", "RiskyUsers", "NonInteractiveUserSignInLogs"])
    error_message = "The connection does not carry the categories."
  }
}

run "entra_all_categories" {
  command = plan

  variables {
    entra_logs = { categories = ["NonInteractiveUserSignInLogs", "ServicePrincipalSignInLogs", "ManagedIdentitySignInLogs", "RiskyUsers", "UserRiskEvents", "RiskyServicePrincipals", "ServicePrincipalRiskEvents", "ADFSSignInLogs", "NetworkAccessTrafficLogs", "EnrichedOffice365AuditLogs"] }
  }

  assert {
    condition     = length(local.entra_categories) == 12 && length(streamsec_azure_connection.this.entra.categories) == 12
    error_message = "Every Entra category is not sent."
  }
}

run "entra_without_realtime" {
  command = plan

  variables {
    realtime   = "off"
    entra_logs = {}
  }

  assert {
    condition     = keys(module.hub) == ["main"] && streamsec_azure_connection.this.collector == true
    error_message = "Entra ID logs without realtime events do not get Stream Security's Event Hub."
  }
  assert {
    condition     = local.hub_tags["main"]["streamsec-connection"] == "ab12"
    error_message = "The Event Hub for Entra ID logs is not tagged with the connection."
  }
  assert {
    condition     = length(module.activity_logs) == 0
    error_message = "Activity logs are sent with realtime off."
  }
}

run "entra_to_own_hub" {
  command = plan

  variables {
    realtime = "own"
    own_hub = {
      namespace_id = "/subscriptions/bbbbbbbb-0000-4000-8000-000000000001/resourceGroups/rg-hub/providers/Microsoft.EventHub/namespaces/evhns-corp"
      name         = "corp-events"
    }
    entra_logs = {}
  }

  assert {
    condition     = streamsec_azure_connection.this.entra.from_own_hub == false && length(module.entra_logs) == 1
    error_message = "The Entra ID setting is not created for the own Event Hub."
  }
}

run "entra_already_in_own_hub" {
  command = plan

  variables {
    realtime = "own"
    own_hub = {
      namespace_id = "/subscriptions/bbbbbbbb-0000-4000-8000-000000000001/resourceGroups/rg-hub/providers/Microsoft.EventHub/namespaces/evhns-corp"
      name         = "corp-events"
    }
    entra_logs = { from_own_hub = true }
  }

  assert {
    condition     = streamsec_azure_connection.this.entra.from_own_hub == true && streamsec_azure_connection_ack.this.entra.from_own_hub == true
    error_message = "Stream Security is not told the own Event Hub already has Entra ID logs."
  }
}

run "entra_refuses_provisioning_logs" {
  command = plan

  variables {
    entra_logs = { categories = ["ProvisioningLogs"] }
  }

  expect_failures = [var.entra_logs]
}

run "entra_refuses_unknown_category" {
  command = plan

  variables {
    entra_logs = { categories = ["signinlogs"] }
  }

  expect_failures = [var.entra_logs]
}
