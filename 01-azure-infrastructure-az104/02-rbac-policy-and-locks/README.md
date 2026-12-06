# Modul 02: Azure Governance, RBAC, Azure Policy & Resource Locks

> **Projektkontext:** SKAYA-IT GmbH (Standorte Düsseldorf & Köln)  
> **Zertifizierungsbezug:** Microsoft Azure Administrator (`AZ-104` – Lab 02a & Lab 02b)  
> **Status:** ✅ Abgeschlossen (inkl. Custom RBAC, Azure Policy JSON & PowerShell-Automatisierung)

---

## 1. Problem & Lösung (In 2 Minuten erklärt)

**Das Problem im IT-Alltag:**  
Ohne klare Governance-Regeln erhalten Teams oft zu weitreichende Rechte (z. B. `Owner` statt gezielter Aufgabenrollen), neue Ressourcen werden ohne Kostenstellen-Tags erstellt und produktive Ressourcengruppen können versehentlich gelöscht werden.

**Meine Lösung für die SKAYA-IT GmbH:**
1. **Granulare Zugriffssteuerung (Azure RBAC):** Erstellung einer benutzerdefinierten Rolle (`SKAYA Custom Support Request`), mit der der Helpdesk Support-Tickets eröffnen kann, aber ausdrücklich keine Resource Provider registrieren darf (*Least Privilege*).
2. **Automatisierte Tagging-Compliance (Azure Policy):** Kombination aus präventiver Blockierung (`Deny` bei fehlendem `Cost Center: 000`-Tag) und automatischer Vererbung (`Modify` + Remediation über Managed Identity).
3. **Löschschutz auf Ressourcenebene (Resource Locks):** Einsatz von `CanNotDelete`-Locks auf kritischen Ressourcengruppen, die selbst Löschbefehle von Administratoren zuverlässig verhindern, unterstützt durch ein wiederholbares PowerShell-Skript.

---

## 2. Enthaltene Dateien

| Datei | Zweck | Referenz |
| :--- | :--- | :--- |
| [`custom-helpdesk-rbac.json`](./custom-helpdesk-rbac.json) | Benutzerdefinierte RBAC-Rolle (`SKAYA Custom Support Request`) mit `NotActions` gegen Provider-Registrierung. | AZ-104 Lab 02a |
| [`policy-require-costcenter-tag.json`](./policy-require-costcenter-tag.json) | Azure Policy Definition (`Effect: Deny`) zur Erzwingung des Pflicht-Tags `Cost Center: 000` vor dem Deployment. | AZ-104 Lab 02b |
| [`policy-inherit-costcenter-tag.json`](./policy-inherit-costcenter-tag.json) | Azure Policy Definition (`Effect: Modify`) zur automatischen Vererbung fehlender Tags von der Ressourcengruppe. | AZ-104 Lab 02b |
| [`Set-SkayaResourceLocks.ps1`](./Set-SkayaResourceLocks.ps1) | Idempotentes PowerShell-Skript (`StrictMode`- und `-WhatIf`-fähig) zum Setzen/Entfernen von Locks und für Tag-Audits. | AZ-104 Lab 02b |
| [`screenshots/`](./screenshots/) | 5 bereinigte Nachweise aus dem Azure-Portal (RBAC, Activity Log, Policy `Deny`/`Modify`, Resource Lock). | Lab 02a & Lab 02b |

---

## 3. Architektur- & Governance-Übersicht

| Governance-Ebene | Dienst / Mechanismus | Wirkungszeitpunkt | Anwendungsfall bei SKAYA-IT GmbH |
| :--- | :--- | :--- | :--- |
| **Organisationsstruktur** | Management Groups (`az104-mg1`) | Hierarchie-Ebene | Zentrale Vererbung von RBAC-Rollen und Richtlinien über mehrere Abonnements |
| **Zugriffskontrolle** | Azure RBAC (Custom Role & Gruppen) | Post-Deployment | Granulare Rechtevergabe an `IT Helpdesk` (`SG-SKAYA-Helpdesk`) statt an Einzelbenutzer |
| **Compliance & Kosten** | Azure Policy (`Deny` & `Modify`) | Pre-Deployment & Remediation | Erzwingung und automatische Vererbung des `Cost Center`-Tags (`000`) |
| **Ressourcenschutz** | Resource Locks (`CanNotDelete`, `ReadOnly`) | Post-Deployment | Schutz produktiver Ressourcengruppen (`az104-rg2`) selbst gegen `Owner`-Löschbefehle |

---

## 4. Durchgeführte Praxis-Schritte & Nachweise

### Teil A: Rollenbasierte Zugriffskontrolle & Auditierung (AZ-104 Lab 02a)
* **Custom Role (`custom-helpdesk-rbac.json`):** Benutzerdefinierte Rolle auf Basis von *Support Request Contributor* erstellt und `Microsoft.Support/register/action` über `NotActions` ausgeschlossen.
* **Gruppenzuweisung & Activity Log:** Rolle der Gruppe `IT Helpdesk` zugewiesen und sämtliche Änderungen im **Azure Activity Log** überprüft. Dabei protokolliert das Activity Log sowohl erfolgreiche Änderungen (`Create or update custom role definition: Succeeded`) als auch abgelehnte Berechtigungsanfragen (z. B. `Write Role eligibility schedule request: Failed` in der eingeschränkten Lab-Subscription).

