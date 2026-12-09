# One-time bootstrap for .github/workflows/cd.yml (run by a subscription Owner, safe to re-run).
#
# Creates the deploy identity "gh-secureapi-deploy" and lets GitHub use it ONLY from the
# GitHub environment "dev", which needs a reviewer's approval. No client secret is created.
#
# Permissions (least privilege for what Terraform must do):
#   - Contributor on the subscription: create and change resources
#   - Storage Blob Data Contributor on the Terraform state account only
#   - Role Based Access Control Administrator, with a CONDITION: it may only grant or remove
#     AcrPull and Key Vault Secrets Officer - never Owner, Contributor or any other role
#
# Usage:  .\scripts\bootstrap-deploy-identity.ps1

$ErrorActionPreference = 'Stop'

function Assert-Ok([string]$what) {
    if ($LASTEXITCODE -ne 0) { throw "Failed: $what" }
}

$appName     = 'gh-secureapi-deploy'
$repo        = 'YounesDjellikh/secure-azure-pipeline'
$subject     = 'repo:YounesDjellikh@86576600/secure-azure-pipeline@1489857421:environment:dev'
$stateRg     = 'rg-tfstate'
$stateSa     = 'sttfstate95292'
$reviewerId  = 86576600   # GitHub user ID that must approve deployments
$acrPullRoleDefId   = '7f951dda-4ed3-4680-a7ca-43fe172d538d'   # AcrPull
$kvOfficerRoleDefId = 'b86a8fe4-44ce-4948-aee5-eccb2c155cd7'   # Key Vault Secrets Officer

$sub     = az account show --query id -o tsv;                                  Assert-Ok 'read subscription'
$stateId = az storage account show -n $stateSa -g $stateRg --query id -o tsv;  Assert-Ok 'read state account'

# 1. App registration and service principal (re-used if they already exist)
$appId = az ad app list --display-name $appName --query "[0].appId" -o tsv
if (-not $appId) { $appId = az ad app create --display-name $appName --query appId -o tsv; Assert-Ok 'create app' }
$spId = az ad sp list --filter "appId eq '$appId'" --query "[0].id" -o tsv
if (-not $spId) { $spId = az ad sp create --id $appId --query id -o tsv; Assert-Ok 'create service principal' }
Write-Host "Deploy identity: appId $appId, object $spId"

# 2. Trust GitHub's OIDC token only for the "dev" environment of this repository
$existing = az ad app federated-credential list --id $appId --query "[?name=='github-env-dev'].name" -o tsv
if (-not $existing) {
    $fcFile = Join-Path $env:TEMP 'fc-env-dev.json'
    @{
        name        = 'github-env-dev'
        issuer      = 'https://token.actions.githubusercontent.com'
        subject     = $subject
        audiences   = @('api://AzureADTokenExchange')
        description = 'GitHub Actions deployments to the dev environment (approval required)'
    } | ConvertTo-Json | Out-File $fcFile -Encoding ascii
    az ad app federated-credential create --id $appId --parameters "@$fcFile" --query subject -o tsv; Assert-Ok 'create federated credential'
}

# 3. Contributor on the subscription, data access to the state account
az role assignment create --assignee-object-id $spId --assignee-principal-type ServicePrincipal `
    --role Contributor --scope "/subscriptions/$sub" --query roleDefinitionId -o tsv | Out-Null
Assert-Ok 'Contributor'
az role assignment create --assignee-object-id $spId --assignee-principal-type ServicePrincipal `
    --role 'Storage Blob Data Contributor' --scope $stateId --query roleDefinitionId -o tsv | Out-Null
Assert-Ok 'Storage Blob Data Contributor'

# 4. Role Based Access Control Administrator, limited by a condition to two roles only
$rbacAdminId = az role definition list --name 'Role Based Access Control Administrator' --query "[0].id" -o tsv
Assert-Ok 'read RBAC Administrator role'
$condition = @"
((!(ActionMatches{'Microsoft.Authorization/roleAssignments/write'})) OR (@Request[Microsoft.Authorization/roleAssignments:RoleDefinitionId] ForAnyOfAnyValues:GuidEquals {$acrPullRoleDefId, $kvOfficerRoleDefId})) AND ((!(ActionMatches{'Microsoft.Authorization/roleAssignments/delete'})) OR (@Resource[Microsoft.Authorization/roleAssignments:RoleDefinitionId] ForAnyOfAnyValues:GuidEquals {$acrPullRoleDefId, $kvOfficerRoleDefId}))
"@
$already = az role assignment list --assignee $spId --scope "/subscriptions/$sub" --query "[?roleDefinitionId=='$rbacAdminId'].id" -o tsv
if (-not $already) {
    $raFile = Join-Path $env:TEMP 'ra-rbac-admin.json'
    @{ properties = @{
        roleDefinitionId = $rbacAdminId
        principalId      = $spId
        principalType    = 'ServicePrincipal'
        condition        = $condition.Trim()
        conditionVersion = '2.0'
        description      = 'Deploy pipeline may grant only AcrPull and Key Vault Secrets Officer'
    } } | ConvertTo-Json -Depth 5 | Out-File $raFile -Encoding ascii
    $raName = [guid]::NewGuid().ToString()
    az rest --method put --url "https://management.azure.com/subscriptions/$sub/providers/Microsoft.Authorization/roleAssignments/${raName}?api-version=2022-04-01" --body "@$raFile" --query "properties.description" -o tsv
    Assert-Ok 'conditional RBAC Administrator'
}

# 5. GitHub environment "dev": a reviewer must approve, and only main may deploy to it
$envFile = Join-Path $env:TEMP 'gh-env-dev.json'
@{
    reviewers                = @(@{ type = 'User'; id = $reviewerId })
    deployment_branch_policy = @{ protected_branches = $false; custom_branch_policies = $true }
} | ConvertTo-Json -Depth 5 | Out-File $envFile -Encoding ascii
gh api -X PUT "repos/$repo/environments/dev" --input $envFile --jq '.name' ; Assert-Ok 'GitHub environment'
$policies = gh api "repos/$repo/environments/dev/deployment-branch-policies" --jq '.branch_policies[].name'
if ($policies -notcontains 'main') {
    gh api -X POST "repos/$repo/environments/dev/deployment-branch-policies" -f name=main -f type=branch --jq '.name' ; Assert-Ok 'branch policy'
}

# 6. The environment's AZURE_CLIENT_ID overrides the repository one (the read-only plan identity)
gh variable set AZURE_CLIENT_ID --env dev --body $appId ; Assert-Ok 'environment variable'

Write-Host ''
Write-Host 'Done. Roles held by the deploy identity:'
az role assignment list --assignee $spId --all --query "[].{role:roleDefinitionName, conditionVersion:conditionVersion, scope:scope}" -o table
