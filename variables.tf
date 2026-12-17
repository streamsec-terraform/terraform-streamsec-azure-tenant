################################################################################
# Connection
################################################################################

variable "display_name" {
  description = "The name of this tenant's connection in Stream Security."
  type        = string
}

variable "scope" {
  description = "What Stream Security reads: `tenant` (the Tenant Root Group and every subscription under it), `management_groups` (the groups in `management_group_ids`) or `subscriptions` (the subscriptions in `subscription_ids`)."
  type        = string
  default     = "tenant"

  validation {
    condition     = contains(["tenant", "management_groups", "subscriptions"], var.scope)
    error_message = "scope is tenant, management_groups or subscriptions."
  }
}

variable "management_group_ids" {
  description = "The IDs (names) of the management groups Stream Security reads, with `scope = \"management_groups\"`. Stream Security reads every subscription under them."
  type        = list(string)
  default     = []

  validation {
    condition     = length(distinct([for id in var.management_group_ids : lower(id)])) == length(var.management_group_ids)
    error_message = "Each management group ID is listed once, in any letter case."
  }
}

variable "subscription_ids" {
  description = "The IDs of the subscriptions Stream Security reads, with `scope = \"subscriptions\"`. The current subscription of the azurerm provider must be one of them when an Event Hub is created."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for id in var.subscription_ids : can(regex("^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$", id))])
    error_message = "Each subscription ID is a GUID."
  }

  validation {
    condition     = length(distinct([for id in var.subscription_ids : lower(id)])) == length(var.subscription_ids)
    error_message = "Each subscription ID is listed once, in any letter case."
  }
}

variable "excluded_subscription_ids" {
  description = "Subscriptions under the tenant or management groups that Stream Security doesn't scan. They are also left out of the activity-log policy. Not used with `scope = \"subscriptions\"`: list only the subscriptions to read there."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for id in var.excluded_subscription_ids : can(regex("^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$", id))])
    error_message = "Each excluded subscription ID is a GUID."
  }
}

variable "auto_onboard" {
  description = "Whether Stream Security scans subscriptions that join the tenant or management groups later."
  type        = bool
  default     = true
}

variable "location" {
  description = "The region of Stream Security's Event Hub and collector, in the current subscription of the azurerm provider, and of the install records."
  type        = string
}

################################################################################
# Sign-in
################################################################################

variable "own_app" {
  description = "Sign in with your own app registration instead of Stream Security's app. null: Stream Security's app. `{}`: a new app registration, with a secret rotated every `rotation_days`. `{ client_id = ... }` with `own_app_client_secret`: an existing app registration. Either way the app gets the Microsoft Graph application permissions Stream Security needs."
  type = object({
    client_id     = optional(string)
    display_name  = optional(string, "Stream Security")
    rotation_days = optional(number, 180)
  })
  default = null
}

variable "own_app_client_secret" {
  description = "The client secret of the existing app registration in `own_app.client_id`."
  type        = string
  default     = null
  sensitive   = true
}

variable "stream_app_consented" {
  description = "Whether the service principal of Stream Security's app was already in the tenant before Terraform, for example through Stream Security's consent link. true: Terraform reads it and leaves it, also on destroy. false: Terraform adds it, and deletes it, with every consent on it, on destroy or on a move to `own_app`; if one is already there, the apply fails with `already exists` and leaves it as it is. Can't be turned on once Terraform has added the service principal. Not used with `own_app`."
  type        = bool
  default     = false
}

variable "graph_permissions_granted" {
  description = "Microsoft Graph application permissions the app already has with admin consent, through Stream Security's consent link or granted by hand. Terraform grants only the others, as Azure refuses a grant that already exists, and leaves these as they are. List only grants made outside Terraform: listing one that Terraform made deletes it on the next apply, which revokes the permission. Not used with a new app registration (`own_app = {}`), which has no grants yet."
  type        = list(string)
  default     = []
}

################################################################################
# Real-time logs
################################################################################

variable "realtime" {
  description = "Where the subscriptions' activity logs go: `stream` (Stream Security's Event Hub, created in `location`), `own` (your Event Hub in `own_hub`; Stream Security's collector reads it) or `off`."
  type        = string
  default     = "stream"

  validation {
    condition     = contains(["stream", "own", "off"], var.realtime)
    error_message = "realtime is stream, own or off."
  }
}

variable "own_hub" {
  description = "Your Event Hub, with `realtime = \"own\"`: the resource ID of its namespace, its name, and the namespace authorization rule (Manage, Send and Listen) that diagnostic settings send with. The rule defaults to the namespace's RootManageSharedAccessKey."
  type = object({
    namespace_id          = string
    name                  = string
    authorization_rule_id = optional(string)
  })
  default = null

  validation {
    condition     = var.own_hub == null || can(regex("(?i)^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft\\.EventHub/namespaces/[^/]+$", var.own_hub.namespace_id))
    error_message = "own_hub.namespace_id is the resource ID of an Event Hubs namespace."
  }
}

