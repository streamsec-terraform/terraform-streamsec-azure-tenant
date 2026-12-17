variable "principal_object_id" {
  description = "The object ID of the service principal Stream Security signs in with."
  type        = string
}

variable "graph_object_id" {
  description = "The object ID of Microsoft Graph's service principal in this tenant."
  type        = string
}

variable "graph_app_roles" {
  description = "Microsoft Graph application permission name to app role ID, granted to the service principal."
  type        = map(string)
}

variable "reader_scopes" {
  description = "Resource IDs of the management groups or subscriptions the service principal gets Reader on."
  type        = list(string)
}
