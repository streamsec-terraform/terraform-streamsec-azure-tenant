output "client_id" {
  description = "The client ID of the app Stream Security signs in with."
  value       = local.create ? azuread_application_registration.this[0].client_id : var.client_id
}

output "client_secret" {
  description = "The client secret of the app Stream Security signs in with."
  value       = local.create ? azuread_application_password.this[0].value : var.client_secret
  sensitive   = true
}

output "object_id" {
  description = "The object ID of the app's service principal in this tenant."
  value       = local.create ? azuread_service_principal.this[0].object_id : data.azuread_service_principal.existing[0].object_id
}
