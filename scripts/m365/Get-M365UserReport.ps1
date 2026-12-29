<#
.SYNOPSIS
    Quick Microsoft 365 / Entra ID check on one user for a ticket.

.DESCRIPTION
    Uses the Microsoft Graph PowerShell SDK (read only) to show: account enabled,
    licences, last sign-in, registered MFA methods and group membership.
    Answers most "why can't I get into Outlook/Teams" questions in one go.

    One-time setup:
        Install-Module Microsoft.Graph -Scope CurrentUser
    Sign-in scopes requested: User.Read.All, AuditLog.Read.All,
    UserAuthenticationMethod.Read.All, GroupMember.Read.All

.EXAMPLE
    .\Get-M365UserReport.ps1 -UserPrincipalName ali.khan@contoso.com
#>
[CmdletBinding()]
param([Parameter(Mandatory)][string]$UserPrincipalName)

$scopes = 'User.Read.All', 'AuditLog.Read.All', 'UserAuthenticationMethod.Read.All', 'GroupMember.Read.All'
if (-not (Get-MgContext)) { Connect-MgGraph -Scopes $scopes -NoWelcome }

$u = Get-MgUser -UserId $UserPrincipalName -Property Id, DisplayName, UserPrincipalName, AccountEnabled, `
    Department, JobTitle, SignInActivity, AssignedLicenses, CreatedDateTime -ErrorAction Stop

$skus = @{}
Get-MgSubscribedSku | ForEach-Object { $skus[$_.SkuId] = $_.SkuPartNumber }
$licences = $u.AssignedLicenses | ForEach-Object { $skus[$_.SkuId] }

$methods = Get-MgUserAuthenticationMethod -UserId $u.Id | ForEach-Object {
    ($_.AdditionalProperties['@odata.type'] -replace '#microsoft.graph.', '') -replace 'AuthenticationMethod', ''
}

$groups = Get-MgUserMemberOf -UserId $u.Id -All | ForEach-Object { $_.AdditionalProperties['displayName'] } | Sort-Object

[pscustomobject]@{
    Name              = $u.DisplayName
    UPN               = $u.UserPrincipalName
    Enabled           = $u.AccountEnabled
    Department        = $u.Department
    JobTitle          = $u.JobTitle
    Licences          = if ($licences) { $licences -join ', ' } else { 'NONE (no mailbox or Teams without one)' }
    LastSignIn        = $u.SignInActivity.LastSignInDateTime
    MfaMethods        = $methods -join ', '
    Groups            = $groups -join ', '
    Created           = $u.CreatedDateTime
} | Format-List

if (-not $u.AccountEnabled) { Write-Warning 'Account is disabled in Entra ID.' }
if (-not $licences) { Write-Warning 'No licence assigned. Outlook and Teams will not work.' }
if (($methods | Where-Object { $_ -ne 'password' }).Count -eq 0) { Write-Warning 'No MFA method registered.' }
