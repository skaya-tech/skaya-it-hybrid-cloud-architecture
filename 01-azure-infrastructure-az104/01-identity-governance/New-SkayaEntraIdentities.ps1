<#
.SYNOPSIS
    Provisioniert Benutzer und Sicherheitsgruppen für die SKAYA-IT GmbH in Microsoft Entra ID.
.DESCRIPTION
    Setzt AZ-104 Lab 01 (Manage Microsoft Entra ID Identities) reproduzierbar per Microsoft Graph SDK um:
    - Importiert Benutzer inkl. Abteilung, Standort und UsageLocation (DE)
    - Erstellt Sicherheitsgruppen für IT-Administration und Helpdesk
    - Weist Mitglieder und Gruppenbesitzer (Owner) nach dem Least-Privilege-Prinzip zu
.NOTES
    Benötigte Graph-Berechtigungen (nur für Setup): User.ReadWrite.All, Group.ReadWrite.All
    Kompatibel mit Microsoft Graph PowerShell SDK v2 und Set-StrictMode -Version Latest.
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

if (-not (Test-Path -Path $CsvPath)) {
    throw "CSV-Datei nicht gefunden: $CsvPath"
}

function Add-MgGroupMemberSafe {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param(
        [Parameter(Mandatory = $true)][string]$GroupId,
        [Parameter(Mandatory = $true)][string]$UserId,
        [Parameter(Mandatory = $true)][string]$Label
    )

    $members = @(Get-MgGroupMember -GroupId $GroupId -All)
    $alreadyMember = @($members | Where-Object { $_.Id -eq $UserId }).Count -gt 0

    if ($alreadyMember) {
        Write-Host "[SKIP] Bereits Mitglied ($Label)" -ForegroundColor Yellow
        return
    }

    if ($PSCmdlet.ShouldProcess($Label, "Gruppenmitglied hinzufügen")) {
        $refBody = @{
            "@odata.id" = "https://graph.microsoft.com/v1.0/directoryObjects/$UserId"
        }
        New-MgGroupMemberByRef -GroupId $GroupId -BodyParameter $refBody | Out-Null
        Write-Host "[OK] Mitglied hinzugefügt ($Label)" -ForegroundColor Green
    }
}

function Add-MgGroupOwnerSafe {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param(
        [Parameter(Mandatory = $true)][string]$GroupId,
        [Parameter(Mandatory = $true)][string]$UserId,
        [Parameter(Mandatory = $true)][string]$Label
    )

    $owners = @(Get-MgGroupOwner -GroupId $GroupId -All)
    $alreadyOwner = @($owners | Where-Object { $_.Id -eq $UserId }).Count -gt 0

    if ($alreadyOwner) {
        Write-Host "[SKIP] Bereits Gruppenbesitzer ($Label)" -ForegroundColor Yellow
        return
    }

    if ($PSCmdlet.ShouldProcess($Label, "Gruppenbesitzer zuweisen")) {
        $refBody = @{
            "@odata.id" = "https://graph.microsoft.com/v1.0/directoryObjects/$UserId"
        }
        New-MgGroupOwnerByRef -GroupId $GroupId -BodyParameter $refBody | Out-Null
        Write-Host "[OK] Gruppenbesitzer zugewiesen ($Label)" -ForegroundColor Green
    }
}

$plainPassword = [System.Net.NetworkCredential]::new("", $InitialPassword).Password

# 1. Verbindung mit minimal erforderlichen Schreibrechten herstellen
Connect-MgGraph -Scopes "User.ReadWrite.All", "Group.ReadWrite.All" -NoWelcome

try {
    $users = @(Import-Csv -Path $CsvPath)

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

    # 3. Sicherheitsgruppen definieren und idempotent anlegen
    $securityGroups = @(
        @{
            DisplayName  = "SG-SKAYA-IT-Administrators"
            MailNickname = "sg-skaya-it-admins"
            Description  = "Administratoren mit Berechtigung für Azure- und M365-Infrastruktur (SKAYA-IT GmbH)"
        },
        @{
            DisplayName  = "SG-SKAYA-Helpdesk"
            MailNickname = "sg-skaya-helpdesk"
            Description  = "IT-Helpdesk für First-Level-Support, VM-Verwaltung und Support-Tickets"
        }
    )

    foreach ($grp in $securityGroups) {
        $existingGroup = Get-MgGroup -Filter "displayName eq '$($grp.DisplayName)'" -ErrorAction SilentlyContinue

        if ($existingGroup) {
            Write-Host "[SKIP] Gruppe existiert bereits: $($grp.DisplayName)" -ForegroundColor Yellow
            continue
        }

        if ($PSCmdlet.ShouldProcess($grp.DisplayName, "Sicherheitsgruppe erstellen")) {
            New-MgGroup `
                -DisplayName $grp.DisplayName `
                -MailNickname $grp.MailNickname `
                -Description $grp.Description `
                -MailEnabled:$false `
                -SecurityEnabled:$true | Out-Null

            Write-Host "[OK] Gruppe erstellt: $($grp.DisplayName)" -ForegroundColor Green
        }
    }

    # 4. Rollenbasierte Gruppenzuweisung (dokumentierte Owner & Members für beide Gruppen)
    $adminGroup    = Get-MgGroup -Filter "displayName eq 'SG-SKAYA-IT-Administrators'" -ErrorAction SilentlyContinue
    $helpdeskGroup = Get-MgGroup -Filter "displayName eq 'SG-SKAYA-Helpdesk'" -ErrorAction SilentlyContinue

    $seniorAdmin  = Get-MgUser -Filter "userPrincipalName eq 'lukas.weber@skaya-it.de'" -ErrorAction SilentlyContinue
    $koelnAdmin   = Get-MgUser -Filter "userPrincipalName eq 'maximilian.koch@skaya-it.de'" -ErrorAction SilentlyContinue
    $helpdeskUser = Get-MgUser -Filter "userPrincipalName eq 'hannah.becker@skaya-it.de'" -ErrorAction SilentlyContinue

    if ($adminGroup -and $seniorAdmin) {
        Add-MgGroupOwnerSafe  -GroupId $adminGroup.Id -UserId $seniorAdmin.Id -Label "lukas.weber -> Owner SG-SKAYA-IT-Administrators"
        Add-MgGroupMemberSafe -GroupId $adminGroup.Id -UserId $seniorAdmin.Id -Label "lukas.weber -> SG-SKAYA-IT-Administrators"
    }

    if ($adminGroup -and $koelnAdmin) {
        Add-MgGroupMemberSafe -GroupId $adminGroup.Id -UserId $koelnAdmin.Id -Label "maximilian.koch -> SG-SKAYA-IT-Administrators"
    }

    if ($helpdeskGroup -and $koelnAdmin) {
        Add-MgGroupOwnerSafe -GroupId $helpdeskGroup.Id -UserId $koelnAdmin.Id -Label "maximilian.koch -> Owner SG-SKAYA-Helpdesk"
    }

    if ($helpdeskGroup -and $helpdeskUser) {
        Add-MgGroupMemberSafe -GroupId $helpdeskGroup.Id -UserId $helpdeskUser.Id -Label "hannah.becker -> SG-SKAYA-Helpdesk"
    }

    Write-Host "`nProvisionierung abgeschlossen." -ForegroundColor Cyan
}
finally {
    $plainPassword = $null
    Disconnect-MgGraph | Out-Null
}