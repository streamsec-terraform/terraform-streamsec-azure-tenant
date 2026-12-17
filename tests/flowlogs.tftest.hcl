mock_provider "azurerm" {
  source          = "./tests/mocks/azurerm"
  override_during = plan
}
mock_provider "streamsec" {
  source          = "./tests/mocks/streamsec"
  override_during = plan
}

variables {
  storage_account_name                = "stflowlogseus"
  storage_account_resource_group_name = "rg-network"
}

run "flowlogs_default_reads_tenant_token" {
  command = plan

  module {
    source = "./modules/flowlogs"
  }

  assert {
    condition     = length(data.streamsec_azure_tenant.this) == 1 && data.streamsec_azure_tenant.this[0].tenant_id == "7e7e0000-0000-4000-8000-000000000001"
    error_message = "Without api_token the tenant is not looked up as before."
  }
  assert {
    condition     = azurerm_linux_function_app.this.app_settings["API_TOKEN"] == "v1-account-token"
    error_message = "Without api_token the function does not report with the tenant's token."
  }
  assert {
    condition     = azurerm_linux_function_app.this.app_settings["API_URL"] == "https://acme.streamsec.io" && azurerm_linux_function_app.this.app_settings["NETWORK_TRAFFIC_CONTAINER"] == "insights-logs-flowlogflowevent"
    error_message = "The function's other settings changed."
  }
  assert {
    condition     = azurerm_linux_function_app.this.name == "funcapp-stream-flowlogs" && azurerm_resource_group.this[0].name == "rg-stream-flowlogs"
    error_message = "The default names changed."
  }
}

run "flowlogs_with_token" {
  command = plan

  module {
    source = "./modules/flowlogs"
  }

  variables {
    read_tenant_token = false
    api_token         = "collector-token"
  }

  assert {
    condition     = length(data.streamsec_azure_tenant.this) == 0
    error_message = "The tenant is looked up though a token is given."
  }
  assert {
    condition     = azurerm_linux_function_app.this.app_settings["API_TOKEN"] == "collector-token"
    error_message = "The function does not report with the given token."
  }
}
