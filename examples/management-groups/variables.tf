variable "display_name" {
  description = "The name of the connection in Stream Security."
  type        = string
  default     = "Contoso platform"
}

variable "location" {
  description = "The Azure region of Stream Security's Event Hub and collector."
  type        = string
  default     = "eastus"
}

variable "subscription_id" {
  description = "The subscription Stream Security's Event Hub and collector go in. It must be under one of the management groups."
  type        = string
}

variable "management_group_ids" {
  description = "The management groups Stream Security reads, by name."
  type        = list(string)
}
