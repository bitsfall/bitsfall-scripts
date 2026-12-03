# Check-UserGpoOnComputerOU.ps1
#
# Finds GPOs that have User settings but are linked to an OU with only computers in it.
# Those User settings never apply, unless loopback is on for those computers.
# For each one, it checks if loopback (UserPolicyMode) is set in a GPO that applies to that OU.
#
# Bitsfall Ep 1: GPO Linked, Wallpaper Never Shows
# https://bitsfall.com
#
# Run it on a DC or any box with RSAT (GroupPolicy and ActiveDirectory modules).
# Read only: it doesn't change any GPO or AD object.
# It saves a CSV report to C:\Temp (and creates C:\Temp if it's missing).
#
# What it does NOT check (look at these by hand if they matter in your env):
#   - security filtering and WMI filters
#   - GPOs linked to sites
#   - loopback turned on in a GPO linked to a child OU, below where the GPO is linked
#   - local policy on the computer
#
# The real answer is always on the client:
#   reg query HKLM\Software\Policies\Microsoft\Windows\System /v UserPolicyMode
#   0x1 = Merge, 0x2 = Replace, error = loopback is off

Import-Module GroupPolicy, ActiveDirectory -ErrorAction Stop

$csvPath = "C:\Temp\loopback_audit_$(Get-Date -Format yyyyMMdd).csv"

$loopKey  = 'HKLM\Software\Policies\Microsoft\Windows\System'
$loopName = 'UserPolicyMode'

# cache so we don't pull the same GPO over and over
$userCache = @{}
$loopCache = @{}

function Test-UserSettings($gpoId) {
    if ($userCache.ContainsKey($gpoId)) { return $userCache[$gpoId] }

    $hasUser = $false
    $gpo = Get-GPO -Guid $gpoId -ErrorAction SilentlyContinue

    # user side turned off = nothing to worry about
    if ($gpo -and $gpo.GpoStatus -ne 'UserSettingsDisabled' -and $gpo.GpoStatus -ne 'AllSettingsDisabled') {
        [xml]$report = Get-GPOReport -Guid $gpoId -ReportType Xml
        if ($report.GPO.User.ExtensionData) { $hasUser = $true }
    }

    $userCache[$gpoId] = $hasUser
    return $hasUser
}

function Get-LoopbackMode($gpoId) {
    if ($loopCache.ContainsKey($gpoId)) { return $loopCache[$gpoId] }

    $mode = $null
    $gpo = Get-GPO -Guid $gpoId -ErrorAction SilentlyContinue

    # loopback is a computer setting, so it does nothing if the computer side is off
    if ($gpo -and $gpo.GpoStatus -ne 'ComputerSettingsDisabled' -and $gpo.GpoStatus -ne 'AllSettingsDisabled') {
        try {
            $val = Get-GPRegistryValue -Guid $gpoId -Key $loopKey -ValueName $loopName -ErrorAction Stop
            if ($val.PolicyState -eq 'Set') {
                switch ($val.Value) {
                    1 { $mode = 'Merge' }
                    2 { $mode = 'Replace' }
                    default { $mode = "Unknown ($($val.Value))" }
                }
            }
        }
        catch {
            # Get-GPRegistryValue throws when the value isn't in the GPO. that's fine, means not set here
        }
    }

    $loopCache[$gpoId] = $mode
    return $mode
}

Write-Host "Checking GPO links on OUs, this can take a minute..." -ForegroundColor Cyan

$results = @()

$ous = Get-ADOrganizationalUnit -Filter * -Properties gPLink, CanonicalName | Where-Object { $_.gPLink }

foreach ($ou in $ous) {
    $inherit = Get-GPInheritance -Target $ou.DistinguishedName
    $links = $inherit.GpoLinks | Where-Object { $_.Enabled }
    if (-not $links) { continue }

    # any users in this OU or below? just need to know if there's at least one
    $users = @(Get-ADUser -Filter * -SearchBase $ou.DistinguishedName -SearchScope Subtree -ResultSetSize 1).Count
    if ($users -gt 0) { continue }

    $computers = @(Get-ADComputer -Filter * -SearchBase $ou.DistinguishedName -SearchScope Subtree).Count
    if ($computers -eq 0) { continue }   # empty OU, skip

    # is loopback set in any GPO that applies to this OU? first one by precedence wins
    $loopMode = $null
    $loopFrom = $null
    foreach ($a in ($inherit.InheritedGpoLinks | Where-Object { $_.Enabled } | Sort-Object Order)) {
        $m = Get-LoopbackMode $a.GpoId
        if ($m) {
            $loopMode = $m
            $loopFrom = $a.DisplayName
            break
        }
    }

    foreach ($link in $links) {
        if (-not (Test-UserSettings $link.GpoId)) { continue }

        if ($loopMode) {
            $status = 'OK'
            $loopText = $loopMode
        }
        else {
            $status = 'PROBLEM'
            $loopText = 'Not set'
        }

        $results += [pscustomobject]@{
            Status       = $status
            GPO          = $link.DisplayName
            LinkedTo     = $ou.CanonicalName
            Computers    = $computers
            Loopback     = $loopText
            LoopbackFrom = $loopFrom
        }
    }
}

if (-not $results) {
    Write-Host "Nothing found. No GPOs with User settings linked to computer-only OUs." -ForegroundColor Green
    return
}

$results | Sort-Object Status -Descending | Format-Table -AutoSize

$bad = @($results | Where-Object { $_.Status -eq 'PROBLEM' })
if ($bad.Count -gt 0) {
    Write-Host "$($bad.Count) link(s) where the User settings never apply." -ForegroundColor Red
    Write-Host "Fix: turn on loopback for those computers, or link the GPO to the OU where the users are." -ForegroundColor Red
}
else {
    Write-Host "All of them have loopback in scope. Still check one client with reg query to be sure." -ForegroundColor Green
}

if (-not (Test-Path C:\Temp)) { New-Item -ItemType Directory -Path C:\Temp | Out-Null }
$results | Export-Csv -Path $csvPath -NoTypeInformation
Write-Host "Saved to $csvPath"
