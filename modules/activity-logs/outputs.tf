output "remediated_subscription_ids" {
  description = "The subscriptions Terraform runs the activity-log remediation in."
  value       = keys(azapi_resource_action.remediation)
}

output "not_scopes" {
  description = "Management group ID to the subscriptions its policy assignment leaves out."
  value       = { for group, assignment in azurerm_management_group_policy_assignment.this : group => assignment.not_scopes }
}
