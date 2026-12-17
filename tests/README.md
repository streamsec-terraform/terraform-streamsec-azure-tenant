# Tests

```sh
terraform init -backend=false
terraform test
```

Every provider is mocked, so no Azure tenant or Stream Security workspace is used. The tests need Terraform 1.11 or later, because the mocks fill in computed values during plan, and version 1.17.0 or later of the streamsec provider, for `streamsec_azure_connection`.

| File | Covers |
|------|--------|
| `scope.tftest.hcl` | the tenant, management groups and subscriptions scopes, and their install records |
| `sign_in.tftest.hcl` | Stream Security's app, a new app registration and an existing one |
| `realtime.tftest.hcl` | `realtime` stream, own and off, and `regions` |
| `entra.tftest.hcl` | Entra ID logs |
| `resource_logs.tftest.hcl` | Key Vault, Storage and flow logs |
| `inputs.tftest.hcl` | input checks, and that outputs and install records hold no secret |
| `create_path.tftest.hcl` | the tenant, multi-region and subscriptions examples' plans with the values only known after apply left unknown, an apply followed by a change to `own_hub` or to `graph_permissions_granted`, and, through `same_apply/`, an own Event Hub and a 1.x policy identity created in the same apply |
| `disabled_subscription.tftest.hcl` | a subscription disabled after install, or found disabled and enabled later: the plan destroys nothing and remediates once, and with the subscriptions scope a settings change keeps its install records as deployed until it is enabled again; another connection's remediations in a disabled subscription, on install and later; groups reordered or a subscription moved to another group, which remediates nothing again |
| `stream_app.tftest.hcl` | the service principal of Stream Security's app after the install: turning on `stream_app_consented`, or a connection with another app, stops instead of deleting it |
| `modules.tftest.hcl`, `modules_azapi.tftest.hcl` | the resources of the root module's submodules |
| `log_modules.tftest.hcl`, `flowlogs.tftest.hcl` | `modules/diagnostic-policy-*` and `modules/flowlogs`, with and without their 2.0 inputs |

The module tells a new connection's first plan by the plan's timestamp, which counts whole seconds, so `disabled_subscription.tftest.hcl` runs `wait/`, a one-second sleep, after each install, and the plans after it are not taken for a first plan.

`create_path.tftest.hcl` fills in no computed value during plan, so a value that is only known after apply, such as the connection's token, stays unknown, as it does in a real first plan.

Submodule runs are split by provider set: a test file's mock providers apply to all its runs, and `azapi` and `streamsec` only resolve to the right provider in modules that declare them.
