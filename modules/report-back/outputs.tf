output "deployments" {
  description = "Each install record's deployment name, the management group or subscription it is in, its region, and its parameters besides connectionToken, by record key."
  value = {
    for key, record in azapi_resource.this : key => {
      name       = record.name
      scope_id   = record.parent_id
      location   = record.location
      parameters = { for name, parameter in record.body.properties.parameters : name => parameter.value if name != "connectionToken" }
    }
  }
}
