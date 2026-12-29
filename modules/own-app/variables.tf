variable "client_id" {
  description = "The client ID of an existing app registration to sign in with. null: create a new app registration."
  type        = string
  default     = null
}

variable "client_secret" {
  description = "The client secret of the existing app registration in `client_id`."
  type        = string
  default     = null
  sensitive   = true
}

variable "display_name" {
  description = "The display name of the new app registration and of its secret."
  type        = string
  default     = "Stream Security"
}

variable "rotation_days" {
  description = "The number of days between rotations of the new app registration's secret."
  type        = number
  default     = 180
}

variable "graph_client_id" {
  description = "The client ID of Microsoft Graph, the API the new app registration requests permissions on."
  type        = string
}

variable "graph_app_roles" {
  description = "Microsoft Graph application permission name to app role ID, requested by the new app registration."
  type        = map(string)
}
