output "graph_permissions" {
  description = "The Microsoft Graph application permissions Terraform grants the service principal."
  value       = keys(azuread_app_role_assignment.graph)
}
