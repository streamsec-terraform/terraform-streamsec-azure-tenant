mock_data "azuread_application_published_app_ids" {
  defaults = {
    result = { MicrosoftGraph = "00000003-0000-0000-c000-000000000000" }
  }
}

mock_data "azuread_service_principal" {
  defaults = {
    object_id = "6a6a0000-0000-4000-8000-000000000001"
    app_role_ids = {
      "Directory.Read.All"                = "00000001-0000-4000-8000-000000000001"
      "AuditLog.Read.All"                 = "00000002-0000-4000-8000-000000000002"
      "Policy.Read.All"                   = "00000003-0000-4000-8000-000000000003"
      "UserAuthenticationMethod.Read.All" = "00000004-0000-4000-8000-000000000004"
      "IdentityRiskEvent.Read.All"        = "00000005-0000-4000-8000-000000000005"
      "IdentityRiskyUser.Read.All"        = "00000006-0000-4000-8000-000000000006"
      "SecurityEvents.Read.All"           = "00000007-0000-4000-8000-000000000007"
      "SecurityIncident.Read.All"         = "00000008-0000-4000-8000-000000000008"
      "User.Read.All"                     = "00000009-0000-4000-8000-000000000009"
    }
  }
}

mock_resource "azuread_service_principal" {
  defaults = {
    object_id = "5e7c0000-0000-4000-8000-00000000000b"
  }
}

mock_resource "azuread_application_registration" {
  defaults = {
    id        = "/applications/0a0a0000-0000-4000-8000-000000000001"
    object_id = "0a0a0000-0000-4000-8000-000000000001"
    client_id = "0a0a0000-0000-4000-8000-000000000002"
  }
}

mock_resource "azuread_application_password" {
  defaults = {
    value = "new-app-secret"
  }
}
