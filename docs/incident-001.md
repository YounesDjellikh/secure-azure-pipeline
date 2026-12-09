# Incident 001 - HTTP 500 on the main endpoint after a configuration change

| | |
|---|---|
| Date | 2026-12-09 |
| Environment | dev (Azure Container Apps, `ca-secureapi-dev`) |
| Severity | Sev 1 alert (main endpoint failing for every request) |
| Type | Planned game-day drill (fault injection), handled as a real incident |
| Impact | About 10 minutes of HTTP 500 responses on `/`; `/health` stayed 200 |
| Detection | Azure Monitor alert `alert-secureapi-dev-http-5xx` (email), about 5 minutes after impact began |
| Resolution | Configuration rolled back through the CD pipeline |

## Summary

A configuration change set `FAULT_INJECTION=true` on the Container App and was deployed through the
normal CD pipeline (manual `workflow_dispatch`, approved in the `dev` environment). The new revision made
`/` return HTTP 500 for every request. The deployment's smoke test passed anyway, so the pipeline did not
catch it. The HTTP 5xx metric alert fired and emailed the owner; the cause was found in the live
container logs and the change was rolled back through the same pipeline.

## Timeline (UTC)

| Time | Event |
|---|---|
| 19:15 | CD run started with `fault_injection=true` and approved for `dev` |
| 19:18:05 | New revision `ca-secureapi-dev--0000001` created with `FAULT_INJECTION=true` |
| 19:18:20 | `terraform apply` completed |
| 19:18:23 | Smoke test **passed** - a false pass (see root cause) |
| ~19:18:30 | **Impact begins**: `/` returns HTTP 500 to every request |
| 19:20 | First 5xx recorded by the Azure Monitor `Requests` metric |
| 19:23:09 | **Alert fired**: "Fired: Sev1 Azure Monitor Alert alert-secureapi-dev-http-5xx" email received |
| 19:24:45 | **Diagnosed** from the live log stream: `ERROR secure-api Fault injection is on: returning HTTP 500 from /` on revision `--0000001` |
| 19:25:33 | Rollback CD run started with `fault_injection=false`, approved |
| 19:28:12 | Revision `ca-secureapi-dev--0000002` created and given 100% of traffic |
| 19:28:30 | **Impact ends** |
| 19:30:33 | Verified: 5/5 requests to `/` returned 200 |
| 19:40:02 | Alert auto-resolved: "Resolved: Sev1 ... alert-secureapi-dev-http-5xx" email received |
| 19:44 | Follow-up deploy (PR #14) proved the smoke-test fix: it waited for revision `--0000003` while `--0000002` was still serving, then passed 3 checks in a row |

Time to detect: about 5 minutes. Time to recover: about 10 minutes from impact, about 5 minutes from the alert.

## Root cause

The direct cause was the configuration value `FAULT_INJECTION=true`, which makes the main endpoint raise
HTTP 500 on purpose.

The reason it reached users without the pipeline stopping it: **the smoke test could not tell the old
revision from the new one.** A configuration-only change keeps the same image tag (`f331d1a`), so
`APP_VERSION` was identical on both revisions. Immediately after `terraform apply`, the old healthy revision
was still answering, returned `"version":"f331d1a"`, and the smoke test passed on its first try - a few
seconds before traffic moved to the broken revision.

## What went well

- The HTTP 5xx alert fired and reached the owner by email with no manual watching.
- Keeping `/health` separate from the failing endpoint meant the replica stayed up; the problem showed as
  user-facing errors rather than a restart loop, which is what the alert is designed to catch.
- The error log line named the cause directly, and the revision name tied it to a specific deployment.
- Rollback used the same audited pipeline and approval gate - no manual changes in the portal.

## What went wrong

- The smoke test gave a false pass (root cause above).
- Log Analytics had not ingested any container logs by the time of diagnosis (a newly created workspace);
  the live log stream (`az containerapp logs show`) was needed instead.

## Actions

| Action | Status |
|---|---|
| Smoke test waits until the newest revision is the ready one, then needs 3 passing checks in a row, 10 s apart | Done (cd.yml) |
| Runbook for the HTTP 5xx alert, including the live log stream for when Log Analytics lags | Done (docs/runbook.md) |
| Consider an availability (synthetic) test so failures are seen even with no user traffic | Open - cost to be checked |
| Consider revision-based deployment (multiple revisions, shift traffic only after checks pass) | Open |
