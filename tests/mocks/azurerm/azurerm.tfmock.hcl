mock_data "azurerm_client_config" {
  defaults = {
    tenant_id       = "7e7e0000-0000-4000-8000-000000000001"
    subscription_id = "aaaaaaaa-0000-4000-8000-000000000001"
    object_id       = "0b0b0000-0000-4000-8000-000000000001"
  }
}

mock_data "azurerm_subscription" {
  defaults = {
    id              = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001"
    subscription_id = "aaaaaaaa-0000-4000-8000-000000000001"
  }
}

mock_data "azurerm_subscriptions" {
  defaults = {
    subscriptions = [
      { subscription_id = "aaaaaaaa-0000-4000-8000-000000000001", state = "Enabled" },
      { subscription_id = "aaaaaaaa-0000-4000-8000-000000000002", state = "Enabled" },
      { subscription_id = "aaaaaaaa-0000-4000-8000-000000000003", state = "Enabled" },
      { subscription_id = "aaaaaaaa-0000-4000-8000-000000000004", state = "Disabled" },
    ]
  }
}

mock_data "azurerm_management_group" {
  defaults = {
    all_subscription_ids = [
      "aaaaaaaa-0000-4000-8000-000000000001",
      "aaaaaaaa-0000-4000-8000-000000000002",
    ]
  }
}

mock_data "azurerm_storage_account" {
  defaults = {
    id                 = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/resourceGroups/rg-flowlogs/providers/Microsoft.Storage/storageAccounts/flowlogs"
    primary_access_key = "flowlogs-key"
  }
}

mock_data "azurerm_resource_group" {
  defaults = {
    id       = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/resourceGroups/rg-existing"
    location = "eastus"
  }
}

mock_resource "azurerm_resource_group" {
  defaults = {
    id = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/resourceGroups/streamsec-ab12"
  }
}

mock_resource "azurerm_eventhub_namespace" {
  defaults = {
    id = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/resourceGroups/streamsec-ab12/providers/Microsoft.EventHub/namespaces/evhns-streamsec-main"
  }
}

mock_resource "azurerm_eventhub" {
  defaults = {
    id = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/resourceGroups/streamsec-ab12/providers/Microsoft.EventHub/namespaces/evhns-streamsec-main/eventhubs/lightlytics-cloud-events"
  }
}

mock_resource "azurerm_eventhub_namespace_authorization_rule" {
  defaults = {
    id = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/resourceGroups/streamsec-ab12/providers/Microsoft.EventHub/namespaces/evhns-streamsec-main/authorizationRules/streamsec-send"
  }
}

mock_resource "azurerm_storage_account" {
  defaults = {
    id = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/resourceGroups/streamsec-ab12/providers/Microsoft.Storage/storageAccounts/ststreamsecmain"
  }
}

mock_resource "azurerm_service_plan" {
  defaults = {
    id = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/resourceGroups/streamsec-ab12/providers/Microsoft.Web/serverFarms/asp-streamsec-main"
  }
}

mock_resource "azurerm_linux_function_app" {
  defaults = {
    id = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/resourceGroups/streamsec-ab12/providers/Microsoft.Web/sites/func-streamsec-main"
    identity = {
      principal_id = "f0f00000-0000-4000-8000-000000000001"
      tenant_id    = "7e7e0000-0000-4000-8000-000000000001"
    }
  }
}

mock_resource "azurerm_role_definition" {
  defaults = {
    role_definition_id          = "2b2b0000-0000-4000-8000-000000000001"
    role_definition_resource_id = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/providers/Microsoft.Authorization/roleDefinitions/2b2b0000-0000-4000-8000-000000000001"
  }
}

mock_resource "azurerm_policy_definition" {
  defaults = {
    id = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/providers/Microsoft.Authorization/policyDefinitions/streamsec-send-activity-logs-ab12"
  }
}

mock_resource "azurerm_management_group_policy_assignment" {
  defaults = {
    identity = {
      principal_id = "3a3a0000-0000-4000-8000-000000000001"
      tenant_id    = "7e7e0000-0000-4000-8000-000000000001"
    }
    id = "/providers/Microsoft.Management/managementGroups/7e7e0000-0000-4000-8000-000000000001/providers/Microsoft.Authorization/policyAssignments/streamsec-ab12"
  }
}

mock_resource "azurerm_subscription_policy_assignment" {
  defaults = {
    identity = {
      principal_id = "3b3b0000-0000-4000-8000-000000000001"
      tenant_id    = "7e7e0000-0000-4000-8000-000000000001"
    }
    id = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/providers/Microsoft.Authorization/policyAssignments/ss-diag"
  }
}
