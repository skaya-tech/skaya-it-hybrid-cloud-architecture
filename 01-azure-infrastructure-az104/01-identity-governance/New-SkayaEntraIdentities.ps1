<#
.SYNOPSIS
    Provisioniert Benutzer und Sicherheitsgruppen für die SKAYA-IT GmbH in Microsoft Entra ID.
.DESCRIPTION
    Setzt Lab 01 (Manage Microsoft Entra ID Identities) reproduzierbar per Microsoft Graph SDK um:
    - Importiert Benutzer inkl. Abteilung, Standort und UsageLocation (DE)
    - Erstellt Sicherheitsgruppen für IT-Administration und Helpdesk
    - Weist Mitglieder und Gruppenbesitzer (Owner) nach dem Least-Privilege-Prinzip zu
.NOTES
    Benötigte Graph-Berechtigungen (nur für Setup): User.ReadWrite.All, Group.ReadWrite.All
#>

[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter(Mandatory = $false)]
    [string]$CsvPath = "$PSScriptRoot\skaya-users-import.csv",

    [Parameter(Mandatory = $true)]
    [SecureString]$InitialPassword
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# 1. Verbindung mit minimal erforderlichen Schreibrechten herstellen
Connect-MgGraph -Scopes "User.ReadWrite.All", "Group.ReadWrite.All" -NoWelcome

$plainPassword = [System.Net.NetworkCredential]::new("", $InitialPassword).Password

if (-not (Test-Path -Path $CsvPath)) {
    throw "CSV-Datei nicht gefunden: $CsvPath"
}

$users = Import-Csv -Path $CsvPath

# 2. Benutzerkonten idempotent anlegen
foreach ($u in $users) {
    $existingUser = Get-MgUser -Filter "userPrincipalName eq '$($u.UserPrincipalName)'" -ErrorAction SilentlyContinue

    if ($existingUser) {
        Write-Host "[SKIP] Benutzer existiert bereits: $($u.UserPrincipalName)" -ForegroundColor Yellow
        continue
    }

    $passwordProfile = @{
        Password                      = $plainPassword
        ForceChangePasswordNextSignIn = $true
    }

    if ($PSCmdlet.ShouldProcess($u.UserPrincipalName, "Entra ID Benutzer erstellen")) {
        New-MgUser `
            -DisplayName $u.DisplayName `
            -UserPrincipalName $u.UserPrincipalName `
            -MailNickname $u.MailNickname `
            -Department $u.Department `
            -JobTitle $u.JobTitle `
            -City $u.City `
            -UsageLocation $u.UsageLocation `
            -AccountEnabled ([System.Convert]::ToBoolean($u.AccountEnabled)) `
            -PasswordProfile $passwordProfile | Out-Null

        Write-Host "[OK] Benutzer erstellt: $($u.UserPrincipalName) ($($u.City) / $($u.Department))" -ForegroundColor Green
    }
}

# 3. Sicherheitsgruppen definieren
$securityGroups = @(
    @{
        DisplayName     = "SG-SKAYA-IT-Administrators"
        MailNickname    = "sg-skaya-it-admins"
        Description     = "Administratoren mit Berechtigung für Azure- und M365-Infrastruktur (SKAYA-IT GmbH)"
    },
    @{
        DisplayName     = "SG-SKAYA-Helpdesk"
        MailNickname    = "sg-skaya-helpdesk"
        Description     = "IT-Helpdesk für First-Level-Support, VM-Verwaltung und Support-Tickets"
    }
)

foreach ($grp in $securityGroups) {
    $existingGroup = Get-MgGroup -Filter "displayName eq '$($grp.DisplayName)'" -ErrorAction SilentlyContinue

    if (-not $existingGroup -and $PSCmdlet.ShouldProcess($grp.DisplayName, "Sicherheitsgruppe erstellen")) {
        $existingGroup = New-MgGroup `
            -DisplayName $grp.DisplayName `
            -MailNickname $grp.MailNickname `
            -Description $grp.Description `
            -MailEnabled:$false `
            -SecurityEnabled:$true

        Write-Host "[OK] Gruppe erstellt: $($grp.DisplayName)" -ForegroundColor Green
    }
    else {
        Write-Host "[SKIP] Gruppe existiert bereits: $($grp.DisplayName)" -ForegroundColor Yellow
    }
}

# 4. Rollenbasierte Gruppenzuweisung (Owner & Members)
$adminGroup    = Get-MgGroup -Filter "displayName eq 'SG-SKAYA-IT-Administrators'"
$helpdeskGroup = Get-MgGroup -Filter "displayName eq 'SG-SKAYA-Helpdesk'"

$seniorAdmin   = Get-MgUser -Filter "userPrincipalName eq 'lukas.weber@skaya-it.de'" -ErrorAction SilentlyContinue
$koelnAdmin    = Get-MgUser -Filter "userPrincipalName eq 'maximilian.koch@skaya-it.de'" -ErrorAction SilentlyContinue
$helpdeskUser  = Get-MgUser -Filter "userPrincipalName eq 'hannah.becker@skaya-it.de'" -ErrorAction SilentlyContinue

function Add-MgGroupMemberSafe {
    param([string]$GroupId, [string]$UserId, [string]$Label)
    $members = Get-MgGroupMember -GroupId $GroupId -All
    if ($members.Id -notcontains $UserId) {
        New-MgGroupMember -GroupId $GroupId -DirectoryObjectId $UserId | Out-Null
        Write-Host "[OK] Mitglied hinzugefügt ($Label)" -ForegroundColor Green
    }
}

if ($adminGroup -and $seniorAdmin) {
    $owners = Get-MgGroupOwner -GroupId $adminGroup.Id -All
    if ($owners.Id -notcontains $seniorAdmin.Id) {
        New-MgGroupOwner -GroupId $adminGroup.Id -DirectoryObjectId $seniorAdmin.Id | Out-Null
        Write-Host "[OK] Gruppenbesitzer zugewiesen: lukas.weber@skaya-it.de" -ForegroundColor Green
    }
    Add-MgGroupMemberSafe -GroupId $adminGroup.Id -UserId $seniorAdmin.Id -Label "lukas.weber -> SG-SKAYA-IT-Administrators"
}

if ($adminGroup -and $koelnAdmin) {
    Add-MgGroupMemberSafe -GroupId $adminGroup.Id -UserId $koelnAdmin.Id -Label "maximilian.koch -> SG-SKAYA-IT-Administrators"
}

if ($helpdeskGroup -and $helpdeskUser) {
    Add-MgGroupMemberSafe -GroupId $helpdeskGroup.Id -UserId $helpdeskUser.Id -Label "hannah.becker -> SG-SKAYA-Helpdesk"
}

Write-Host "`nProvisionierung abgeschlossen." -ForegroundColor Cyan