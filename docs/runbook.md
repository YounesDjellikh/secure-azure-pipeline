# Runbook - secure-api (dev)

## Service at a glance

| | |
|---|---|
| App | Azure Container App `ca-secureapi-dev` in `rg-secureapi-dev` (UK South) |
| Endpoints | `/` (service info), `/health` (liveness and readiness), `/docs` (API docs) |
| Logs | Log Analytics workspace `log-secureapi-dev`, table `ContainerAppConsoleLogs_CL` |
| Alert | `alert-secureapi-dev-http-5xx` - any HTTP 5xx in 5 minutes, emails the owner |
| Deploy | `.github/workflows/cd.yml` on merge to `main` or manual run; needs approval in the `dev` environment |

## Alert: alert-secureapi-dev-http-5xx fired

1. **Confirm the impact**

   ```powershell
   $u = (cd infra; terraform output -raw app_url)
   1..5 | % { try { (iwr -UseBasicParsing "$u/" -TimeoutSec 20).StatusCode } catch { $_.Exception.Response.StatusCode.value__ } }
   (iwr -UseBasicParsing "$u/health").StatusCode
   ```

2. **Find the cause in the logs.** The live stream works straight away:

   ```powershell
   az containerapp logs show -n ca-secureapi-dev -g rg-secureapi-dev --type console --tail 50
   ```

   Or query Log Analytics (can lag by several minutes):

   ```kusto
   ContainerAppConsoleLogs_CL
   | where TimeGenerated > ago(30m)
   | where Log_s has "ERROR"
   | project TimeGenerated, RevisionName_s, Log_s
   | order by TimeGenerated desc
   ```

3. **Find which deployment introduced it.**

   ```powershell
   az containerapp revision list -n ca-secureapi-dev -g rg-secureapi-dev --query "[].{revision:name, active:properties.active, traffic:properties.trafficWeight, created:properties.createdTime}" -o table
   gh run list --workflow cd --limit 5
   ```

4. **Roll back through the pipeline** - never by editing the app in the portal, so the change is
   reviewed, recorded and matches the Terraform state.
   - Bad configuration: re-run `cd` with the previous value, e.g.
     `gh workflow run cd.yml --ref main -f fault_injection=false`, then approve it.
   - Bad code: revert the commit on `main` with a pull request (`git revert <sha>`); merging deploys the
     previous code after approval.

5. **Verify** `/` returns 200 several times in a row and wait for the "Resolved" alert email.

6. **Write it up** in `docs/incident-NNN.md`: timeline, root cause, what went well and wrong, actions.

## Game-day drill (fault injection)

`FAULT_INJECTION=true` makes `/` return HTTP 500 while `/health` stays 200. Start a drill with
`gh workflow run cd.yml --ref main -f fault_injection=true`, approve it, and follow this runbook.
See `docs/incident-001.md` for the first drill.

## Rotate a secret

Secrets live in Key Vault `kv-secureapi-dev-<suffix>`; access is RBAC only.

```powershell
az keyvault secret set --vault-name <vault> -n <name> --value <new-value>
```

Then deploy (or restart the revision) so the app reads the new value. There are no stored credentials
for GitHub or Azure to rotate: the pipelines use OIDC.

## Tear down (cost control)

```powershell
cd infra
$env:ARM_SUBSCRIPTION_ID = az account show --query id -o tsv
$env:TF_VAR_alert_email = "<your email>"
terraform destroy
```

Takes about 25 minutes, mostly the Container Apps environment. The Key Vault stays soft-deleted for
7 days (purge protection). The state storage `rg-tfstate` is not managed by Terraform and stays.
