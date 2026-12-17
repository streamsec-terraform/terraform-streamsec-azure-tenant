variable "records" {
  description = "The install records, by a stable key: the deployment name, the resource ID of the management group or subscription it goes in, its public parameters besides connectionToken and templateVersion, and, for a record kept as Azure has it, the template version it was deployed with instead of template_version and its region instead of location."
  type = map(object({
    name             = string
    scope_id         = string
    parameters       = optional(map(string), {})
    template_version = optional(string)
    location         = optional(string)
  }))
}

variable "connection_token" {
  description = "The code Stream Security matches an install record to its connection with. Not a credential: anyone with Reader on the scope can read it. Hidden from plan output."
  type        = string
  sensitive   = true
}

variable "template_version" {
  description = "The ARM install's template version these records stand for."
  type        = string
}

variable "location" {
  description = "The region of the deployments; Stream Security reads it as the install's region."
  type        = string
}
