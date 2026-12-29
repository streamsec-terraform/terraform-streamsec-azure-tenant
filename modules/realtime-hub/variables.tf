variable "name_suffix" {
  description = "Lowercase letters and digits that make the globally unique names (namespace, storage account, function app) unique."
  type        = string
}

variable "resource_group_name" {
  description = "The resource group the hub and its collector go in."
  type        = string
}

variable "location" {
  description = "The region of the hub and its collector."
  type        = string
}

variable "own_hub" {
  description = "Your existing Event Hub for the collector to read, instead of a new namespace and hub. null: create Stream Security's namespace, the `lightlytics-cloud-events` hub and the `streamsec-send` rule."
  type = object({
    namespace_id          = string
    name                  = string
    authorization_rule_id = string
  })
  default = null
}

variable "api_url" {
  description = "Stream Security's host the collector reports to."
  type        = string
}

variable "api_token" {
  description = "The connection's collector token."
  type        = string
  sensitive   = true
}

variable "service_plan_id" {
  description = "The ID of an existing Linux service plan for the collector. null: a new Y1 (consumption) Linux plan."
  type        = string
  default     = null
}

variable "function_virtual_network_subnet_id" {
  description = "The ID of a subnet to integrate the collector with."
  type        = string
  default     = null
}

variable "function_public_access_enabled" {
  description = "Whether the collector function app accepts public network traffic."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Tags for the resources this module creates."
  type        = map(string)
  default     = {}
}
