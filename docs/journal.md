# Project journal

## Day 1 - 2026-12-09: Foundations

**Done**
- Installed Azure CLI, Terraform, GitHub CLI and Docker Desktop with winget
- Created a pay-as-you-go Azure subscription and a GBP 10/month budget (`monthly-cap`) from the CLI with `az rest`
- Created this repo and protected `main` with a ruleset (PR required, no force push, no deletion), then proved it by pushing directly and getting GH013

**What broke and how I fixed it**
- `winget` not recognised: the WindowsApps folder was missing from the user PATH. Added it back; new windows read PATH once at start-up.
- `gh api --jq` failed: Windows PowerShell 5.1 strips inner double quotes when passing arguments to native programs. Built the value in PowerShell instead.
- Azure free account: "not eligible". Switched to pay-as-you-go with a budget alert and a destroy-after-every-session rule.
- Portal could not create a budget on the brand-new subscription (Cost Management still loading), so I created it through the Consumption REST API.

**Next**
- Day 2: FastAPI app with /health, two unit tests, Dockerfile

## Day 2 - 2026-12-09: Health API and container

**Done**
- FastAPI app (`app/main.py`) with `/` (service + version) and `/health` (status + UTC time); version comes from the `APP_VERSION` environment variable
- Tests written first (`app/tests/test_main.py`): watched them fail with `ModuleNotFoundError`, then wrote the app - 2 passed
- Pinned dependencies in `requirements.txt` (runtime) and `requirements-dev.txt` (tests)
- Dockerfile on `python:3.13-slim`: dependencies installed before the code is copied (layer caching), runs as non-root `appuser` (uid 10001), HEALTHCHECK on `/health`
- `.dockerignore` keeps tests and caches out of the image; `.gitattributes` forces LF line endings
- Proved it: `docker ps` showed `(healthy)`, `/` returned `version: local-1`, `whoami` inside the container returned `appuser`

**What broke and how I fixed it**
- Docker Desktop: "Virtual Machine Platform is not enabled". CPU virtualisation was already on in the BIOS; enabled the Windows feature in admin PowerShell (`Enable-WindowsOptionalFeature -Online -FeatureName VirtualMachinePlatform`) and restarted.
- Pasting a long here-string into PowerShell cut off part-way; long files are now written in the editor instead.

**Next**
- Day 3: Terraform basics - resource group, remote state in an Azure Storage account, init/plan/apply/destroy

## Day 3 - 2026-12-09: Terraform and remote state

**Done**
- Bootstrapped the state storage by hand with the Azure CLI (Terraform cannot create the storage that holds its own state): `rg-tfstate`, storage account `sttfstate95292` (Standard_LRS, TLS 1.2 minimum, HTTPS only, no public blob access), container `tfstate`
- Gave myself `Storage Blob Data Contributor` on the account and used `--auth-mode login` / `use_azuread_auth`, so no storage keys are used anywhere
- First Terraform: `azurerm` provider 4.81.0 (pinned by `.terraform.lock.hcl`), variables, locals for naming and tags, resource group `rg-secureapi-dev`, one output
- Ran init, fmt, validate, plan (saved to a file), apply - "1 added"
- Migrated the local state into Azure with `terraform init -migrate-state` and a partial backend config (`backend.hcl`); the blob `secure-api/dev.tfstate` appeared and `terraform plan` said "No changes", which proved the remote state works. Terraform now takes a lease (lock) on the state for every run
- `terraform destroy` removed the resource group; the state storage stays because Terraform does not manage it

**What broke and how I fixed it**
- Pasted the Terraform files into the wrong names (skipped one file); Terraform reads every `.tf` file, so it would have run, but I renamed them so file names match their contents
- First `terraform plan` sat silent for several minutes: azurerm registers Azure resource providers on a new subscription the first time it runs
- `terraform init -backend-config=backend.hcl` failed with "No positional arguments are expected": PowerShell 5.1 splits `-flag=file.ext` at the dot; quoting the whole argument fixed it
- The Terraform `.gitignore` template does not ignore a plan file called `tfplan`; added `tfplan` and `*.tfplan`, because plan files can contain sensitive values

**Next**
- Day 4: Container Registry, Log Analytics workspace and Key Vault in Terraform, split into a module

## Day 4 - 2026-12-09: Platform module (ACR, Log Analytics, Key Vault)

