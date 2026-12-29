<#
.SYNOPSIS
    First-line network check for "the internet isn't working" tickets.

.DESCRIPTION
    Walks up the stack the same way I would by hand and stops guessing:
      1. Adapter up? IP address from DHCP, or a 169.254.x.x APIPA address (DHCP failed)?
      2. Can I ping the default gateway? (local network)
      3. Can I reach an outside IP, 8.8.8.8? (routing / internet)
      4. Does DNS resolve a name? (DNS)
      5. Can I open HTTPS to a site? (proxy / firewall)
      6. Optional: a specific host and port, e.g. a printer on 9100 or a server on 3389
    The first failing step is where the problem is, and the summary says what to try next.

.EXAMPLE
    .\Test-NetworkHealth.ps1
    .\Test-NetworkHealth.ps1 -TargetHost 192.168.10.50 -TargetPort 9100
#>
[CmdletBinding()]
param(
    [string]$TargetHost,
    [int]$TargetPort,
    [string]$DnsTestName = 'www.microsoft.com'
)

$results = [System.Collections.Generic.List[object]]::new()
function Add-Result($Step, $Ok, $Detail, $Hint) {
    $results.Add([pscustomobject]@{ Step = $Step; Result = $(if ($Ok) { 'PASS' } else { 'FAIL' }); Detail = $Detail; NextStep = $(if ($Ok) { '' } else { $Hint }) })
}

# 1. adapter and IP
$cfg = Get-NetIPConfiguration | Where-Object { $_.NetAdapter.Status -eq 'Up' -and $_.IPv4Address } | Select-Object -First 1
if (-not $cfg) {
    Add-Result 'Adapter' $false 'No connected adapter with an IPv4 address' 'Check the cable or Wi-Fi, airplane mode, and that the adapter is enabled in ncpa.cpl'
}
else {
    $ip = $cfg.IPv4Address.IPAddress
    $apipa = $ip -like '169.254.*'
    Add-Result 'Adapter / IP' (-not $apipa) "$($cfg.InterfaceAlias): $ip/$($cfg.IPv4Address.PrefixLength)" 'APIPA address: DHCP did not answer. Try ipconfig /release then /renew, check the DHCP server or scope'

    # 2. gateway
    $gw = $cfg.IPv4DefaultGateway.NextHop
    if ($gw) {
        $ok = Test-Connection -ComputerName $gw -Count 2 -Quiet
        Add-Result 'Default gateway' $ok "Gateway $gw" 'Local network problem: check switch port, VLAN, Wi-Fi signal, or whether other users are affected'
    }
    else {
        Add-Result 'Default gateway' $false 'No default gateway set' 'Static IP missing a gateway, or DHCP options are wrong'
    }

    $dnsServers = ($cfg.DNSServer | Where-Object AddressFamily -eq 2).ServerAddresses -join ', '
}

# 3. outside IP
$ok = Test-Connection -ComputerName 8.8.8.8 -Count 2 -Quiet
Add-Result 'Internet by IP' $ok 'Ping 8.8.8.8' 'Gateway works but no internet: router/ISP issue or ICMP blocked by firewall'

# 4. DNS
try {
    $answer = Resolve-DnsName -Name $DnsTestName -Type A -ErrorAction Stop | Where-Object IPAddress | Select-Object -First 1
    Add-Result 'DNS' $true "$DnsTestName -> $($answer.IPAddress) (servers: $dnsServers)" ''
}
catch {
    Add-Result 'DNS' $false "Could not resolve $DnsTestName (servers: $dnsServers)" 'Run ipconfig /flushdns, check the DNS servers handed out by DHCP'
}

# 5. HTTPS
$https = Test-NetConnection -ComputerName $DnsTestName -Port 443 -WarningAction SilentlyContinue
Add-Result 'HTTPS (443)' $https.TcpTestSucceeded "${DnsTestName}:443" 'DNS works but HTTPS blocked: proxy settings, firewall or web filter'

# 6. optional target
if ($TargetHost) {
    if ($TargetPort) {
        $t = Test-NetConnection -ComputerName $TargetHost -Port $TargetPort -WarningAction SilentlyContinue
        Add-Result "Target $($TargetHost):$TargetPort" $t.TcpTestSucceeded "TCP $TargetPort" 'Host reachable? Service running? Firewall on the target?'
    }
    else {
        $ok = Test-Connection -ComputerName $TargetHost -Count 2 -Quiet
        Add-Result "Target $TargetHost" $ok 'Ping' 'Device off, wrong IP, or ICMP blocked on the target'
    }
}

$results | Format-Table -AutoSize -Wrap
$firstFail = $results | Where-Object Result -eq 'FAIL' | Select-Object -First 1
if ($firstFail) { Write-Host "First failure: $($firstFail.Step). $($firstFail.NextStep)" -ForegroundColor Yellow }
else { Write-Host 'All checks passed. If the user still has a problem, it is probably the application, not the network.' -ForegroundColor Green }
