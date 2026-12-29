variable "short_id" {
  description = "The connection's short ID; names the policy assignment `streamsec-<short_id>`, which Stream Security reads the left-out subscriptions from."
  type        = string
}

variable "location" {
  description = "The region of the policy assignment and of its deployments."
  type        = string
}

variable "management_groups" {
  description = "Management group ID to the IDs of the subscriptions under it. The policy is assigned at each group and remediates these subscriptions once, on the apply that first lists them; later subscriptions get the setting from the policy."
  type        = map(list(string))
  default     = {}
}

variable "subscription_ids" {
  description = "Subscriptions that get the `streamsec-activity-<short_id>` setting directly, without a policy."
  type        = list(string)
  default     = []
}

variable "excluded_subscription_ids" {
  description = "Management group ID to the subscriptions under it that are left out of its policy and remediation. Each list holds only subscriptions under that group: Azure refuses an exclusion outside the assignment's scope."
  type        = map(list(string))
  default     = {}
}

variable "eventhub_authorization_rule_id" {
  description = "The namespace authorization rule the activity settings send with."
  type        = string
}

variable "eventhub_name" {
  description = "The Event Hub the activity settings send to."
  type        = string
}

variable "list_keys_role_definition_id" {
  description = "The resource ID of a role that can list the keys of the authorization rule. Each policy assignment's system-assigned identity gets it on the rule, and at its group the custom role `Stream Security activity-log policy <short_id> <group>`, with the actions in policy.json."
  type        = string
  default     = null
}