**Done**
- First Terraform module, `infra/modules/platform` (inputs, resources, outputs), called from the root with values from locals and `data.azurerm_client_config`
- Container Registry (Basic, admin user disabled - no shared password), Log Analytics workspace (30-day retention, 0.5 GB/day ingestion cap for cost control), Key Vault (RBAC authorisation, purge protection off and 7-day soft delete so the dev vault can be rebuilt)
- `random_string` suffix so ACR and Key Vault names are globally unique; it lives in state, so names stay stable between runs
- Least privilege: Terraform grants my user only `Key Vault Secrets Officer` on the vault, not Owner or Key Vault Administrator
- Proved it: `terraform apply` created 6 resources; Terraform built the registry, vault and workspace in parallel and the role assignment after the vault, from the references alone. Wrote and read back a test secret using only the RBAC role
- `terraform destroy` removed all 6 resources

**Notes for later**
- The plan shows `public_network_access_enabled = true` on the registry and the vault. Fine for a dev project; expect Checkov to flag it on Day 8, then fix it or record why it is accepted

**Next**
- Day 5: Container App, push the image to ACR by hand, reach the URL, then destroy and rebuild from scratch to prove it is repeatable

## Day 5 - 2026-12-09: Container App - live URL from code

**Done**
- New `infra/modules/app`: Container Apps environment (consumption, logs to Log Analytics), user-assigned managed identity with only `AcrPull` on the registry, and the Container App (HTTPS ingress to port 8000, `/health` liveness and readiness probes, scale to zero, `APP_VERSION` from the image tag)
- The app pulls its private image with its own identity - no registry password anywhere
- Bootstrap order from an empty subscription: `terraform apply -target=module.platform` (registry must exist first), `az acr login` + `docker push` of `secure-api:v1`, then a full `terraform apply`
- Live in Azure: `/health` returned `{"status":"ok"}`, `/` returned `version: v1`, `/docs` returned 200
- `terraform destroy` removed all 11 resources; only the state storage remains

**What broke and how I fixed it**
- `Microsoft.App` was not registered on the subscription; registered it with `az provider register --namespace Microsoft.App --wait` before applying
- Role assignments take time to reach every Azure service; a `time_sleep` of 60 s after the `AcrPull` assignment stops the first image pull failing with "unauthorized"
- Configuration drift: after the first apply, `terraform plan` wanted to remove a "Consumption" workload profile that Azure adds automatically - a perpetual diff. Declared the profile in the environment and `workload_profile_name` on the app; the next plan said "No changes"
- Destroy took 24 minutes: the Container Apps environment is slow to delete and the Key Vault purge took 10 minutes. Plan for this at the end of a session

**Week 1 done when** - met: `terraform apply` from an empty subscription produced a working URL, and `terraform destroy` removed everything.

**Next**
- Week 2, Day 6: OIDC between GitHub and Azure (federated credential, least-privilege role) and a first workflow login test

## Day 6 - 2026-12-09: GitHub to Azure with OIDC (no secrets)

**Done**
- Entra ID app registration and service principal `gh-secureapi-plan`, used only by pull-request checks
- Least privilege: `Reader` on the subscription (can look, cannot change) and `Storage Blob Data Contributor` on the Terraform state account only (so `terraform plan` can lock and read state)
- Federated credential: Azure trusts GitHub's short-lived OIDC token only when the subject is this repository's pull requests. No client secret exists anywhere
- GitHub repository variables (not secrets - they are IDs, not passwords): `AZURE_CLIENT_ID`, `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID`
- `.github/workflows/oidc-login-test.yml` with `permissions: id-token: write` and `azure/login`
- Positive test: the PR run logged in ("Subscription is set successfully") and could list `rg-tfstate`
- Negative test: a manual `workflow_dispatch` run from the same branch was refused with `AADSTS700213` (subject `...:ref:refs/heads/feat/oidc-login`), which proves only pull requests can use this identity

**What broke and how I fixed it**
- First run: "The job was not started because your account is locked due to a billing issue". Nothing was owed (GitHub Free, $0 usage); an old card had failed GitHub's authorisation hold. Replacing the payment method unlocked Actions
- `AADSTS700213` on the first real login: GitHub now sends the subject with immutable IDs (`repo:YounesDjellikh@86576600/secure-azure-pipeline@1489857421:pull_request`), not just names. Updated the federated credential to match exactly. Using IDs means a deleted and re-created repo with the same name cannot reuse the trust
- `azure/login@v2` shows a Node.js 20 deprecation warning; review the action version when pinning actions on Day 14

