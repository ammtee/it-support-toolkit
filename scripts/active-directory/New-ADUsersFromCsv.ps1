<#
.SYNOPSIS
    Onboards new starters into Active Directory from a CSV file.

.DESCRIPTION
    For each row it creates the user in the right OU, sets a random temporary
    password that must be changed at first logon, adds the department groups
    and writes a log line. Existing usernames are skipped, not overwritten.
    Supports -WhatIf, so I can see exactly what would happen first.

.EXAMPLE
    .\New-ADUsersFromCsv.ps1 -CsvPath ..\..\samples\new-starters.csv -WhatIf
    .\New-ADUsersFromCsv.ps1 -CsvPath ..\..\samples\new-starters.csv -TicketNumber REQ0012345
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateScript({ Test-Path $_ -PathType Leaf })]
    [string]$CsvPath,

    [string]$TicketNumber = 'not given',

    [string]$LogPath = ".\onboarding-$(Get-Date -Format yyyyMMdd).log",

    # where the one-time passwords are written for handover; delete it after
    [string]$PasswordReportPath = ".\temp-passwords-$(Get-Date -Format yyyyMMdd-HHmm).csv"
)

Import-Module ActiveDirectory -ErrorAction Stop

function New-TempPassword {
    # 14 characters with at least one of each type, no look-alike characters (0/O, 1/l/I)
    $sets = @('ABCDEFGHJKLMNPQRSTUVWXYZ', 'abcdefghijkmnpqrstuvwxyz', '23456789', '!@#$%*?')
    $chars = foreach ($set in $sets) { $set[(Get-Random -Maximum $set.Length)] }
    $all = -join $sets
    $chars += 1..10 | ForEach-Object { $all[(Get-Random -Maximum $all.Length)] }
    -join ($chars | Sort-Object { Get-Random })
}

function Write-Log([string]$Message) {
    $line = "{0} [{1}] {2}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $TicketNumber, $Message
    Add-Content -Path $LogPath -Value $line
    Write-Host $line
}

$domain = (Get-ADDomain).DNSRoot
$rows = Import-Csv -Path $CsvPath
$required = 'FirstName', 'LastName', 'Department', 'Title', 'OU'
$missing = $required | Where-Object { $_ -notin $rows[0].PSObject.Properties.Name }
if ($missing) { throw "CSV is missing column(s): $($missing -join ', ')" }

$created = @()
foreach ($row in $rows) {
    $first = $row.FirstName.Trim()
    $last = $row.LastName.Trim()
    # firstname.lastname, lower case, letters only, max 20 chars for the pre-2000 name
    $sam = ("{0}.{1}" -f $first, $last).ToLower() -replace '[^a-z.]', ''
    if ($sam.Length -gt 20) { $sam = $sam.Substring(0, 20) }

    if (Get-ADUser -Filter "SamAccountName -eq '$sam'" -ErrorAction SilentlyContinue) {
        Write-Log "SKIP  $sam already exists"
        continue
    }

    $password = New-TempPassword
    $params = @{
        Name                  = "$first $last"
        GivenName             = $first
        Surname               = $last
        DisplayName           = "$first $last"
        SamAccountName        = $sam
        UserPrincipalName     = "$sam@$domain"
        EmailAddress          = "$sam@$domain"
        Title                 = $row.Title
        Department            = $row.Department
        Path                  = $row.OU
        AccountPassword       = (ConvertTo-SecureString $password -AsPlainText -Force)
        ChangePasswordAtLogon = $true
        Enabled               = $true
        Description           = "Created $(Get-Date -Format yyyy-MM-dd) for $TicketNumber"
    }

    if ($PSCmdlet.ShouldProcess($sam, 'Create AD user')) {
        try {
            New-ADUser @params -ErrorAction Stop
            Write-Log "OK    created $sam in $($row.OU)"

            foreach ($group in ($row.Groups -split ';' | Where-Object { $_ })) {
                Add-ADGroupMember -Identity $group.Trim() -Members $sam -ErrorAction Stop
                Write-Log "OK    added $sam to $group"
            }
            $created += [pscustomobject]@{ User = $sam; TempPassword = $password }
        }
        catch {
            Write-Log "FAIL  $sam : $($_.Exception.Message)"
        }
    }
}

if ($created) {
    $created | Export-Csv -Path $PasswordReportPath -NoTypeInformation
    Write-Warning "Temporary passwords saved to $PasswordReportPath. Hand them over securely, then delete the file."
}
Write-Log "Done. $($created.Count) user(s) created."
