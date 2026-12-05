# Modul 02: Azure Governance, RBAC, Azure Policy & Resource Locks

Dieses Modul dokumentiert die Implementierung der Cloud-Governance-Architektur für die **SKAYA-IT GmbH** auf Basis der Microsoft-AZ-104-Referenzszenarien (**Lab 02a** & **Lab 02b**). Ziel ist die Durchsetzung des *Least-Privilege*-Prinzips, automatisierter Tagging-Compliance sowie des Schutzes kritischer Produktionsressourcen vor versehentlichem Löschen.

---

## 1. Architektur- & Governance-Übersicht

Die Governance-Strategie kombiniert präventive (**Pre-Deployment**) und reaktive/operative (**Post-Deployment**) Sicherheitsmechanismen:

| Governance-Ebene | Dienst / Mechanismus | Wirkungszeitpunkt | Anwendungsfall bei SKAYA-IT GmbH |
| :--- | :--- | :--- | :--- |
| **Organisationsstruktur** | Management Groups (`az104-mg1`) | Hierarchie-Ebene | Zentrale Vererbung von RBAC-Rollen und Richtlinien über mehrere Abonnements |
| **Zugriffskontrolle** | Azure RBAC & PIM (*Eligible*) | Post-Deployment | Granulare Rechtevergabe an die Gruppe `IT Helpdesk` statt an Einzelbenutzer |
| **Compliance & Kosten** | Azure Policy (`Deny` & `Modify`) | Pre-Deployment & Remediation | Erzwingung und automatische Vererbung des `Cost Center`-Tags (`000`) |
| **Ressourcenschutz** | Resource Locks (`CanNotDelete`, `ReadOnly`) | Post-Deployment | Schutz produktiver Ressourcengruppen (`az104-rg2`) selbst gegen `Owner`-Löschbefehle |

---

## 2. Verzeichnisstruktur

```text
02-rbac-policy-and-locks/
├── README.md                              # Technische Dokumentation & Verifizierungsmatrix
├── custom-helpdesk-rbac.json              # Benutzerdefinierte RBAC-Rolle (Custom Support Request)
├── policy-require-costcenter-tag.json     # Azure Policy Definition (Effect: Deny)
├── policy-inherit-costcenter-tag.json     # Azure Policy Definition (Effect: Modify + Remediation)
├── Set-SkayaResourceLocks.ps1             # PowerShell-Automatisierung für Locks & Tag-Audits
└── screenshots/                           # Verifizierungsnachweise aus dem Azure-Portal
    ├── 01-custom-rbac-assignment.png
    ├── 02-activity-log-role-audit.png
    ├── 03-policy-deny-missing-tag.png
    ├── 04-policy-inherit-tag-remediation.png
    └── 05-resource-lock-delete-denied.png
```

---

## 3. Implementierung & RBAC-/Policy-Matrix

### 3.1 Rollenbasierte Zugriffskontrolle (Lab 02a)

* **Built-in Rolle (PIM / Just-in-Time):** Die Gruppe `IT Helpdesk` erhält die Rolle **Virtual Machine Contributor** als zeitlich begrenzte, berechtigte Zuweisung (*Eligible time-bound*). Dies folgt dem *Zero-Standing-Privilege*-Ansatz.
* **Benutzerdefinierte Rolle (`custom-helpdesk-rbac.json`):** Basierend auf *Support Request Contributor* wurde die Rolle **SKAYA Custom Support Request** erstellt. Über `NotActions` wird `Microsoft.Support/register/action` explizit ausgeschlossen, sodass Support-Mitarbeiter Tickets eröffnen, aber keine neuen Resource Provider registrieren können.
* **Auditierung:** Alle Rollenänderungen und -zuweisungen werden über das **Azure Activity Log** protokolliert (`Create or update custom role definition`, `Create role assignment`) und zusätzlich per PowerShell (`Get-AzRoleAssignment`, `Get-AzRoleDefinition -Custom`) verifiziert.

### 3.2 Azure Policy & Tagging-Governance (Lab 02b)

1. **Tagging-Basis:** Die Ressourcengruppe `az104-rg2` erhält das Metadaten-Tag `Cost Center: 000`.
2. **Präventive Erzwingung (`Deny`):** Mit `policy-require-costcenter-tag.json` wird die Bereitstellung neuer Ressourcen (z. B. Storage Accounts) ohne das Pflicht-Tag bereits vor dem Deployment blockiert (`Validation failed` / `RequestDisallowedByPolicy`).
3. **Automatische Vererbung & Remediation (`Modify`):** Mit `policy-inherit-costcenter-tag.json` und einer **System-Assigned Managed Identity** erben neue und bestehende Ressourcen das fehlende `Cost Center`-Tag automatisch von der übergeordneten Ressourcengruppe.

### 3.3 Resource Locks & Schutzebenen

* **`CanNotDelete` (`rg-lock`):** Auf `az104-rg2` angewendet. Verhindert das Löschen der Ressourcengruppe und ihrer untergeordneten Ressourcen unabhängig von RBAC-Berechtigungen.
* **`ReadOnly` (Zusatztest):** Auf dem Storage Account validiert. Blockiert sämtliche Schreib- und `POST`-Operationen (z. B. Erstellen neuer Blob-Container oder Auslesen von Access Keys).

---

## 4. Verifizierung & Nachweise

| # | Nachweis-Screenshot | Geprüfte Funktion | Erwartetes & bestätigtes Ergebnis |
| :-: | :--- | :--- | :--- |
| 01 | `screenshots/01-custom-rbac-assignment.png` | Custom Role & IAM Assignment | `IT Helpdesk` besitzt aktive Zuweisung für Custom Role sowie *Eligible* `Virtual Machine Contributor` |
| 02 | `screenshots/02-activity-log-role-audit.png` | Activity Log Audit | `Create or update custom role definition` und `Create role assignment` mit Status `Succeeded` |
| 03 | `screenshots/03-policy-deny-missing-tag.png` | Policy `Deny`-Effekt | Deployment eines ungetaggten Storage Accounts schlägt bei der Tag-Validierung fehl (`Please review the field: Tags`) |
| 04 | `screenshots/04-policy-inherit-tag-remediation.png` | Policy `Modify` & Vererbung | Neuer Storage Account erhält automatisch das Tag `Cost Center: 000` von `az104-rg2` |
| 05 | `screenshots/05-resource-lock-delete-denied.png` | Resource Lock (`Delete`) | Löschversuch von `az104-rg2` wird mit `Failed to delete resource group` blockiert |

---

## 5. Deployment-Beispiele (PowerShell)

```powershell
# 1. Benutzerdefinierte RBAC-Rolle aus JSON bereitstellen
New-AzRoleDefinition -InputFile ".\custom-helpdesk-rbac.json"

# 2. Resource Lock setzen und Tag-Compliance prüfen
.\Set-SkayaResourceLocks.ps1 -ResourceGroupName "az104-rg2" -LockName "rg-lock" -LockLevel "CanNotDelete" -TagName "Cost Center"

# 3. Nach Abschluss der Tests: Locks entfernen und Lab-Ressourcen bereinigen
.\Set-SkayaResourceLocks.ps1 -ResourceGroupName "az104-rg2" -RemoveLocks
Remove-AzResourceGroup -Name "az104-rg2" -Force -AsJob
```