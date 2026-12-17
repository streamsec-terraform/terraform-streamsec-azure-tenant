variable "display_name" {
  description = "The name of the connection in Stream Security."
  type        = string
  default     = "Contoso"
}

variable "location" {
  description = "The Azure region of Stream Security's Event Hub and collector."
  type        = string
  default     = "eastus"
}

variable "subscription_id" {
  description = "The subscription Stream Security's Event Hub and collector go in."
  type        = string
}
