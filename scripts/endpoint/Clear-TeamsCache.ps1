<#
.SYNOPSIS
    Clears the new Microsoft Teams cache for the signed-in user.

.DESCRIPTION
    Fixes a lot of "Teams won't load / stuck on sign-in / old profile picture" tickets.
    Closes Teams, removes its local cache folder and starts it again. Chats and
    files are in the cloud, so nothing is lost. Run as the user, not as admin.
#>
[CmdletBinding(SupportsShouldProcess)]
param()

$cache = Join-Path $env:LOCALAPPDATA 'Packages\MSTeams_8wekyb3d8bbwe\LocalCache\Microsoft\MSTeams'

if (-not (Test-Path $cache)) {
    Write-Warning "New Teams cache not found at $cache. Is the new Teams client installed for this user?"
    return
}

if ($PSCmdlet.ShouldProcess($cache, 'Close Teams and delete cache')) {
    Get-Process -Name 'ms-teams' -ErrorAction SilentlyContinue | Stop-Process -Force
    Start-Sleep -Seconds 3
    Remove-Item -Path "$cache\*" -Recurse -Force -ErrorAction SilentlyContinue
    Write-Host 'Cache cleared. Starting Teams...'
    Start-Process 'ms-teams.exe' -ErrorAction SilentlyContinue
}
