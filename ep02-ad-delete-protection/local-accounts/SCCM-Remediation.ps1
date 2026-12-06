# Bitsfall EP02: unexpected local accounts on servers
# Configuration Manager remediation script. Runs only when the discovery script says non-compliant
# (tick "Run the specified remediation script when this setting is noncompliant").
# Default action: DISABLE the account. Change $Action to 'Remove' only after you have run it
# in Disable mode for a while and nobody missed the accounts.
# Every change is written to C:\Windows\Temp\Bitsfall-LocalAccounts.log.
# Needs Windows Server 2016 or later (Get-LocalUser). Test on a lab server first.

# Keep this list the same as in SCCM-Discovery.ps1.
$Allow  = @()
$Action = 'Disable'   # 'Disable' or 'Remove'
$Log    = "$env:windir\Temp\Bitsfall-LocalAccounts.log"

# Never on a domain controller: there, "local" users are domain users.
if ((Get-CimInstance Win32_ComputerSystem).DomainRole -ge 4) {
    Add-Content $Log "$(Get-Date -Format s) Domain controller, nothing changed."
    exit 0
}

$found = Get-LocalUser | Where-Object {
    $_.Enabled -and
    $_.SID.Value -notmatch '-(500|501|503|504)$' -and
    $Allow -notcontains $_.Name
}

foreach ($u in $found) {
    try {
        if ($Action -eq 'Remove') { Remove-LocalUser -SID $u.SID -ErrorAction Stop }
        else                      { Disable-LocalUser -SID $u.SID -ErrorAction Stop }
        Add-Content $Log "$(Get-Date -Format s) $Action $($u.Name) $($u.SID)"
    }
    catch {
        Add-Content $Log "$(Get-Date -Format s) FAILED $Action $($u.Name): $($_.Exception.Message)"
    }
}
