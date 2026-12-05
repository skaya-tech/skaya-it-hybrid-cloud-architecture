# 01 – Identity Governance & Entra ID Grundlagen (SKAYA-IT GmbH)

Dieses Modul bildet die Identitäts- und Zugriffsbasis für das Modellunternehmen **SKAYA-IT GmbH** (85 Mitarbeitende, Standorte **Düsseldorf** und **Köln**) auf Basis von **AZ-104 (Lab 01 – Manage Microsoft Entra ID Identities)**.

Statt Benutzer und Gruppen dauerhaft manuell im Portal anzulegen, setzt diese Umsetzung auf eine reproduzierbare Trennung zwischen **Provisionierung** (`ReadWrite.All`) und **schreibgeschützter Prüfung** (`Read.All`).

---

## 1. Architekturentscheidungen & Sicherheitsbezug

| Bereich | Umsetzung | Bezug zu Compliance & Betrieb |
| :--- | :--- | :--- |
| **Standardisierte Benutzerattribute** | Pflege von `Department`, `JobTitle`, `City` (`Duesseldorf` / `Koeln`) und `UsageLocation` (`DE`) über `skaya-users-import.csv` | Voraussetzung für dynamische Gruppenregeln, Lizenzierung und sauberes Offboarding |
| **Rollenbasierte Sicherheitsgruppen** | Trennung zwischen `SG-SKAYA-IT-Administrators` und `SG-SKAYA-Helpdesk` inklusive dokumentierter Gruppenbesitzer (*Owner*) | Grundlage für Azure RBAC nach dem *Least-Privilege*-Prinzip (siehe Modul 02) |
| **B2B-Gastzugriffe (External Identities)** | Kennzeichnung externer Dienstleister (`UserType = Guest`) und regelmäßige Bestandsprüfung im Audit-Skript | Datensparsamkeit und Zugriffskontrolle nach **ISO/IEC 27001** und **DSGVO** |
| **Trennung von Schreib- und Leserechten** | Getrennte Skripte für Einrichtung (`New-SkayaEntraIdentities.ps1`) und Nachweisführung (`Get-SkayaEntraAudit.ps1`) | Minimierung von Fehlerrisiken im laufenden Betrieb |

> **Hinweis zur Lizenzierung (Dynamic Groups):** Regeln für dynamische Mitgliedschaften wie `(user.department -eq "IT") and (user.accountEnabled -eq true)` erfordern in Microsoft Entra ID eine **P1- oder P2-Lizenz**. Ohne P1-Lizenz werden die Gruppen als *Assigned* geführt und über das Skript idempotent gepflegt.

---

## 2. Enthaltenen Dateien

- **`skaya-users-import.csv`** – Strukturierte Beispieldaten für Mitarbeitende an den Standorten Düsseldorf und Köln
- **`New-SkayaEntraIdentities.ps1`** – Idempotentes PowerShell-Skript (Microsoft Graph SDK) zum Erstellen von Benutzern, Sicherheitsgruppen und Zuweisungen
- **`Get-SkayaEntraAudit.ps1`** – Schreibgeschütztes Audit-Skript zur Prüfung von Benutzerattributen, Gastkonten und Gruppenbesitzern
- **`screenshots/`** – Nachweise aus der praktischen Umsetzung im Azure-Portal (Benutzeranlage, B2B-Gasteinladung, Sicherheitsgruppe)

---

## 3. Ausführung & Verifizierung

```powershell
# 1. Initialpasswort sicher erfassen und Provisionierung starten
$pw = Read-Host "Initialpasswort eingeben" -AsSecureString
.\New-SkayaEntraIdentities.ps1 -InitialPassword $pw

# 2. Schreibgeschütztes Governance-Audit ausführen
.\Get-SkayaEntraAudit.ps1