<#
.SYNOPSIS
    Lists Intune-managed devices that are non-compliant or haven't checked in.

.DESCRIPTION
    Read only, through Microsoft Graph. Good for a weekly check or before
    chasing a user whose device is blocked by Conditional Access.
    Needs the DeviceManagementManagedDevices.Read.All scope.

.EXAMPLE
    .\Get-IntuneDeviceCompliance.ps1 -StaleDays 14 -ExportPath .\intune-report.csv
#>
[CmdletBinding()]
param(
    [int]$StaleDays = 14,
    [string]$ExportPath
)

if (-not (Get-MgContext)) { Connect-MgGraph -Scopes 'DeviceManagementManagedDevices.Read.All' -NoWelcome }

$cutoff = (Get-Date).AddDays(-$StaleDays)
$devices = Get-MgDeviceManagementManagedDevice -All -Property DeviceName, UserPrincipalName, OperatingSystem,
    OsVersion, ComplianceState, LastSyncDateTime, Model, SerialNumber

$report = $devices | Where-Object { $_.ComplianceState -ne 'compliant' -or $_.LastSyncDateTime -lt $cutoff } |
    Select-Object DeviceName, UserPrincipalName, OperatingSystem, OsVersion, ComplianceState,
        @{n = 'LastSync'; e = { $_.LastSyncDateTime } },
        @{n = 'Issue'; e = { if ($_.ComplianceState -ne 'compliant') { "Compliance: $($_.ComplianceState)" } else { "No sync for $StaleDays+ days" } } },
        Model, SerialNumber |
    Sort-Object LastSync

Write-Host "$($report.Count) of $($devices.Count) device(s) need attention."
$report | Format-Table DeviceName, UserPrincipalName, OperatingSystem, Issue, LastSync -AutoSize
if ($ExportPath) { $report | Export-Csv $ExportPath -NoTypeInformation; Write-Host "Saved to $ExportPath" }
