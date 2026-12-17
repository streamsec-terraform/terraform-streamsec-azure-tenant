locals {
  own            = var.own_hub != null
  namespace_name = local.own ? basename(var.own_hub.namespace_id) : azurerm_eventhub_namespace.this[0].name
  hub_name       = local.own ? var.own_hub.name : "lightlytics-cloud-events"
  hub_id         = local.own ? "${var.own_hub.namespace_id}/eventhubs/${var.own_hub.name}" : azurerm_eventhub.this[0].id
  consumer_group = local.own ? "streamsec" : "$Default"
  package_url    = "https://prod-lightlytics-azure-functions.s3.amazonaws.com/StreamSecurityCollector-2.0.0.zip"
}

resource "azurerm_eventhub_namespace" "this" {
  count                    = local.own ? 0 : 1
  name                     = "evhns-streamsec-${var.name_suffix}"
  location                 = var.location
  resource_group_name      = var.resource_group_name
  sku                      = "Standard"
  capacity                 = 1
  auto_inflate_enabled     = true
  maximum_throughput_units = 4
  minimum_tls_version      = "1.2"
  tags                     = var.tags
}

resource "azurerm_eventhub" "this" {
  count             = local.own ? 0 : 1
  name              = local.hub_name
  namespace_id      = azurerm_eventhub_namespace.this[0].id
  partition_count   = 4
  message_retention = 1
}

resource "azurerm_eventhub_namespace_authorization_rule" "send" {
  count               = local.own ? 0 : 1
  name                = "streamsec-send"
  namespace_name      = azurerm_eventhub_namespace.this[0].name
  resource_group_name = var.resource_group_name
  manage              = true
  listen              = true
  send                = true
}

resource "azapi_resource" "consumer_group" {
  count     = local.own ? 1 : 0
  type      = "Microsoft.EventHub/namespaces/eventhubs/consumergroups@2024-01-01"
  name      = local.consumer_group
  parent_id = local.hub_id
  body = {
    properties = {}
  }
}

resource "azurerm_storage_account" "this" {
  name                            = "ststreamsec${var.name_suffix}"
  location                        = var.location
  resource_group_name             = var.resource_group_name
  account_kind                    = "StorageV2"
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  shared_access_key_enabled       = false
  allow_nested_items_to_be_public = false
  min_tls_version                 = "TLS1_2"
  tags                            = var.tags
}

resource "azurerm_service_plan" "this" {
  count               = var.service_plan_id == null ? 1 : 0
  name                = "asp-streamsec-${var.name_suffix}"
  location            = var.location
  resource_group_name = var.resource_group_name
  os_type             = "Linux"
  sku_name            = "Y1"
  tags                = var.tags
}

resource "azurerm_linux_function_app" "this" {
  name                          = "func-streamsec-${var.name_suffix}"
  location                      = var.location
  resource_group_name           = var.resource_group_name
  service_plan_id               = var.service_plan_id == null ? azurerm_service_plan.this[0].id : var.service_plan_id
  storage_account_name          = azurerm_storage_account.this.name
  storage_uses_managed_identity = true
  https_only                    = true
  client_certificate_enabled    = true
  client_certificate_mode       = "Required"
  public_network_access_enabled = var.function_public_access_enabled
  virtual_network_subnet_id     = var.function_virtual_network_subnet_id

  identity {
    type = "SystemAssigned"
  }

  app_settings = {
    EventHubConnectionString__fullyQualifiedNamespace = "${local.namespace_name}.servicebus.windows.net"
    EVENTHUB_NAME                                     = local.hub_name
    EVENTHUB_CONSUMER_GROUP                           = local.consumer_group
    API_URL                                           = var.api_url
    API_TOKEN                                         = var.api_token
    WEBSITE_RUN_FROM_PACKAGE                          = local.package_url
  }

  site_config {
    ftps_state          = "Disabled"
    minimum_tls_version = "1.2"

    application_stack {
      python_version = "3.12"
    }
  }

  tags = var.tags

  depends_on = [azurerm_eventhub.this, azapi_resource.consumer_group]
}

resource "azurerm_role_assignment" "storage" {
  scope                = azurerm_storage_account.this.id
  role_definition_name = "Storage Blob Data Owner"
  principal_id         = azurerm_linux_function_app.this.identity[0].principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "receiver" {
  scope                = local.hub_id
  role_definition_name = "Azure Event Hubs Data Receiver"
  principal_id         = azurerm_linux_function_app.this.identity[0].principal_id
  principal_type       = "ServicePrincipal"
}
