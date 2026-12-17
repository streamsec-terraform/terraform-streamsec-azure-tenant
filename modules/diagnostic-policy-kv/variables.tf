variable "subscriptions" {
  description = "The list of Azure subscription IDs to assign the diagnostic policy to. With `management_group_id`, the policy is assigned once at the group and these subscriptions are only remediated."
  type        = list(string)
}

variable "location" {
  description = "The Azure region for the policy assignment's managed identity."
  type        = string
}

variable "eventhub_namespace_authorization_rule_id" {
  description = "The Event Hub namespace authorization rule ID for diagnostic settings."
  type        = string
}

variable "eventhub_name" {
  description = "The name of the Event Hub to send diagnostic logs to."
  type        = string
}

variable "policy_identity_id" {
  description = "The ID of the User Assigned Managed Identity for the policy assignment. null with `system_identity`."
  type        = string
}

variable "system_identity" {
  description = "Whether each policy assignment gets a system-assigned identity instead of `policy_identity_id`, which is then null. The identity gets its role in `policy_role_definition_ids` at its scope, which the policy rule names in `roleDefinitionIds`, and `list_keys_role_definition_id` on the authorization rule. false: the user-assigned identity, as in 1.x."
  type        = bool
  default     = false
}

variable "region_key" {
  description = "Short region identifier used to make policy assignment names unique per region."
  type        = string
}

variable "diagnostic_setting_name" {
  description = "The name prefix for diagnostic settings created by the policy."
  type        = string
  default     = "streamsec-diag"
}

variable "management_group_id" {
  description = "The resource ID of a management group to define and assign the policy at, instead of at each subscription. null: the 1.x behavior, a definition in the current subscription and an assignment per subscription."
  type        = string
  default     = null
}

variable "excluded_subscription_ids" {
  description = "Subscriptions under `management_group_id` that the policy leaves out. Only used with `management_group_id`."
  type        = list(string)
  default     = []
}

variable "policy_role_definition_ids" {
  description = "Assignment scope, the resource ID of `management_group_id` or of each subscription, to the ID of the role its system-assigned identity gets there, which lets a remediation create diagnostic settings. Required with `system_identity`."
  type        = map(string)
  default     = {}
}

variable "list_keys_role_definition_id" {
  description = "The resource ID of a role that can list the keys of the authorization rule, granted to the system-assigned identities. Required with `system_identity`."
  type        = string
  default     = null
}

variable "create_remediations" {
  description = "Whether the module remediates each subscription in `subscriptions` now. false: it leaves that to the caller, with the `remediations` output."
  type        = bool
  default     = true
}

variable "require_destination" {
  description = "Whether a resource's setting must also send to `eventhub_namespace_authorization_rule_id` and `eventhub_name` to count as compliant, so a remediation re-points a setting left on another Event Hub. false: any setting with logs on counts, as in 1.x."
  type        = bool
  default     = false
}
