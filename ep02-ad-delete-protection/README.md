# Episode 2: Cleanup Script Deleted Every Domain User

**The misconfig:** a "delete local users" cleanup script, made for kiosks, was run on a domain controller. A DC has no normal local accounts. Ask it for local users, and you get every domain user. So the script deleted them all.

**The fix:** restore the users with the AD Recycle Bin (only works if it was on before the delete).
**The prevention:** protect users, computers and OUs from accidental deletion, and make "local" scripts stop on a DC.

## Check-ADDeleteProtection.ps1

Answers two questions:

1. Is the AD Recycle Bin on?
2. Which users, computers and OUs are not protected from accidental deletion?

- Run on a DC or any machine with RSAT (ActiveDirectory module).
- Read only: it doesn't change any AD object.
- Saves a CSV report to `C:\Temp` (creates the folder if missing).

```powershell
.\Check-ADDeleteProtection.ps1
```

Administrator and krbtgt often show as not protected. They are protected accounts: every 60 minutes AD resets their permissions from AdminSDHolder, which removes the flag. Windows blocks deleting them anyway.

## The two lines

From the AskDS blog post "Two lines that can save your AD from a crisis". Test in a lab first.

```powershell
Get-ADObject -Filter {(ObjectClass -eq "user")} | Set-ADObject -ProtectedFromAccidentalDeletion:$true
Get-ADOrganizationalUnit -Filter * | Set-ADObject -ProtectedFromAccidentalDeletion:$true
```

The protection is a Deny Delete permission for Everyone, so it also blocks Domain Admins. To delete a user on purpose, turn the protection off on that one object first.

## Local accounts on all your servers: SCCM and SolarWinds

Unexpected local accounts on member servers are a real audit finding. These scripts check every server, and alert or fix it. All of them skip domain controllers, for the reason this episode is about.

"Unexpected" means: an **enabled** local account that is not built-in and not on your allow list. Built-in accounts are matched by SID (RID 500, 501, 503, 504), so a renamed Administrator is still recognised. Put your own allowed accounts (for example a LAPS admin with a custom name) in `$Allow` at the top of each script. Needs Windows Server 2016 or later (`Get-LocalUser`).

| File | Tool | What it does |
| --- | --- | --- |
| `local-accounts/SCCM-Discovery.ps1` | Configuration Manager | Returns the count. Read only. |
| `local-accounts/SCCM-Remediation.ps1` | Configuration Manager | Disables them (or removes them, if you change `$Action`). Logs to `C:\Windows\Temp\Bitsfall-LocalAccounts.log`. |
| `local-accounts/SolarWinds-SAM-Monitor.ps1` | SolarWinds SAM | Statistic = the count, Message = the names. Read only. |

**Configuration Manager (Compliance Settings):**

1. New Configuration Item, Windows desktops and servers (custom). Setting type **Script**, data type **Integer**.
2. Discovery script: `SCCM-Discovery.ps1`. Remediation script: `SCCM-Remediation.ps1`.
3. Compliance rule: value returned **Equals 0**. Tick "Run the specified remediation script when this setting is noncompliant" only when you are ready to change servers.
4. Add it to a baseline, and deploy the baseline to a **member servers** collection. Start without remediation: you get a report first.
5. Client settings: the PowerShell execution policy must allow the script (Bypass), or sign it.

Domain controllers always report 0 (compliant), because the scripts skip them.

**SolarWinds SAM:**

1. Application template > add component **Windows PowerShell Monitor**. Paste `SolarWinds-SAM-Monitor.ps1` as the script body.
2. Set the Statistic threshold to Warning (or Critical) **greater than 0**.
3. The script exits 0 when it works, because SAM drops the message for other exit codes. On an error it exits 4 (Unknown).

**Disable first, remove later.** Deleting accounts is how this episode started. Run in Disable mode for a few weeks. If nobody asks for an account back, then decide about Remove.

## Stop a local script on a DC

Put this at the top of any script that works on local accounts:

```powershell
if ((Get-CimInstance Win32_ComputerSystem).DomainRole -ge 4) { throw "This script must not run on a domain controller." }
```
