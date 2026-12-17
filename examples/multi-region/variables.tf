variable "display_name" {
  description = "The name of the connection in Stream Security."
  type        = string
  default     = "Contoso"
}

variable "location" {
  description = "The Azure region of the main Event Hub, which also receives activity logs."
  type        = string
  default     = "francecentral"
}

variable "subscription_id" {
  description = "The subscription Stream Security's Event Hubs and collector go in."
  type        = string
}

variable "regions" {
  description = "The other regions with Key Vaults and Storage Accounts, by a short key. Each gets an Event Hub and collector, or reads yours in own_hub, and can collect its flow logs."
  type = map(object({
    location = string
    own_hub = optional(object({
      namespace_id = string
      name         = string
    }))
    flow_logs = optional(object({
      storage_account_name                = string
      storage_account_resource_group_name = string
    }))
  }))
}
