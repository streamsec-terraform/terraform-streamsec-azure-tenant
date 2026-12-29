output "object_id" {
  description = "The object ID of Stream Security's service principal in this tenant."
  value       = var.consented ? data.azuread_service_principal.consented[0].object_id : azuread_service_principal.this[0].object_id
}
