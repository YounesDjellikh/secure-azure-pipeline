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
