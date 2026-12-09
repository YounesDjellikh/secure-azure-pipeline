# Secure Azure Deployment Pipeline

[![ci](https://github.com/YounesDjellikh/secure-azure-pipeline/actions/workflows/ci.yml/badge.svg)](https://github.com/YounesDjellikh/secure-azure-pipeline/actions/workflows/ci.yml)
[![cd](https://github.com/YounesDjellikh/secure-azure-pipeline/actions/workflows/cd.yml/badge.svg)](https://github.com/YounesDjellikh/secure-azure-pipeline/actions/workflows/cd.yml)

A small Python API deployed to Azure entirely through infrastructure as code, by a CI/CD pipeline
that blocks insecure changes, logs in to Azure without any stored secret, needs a human approval to
deploy, and pages me when the service breaks.

The app is deliberately simple. The point of the project is everything around it: Terraform,
GitHub Actions, OIDC, least-privilege identities, security scanning, monitoring, and an incident drill
with a written post-incident review.

## Architecture

```mermaid
flowchart LR
    dev[Developer] -->|feature branch + PR| gh[GitHub]
    subgraph ci[CI on every pull request - all required to merge]
        t[app-tests<br/>ruff + pytest]
        iac[iac-scan<br/>Checkov]
        img[image-scan<br/>Trivy]
        sec[secret-scan<br/>gitleaks]
        plan[terraform-plan<br/>posted as PR comment]
    end
    gh --> ci
    ci -->|squash merge to protected main| cd
    subgraph cd[CD on merge]
        appr{Approval<br/>environment: dev} --> build[Build + push image<br/>tag = commit SHA]
        build --> apply[terraform apply] --> smoke[Smoke test<br/>new revision, 3 checks in a row]
    end
    plan -. OIDC, read-only identity .-> az
    apply -. OIDC, deploy identity .-> az
    subgraph az[Azure - UK South]
        acr[Container Registry] -->|AcrPull, managed identity| app[Container App<br/>scale to zero]
        app --> law[Log Analytics]
        app --> alert[HTTP 5xx alert] --> email[Email to owner]
        kv[Key Vault<br/>RBAC, purge protection]
    end
    state[(Terraform state<br/>Azure Storage, keyless)] --- plan
    state --- apply
```

## What it does

1. A change goes on a feature branch and opens a pull request. `main` is protected: no direct pushes,
   no force pushes, and five checks must pass before merging.
2. CI runs lint and unit tests, scans the Terraform (Checkov), the container image (Trivy) and the git
   history (gitleaks), and posts the Terraform plan as a comment on the PR.
3. Merging to `main` starts CD, which waits for approval in the GitHub environment `dev`, then builds and
   pushes the image (tagged with the commit SHA), applies Terraform, and smoke-tests the new revision.
4. Azure Monitor emails me if the app returns HTTP 5xx. `docs/runbook.md` says what to do next.

## Security controls

| Control | How |
|---|---|
| No stored cloud credentials | GitHub Actions logs in to Azure with OIDC (workload identity federation). There is no client secret anywhere. |
| Separate read and write identities | PRs use `gh-secureapi-plan` (Reader + a two-action custom role). Only the `dev` environment, after approval, can use `gh-secureapi-deploy`. |
| Least privilege for the deployer | The deploy identity can grant roles, but an ABAC condition limits it to `AcrPull` and `Key Vault Secrets Officer` - never Owner. |
| Trust bound to the repository | Federated credentials match GitHub's immutable owner and repo IDs; runs from other branches or events are refused (tested). |
| Infrastructure scanning | Checkov blocks every finding that is not fixed or accepted in writing - see `docs/security-exceptions.md`. A deliberate regression (ACR admin user) was blocked (PR #9). |
| Image scanning | Trivy blocks HIGH/CRITICAL CVEs with a fix available. The first scan found 14; all fixed (dependency upgrades, `apt-get upgrade`, pip removed from the runtime image). |
| Secret scanning | gitleaks over the full history of every PR. |
| Hardened container | `python:3.13-slim`, non-root user (uid 10001), health check, no package manager at runtime. |
| Keyless data access | Terraform state and Key Vault use Entra ID + RBAC, not access keys or access policies. |
| Secrets and personal data | Key Vault with purge protection. The alert email is a GitHub secret and a `sensitive` Terraform variable, so it never appears in the repo or in plans. |

## Reliability

- **SLO:** 99% of requests to the service return a non-5xx response, measured over 30 days with the
  Container Apps `Requests` metric. Error budget: 1% of requests.
- **Alerting:** any HTTP 5xx within 5 minutes fires a Sev 1 alert by email and resolves itself when the
  errors stop.
- **Smoke test:** after every deploy, waits until the newest revision is ready, then needs three passing
  checks in a row.
- **Incident drill:** a fault-injection switch (`FAULT_INJECTION`) makes the main endpoint fail on purpose.
  The first drill is written up in [`docs/incident-001.md`](docs/incident-001.md): detected by the alert
  in about 5 minutes, rolled back through the pipeline in about 10 - and it exposed a false pass in the
  smoke test, which is now fixed.

## Repository layout

```
app/                  FastAPI app, tests, Dockerfile
infra/                Terraform root (remote state in Azure Storage)
  modules/platform/   Container Registry, Log Analytics, Key Vault
  modules/app/        Container Apps environment, managed identity, Container App
  modules/monitoring/ Action group and HTTP 5xx alert
.github/workflows/    ci.yml (pull requests), cd.yml (deploy)
scripts/              One-time bootstrap: deploy identity, plan-reader role
docs/                 Journal, decisions, runbook, incident review, security exceptions
```

## Running it

Locally:

```powershell
cd app
pip install -r requirements-dev.txt
pytest
uvicorn main:app --reload --port 8000     # http://localhost:8000/docs
```

In Azure: merge to `main` and approve the deployment, or run the `cd` workflow by hand. One-time
setup (state storage, identities, GitHub environment) is described in `docs/journal.md` and
`scripts/`. Tear down with `terraform destroy` - see `docs/runbook.md`.

## Cost

Everything runs on consumption or basic tiers (Container Apps scales to zero, Basic registry, Log
Analytics capped at 0.5 GB a day). The environment is destroyed after every working session, a
GBP 10 monthly budget emails at 50, 80 and 100%, and only the Terraform state storage stays up
between sessions.

## Documentation

- [`docs/decisions.md`](docs/decisions.md) - why each technology and design choice was made
- [`docs/runbook.md`](docs/runbook.md) - responding to the alert, rolling back, rotating secrets, teardown
- [`docs/incident-001.md`](docs/incident-001.md) - post-incident review of the first drill
- [`docs/security-exceptions.md`](docs/security-exceptions.md) - every accepted scanner finding and permission
- [`docs/journal.md`](docs/journal.md) - day-by-day build log, including what broke and how it was fixed

## What I would do next

- Private networking: a VNet with private endpoints for Key Vault and the registry (Premium SKU)
- A production environment with its own state and approvers
- Revision-based deployment: shift traffic to a new revision only after its checks pass
- Pin every GitHub Action to a commit SHA and add Dependabot
