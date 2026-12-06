# Check-ADDeleteProtection.ps1
#
# Answers two questions before a bad script or a wrong click deletes your users:
#   1. Is the AD Recycle Bin on? (Without it, a restore needs a backup.)
#   2. Which users, computers and OUs are NOT protected from accidental deletion?
#
# Bitsfall Ep 2: Cleanup Script Deleted Every Domain User
# https://bitsfall.com
#
# Run it on a DC or any box with RSAT (ActiveDirectory module).
# Read only: it doesn't change any AD object.
# It saves a CSV report to C:\Temp (and creates C:\Temp if it's missing).
#
# Notes:
#   - "user" includes computers. In AD a computer is a kind of user.
#   - The Recycle Bin only helps with objects deleted AFTER it was turned on.
#   - Protection blocks deletes, not changes. You still need real backups.
#   - Administrator and krbtgt often show up as not protected. They are protected
#     accounts: every 60 minutes AD (SDProp) resets their permissions from
#     AdminSDHolder, which removes the flag. Windows blocks deleting them anyway.

Import-Module ActiveDirectory -ErrorAction Stop

$csvPath = "C:\Temp\ad_delete_protection_$(Get-Date -Format yyyyMMdd).csv"

# --- 1. Recycle Bin -----------------------------------------------------------
$rb = Get-ADOptionalFeature -Identity 'Recycle Bin Feature'
if ($rb.EnabledScopes.Count -gt 0) {
    Write-Host "AD Recycle Bin: ON" -ForegroundColor Green
} else {
    Write-Host "AD Recycle Bin: OFF. Deleted users can't be restored without a backup." -ForegroundColor Yellow
    Write-Host "  Forest mode: $((Get-ADForest).ForestMode) (needs Windows2008R2Forest or newer)"
}

# --- 2. Objects without delete protection -------------------------------------
$filter = 'objectClass -eq "user" -or objectClass -eq "organizationalUnit"'
$open = Get-ADObject -Filter $filter -Properties ProtectedFromAccidentalDeletion, ObjectClass |
    Where-Object { -not $_.ProtectedFromAccidentalDeletion } |
    Select-Object Name, ObjectClass, DistinguishedName

$all = (Get-ADObject -Filter $filter).Count
Write-Host ""
Write-Host "Not protected: $($open.Count) of $all users, computers and OUs."

if ($open.Count -gt 0) {
    $open | Group-Object ObjectClass | ForEach-Object {
        Write-Host ("  {0,-20} {1}" -f $_.Name, $_.Count)
    }
    # Short list on screen; the CSV always has all of them.
    Write-Host ""
    $open | Select-Object -First 20 | ForEach-Object {
        Write-Host ("  {0,-20} {1}" -f $_.ObjectClass, $_.Name)
    }
    if ($open.Count -gt 20) { Write-Host "  ... and $($open.Count - 20) more (see the CSV)" }
    if (-not (Test-Path C:\Temp)) { New-Item -ItemType Directory -Path C:\Temp | Out-Null }
    $open | Export-Csv -Path $csvPath -NoTypeInformation -Encoding UTF8
    Write-Host ""
    Write-Host "Full list: $csvPath"
    Write-Host ""
    Write-Host "To protect them (test in a lab first):"
    Write-Host '  Get-ADObject -Filter {(ObjectClass -eq "user")} | Set-ADObject -ProtectedFromAccidentalDeletion:$true'
    Write-Host '  Get-ADOrganizationalUnit -Filter * | Set-ADObject -ProtectedFromAccidentalDeletion:$true'
} else {
    Write-Host "Everything is protected." -ForegroundColor Green
}
