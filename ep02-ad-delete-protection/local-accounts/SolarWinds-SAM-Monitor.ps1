# Bitsfall EP02: unexpected local accounts on servers
# SolarWinds SAM, Windows PowerShell Monitor (component in an application template).
# Statistic.Unexpected = number of ENABLED local accounts that are not built-in and not allowed.
# Message.Unexpected   = their names.
# Set the alert in the monitor: Statistic threshold Warning or Critical "greater than 0".
# The script always exits 0 on success, because SAM drops the message for other exit codes.
# Read only. Needs Windows Server 2016 or later on the target (Get-LocalUser).

# Extra local accounts that are allowed on your servers.
$Allow = @()

# Never check a domain controller: there, Get-LocalUser lists DOMAIN users.
if ((Get-CimInstance Win32_ComputerSystem).DomainRole -ge 4) {
    Write-Host "Statistic.Unexpected: 0"
    Write-Host "Message.Unexpected: Domain controller, check skipped"
    exit 0
}

try {
    $found = @(Get-LocalUser -ErrorAction Stop | Where-Object {
        $_.Enabled -and
        $_.SID.Value -notmatch '-(500|501|503|504)$' -and
        $Allow -notcontains $_.Name
    })
}
catch {
    Write-Host "Message.Unexpected: $($_.Exception.Message)"
    exit 4   # Unknown in SAM
}

$names = if ($found.Count) { $found.Name -join ', ' } else { 'None' }
Write-Host "Statistic.Unexpected: $($found.Count)"
Write-Host "Message.Unexpected: $names"
exit 0
