variable "display_name" {
  description = "The name of the connection in Stream Security."
  type        = string
  default     = "Contoso"
}

variable "location" {
  description = "The Azure region of Stream Security's Event Hub, collector and volume scanner."
  type        = string
  default     = "eastus"
}

variable "subscription_id" {
  description = "The subscription Stream Security's Event Hub and collector go in."
  type        = string
}

variable "excluded_subscription_ids" {
  description = "Subscriptions Stream Security does not scan."
  type        = list(string)
  default     = []
}

variable "flow_logs_storage_account_name" {
  description = "The storage account the flow logs of location are written to."
  type        = string
}

variable "flow_logs_storage_account_resource_group_name" {
  description = "The resource group of the flow logs storage account."
  type        = string
}

variable "workspace_id" {
  description = "The Stream Security workspace ID, the same as the streamsec provider's workspace_id."
  type        = string
}