variable "entra_logs" {
  description = "Entra ID logs, sent by the `streamsec-entra` setting to the main Event Hub. null: off. AuditLogs and SignInLogs are always sent; `categories` adds any of NonInteractiveUserSignInLogs, ServicePrincipalSignInLogs, ManagedIdentitySignInLogs, RiskyUsers, UserRiskEvents, RiskyServicePrincipals, ServicePrincipalRiskEvents, ADFSSignInLogs, NetworkAccessTrafficLogs and EnrichedOffice365AuditLogs. `from_own_hub = true` (with `realtime = \"own\"`): your Event Hub already gets them, so no setting is made."
  type = object({
    categories   = optional(list(string), [])
    from_own_hub = optional(bool, false)
  })
  default = null

  validation {
    condition = var.entra_logs == null ? true : alltrue([
      for category in var.entra_logs.categories : contains([
        "AuditLogs",
        "SignInLogs",
        "NonInteractiveUserSignInLogs",
        "ServicePrincipalSignInLogs",
        "ManagedIdentitySignInLogs",
        "RiskyUsers",
        "UserRiskEvents",
        "RiskyServicePrincipals",
        "ServicePrincipalRiskEvents",
        "ADFSSignInLogs",
        "NetworkAccessTrafficLogs",
        "EnrichedOffice365AuditLogs",
      ], category)
    ])
    error_message = "entra_logs.categories takes AuditLogs, SignInLogs, NonInteractiveUserSignInLogs, ServicePrincipalSignInLogs, ManagedIdentitySignInLogs, RiskyUsers, UserRiskEvents, RiskyServicePrincipals, ServicePrincipalRiskEvents, ADFSSignInLogs, NetworkAccessTrafficLogs and EnrichedOffice365AuditLogs only."
  }
}

variable "regions" {
  description = "Extra regions, by a short key (lowercase letters, digits and hyphens, up to 13 characters, not `main`), each in a location of its own other than `location`. Each gets an Event Hub and a collector in the current subscription of the azurerm provider, or a collector reading your Event Hub in `own_hub`. Key Vault and Storage logs of a region go to its Event Hub. `flow_logs` collects the region's flow logs, as the top-level `flow_logs` does for `location`."
  type = map(object({
    location = string
    own_hub = optional(object({
      namespace_id          = string
      name                  = string
      authorization_rule_id = optional(string)
    }))
    service_plan_id                    = optional(string)
    function_virtual_network_subnet_id = optional(string)
    flow_logs = optional(object({
      storage_account_name                = string
      storage_account_resource_group_name = string
      network_traffic_container_name      = optional(string, "insights-logs-flowlogflowevent")
      service_plan_id                     = optional(string)
      function_virtual_network_subnet_id  = optional(string)
    }))
  }))
  default = {}

  validation {
    condition     = alltrue([for key in keys(var.regions) : can(regex("^[a-z0-9-]{1,13}$", key)) && key != "main"])
    error_message = "Region keys are up to 13 lowercase letters, digits and hyphens, and not main (the key of `location`)."
  }

  validation {
    condition = alltrue([
      for region in values(var.regions) : region.own_hub == null || can(regex("(?i)^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft\\.EventHub/namespaces/[^/]+$", region.own_hub.namespace_id))
    ])
    error_message = "regions[*].own_hub.namespace_id is the resource ID of an Event Hubs namespace."
  }
}

################################################################################
# Collector
################################################################################

variable "service_plan_id" {
  description = "The ID of an existing Linux service plan in `location` for the main collector. null: a new Y1 (consumption) Linux plan."
  type        = string
  default     = null
}

variable "function_virtual_network_subnet_id" {
  description = "The ID of a subnet in `location` to integrate the main collector with."
  type        = string
  default     = null
}

variable "function_public_access_enabled" {
  description = "Whether the collector and flow-log function apps accept public network traffic."
  type        = bool
  default     = false
}

################################################################################
# Resource logs
################################################################################

variable "key_vault_logs" {
  description = "Whether an Azure Policy sends every Key Vault's AuditEvent logs to the Event Hub of its region."
  type        = bool
  default     = false
}

variable "storage_blob_logs" {
  description = "Whether an Azure Policy sends every Storage Account's blob StorageRead, StorageWrite and StorageDelete logs to the Event Hub of its region."
  type        = bool
  default     = false
}

variable "storage_file_logs" {
  description = "Whether an Azure Policy sends every Storage Account's file StorageRead, StorageWrite and StorageDelete logs to the Event Hub of its region."
  type        = bool
  default     = false
}

variable "flow_logs" {
  description = "Collects the flow logs of `location` with a function app in that region: the storage account its flow logs are written to. null: no flow logs. For other regions, set `regions[*].flow_logs`."
  type = object({
    storage_account_name                = string
    storage_account_resource_group_name = string
    network_traffic_container_name      = optional(string, "insights-logs-flowlogflowevent")
    service_plan_id                     = optional(string)
    function_virtual_network_subnet_id  = optional(string)
  })
  default = null
}

variable "tags" {
  description = "Tags for the Azure resources this module creates. A `streamsec-connection` tag, in any case, is dropped: the module sets it on the main Event Hubs namespace only, where Stream Security looks for it."
  type        = map(string)
  default     = {}
}
