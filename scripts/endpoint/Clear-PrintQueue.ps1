<#
.SYNOPSIS
    Fixes the classic "document stuck in the print queue" ticket.

.DESCRIPTION
    Stops the Print Spooler, deletes the stuck spool files, starts the spooler
    again and lists the printers with their status. Needs an admin PowerShell.

.EXAMPLE
    .\Clear-PrintQueue.ps1
#>
[CmdletBinding(SupportsShouldProcess)]
param()

$principal = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Run this from an elevated (Run as administrator) PowerShell window.'
}

$spool = Join-Path $env:SystemRoot 'System32\spool\PRINTERS'
$stuck = Get-ChildItem -Path $spool -File -ErrorAction SilentlyContinue
Write-Host "Found $($stuck.Count) spool file(s) in $spool"

if ($PSCmdlet.ShouldProcess('Print Spooler', 'Stop, clear queue, start')) {
    Stop-Service -Name Spooler -Force
    $stuck | Remove-Item -Force -ErrorAction SilentlyContinue
    Start-Service -Name Spooler
    Write-Host "Spooler status: $((Get-Service Spooler).Status)"
}

Get-Printer | Select-Object Name, PrinterStatus, PortName, Shared | Format-Table -AutoSize
Write-Host 'Ask the user to print a test page. If it still fails, check the printer itself (paper, toner, error on the panel) and its IP with Test-NetworkHealth.ps1.'
