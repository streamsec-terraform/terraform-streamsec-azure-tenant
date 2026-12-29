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

run "refuses_unknown_scope" {
  command = plan

  variables {
    scope = "account"
  }

  expect_failures = [var.scope]
}

run "refuses_unknown_realtime" {
  command = plan

  variables {
    realtime = "events"
  }

  expect_failures = [var.realtime]
}

run "refuses_malformed_subscription_id" {
  command = plan

  variables {
    scope            = "subscriptions"
    subscription_ids = ["contoso-prod"]
  }

  expect_failures = [var.subscription_ids]
}

run "refuses_repeated_subscription_id" {
  command = plan

  variables {
    scope            = "subscriptions"
    subscription_ids = ["AAAAAAAA-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000001"]
  }

  expect_failures = [var.subscription_ids]
}

run "refuses_repeated_management_group_id" {
  command = plan

  variables {
    scope                = "management_groups"
    management_group_ids = ["mg-platform", "MG-Platform"]
  }

  expect_failures = [var.management_group_ids]
}

run "refuses_malformed_excluded_subscription_id" {
  command = plan

  variables {
    excluded_subscription_ids = ["/subscriptions/aaaaaaaa-0000-4000-8000-000000000002"]
  }

  expect_failures = [var.excluded_subscription_ids]
}

run "refuses_malformed_own_hub" {
  command = plan

  variables {
    realtime = "own"
    own_hub  = { namespace_id = "evhns-corp", name = "corp-events" }
  }

  expect_failures = [var.own_hub]
}

run "refuses_region_named_main" {
  command = plan

  variables {
    regions = { main = { location = "westeurope" } }
  }

  expect_failures = [var.regions]
}

run "refuses_long_region_key" {
  command = plan

  variables {
    regions = { west-europe-02 = { location = "westeurope" } }
  }

  expect_failures = [var.regions]
}

run "refuses_malformed_region_own_hub" {
  command = plan

  variables {
    regions = { westeu = { location = "westeurope", own_hub = { namespace_id = "evhns-corp-weu", name = "corp-events" } } }
  }

  expect_failures = [var.regions]
}

run "refuses_groups_outside_groups_scope" {
  command = plan

  variables {
    management_group_ids = ["mg-platform"]
  }

  expect_failures = [streamsec_azure_connection.this]
}

run "refuses_groups_scope_without_groups" {
  command = plan

  variables {
    scope = "management_groups"
  }

  expect_failures = [streamsec_azure_connection.this]
}

run "refuses_subscriptions_outside_subscriptions_scope" {
  command = plan

  variables {
    subscription_ids = ["aaaaaaaa-0000-4000-8000-000000000001"]
  }

  expect_failures = [streamsec_azure_connection.this]
}

run "refuses_subscriptions_scope_without_subscriptions" {
  command = plan

  variables {
    scope    = "subscriptions"
    realtime = "off"
  }

  expect_failures = [streamsec_azure_connection.this]
}

run "refuses_exclusions_in_subscriptions_scope" {
  command = plan

  variables {
    scope                     = "subscriptions"
    subscription_ids          = ["aaaaaaaa-0000-4000-8000-000000000001"]
    excluded_subscription_ids = ["aaaaaaaa-0000-4000-8000-000000000002"]
  }

  expect_failures = [streamsec_azure_connection.this]
}

run "refuses_own_realtime_without_own_hub" {
  command = plan

  variables {
    realtime = "own"
  }

  expect_failures = [streamsec_azure_connection.this]
}

run "refuses_own_hub_without_own_realtime" {
  command = plan

  variables {
    own_hub = {
      namespace_id = "/subscriptions/bbbbbbbb-0000-4000-8000-000000000001/resourceGroups/rg-hub/providers/Microsoft.EventHub/namespaces/evhns-corp"
      name         = "corp-events"
    }
  }

  expect_failures = [streamsec_azure_connection.this]
}

run "refuses_entra_from_own_hub_without_own_hub" {
  command = plan

  variables {
    entra_logs = { from_own_hub = true }
  }

  expect_failures = [streamsec_azure_connection.this]
}

