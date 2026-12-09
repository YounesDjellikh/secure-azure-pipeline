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
