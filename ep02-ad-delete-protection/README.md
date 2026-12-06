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

## Stop a local script on a DC

Put this at the top of any script that works on local accounts:

```powershell
if ((Get-CimInstance Win32_ComputerSystem).DomainRole -ge 4) { throw "This script must not run on a domain controller." }
```
