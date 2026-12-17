variable "display_name" {
  description = "The name of the connection in Stream Security."
  type        = string
  default     = "Contoso"
}

variable "location" {
  description = "The Azure region of the collector that reads your Event Hub."
  type        = string
  default     = "eastus"
}

variable "subscription_id" {
  description = "The subscription Stream Security's collector goes in."
  type        = string
}

variable "own_hub_namespace_id" {
  description = "The resource ID of the Event Hubs namespace your activity and Entra ID logs already go to."
  type        = string
}

variable "own_hub_name" {
  description = "The Event Hub in that namespace."
  type        = string
}
