<#
.SYNOPSIS
    Schreibgeschütztes Governance- und Compliance-Audit für Microsoft Entra ID (SKAYA-IT GmbH).
.DESCRIPTION
    Prüft ohne Schreibrechte (Least Privilege):
    1. Vollständigkeit von Abteilung, Standort und UsageLocation bei internen Benutzern
    2. Bestand und Status externer B2B-Gastkonten (#EXT#) nach DSGVO / ISO 27001
    3. Mitglieder- und Besitzerstruktur der sicherheitsrelevanten Gruppen
.NOTES
    Benötigte Graph-Berechtigungen: User.Read.All, Group.Read.All
    Kompatibel mit Microsoft Graph PowerShell SDK v2 und Set-StrictMode -Version Latest.
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $false)]
    [string]$ReportOutputPath = "$PSScriptRoot\entra-governance-audit.csv"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

Connect-MgGraph -Scopes "User.Read.All", "Group.Read.All" -NoWelcome

try {
    Write-Host "=== SKAYA-IT GmbH | Entra ID Identity Governance Audit ===" -ForegroundColor Cyan

    # 1. Benutzerattribute prüfen
    $allUsers = @(Get-MgUser -All -Property Id, DisplayName, UserPrincipalName, UserType, Department, JobTitle, City, UsageLocation, AccountEnabled)
    $memberUsers = @($allUsers | Where-Object { $_.UserType -eq "Member" })

    $incompleteUsers = @($memberUsers | Where-Object {
        [string]::IsNullOrWhiteSpace($_.Department) -or
        [string]::IsNullOrWhiteSpace($_.City) -or
        [string]::IsNullOrWhiteSpace($_.UsageLocation)
    })

    Write-Host "`n[1] Interne Benutzer gesamt: $($memberUsers.Count)"
    Write-Host "    Benutzer mit unvollständigen Governance-Attributen: $($incompleteUsers.Count)" -ForegroundColor $(if ($incompleteUsers.Count -gt 0) { "Yellow" } else { "Green" })

    if ($incompleteUsers.Count -gt 0) {
        $incompleteUsers | Select-Object DisplayName, UserPrincipalName, Department, City, UsageLocation | Format-Table -AutoSize
    }

    # 2. Externe B2B-Gastkonten prüfen
    $guestUsers = @($allUsers | Where-Object { $_.UserType -eq "Guest" })
    Write-Host "`n[2] Externe B2B-Gastkonten (#EXT#): $($guestUsers.Count)" -ForegroundColor Cyan

    if ($guestUsers.Count -gt 0) {
        $guestUsers | Select-Object DisplayName, UserPrincipalName, AccountEnabled, Department | Format-Table -AutoSize
    }

    # 3. Sicherheitsgruppen & Owner-Compliance prüfen
    Write-Host "[3] Sicherheitsgruppen & Berechtigungsstruktur:" -ForegroundColor Cyan
    $targetGroups = @("SG-SKAYA-IT-Administrators", "SG-SKAYA-Helpdesk")

    $auditRows = @(foreach ($groupName in $targetGroups) {
        $grp = Get-MgGroup -Filter "displayName eq '$groupName'" -ErrorAction SilentlyContinue
        if ($grp) {
            $members = @(Get-MgGroupMember -GroupId $grp.Id -All)
            $owners  = @(Get-MgGroupOwner -GroupId $grp.Id -All)

            [PSCustomObject]@{
                GroupName   = $grp.DisplayName
                MemberCount = $members.Count
                OwnerCount  = $owners.Count
                HasOwner    = ($owners.Count -gt 0)
                CheckedAt   = (Get-Date -Format "yyyy-MM-dd HH:mm:ss")
            }
        }
        else {
            Write-Host "[WARN] Zielgruppe nicht gefunden: $groupName" -ForegroundColor Yellow
        }
    })

    if ($auditRows.Count -gt 0) {
        $auditRows | Format-Table -AutoSize
        $auditRows | Export-Csv -Path $ReportOutputPath -NoTypeInformation -Encoding UTF8
        Write-Host "[OK] Audit-Bericht gespeichert unter: $ReportOutputPath" -ForegroundColor Green
    }
    else {
        Write-Host "[INFO] Keine Zielgruppen für den Export gefunden." -ForegroundColor Yellow
    }
}
finally {
    Disconnect-MgGraph | Out-Null
}