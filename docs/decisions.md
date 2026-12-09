# Decisions

Short architecture decision records: the choice, the alternatives, and why.

## 1. Terraform rather than Bicep

- **Chose:** Terraform with the `azurerm` provider (pinned with `~> 4.0` and a lock file).
- **Alternatives:** Bicep (Azure-native), ARM templates.
- **Why:** Terraform is the most widely used IaC tool in job adverts, works across clouds, has a plan
  output that can be reviewed in a PR, and a mature module and state model. Bicep would be a good choice
  for an Azure-only team; I already have foundational Bicep experience.
- **Trade-off:** state has to be stored and protected (see 3).

## 2. Azure Container Apps rather than App Service or AKS

- **Chose:** Container Apps on a consumption workload profile.
- **Alternatives:** App Service for Containers, AKS.
- **Why:** it runs a container with HTTPS ingress, revisions, probes and managed identity without
  managing a cluster, and it scales to zero, so a dev environment costs almost nothing when idle.
  AKS is more than one small API needs.
- **Trade-off:** slower to create and delete (the environment takes about 20 minutes to delete) and less
  control than Kubernetes.

## 3. Remote state in Azure Storage, keyless

- **Chose:** `azurerm` backend, state in a dedicated storage account created once by hand,
  `use_azuread_auth = true`, access through `Storage Blob Data Contributor`.
- **Alternatives:** local state, storage account keys, Terraform Cloud.
- **Why:** state is shared by me and the pipeline, locked during runs (blob lease), backed up, and
  reachable with identities rather than a long-lived key.
- **Trade-off:** the state storage is a bootstrap resource outside Terraform.

## 4. OIDC instead of a stored client secret

- **Chose:** GitHub Actions OIDC tokens exchanged for Azure access (federated credentials).
- **Alternatives:** a service principal client secret stored as a GitHub secret.
- **Why:** nothing long-lived to leak or rotate; each token lasts minutes and is only accepted for an
  exact subject (this repository's pull requests, or its `dev` environment), matched on GitHub's immutable
  owner and repository IDs.

## 5. Separate plan and deploy identities

- **Chose:** `gh-secureapi-plan` for pull requests (Reader, plus a custom role with two read actions) and
  `gh-secureapi-deploy` for the `dev` environment only (Contributor, state access, and a conditional RBAC
  administrator role).
- **Why:** a pull request, including one with a mistake or malicious change, can never change Azure.
  Only an approved deployment from `main` can.
- **Detail:** Terraform has to create two role assignments, so the deploy identity holds Role Based
  Access Control Administrator with an ABAC condition that allows only `AcrPull` and `Key Vault Secrets
  Officer`. This avoids giving it User Access Administrator or Owner.

## 6. Approval gate on deployments

- **Chose:** GitHub environment `dev` with a required reviewer and a branch policy (`main` only).
- **Why:** a person decides when Azure changes, including for configuration-only changes, and can choose
  not to deploy (used during the team Git exercise to skip rebuilding for a text change).

## 7. Image tag = commit SHA

- **Why:** every running version traces back to an exact commit; the app reports it at `/`, and the
  smoke test checks it.
- **Known gap:** a configuration-only change keeps the same tag, which caused the false pass in
  incident 001. The smoke test now also checks that the newest revision is the ready one.

## 8. Scanner findings are fixed or written down, never silently ignored

- **Chose:** Checkov, Trivy and gitleaks as required checks. Accepted Checkov findings use inline
  `#checkov:skip=<ID>:<reason>` and a row in `docs/security-exceptions.md`.
- **Why:** a gate is only useful if every finding has an owner and a decision. Premium-only registry
  features and private networking were accepted for a dev environment, with compensating controls.

## 9. Alert on HTTP 5xx rather than on CPU or memory

- **Why:** users feel errors, not CPU. The alert watches the Container Apps `Requests` metric for 5xx.
  `/health` is kept separate so a broken endpoint shows up as user-facing errors (which the alert
  catches) rather than a restart loop.
- **Next:** an availability test would catch failures even with no traffic (scale to zero means a
  silent service sends no errors).

## 10. Fault injection for drills

- **Chose:** an environment variable, `FAULT_INJECTION`, set through a `workflow_dispatch` input, so a
  drill goes through the same pipeline and approval as a real change.
- **Why:** practising detection, diagnosis and rollback on purpose is cheaper than learning during a
  real outage - and the first drill found a real gap in the smoke test.
