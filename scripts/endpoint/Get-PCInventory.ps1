<#
.SYNOPSIS
    Collects hardware and OS details from one or more Windows PCs for the asset register.

.DESCRIPTION
    Uses CIM (WinRM) so it works on remote machines without installing anything.
    PCs that are offline are listed with Status 'Unreachable' instead of stopping the run.

.EXAMPLE
    .\Get-PCInventory.ps1                                   # this PC
    .\Get-PCInventory.ps1 -ComputerName PC-ACC-01, PC-ACC-02 -ExportPath .\inventory.csv
    Get-Content .\pcs.txt | .\Get-PCInventory.ps1 -ExportPath .\inventory.csv
#>
[CmdletBinding()]
param(
    [Parameter(ValueFromPipeline)]
    [string[]]$ComputerName = $env:COMPUTERNAME,
    [string]$ExportPath
)

begin { $results = [System.Collections.Generic.List[object]]::new() }

process {
    foreach ($pc in $ComputerName) {
        try {
            $session = New-CimSession -ComputerName $pc -ErrorAction Stop
            $cs   = Get-CimInstance Win32_ComputerSystem -CimSession $session
            $bios = Get-CimInstance Win32_BIOS -CimSession $session
            $os   = Get-CimInstance Win32_OperatingSystem -CimSession $session
            $cpu  = Get-CimInstance Win32_Processor -CimSession $session | Select-Object -First 1
            $disk = Get-CimInstance Win32_LogicalDisk -CimSession $session -Filter "DeviceID='C:'"
            $nic  = Get-CimInstance Win32_NetworkAdapterConfiguration -CimSession $session -Filter 'IPEnabled=True' |
                    Select-Object -First 1

            $results.Add([pscustomobject]@{
                ComputerName = $cs.Name
                Status       = 'OK'
                Manufacturer = $cs.Manufacturer
                Model        = $cs.Model
                SerialNumber = $bios.SerialNumber
                OS           = $os.Caption
                OSBuild      = $os.BuildNumber
                CPU          = $cpu.Name.Trim()
                RAM_GB       = [math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
                C_Size_GB    = [math]::Round($disk.Size / 1GB, 0)
                C_Free_GB    = [math]::Round($disk.FreeSpace / 1GB, 0)
                IPAddress    = ($nic.IPAddress | Where-Object { $_ -match '^\d+\.' }) -join ', '
                MACAddress   = $nic.MACAddress
                LoggedOnUser = $cs.UserName
                LastBoot     = $os.LastBootUpTime
                CollectedAt  = Get-Date
            })
            Remove-CimSession $session
        }
        catch {
            $results.Add([pscustomobject]@{ ComputerName = $pc; Status = "Unreachable: $($_.Exception.Message)" })
        }
    }
}

end {
    $results | Format-Table ComputerName, Status, Model, SerialNumber, OS, RAM_GB, C_Free_GB -AutoSize
    if ($ExportPath) {
        $results | Export-Csv -Path $ExportPath -NoTypeInformation
        Write-Host "Saved $($results.Count) record(s) to $ExportPath"
    }
}
