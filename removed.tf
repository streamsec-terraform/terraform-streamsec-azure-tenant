resource "streamsec_azure_tenant" "this" {
  count        = 0
  display_name = var.display_name
  tenant_id    = local.tenant_id

  lifecycle {
    prevent_destroy = true
  }
}

removed {
  from = streamsec_azure_tenant_ack.this

  lifecycle {
    destroy = false
  }
}

removed {
  from = azuread_application_registration.this

  lifecycle {
    destroy = false
  }
}

removed {
  from = azuread_application_api_access.this

  lifecycle {
    destroy = false
  }
}

removed {
  from = azuread_application_password.this

  lifecycle {
    destroy = false
  }
}

removed {
  from = time_rotating.this

  lifecycle {
    destroy = false
  }
}

removed {
  from = azuread_service_principal.this

  lifecycle {
    destroy = false
  }
}

removed {
  from = azuread_service_principal.msgraph

  lifecycle {
    destroy = false
  }
}

removed {
  from = azuread_app_role_assignment.this

  lifecycle {
    destroy = false
  }
}

removed {
  from = azuread_service_principal_delegated_permission_grant.this

  lifecycle {
    destroy = false
  }
}

removed {
  from = azurerm_role_assignment.this

  lifecycle {
    destroy = false
  }
}

removed {
  from = azurerm_role_definition.function_app_appsettings_reader

  lifecycle {
    destroy = false
  }
}

removed {
  from = azurerm_role_assignment.function_app_appsettings_reader

  lifecycle {
    destroy = false
  }
}

removed {
  from = time_sleep.wait

  lifecycle {
    destroy = false
  }
}
