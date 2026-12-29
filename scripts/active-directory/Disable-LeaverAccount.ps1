<#
.SYNOPSIS
    Offboards a leaver: disables the account without deleting anything.

.DESCRIPTION
    1. Saves the user's group memberships to a CSV (so access can be restored if HR made a mistake)
    2. Disables the account and resets the password to a random value
    3. Removes all groups except Domain Users
    4. Stamps the description with the date and ticket number
    5. Moves the account to the Disabled Users OU
    The account is kept so mailbox and file ownership can be handed over before deletion.

.EXAMPLE
    .\Disable-LeaverAccount.ps1 -Identity sara.ahmed -TicketNumber REQ0012399 -DisabledOU "OU=Disabled Users,DC=lab,DC=local" -WhatIf
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)][string]$Identity,
    [Parameter(Mandatory)][string]$TicketNumber,
    [Parameter(Mandatory)][string]$DisabledOU,
    [string]$BackupFolder = '.\leaver-backups'
)

Import-Module ActiveDirectory -ErrorAction Stop

$user = Get-ADUser -Identity $Identity -Properties MemberOf, Description, Manager -ErrorAction Stop
$sam = $user.SamAccountName

New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null
$backup = Join-Path $BackupFolder "$sam-groups-$(Get-Date -Format yyyyMMdd-HHmm).csv"
$user.MemberOf | ForEach-Object { Get-ADGroup $_ | Select-Object Name, DistinguishedName } |
    Export-Csv -Path $backup -NoTypeInformation
Write-Host "Saved $($user.MemberOf.Count) group membership(s) to $backup"

if (-not $PSCmdlet.ShouldProcess($sam, "Disable, strip groups and move to $DisabledOU")) { return }

Disable-ADAccount -Identity $user

$bytes = New-Object byte[] 24
[System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
$random = ConvertTo-SecureString ([Convert]::ToBase64String($bytes)) -AsPlainText -Force
Set-ADAccountPassword -Identity $user -Reset -NewPassword $random

foreach ($groupDn in $user.MemberOf) {
    Remove-ADGroupMember -Identity $groupDn -Members $user -Confirm:$false
}

Set-ADUser -Identity $user -Description "Disabled $(Get-Date -Format yyyy-MM-dd) | $TicketNumber | was: $($user.Description)"
Move-ADObject -Identity $user.DistinguishedName -TargetPath $DisabledOU

Write-Host "Done: $sam disabled, $($user.MemberOf.Count) group(s) removed, moved to $DisabledOU."
if ($user.Manager) {
    Write-Host "Manager on record: $((Get-ADUser $user.Manager).Name). Confirm mailbox and file handover with them."
}
