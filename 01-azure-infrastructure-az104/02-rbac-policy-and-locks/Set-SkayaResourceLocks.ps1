<#
.SYNOPSIS
    Verwaltet Azure Resource Locks und prüft die Tag-Compliance für Ressourcengruppen der SKAYA-IT GmbH.

.DESCRIPTION
    Dieses Skript automatisiert das Setzen, Auditieren und Entfernen von Resource Locks (CanNotDelete / ReadOnly)
    auf Ebene einer Ressourcengruppe und listet Ressourcen mit dem angegebenen Governance-Tag auf.

.PARAMETER ResourceGroupName
    Name der Ziel-Ressourcengruppe (Standard: az104-rg2).

.PARAMETER LockName
    Name des Resource Locks (Standard: rg-lock).

.PARAMETER LockLevel
    Sperrstufe: CanNotDelete oder ReadOnly (Standard: CanNotDelete).

.PARAMETER TagName
    Name des zu prüfenden Governance-Tags (Standard: Cost Center).

.PARAMETER RemoveLocks
    Wenn angegeben, werden alle vorhandenen Locks der Ressourcengruppe entfernt (z. B. vor Cleanup).

.EXAMPLE
    .\Set-SkayaResourceLocks.ps1 -ResourceGroupName "az104-rg2" -LockName "rg-lock" -LockLevel "CanNotDelete"

.EXAMPLE
    .\Set-SkayaResourceLocks.ps1 -ResourceGroupName "az104-rg2" -RemoveLocks
#>

[CmdletBinding(SupportsShouldProcess = $true)]
param (
    [Parameter(Mandatory = $false)]
    [string]$ResourceGroupName = "az104-rg2",

    [Parameter(Mandatory = $false)]
    [string]$LockName = "rg-lock",

    [Parameter(Mandatory = $false)]
    [ValidateSet("CanNotDelete", "ReadOnly")]
    [string]$LockLevel = "CanNotDelete",

    [Parameter(Mandatory = $false)]
    [string]$TagName = "Cost Center",

    [Parameter(Mandatory = $false)]
    [switch]$RemoveLocks
)

$ErrorActionPreference = "Stop"

# Azure-Kontext prüfen (nur falls keine aktive Cloud-Shell-/Terminal-Sitzung besteht)
$azContext = Get-AzContext
if (-not $azContext) {
    Write-Warning "Keine aktive Azure-Sitzung gefunden. Starte Connect-AzAccount..."
    Connect-AzAccount | Out-Null
}

# Existenz der Ressourcengruppe prüfen
$rg = Get-AzResourceGroup -Name $ResourceGroupName -ErrorAction SilentlyContinue
if (-not $rg) {
    Write-Error "Ressourcengruppe '$ResourceGroupName' wurde im aktuellen Abonnement nicht gefunden."
    exit 1
}

if ($RemoveLocks) {
    Write-Host "Entferne alle Resource Locks auf Ressourcengruppe '$ResourceGroupName'..." -ForegroundColor Yellow
    $existingLocks = Get-AzResourceLock -ResourceGroupName $ResourceGroupName
    if ($existingLocks) {
        foreach ($lock in $existingLocks) {
            if ($PSCmdlet.ShouldProcess($lock.Name, "Remove-AzResourceLock")) {
                Remove-AzResourceLock -LockId $lock.LockId -Force | Out-Null
                Write-Host "  [OK] Lock '$($lock.Name)' entfernt." -ForegroundColor Green
            }
        }
    } else {
        Write-Host "  [INFO] Keine Locks auf '$ResourceGroupName' vorhanden." -ForegroundColor Cyan
    }
} else {
    Write-Host "Konfiguriere Resource Lock '$LockName' ($LockLevel) auf '$ResourceGroupName'..." -ForegroundColor Cyan
    $currentLock = Get-AzResourceLock -ResourceGroupName $ResourceGroupName -LockName $LockName -ErrorAction SilentlyContinue

    if ($currentLock) {
        Write-Host "  [INFO] Lock '$LockName' existiert bereits (Level: $($currentLock.Properties.level))." -ForegroundColor Yellow
    } else {
        if ($PSCmdlet.ShouldProcess($ResourceGroupName, "New-AzResourceLock ($LockLevel)")) {
            New-AzResourceLock `
                -LockName $LockName `
                -LockLevel $LockLevel `
                -ResourceGroupName $ResourceGroupName `
                -LockNotes "SKAYA-IT Governance Protection Lock" `
                -Force | Out-Null
            Write-Host "  [OK] Lock '$LockName' ($LockLevel) erfolgreich erstellt." -ForegroundColor Green
        }
    }

    Write-Host "`nAktive Resource Locks auf '$ResourceGroupName':" -ForegroundColor Cyan
    Get-AzResourceLock -ResourceGroupName $ResourceGroupName |
        Select-Object Name, @{Name="Level"; Expression={$_.Properties.level}}, ResourceGroupName |
        Format-Table -AutoSize
}

Write-Host "Tag-Compliance-Audit für Tag '$TagName' in '$ResourceGroupName':" -ForegroundColor Cyan
$taggedResources = Get-AzResource -ResourceGroupName $ResourceGroupName -TagName $TagName
if ($taggedResources) {
    $taggedResources |
        Select-Object Name, ResourceType, @{Name=$TagName; Expression={$_.Tags[$TagName]}} |
        Format-Table -AutoSize
} else {
    Write-Warning "Keine Ressourcen mit dem Tag '$TagName' in '$ResourceGroupName' gefunden."
}