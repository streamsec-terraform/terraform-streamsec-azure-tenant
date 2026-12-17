mock_provider "azuread" {
  source = "./tests/mocks/azuread"
}

variables {
  app_id = "5e7c0000-0000-4000-8000-00000000000a"
}

run "added" {
  module {
    source = "./modules/stream-app"
  }

  assert {
    condition     = output.object_id == "5e7c0000-0000-4000-8000-00000000000b" && terraform_data.consented.output == false
    error_message = "The service principal Terraform added is not recorded as its own."
  }
}

run "consented_after_it_was_added" {
  command = plan

  module {
    source = "./modules/stream-app"
  }

  variables {
    consented = true
  }

  expect_failures = [terraform_data.consented]
}

run "another_app" {
  command = plan

  module {
    source = "./modules/stream-app"
  }

  variables {
    app_id = "5e7c0000-0000-4000-8000-00000000000d"
  }

  expect_failures = [azuread_service_principal.this]
}
