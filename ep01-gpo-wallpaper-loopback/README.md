# Episode 1: GPO Linked, Wallpaper Never Shows

**The misconfig:** a GPO with User settings (here: Desktop Wallpaper) is linked to an OU that holds only computers. User settings follow the user, so they never apply. No error anywhere.

**The fix:** turn on loopback processing for those computers:
Computer Configuration > Policies > Administrative Templates > System > Group Policy > Configure user Group Policy loopback processing mode (Merge or Replace).
Or link the GPO to the OU where the users are.

## Check-UserGpoOnComputerOU.ps1

Finds GPOs that have User settings and are linked to an OU with only computers in it (no users), and checks if loopback is set in a GPO that applies to that OU.

- Run on a DC or any machine with RSAT (GroupPolicy and ActiveDirectory modules).
- Read only: it doesn't change any GPO or AD object.
- Saves a CSV report to `C:\Temp` (creates the folder if missing).

```powershell
.\Check-UserGpoOnComputerOU.ps1
```

Status `PROBLEM` = User settings that never apply. `OK` = loopback is in scope.

**Not checked** (look by hand if they matter in your environment): security filtering and WMI filters, GPOs linked to sites, loopback set in a GPO on a child OU, local policy.

**The real answer is always on the client:**

```
reg query HKLM\Software\Policies\Microsoft\Windows\System /v UserPolicyMode
```

`0x1` = Merge, `0x2` = Replace, error = loopback is off.
