variable "app_id" {
  description = "The client ID of Stream Security's multitenant app, from the connection."
  type        = string
}

variable "consented" {
  description = "Whether the app's service principal was already in the tenant before Terraform, for example through its consent link. Terraform then reads it and leaves it, also on destroy. Otherwise Terraform adds it, fails if one is already there, and deletes it on destroy."
  type        = bool
  default     = false
}