run "refuses_secret_without_existing_app" {
  command = plan

  variables {
    own_app               = {}
    own_app_client_secret = "existing-secret"
  }

  expect_failures = [streamsec_azure_connection.this]
}

run "refuses_existing_app_without_secret" {
  command = plan

  variables {
    own_app = { client_id = "0d0d0000-0000-4000-8000-000000000001" }
  }

  expect_failures = [streamsec_azure_connection.this]
}

run "refuses_region_in_main_location" {
  command = plan

  variables {
    regions = { east = { location = "East US" } }
  }

  expect_failures = [streamsec_azure_connection.this]
}

run "refuses_two_regions_in_one_location" {
  command = plan

  variables {
    regions = {
      westeu  = { location = "westeurope" }
      westeu2 = { location = "West Europe" }
    }
  }

  expect_failures = [streamsec_azure_connection.this]
}

run "refuses_resource_logs_without_event_hub" {
  command = plan

  variables {
    realtime       = "off"
    key_vault_logs = true
  }

  expect_failures = [streamsec_azure_connection.this]
}

run "refuses_event_hub_outside_listed_subscriptions" {
  command = plan

  variables {
    scope            = "subscriptions"
    subscription_ids = ["aaaaaaaa-0000-4000-8000-000000000002"]
  }

  expect_failures = [streamsec_azure_connection.this]
}

run "refuses_resource_logs_beyond_provider_subscription" {
  command = plan

  variables {
    scope            = "subscriptions"
    subscription_ids = ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"]
    key_vault_logs   = true
  }

  expect_failures = [streamsec_azure_connection.this]
}

run "refuses_event_hub_outside_groups" {
  command = plan

  variables {
    scope                = "management_groups"
    management_group_ids = ["mg-workloads"]
  }

  override_data {
    target = data.azurerm_management_group.this["mg-workloads"]
    values = {
      all_subscription_ids = ["/subscriptions/aaaaaaaa-0000-4000-8000-000000000002"]
    }
  }

  expect_failures = [streamsec_azure_connection.this]
}

run "groups_without_event_hub_need_no_hub_subscription" {
  command = plan

  variables {
    scope                = "management_groups"
    management_group_ids = ["mg-workloads"]
    realtime             = "off"
  }

  override_data {
    target = data.azurerm_management_group.this["mg-workloads"]
    values = {
      all_subscription_ids = ["/subscriptions/aaaaaaaa-0000-4000-8000-000000000002"]
    }
  }

  assert {
    condition     = length(module.hub) == 0
    error_message = "Without an Event Hub, the azurerm provider's subscription must still be under a group."
  }
}

run "outputs_are_not_secret" {
  command = plan

  assert {
    condition     = output.connection_id == "6578a1b2c3d4e5f6a7b8c9d0" && !issensitive(output.connection_id)
    error_message = "connection_id is not the connection's ID in plain text."
  }
  assert {
    condition     = output.short_id == "ab12" && !issensitive(output.short_id)
    error_message = "short_id is not the connection's short ID in plain text."
  }
  assert {
    condition     = [for match in regexall("(?m)^output \"([a-z_]+)\"", file("outputs.tf")) : match[0]] == ["connection_id", "short_id"] && !issensitive(output.short_id)
    error_message = "The module outputs more than the connection ID and short ID, which may expose a token or secret."
  }
}

run "records_carry_no_secret" {
  command = plan

  variables {
    scope            = "subscriptions"
    subscription_ids = ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"]
    realtime         = "own"
    own_hub = {
      namespace_id = "/subscriptions/bbbbbbbb-0000-4000-8000-000000000001/resourceGroups/rg-hub/providers/Microsoft.EventHub/namespaces/evhns-corp"
      name         = "corp-events"
    }
    entra_logs = {}
  }

  assert {
    condition = toset(flatten([for record in values(local.records) : keys(record.parameters)])) == toset([
      "eventHubSubscription",
      "ownHubNamespaceId",
      "ownHubName",
      "settings",
    ])
    error_message = "An install record carries a parameter that is not public."
  }
  assert {
    condition = alltrue(flatten([
      for record in values(local.records) : [
        for value in values(record.parameters) : value != nonsensitive(streamsec_azure_connection.this.collector_token)
      ]
    ]))
    error_message = "An install record carries the collector token."
  }
}
