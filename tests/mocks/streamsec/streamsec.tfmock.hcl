mock_resource "streamsec_azure_connection" {
  defaults = {
    id               = "6578a1b2c3d4e5f6a7b8c9d0"
    short_id         = "ab12"
    app_id           = "5e7c0000-0000-4000-8000-00000000000a"
    connection_token = "Kq7Zp2Xw"
    collector_token  = "collector-token"
    bound            = false
    setup_step       = "install"
  }
}

mock_data "streamsec_host" {
  defaults = {
    host = "acme.streamsec.io"
    url  = "https://acme.streamsec.io"
  }
}

mock_data "streamsec_azure_tenant" {
  defaults = {
    account_token = "v1-account-token"
  }
}
