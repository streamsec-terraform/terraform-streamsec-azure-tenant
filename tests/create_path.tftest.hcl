mock_provider "azurerm" {
  source = "./tests/mocks/azurerm"
}
mock_provider "azuread" {
  source = "./tests/mocks/azuread"
}
mock_provider "azapi" {}
mock_provider "streamsec" {
  source = "./tests/mocks/streamsec"
}
mock_provider "time" {}

variables {
  display_name = "Contoso"
  location     = "eastus"
}

run "tenant_example" {
  command = plan

  variables {
    entra_logs        = { categories = ["NonInteractiveUserSignInLogs", "ServicePrincipalSignInLogs", "RiskyUsers"] }
    key_vault_logs    = true
    storage_blob_logs = true
    flow_logs         = { storage_account_name = "stflowlogs", storage_account_resource_group_name = "rg-network" }
  }

  assert {
    condition     = keys(module.hub) == ["main"] && tolist(keys(module.flow_logs)) == tolist(["main"]) && length(module.entra_logs) == 1
    error_message = "The tenant example does not plan its Event Hub, flow logs and Entra ID logs before the connection exists."
  }
  assert {
    condition     = keys(module.key_vault_logs) == ["7e7e0000-0000-4000-8000-000000000001/main"] && keys(module.storage_blob_logs) == ["7e7e0000-0000-4000-8000-000000000001/main"]
    error_message = "The tenant example does not plan its Key Vault and Storage policies before the connection exists."
  }
  assert {
    condition     = keys(module.report_back.deployments) == ["install/7e7e0000-0000-4000-8000-000000000001", "policy/7e7e0000-0000-4000-8000-000000000001"] && length(azurerm_role_definition.list_keys) == 1
    error_message = "The tenant example does not plan its install and policy records before the connection exists."
  }
}

run "multi_region_example" {
  command = plan

  variables {
    location          = "francecentral"
    key_vault_logs    = true
    storage_blob_logs = true
    storage_file_logs = true
    regions = {
      westeu = {
        location  = "westeurope"
        flow_logs = { storage_account_name = "stflowlogsweu", storage_account_resource_group_name = "rg-network-weu" }
      }
      uksouth = {
        location = "uksouth"
        own_hub = {
          namespace_id = "/subscriptions/bbbbbbbb-0000-4000-8000-000000000001/resourceGroups/rg-logging-uks/providers/Microsoft.EventHub/namespaces/evhns-logging-uks"
          name         = "diagnostics"
        }
      }
    }
  }

  assert {
    condition     = keys(module.hub) == ["main", "uksouth", "westeu"] && tolist(keys(module.flow_logs)) == tolist(["westeu"])
    error_message = "The multi-region example does not plan an Event Hub per region before the connection exists."
  }
  assert {
    condition     = keys(module.storage_file_logs) == ["7e7e0000-0000-4000-8000-000000000001/main", "7e7e0000-0000-4000-8000-000000000001/uksouth", "7e7e0000-0000-4000-8000-000000000001/westeu"]
    error_message = "The multi-region example does not plan a Storage policy per region before the connection exists."
  }
}

run "subscriptions_example" {
  command = plan

  variables {
    scope            = "subscriptions"
    subscription_ids = ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"]
  }

  assert {
    condition = keys(module.report_back.deployments) == [
      "activity/aaaaaaaa-0000-4000-8000-000000000001",
      "activity/aaaaaaaa-0000-4000-8000-000000000002",
      "hub/aaaaaaaa-0000-4000-8000-000000000001",
      "install/aaaaaaaa-0000-4000-8000-000000000001",
      "install/aaaaaaaa-0000-4000-8000-000000000002",
    ]
    error_message = "The subscriptions example does not plan its install records before the connection exists."
  }
}

run "apply_stream" {
  variables {
    entra_logs     = {}
    key_vault_logs = true
  }

  assert {
    condition     = streamsec_azure_connection_ack.this.realtime == "stream"
    error_message = "The connection is not applied."
  }
  assert {
    condition     = keys(azapi_resource_action.remediation) == ["key_vault/main/aaaaaaaa-0000-4000-8000-000000000001", "key_vault/main/aaaaaaaa-0000-4000-8000-000000000002"]
    error_message = "The Key Vaults are not remediated."
  }
  assert {
    condition     = azapi_resource_action.remediation["key_vault/main/aaaaaaaa-0000-4000-8000-000000000002"].resource_id == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000002/providers/Microsoft.PolicyInsights/remediations/remediate-kv-diag-main-ab12-2beb12f4"
    error_message = "The Key Vault remediation is not named for this connection and Stream Security's Event Hub."
  }
}

run "change_to_own_hub" {
  command = plan

  variables {
    realtime = "own"
    own_hub = {
      namespace_id = "/subscriptions/bbbbbbbb-0000-4000-8000-000000000001/resourceGroups/rg-hub/providers/Microsoft.EventHub/namespaces/evhns-corp"
      name         = "corp-events"
    }
    entra_logs     = {}
    key_vault_logs = true
  }

  assert {
    condition     = jsondecode(module.report_back.deployments["install/7e7e0000-0000-4000-8000-000000000001"].parameters.settings).realtime == "own" && jsondecode(module.report_back.deployments["install/7e7e0000-0000-4000-8000-000000000001"].parameters.settings).own_hub == { namespace = "evhns-corp", name = "corp-events" }
    error_message = "Moving to an own Event Hub does not redeploy the install records."
  }
  assert {
    condition     = streamsec_azure_connection_ack.this.realtime == "own"
    error_message = "The acknowledgement does not report the change."
  }
  assert {
    condition     = keys(azapi_resource_action.remediation) == ["key_vault/main/aaaaaaaa-0000-4000-8000-000000000001", "key_vault/main/aaaaaaaa-0000-4000-8000-000000000002"]
    error_message = "Changing the Event Hub changes which subscriptions are remediated."
  }
  assert {
    condition     = azapi_resource_action.remediation["key_vault/main/aaaaaaaa-0000-4000-8000-000000000002"].resource_id == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000002/providers/Microsoft.PolicyInsights/remediations/remediate-kv-diag-main-ab12-7f6317ac"
    error_message = "Changing the Event Hub does not replace the remediation with a new one, so Key Vault settings stay on the old Event Hub."
  }
}

run "consent_by_link_after_the_install" {
  command = plan

  variables {
    entra_logs                = {}
    key_vault_logs            = true
    graph_permissions_granted = ["Directory.Read.All"]
  }

  assert {
    condition     = local.principal_object_id == "5e7c0000-0000-4000-8000-00000000000b"
    error_message = "Listing a grant after the install deletes the service principal Terraform added, and with it every consent."
  }
  assert {
    condition     = length(module.access.graph_permissions) == 7 && !contains(module.access.graph_permissions, "Directory.Read.All")
    error_message = "A Graph permission consented through the link after the install is still granted by Terraform."
  }
}

run "own_hub_and_policy_identity_created_in_the_same_apply" {
  command = plan

  module {
    source = "./tests/same_apply"
  }
}
