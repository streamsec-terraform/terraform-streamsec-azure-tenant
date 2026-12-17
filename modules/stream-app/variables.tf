variable "app_id" {
  description = "The client ID of Stream Security's multitenant app, from the connection."
  type        = string
}

variable "consented" {
  description = "Whether the app was already consented in the tenant outside Terraform, so its service principal is there. Terraform then reads it and leaves it, also on destroy. Otherwise Terraform adds it, adopting one already there, and deletes it on destroy."
  type        = bool
  default     = false
}