**Next**
- Day 7: `ci.yml` - lint, unit tests, terraform fmt/validate/plan with the plan posted as a PR comment

## Day 7 - 2026-12-09: CI pipeline on every pull request

**Done**
- `.github/workflows/ci.yml`, triggered on pull requests into `main`, two parallel jobs:
  - `app-tests`: Python 3.13 with pip cache, `ruff check` (lint), `pytest`
  - `terraform-plan`: OIDC login with the read-only plan identity (`ARM_USE_OIDC` plus client, tenant and subscription IDs from repository variables), `fmt -check`, `init` against the remote state, `validate`, `plan`
- The plan is posted as a PR comment by `actions/github-script`; a hidden marker means the same comment is updated on each push instead of adding a new one
- `concurrency` per PR cancels older runs, so two plans never fight over the state lock
- `resource_provider_registrations = "none"` in the azurerm provider: the CI identity is Reader-only and cannot register resource providers, and the ones the project needs were registered by hand
- Removed the Day 6 `oidc-login-test.yml`; `ci.yml` now covers the login
- First run green: `app-tests` 13 s, `terraform-plan` 36 s, bot comment "Plan: 11 to add, 0 to change, 0 to destroy" (correct - nothing is deployed)
- Made both checks mandatory in the `protect-main` ruleset (`required_status_checks`, branch must be up to date), so a PR cannot be merged unless lint, tests and plan pass

**What broke and how I fixed it**
- Looking up the ruleset ID returned nothing, so the update went to `/rulesets/` and failed with 404: in Windows PowerShell 5.1, `ConvertFrom-Json` does not unroll a JSON array in the pipeline, so `Where-Object` saw one object. Used `gh api --jq` to get the ID instead

**Next**
- Day 8: security gates - Checkov (IaC), Trivy (image), gitleaks (secrets); make one fail on purpose, then fix or justify it

## Day 8 - 2026-12-09: Security gates (Checkov, Trivy, gitleaks)

**Done**
- Ran all three scanners locally first (in Docker) to see the real findings before adding them to CI
- **Trivy (image)**: 14 HIGH findings with fixes available. Three causes, three fixes:
  - Starlette 0.41.3 had 3 HIGH CVEs (DoS, SSRF) because FastAPI was pinned old on Day 2. Upgraded to FastAPI 0.166.0 / Starlette 1.10.0 / uvicorn 0.56.0 (and pytest 9.2.0, httpx 0.29.0); tests still pass. Lesson: pinning makes builds repeatable, but pins must be updated
  - Debian packages (glibc, OpenSSL, zstd) were behind: `apt-get upgrade` in the Dockerfile
  - pip's vendored msgpack/urllib3 and setuptools: removed pip and setuptools from the runtime image - the running app never needs a package manager
  - Result: 0 HIGH/CRITICAL, container still healthy
- **gitleaks (secrets)**: 15 commits, no leaks
- **Checkov (Terraform)**: 13 findings, each fixed or accepted in writing:
  - Fixed: Key Vault purge protection (CKV_AZURE_110, CKV_AZURE_42). The random name suffix means rebuilds never clash with a soft-deleted vault, and destroys no longer wait about 10 minutes for a purge (`purge_soft_delete_on_destroy = false`)
  - Accepted: 11 findings - Premium-only registry features, Defender scanning (compensating control: Trivy in CI), and public network access / private endpoints (needs a VNet; access is Entra ID + RBAC only). Each has an inline `#checkov:skip` reason and a row in `docs/security-exceptions.md`
  - Result: 5 passed, 0 failed, 11 skipped
