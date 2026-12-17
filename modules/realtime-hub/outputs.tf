output "eventhub_name" {
  description = "The name of the Event Hub the collector reads."
  value       = local.own ? var.own_hub.name : azurerm_eventhub.this[0].name
}

output "eventhub_authorization_rule_id" {
  description = "The namespace authorization rule diagnostic settings send with."
  value       = local.own ? var.own_hub.authorization_rule_id : azurerm_eventhub_namespace_authorization_rule.send[0].id
}
