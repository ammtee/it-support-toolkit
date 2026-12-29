<#
.SYNOPSIS
    Service desk password reset: unlock, reset, force change at next logon.

.DESCRIPTION
    Shows the account state first (enabled, locked, last bad password, password
    last set) so I can tell the user why they were locked out, then resets.
    The temporary password is copied to the clipboard, never written to disk.

.EXAMPLE
    .\Reset-UserPassword.ps1 -Identity ali.khan -TicketNumber INC0045678
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][string]$Identity,
    [Parameter(Mandatory)][string]$TicketNumber
)

Import-Module ActiveDirectory -ErrorAction Stop

$props = 'Enabled', 'LockedOut', 'LastBadPasswordAttempt', 'BadLogonCount', 'PasswordLastSet', 'PasswordExpired'
$user = Get-ADUser -Identity $Identity -Properties $props -ErrorAction Stop
$user | Select-Object (@('Name', 'SamAccountName') + $props) | Format-List

if (-not $user.Enabled) {
    Write-Warning "$($user.SamAccountName) is DISABLED. Check with the manager or HR before re-enabling; this script will not do it."
    return
}

$sets = 'ABCDEFGHJKLMNPQRSTUVWXYZ', 'abcdefghijkmnpqrstuvwxyz', '23456789', '!@#$%*?'
$chars = foreach ($s in $sets) { $s[(Get-Random -Maximum $s.Length)] }
$chars += 1..8 | ForEach-Object { $all = -join $sets; $all[(Get-Random -Maximum $all.Length)] }
$temp = -join ($chars | Sort-Object { Get-Random })

if ($PSCmdlet.ShouldProcess($user.SamAccountName, 'Unlock and reset password')) {
    if ($user.LockedOut) { Unlock-ADAccount -Identity $user; Write-Host 'Account unlocked.' }
    Set-ADAccountPassword -Identity $user -Reset -NewPassword (ConvertTo-SecureString $temp -AsPlainText -Force)
    Set-ADUser -Identity $user -ChangePasswordAtLogon $true
    Set-Clipboard -Value $temp
    Write-Host "Password reset for $($user.SamAccountName) ($TicketNumber). Temporary password is on the clipboard."
    Write-Host 'Verify the caller first, give it over the phone, and remind them they must change it at logon.'
}
