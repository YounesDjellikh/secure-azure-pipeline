# Security exceptions register

Every Checkov finding is either fixed or accepted here with a reason. Accepted findings are also
marked inline in the Terraform with `#checkov:skip=<ID>:<reason>`, so the scan stays green only
for decisions that are written down. Reviewed: 2026-12-09.

## Fixed

| Check | Resource | Finding | Fix |
|---|---|---|---|
| CKV_AZURE_110 | Key Vault | Purge protection disabled | `purge_protection_enabled = true` |
| CKV_AZURE_42 | Key Vault | Vault not recoverable | Fixed by the same change (soft delete + purge protection) |

## Accepted

| Check | Resource | Finding | Why accepted | Compensating control / plan |
|---|---|---|---|---|
| CKV_AZURE_139 | Container Registry | Public network access enabled | Private networking needs Premium SKU and a VNet; GitHub-hosted runners push over the internet | Admin user disabled; push/pull only with Entra ID identities (AcrPull for the app). Planned: VNet + private endpoint |
| CKV_AZURE_163 | Container Registry | No Defender vulnerability scanning | Defender for Containers is a paid add-on | Trivy scans every image in CI and blocks HIGH/CRITICAL findings that have a fix |
| CKV_AZURE_164 | Container Registry | No content trust | Premium-only feature | Images are only pushed by the pipeline from protected `main` |
| CKV_AZURE_165 | Container Registry | No geo-replication | Premium-only; single-region dev environment | None needed for dev |
| CKV_AZURE_166 | Container Registry | No image quarantine | Premium-only feature | Trivy gate in CI |
| CKV_AZURE_167 | Container Registry | No retention policy for untagged manifests | Premium-only feature | Dev registry is destroyed after each session |
| CKV_AZURE_233 | Container Registry | Not zone redundant | Premium-only; dev environment | None needed for dev |
| CKV_AZURE_237 | Container Registry | No dedicated data endpoints | Premium-only feature | None needed for dev |
| CKV_AZURE_109 | Key Vault | No firewall rules | No VNet in this dev environment | RBAC authorisation only, no access policies; least-privilege Secrets Officer role. Planned: network rules with private endpoint |
| CKV_AZURE_189 | Key Vault | Public network access enabled | Same as above | Same as above |
| CKV2_AZURE_32 | Key Vault | No private endpoint | Needs a VNet and private DNS zone | Planned improvement |

## Identity permissions accepted beyond the minimum

| Identity | Extra permission | Why | Mitigation |
|---|---|---|---|
| `gh-secureapi-plan` (PR plans) | Custom role "Terraform Plan Reader (secure-api)": `Microsoft.App/containerApps/listSecrets/action`, `Microsoft.OperationalInsights/workspaces/sharedKeys/action` | `terraform plan` refreshes deployed resources and Azure treats these two reads as actions, so Reader alone failed (PR #14) | The app keeps no secrets in Container App settings (secrets belong in Key Vault); the identity is trusted only for pull requests from this repository, not forks; no write actions |

## Review rule

An accepted finding is re-checked when the environment changes (for example a production
environment, a VNet, or a move to the Premium registry SKU).