- CI now has 5 required checks: `app-tests`, `iac-scan`, `image-scan`, `secret-scan`, `terraform-plan`. All green on the first run (PR #8)
- **Deliberate failure**: PR #9 turned on the registry admin user. `iac-scan` failed with CKV_AZURE_137 "Ensure ACR admin account is disabled", and `gh pr merge` was refused: "the base branch policy prohibits the merge". Closed the PR without merging

**What broke and how I fixed it**
- Nothing broke in CI; the work was triage. Main lesson: a scanner is only useful once every finding has an owner and a decision

**Next**
- Day 9: `cd.yml` - separate deploy identity, environment approval, build/push and apply on merge to `main`

## Day 9 - 2026-12-09: Continuous deployment with an approval gate

**Done**
- Second, separate identity `gh-secureapi-deploy`, created by `scripts/bootstrap-deploy-identity.ps1` (repeatable, safe to re-run):
  - `Contributor` on the subscription, `Storage Blob Data Contributor` on the state account
  - `Role Based Access Control Administrator` with an ABAC condition: it may grant or remove only `AcrPull` and `Key Vault Secrets Officer`. A stolen deploy token still cannot make anyone Owner
  - Federated credential trusted only for the GitHub environment `dev`
- GitHub environment `dev`: a required reviewer (me) and a branch policy so only `main` can deploy; the environment's `AZURE_CLIENT_ID` overrides the repository's read-only plan identity
- `.github/workflows/cd.yml` on push to `main`: waits for approval, OIDC login, `terraform apply -target=module.platform` (no-op once the registry exists), builds and pushes the image tagged with the short commit SHA, plans and applies with `image_tag=<sha>`, then a smoke test that retries until `/health` answers and `/` reports the new version
- The Key Vault Secrets Officer role is now an explicit variable (my object ID) instead of "whoever runs Terraform", so it no longer moves between me and the pipeline
- First deploy (run 48366180360): approved in GitHub, completed in 8 min 10 s, live at the Container Apps URL serving `{"version":"fb03134"}` - the commit that was merged

**What broke and how I fixed it**
- gitleaks blocked the PR: `generic-api-key` on `$kvSecretsId = '<GUID>'`. A false positive - it is Azure's public built-in role ID - triggered by the word "Secrets" next to a long random-looking value. Renamed the variables to `...RoleDefId` rather than suppressing the rule, then amended the commit and force-pushed with `--force-with-lease`, because gitleaks scans every commit in the PR, not just the final files. With a real secret: rewrite the history AND rotate the secret
- The pipeline sat at "waiting" until the deployment was approved in the GitHub UI - that is the gate working

**Next**
- Destroy the dev environment. Day 10: team Git practice - two branches change the same file, create and resolve a merge conflict, review a PR

## Day 10 - 2026-12-09: Team Git workflow - merge conflict and code review

**Done**
- Simulated two teammates: `feat/root-environment` (PR #11) added an `environment` field to `/`, and `feat/root-docs-link` (PR #12) added a `docs` link - both branched from `main` and both changed the same `return` line and the end of the test file
- PR #11 merged first; GitHub then reported PR #12 as `mergeable: CONFLICTING` (`mergeStateStatus: DIRTY`)
- Resolved it locally: `git fetch origin` + `git merge origin/main`, conflicts in `app/main.py` and `app/tests/test_main.py`. Kept both features (one combined `return`, both tests), removed every conflict marker, ran `pytest` (4 passed) and `ruff` before committing the merge
- Code review on PR #12 (teammate role):
  - Found that PR #11 had merged a `return` line with 8-space indentation, a missing blank line and an over-long line - `ruff check` did not catch formatting. Fix: `ruff format`, and a new `ruff format --check` step in CI so formatting is enforced, not left to reviewers
  - The docs test only compared the string `/docs`; it now also requests `/docs` and expects 200, so it tests behaviour
- Merging too early was refused ("base branch policy prohibits the merge") because the checks had not started yet; merged once all 5 were green
- Cancelled the two `cd` runs triggered by these merges instead of approving them - a small text change did not need a full Azure rebuild. The approval gate makes that a deliberate decision

**Notes for later**
- `StarletteDeprecationWarning`: `httpx` with `starlette.testclient` is deprecated in favour of `httpx2` (after the Day 8 FastAPI upgrade). Tidy in Week 3 polish

**Week 2 done when** - met: a PR shows green checks and a Terraform plan; merging deploys automatically (after approval) with no secrets stored in GitHub.

**Next**
- Week 3, Day 11: monitoring - container logs in Log Analytics, an Azure Monitor alert, an SLO in the README

## Days 11-12 - 2026-12-09: Monitoring, alerting and the first incident drill

**Done (Day 11 - monitoring)**
- New `infra/modules/monitoring`: an action group that emails the owner, and a metric alert `alert-secureapi-dev-http-5xx` (Container Apps `Requests` metric, dimension `statusCodeCategory = 5xx`, more than 0 in 5 minutes, checked every minute, Sev 1, resolves itself)
- The alert email is personal data, so it is a GitHub secret (`ALERT_EMAIL`), passed as `TF_VAR_alert_email`, and a `sensitive` Terraform variable - the PR plan comment shows `(sensitive value)`
- The app now logs with timestamps and levels, gets `APP_ENV` from Terraform (`environment: dev`), and has a `FAULT_INJECTION` game-day switch (tests first: 2 new tests, 6 passed). `/` fails while `/health` stays 200, so a drill produces user-facing 5xx rather than a restart loop
- `cd.yml` gained a `workflow_dispatch` input `fault_injection`, so a configuration change goes through the same approval gate as code
- Deployed `f331d1a` through the pipeline; Azure confirmed the email with "You've been added to an action group"

**Done (Day 12 - incident drill)** - full write-up in `docs/incident-001.md`, procedure in `docs/runbook.md`
- Injected the fault through the pipeline, detected it by alert email about 5 minutes after impact, diagnosed it from the live container logs, rolled back through the pipeline: about 10 minutes of impact in total

**What broke and how I fixed it**
- The deployment smoke test gave a **false pass**: a configuration-only change keeps the same image tag, so the old healthy revision answered with the right version before traffic moved. Fix: the smoke test now waits until the newest revision is the ready one, then needs 3 passing checks in a row
- Log Analytics had not ingested any logs yet (new workspace), so KQL returned nothing; `az containerapp logs show` (live stream) found the cause straight away. The runbook lists both
- I pasted KQL into PowerShell at first - KQL runs in the Log Analytics query editor or through `az monitor log-analytics query`, not as shell commands
- The PR `terraform-plan` check failed for the first time with resources deployed: `AuthorizationFailed ... Microsoft.App/containerApps/listSecrets/action`. Reader is not enough once there is something to refresh. Added a custom role "Terraform Plan Reader (secure-api)" (`scripts/plan-reader-role.json`) with only the two extra read actions, instead of upgrading to Contributor; recorded in `docs/security-exceptions.md`
- Known gap: the PR plan uses the default `image_tag` (`v1`), so while dev is deployed it shows an image change. Fix in polish: read the deployed tag and pass it to the PR plan

**Next**
- Day 13: README (diagram, pipeline stages, security controls, SLO, costs) and `docs/decisions.md`

## Day 13 - 2026-12-09: README and decisions

**Done**
- `README.md`: what the project is, a Mermaid architecture diagram (renders on GitHub), what happens from PR to production, a table of security controls with evidence, the SLO (99% non-5xx over 30 days), cost controls, repository layout, how to run it, links to every document, and next steps. CI and CD status badges
- `docs/decisions.md`: ten short decision records - Terraform vs Bicep, Container Apps vs App Service/AKS, keyless remote state, OIDC vs client secret, separate plan and deploy identities with the conditional RBAC role, the approval gate, commit-SHA image tags, the scanner exception policy, alerting on 5xx, and fault injection
- `cd.yml` ignores pushes that only change `docs/**` or Markdown files, so documentation does not trigger a deployment that needs approving
- The incident timeline now includes the alert auto-resolving at 19:40:02 and the follow-up deploy proving the smoke-test fix

**Next**
- Day 14: polish - pin GitHub Actions to commit SHAs (Node 20 deprecation warnings), the `httpx2` deprecation, pass the deployed image tag to the PR plan, Dependabot, record a short demo

## Day 14 - 2026-12-10: polish

**Done**
- Every GitHub Action is pinned to a full commit SHA, with the version in a comment. A tag can be moved to point at different code; a SHA cannot
- Moved the three actions that still ran on Node 20 to their Node 24 majors: `azure/login` v3, `hashicorp/setup-terraform` v4, `gitleaks/gitleaks-action` v3. I read each release note first: none changed inputs. Kept `actions/github-script` on v8, because v9 changes how scripts load modules and our plan-comment script would need rewriting
- Tests: replaced `httpx` with `httpx2`. Starlette's test client warned that `httpx` is deprecated; the 6 tests now pass with no warnings
- The PR plan now uses the image tag that is deployed: a new `image_tag` output is read from the state before planning (falls back to `v1` before the first deploy). This closes the known gap from Day 12, where every PR showed an image change
- Dependabot (`.github/dependabot.yml`): weekly grouped PRs for GitHub Actions, the Python packages and the Docker base image. The `terraform-plan` job is skipped for Dependabot PRs, because those runs get no OIDC token or secrets; Terraform providers stay manual for that reason
- Checked locally before pushing: actionlint, terraform fmt and validate, ruff, pytest (6 passed, no warnings), gitleaks (no leaks)