### Teil B: Azure Policy & Resource Locks (AZ-104 Lab 02b)
* **Pre-Deployment `Deny`:** Bereitstellung eines Storage Accounts (`skayastorage123`) ohne `Cost Center`-Tag wurde vorab durch die Richtlinie blockiert (`Validation failed`).
* **Automatische Vererbung (`Modify`):** Nach Umstellung auf die `Modify`-Richtlinie erbte der neue Storage Account (`storageaccountskaya123`) das Tag `Cost Center: 000` automatisch von `az104-rg2`.
* **Löschschutz (`CanNotDelete`):** Ein angelegter Resource Lock verhinderte das Löschen der Ressourcengruppe `az104-rg2` zuverlässig.

| Nachweis | Beschreibung |
| :--- | :--- |
| ![Custom RBAC Assignment](./screenshots/01-custom-rbac-assignment.png) | **01 – Custom Role Zuweisung:** Erfolgreiche Zuweisung der benutzerdefinierten Rolle (`Custom Support Request68041843`) an die Gruppe `IT Helpdesk`. |
| ![Activity Log Audit](./screenshots/02-activity-log-role-audit.png) | **02 – Activity Log Nachweis:** Protokollierung der Custom-Role-Erstellung (`Succeeded`), der System-Zuweisung sowie des abgelehnten PIM-Eligibility-Tests (`Failed` aufgrund von Lab-Beschränkungen). |
| ![Policy Deny Missing Tag](./screenshots/03-policy-deny-missing-tag.png) | **03 – Policy `Deny`-Effekt:** Bereitstellung von `skayastorage123` ohne Pflicht-Tag wird bereits bei der Validierung blockiert (`Please review the field: Tags`). |
| ![Policy Inherit Tag Remediation](./screenshots/04-policy-inherit-tag-remediation.png) | **04 – Policy `Modify` & Vererbung:** `storageaccountskaya123` erhält das Tag `Cost Center: 000` automatisch von der Ressourcengruppe `az104-rg2`. |
| ![Resource Lock Delete Denied](./screenshots/05-resource-lock-delete-denied.png) | **05 – Resource Lock (`CanNotDelete`):** Löschversuch für `az104-rg2` wird trotz Administratorrechten mit `Failed to delete resource group` abgewiesen. |

---

## 5. Deployment-Beispiele (PowerShell & Azure CLI)

```powershell
# 1. Benutzerdefinierte RBAC-Rolle bereitstellen (zuvor <SUBSCRIPTION_ID> in der JSON ersetzen)
New-AzRoleDefinition -InputFile ".\custom-helpdesk-rbac.json"

# 2. Resource Lock per Trockenlauf (-WhatIf) prüfen und anschließend setzen
.\Set-SkayaResourceLocks.ps1 -ResourceGroupName "az104-rg2" -LockName "rg-lock" -LockLevel "CanNotDelete" -WhatIf
.\Set-SkayaResourceLocks.ps1 -ResourceGroupName "az104-rg2" -LockName "rg-lock" -LockLevel "CanNotDelete" -TagName "Cost Center"

# 3. Nach Abschluss der Tests: Locks entfernen und Lab-Ressourcen bereinigen
.\Set-SkayaResourceLocks.ps1 -ResourceGroupName "az104-rg2" -RemoveLocks
Remove-AzResourceGroup -Name "az104-rg2" -Force -AsJob
```

```bash
# Optional: Azure Policy Definitionen über Azure CLI (Policy-Rule & Parameter) registrieren
az policy definition create \
  --name "skaya-require-costcenter-tag" \
  --display-name "SKAYA - Require Cost Center tag and its value on resources" \
  --mode Indexed \
  --rules ./policy-require-costcenter-tag.json
```

---

## 6. Lab- vs. Produktionsumgebung (Transparenz)

* **Namensgebung & Region:** Die Lab-Nachweise stammen aus den Testumgebungen `az104-rg2` (`East US`) und der Gruppe `IT Helpdesk`. In der Zielarchitektur der **SKAYA-IT GmbH** entsprechen diese der Region **`germanywestcentral` (Frankfurt)** und den Gruppen aus Modul 01 (`SG-SKAYA-Helpdesk`, `SG-SKAYA-IT-Administrators`).
* **Datenschutz:** In `custom-helpdesk-rbac.json` wird bewusst der Platzhalter `<SUBSCRIPTION_ID>` verwendet, sodass keine sensiblen Abonnement-IDs im Repository liegen.
* **Managed Identity Rolle (`Modify` Policy):** Im Lab und in `policy-inherit-costcenter-tag.json` wird die integrierte Rolle **Contributor** (`b24988ac-6180-42a0-ab88-20f7382dd24c`) genutzt. Für den strikten *Least-Privilege*-Betrieb in Produktion empfiehlt sich der Wechsel auf die Rolle **Tag Contributor** (`4a9ae827-6dc8-4573-8ac7-8239d42aa03f`).