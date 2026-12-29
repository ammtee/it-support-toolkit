<#
.SYNOPSIS
    Lists enabled user and computer accounts that haven't logged on for N days.

.DESCRIPTION
    Report only, nothing is changed. Useful for monthly clean-up and audits.
    LastLogonTimestamp replicates every 9 to 14 days, so treat it as approximate.

.EXAMPLE
    .\Get-StaleAccounts.ps1 -Days 90 -ExportPath .\stale-accounts.csv
#>
param(
    [int]$Days = 90,
    [string]$ExportPath
)

Import-Module ActiveDirectory -ErrorAction Stop
$cutoff = (Get-Date).AddDays(-$Days)

$users = Get-ADUser -Filter { Enabled -eq $true -and LastLogonTimestamp -lt $cutoff } -Properties LastLogonTimestamp, Department |
    Select-Object @{n = 'Type'; e = { 'User' } }, Name, SamAccountName, Department,
        @{n = 'LastLogon'; e = { [datetime]::FromFileTime($_.LastLogonTimestamp) } }

$computers = Get-ADComputer -Filter { Enabled -eq $true -and LastLogonTimestamp -lt $cutoff } -Properties LastLogonTimestamp, OperatingSystem |
    Select-Object @{n = 'Type'; e = { 'Computer' } }, Name, @{n = 'SamAccountName'; e = { $_.SamAccountName } },
        @{n = 'Department'; e = { $_.OperatingSystem } },
        @{n = 'LastLogon'; e = { [datetime]::FromFileTime($_.LastLogonTimestamp) } }

$report = @($users) + @($computers) | Sort-Object LastLogon
Write-Host "$($report.Count) account(s) with no logon since $($cutoff.ToString('yyyy-MM-dd'))"
$report | Format-Table -AutoSize
if ($ExportPath) { $report | Export-Csv -Path $ExportPath -NoTypeInformation; Write-Host "Saved to $ExportPath" }
