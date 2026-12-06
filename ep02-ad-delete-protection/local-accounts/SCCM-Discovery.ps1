# Bitsfall EP02: unexpected local accounts on servers
# Configuration Manager discovery script (Configuration Item, setting type Script, data type Integer).
# Returns the number of ENABLED local accounts that are not built-in and not on the allow list.
# Compliance rule: the value returned equals 0.
# Read only. Needs Windows Server 2016 or later (Get-LocalUser).

# Extra local accounts that are allowed on your servers, for example a renamed LAPS admin.
$Allow = @()

# Never on a domain controller: a DC has no normal local accounts.
# There, Get-LocalUser lists DOMAIN users. That is exactly how EP02 deleted every user.
if ((Get-CimInstance Win32_ComputerSystem).DomainRole -ge 4) { Write-Output 0; exit 0 }

# Built-in accounts are matched by SID (RID 500 Administrator, 501 Guest, 503 DefaultAccount,
# 504 WDAGUtilityAccount), so a renamed Administrator is still recognised.
$found = Get-LocalUser | Where-Object {
    $_.Enabled -and
    $_.SID.Value -notmatch '-(500|501|503|504)$' -and
    $Allow -notcontains $_.Name
}

Write-Output @($found).Count
