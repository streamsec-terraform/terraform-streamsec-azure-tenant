variable "categories" {
  description = "The Entra ID log categories the `streamsec-entra` setting sends."
  type        = list(string)
}

variable "eventhub" {
  description = "The Event Hub the `streamsec-entra` setting sends to, and the namespace authorization rule it sends with. null: no setting, your own Event Hub already gets the Entra logs."
  type = object({
    name                  = string
    authorization_rule_id = string
  })
  default = null
}

variable "principal_object_id" {
  description = "The object ID of the service principal Stream Security signs in with; it gets Monitoring Reader on Entra ID's diagnostic settings, to report their state."
  type        = string
}
