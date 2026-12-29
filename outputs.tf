output "connection_id" {
  description = "The Stream Security ID of this tenant's connection, used as `account_id` by modules/volume-scanner. Known once Stream Security has bound the connection."
  value       = streamsec_azure_connection.this.id

  depends_on = [streamsec_azure_connection_ack.this]
}

output "short_id" {
  description = "The connection's short ID, in the names of its install records and resource group (`streamsec-<short_id>`)."
  value       = streamsec_azure_connection.this.short_id
}
