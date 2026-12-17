variable "display_name" {
  description = "The name of the connection in Stream Security."
  type        = string
  default     = "Contoso production"
}

variable "location" {
  description = "The Azure region of Stream Security's Event Hub and collector."
  type        = string
  default     = "eastus"
}

variable "subscription_ids" {
  description = "The subscriptions Stream Security reads. The Event Hub goes in the first."
  type        = list(string)
}
