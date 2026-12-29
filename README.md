# IT support toolkit (PowerShell)

PowerShell scripts for the tickets a service desk sees every day: new starters, leavers, password resets, PC inventory, stuck printers, Teams problems and "the internet is down". I wrote them for my Windows Server home lab (see [windows-ad-homelab](https://github.com/ammtee/windows-ad-homelab)) and tried to make each one safe enough to hand to another L1 analyst.

## What's here

| Script | Ticket it handles |
|---|---|
| `active-directory/New-ADUsersFromCsv.ps1` | New starters. Creates users from a CSV in the right OU, random temporary password, change at first logon, department groups, log file. |
| `active-directory/Disable-LeaverAccount.ps1` | Leavers. Backs up group memberships, disables, resets the password, removes groups, moves to the Disabled OU. Deletes nothing. |
| `active-directory/Reset-UserPassword.ps1` | "I'm locked out." Shows why (bad password count, last attempt), unlocks, resets, forces a change at logon. |
| `active-directory/Get-StaleAccounts.ps1` | Monthly audit of enabled users and computers that haven't logged on in 90 days. Report only. |
| `endpoint/Get-PCInventory.ps1` | Asset register. Model, serial, OS build, RAM, disk, IP, MAC and logged-on user from one or many PCs, to CSV. |
| `endpoint/Clear-PrintQueue.ps1` | "My print job is stuck." Stops the spooler, clears the queue, starts it again. |
| `endpoint/Clear-TeamsCache.ps1` | "Teams won't load." Clears the new Teams cache for the user. |
| `network/Test-NetworkHealth.ps1` | "No internet." Checks adapter and DHCP, gateway, internet by IP, DNS and HTTPS in order, and says where it broke. |
| `m365/Get-M365UserReport.ps1` | "Outlook/Teams won't let me in." Account status, licences, last sign-in, MFA methods and groups from Microsoft Graph. |
| `m365/Get-IntuneDeviceCompliance.ps1` | Intune devices that are non-compliant or haven't synced. |

## Rules I followed in every script

- Anything that changes something supports `-WhatIf`, so you can see what it would do first. The leaver script also asks for confirmation.
- Ticket numbers go into the log and the AD description, so there's a trail.
- Nothing is deleted. Leavers are disabled and moved, and their groups are saved to CSV first.
- Temporary passwords are never printed to the screen. The reset script puts it on the clipboard. The onboarding script writes one CSV for handover and warns you to delete it.
- Microsoft 365 scripts only ask for read permissions.

## Example: network check

```powershell
PS> .\Test-NetworkHealth.ps1

Step            Result Detail                                    NextStep
----            ------ ------                                    --------
Adapter / IP    FAIL   Ethernet: 169.254.31.7/16                 APIPA address: DHCP did not answer...
Default gateway FAIL   No default gateway set                    Static IP missing a gateway, or DHCP...
Internet by IP  FAIL   Ping 8.8.8.8                              Gateway works but no internet...
DNS             FAIL   Could not resolve www.microsoft.com       Run ipconfig /flushdns...
HTTPS (443)     FAIL   www.microsoft.com:443                     DNS works but HTTPS blocked...

First failure: Adapter / IP. APIPA address: DHCP did not answer. Try ipconfig /release then /renew, check the DHCP server or scope
```

That's what you see when the DHCP server is down: everything fails, but only the first failure matters.

## Requirements

- Windows PowerShell 5.1 or PowerShell 7
- Active Directory scripts: RSAT Active Directory module (`Add-WindowsCapability -Online -Name Rsat.ActiveDirectory.DS-LDS.Tools~~~~0.0.1.0`) and an account with rights on the OUs
- Microsoft 365 scripts: `Install-Module Microsoft.Graph -Scope CurrentUser`
- Remote inventory: WinRM enabled on the target PCs (`Enable-PSRemoting`)

If the execution policy blocks them: `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`, then `Unblock-File` on the downloaded scripts.

## Status

- [x] Scripts written, every file parses in PowerShell 7
- [x] Sample CSV in `samples/`
- [ ] Tested against my Windows Server 2022 lab domain, with screenshots
