# Modul 01: Identity Governance & Entra ID Grundlagen

> **Projektkontext:** SKAYA-IT GmbH (85 Mitarbeitende, Standorte Düsseldorf & Köln)  
> **Zertifizierungsbezug:** Microsoft Azure Administrator (`AZ-104` – Lab 01: Manage Microsoft Entra ID Identities)  
> **Status:** ✅ Abgeschlossen (inkl. PowerShell-Automatisierung & Audit-Skript)

---

## 1. Problem & Lösung (In 2 Minuten erklärt)

**Das Problem im IT-Alltag:**  
Wenn Benutzerkonten, Abteilungen und Sicherheitsgruppen immer manuell im Portal gepflegt werden, fehlen oft wichtige Angaben (wie Standort oder Abteilung). Außerdem bleiben externe Gastkonten häufig unkontrolliert aktiv oder Gruppen haben keinen verantwortlichen Besitzer (*Owner*).

**Meine Lösung für die SKAYA-IT GmbH:**
1. **Saubere Datenbasis (`CSV`):** Einheitliche Benutzerattribute (`Department`, `JobTitle`, `City`, `UsageLocation`) als Grundlage für Lizenzierung, dynamische Gruppen und geordnetes Offboarding.
2. **Klare Trennung von Schreib- und Leserechten:** Ein Skript übernimmt die Einrichtung (`ReadWrite.All`), ein zweites führt rein lesende Compliance-Prüfungen durch (`Read.All` nach dem *Least-Privilege*-Prinzip).
3. **Rollenbasierte Gruppen & B2B-Kontrolle:** Klare Trennung zwischen `SG-SKAYA-IT-Administrators` und `SG-SKAYA-Helpdesk` (beide mit dokumentiertem *Owner*) sowie regelmäßige Prüfung externer Gastkonten (`#EXT#`) nach **DSGVO** und **ISO/IEC 27001**.

> **Hinweis zur Lizenzierung (Dynamic Groups):** Regeln wie `(user.department -eq "IT") and (user.accountEnabled -eq true)` erfordern in Microsoft Entra ID eine **P1- oder P2-Lizenz**. Ohne P1-Lizenz werden die Gruppen als *Assigned* geführt und über das Skript wiederholbar (*idempotent*) gepflegt.

---

## 2. Enthaltene Dateien

| Datei | Zweck | Berechtigungen / Referenz |
| :--- | :--- | :--- |
| [`skaya-users-import.csv`](./skaya-users-import.csv) | Strukturierte Beispieldaten für Mitarbeitende an den Standorten Düsseldorf (`Duesseldorf`) und Köln (`Koeln`). | Datenbasis für Provisionierung |
| [`New-SkayaEntraIdentities.ps1`](./New-SkayaEntraIdentities.ps1) | Idempotentes PowerShell-Skript (Microsoft Graph SDK v2) zum Anlegen von Benutzern, Sicherheitsgruppen, Mitgliedern und Gruppenbesitzern inkl. `-WhatIf`-Unterstützung. | `User.ReadWrite.All`, `Group.ReadWrite.All` |
| [`Get-SkayaEntraAudit.ps1`](./Get-SkayaEntraAudit.ps1) | Schreibgeschütztes Audit-Skript zur Prüfung fehlender Attribute, externer Gastkonten (`#EXT#`) und Gruppenbesitzer inkl. CSV-Export. | `User.Read.All`, `Group.Read.All` |
| [`screenshots/`](./screenshots/) | Bereinigte Nachweise aus dem Microsoft Entra / Azure-Portal. | AZ-104 Lab 01 |

---

## 3. Durchgeführte Praxis-Schritte & Nachweise

* **Benutzeranlage & B2B-Gasteinladung:** Internen Benutzer (`az104-user1`) mit vollständigen Attributen angelegt sowie externen B2B-Gast (`SKaya`) eingeladen und verifiziert.
* **Sicherheitsgruppe & Rollenzuweisung:** Sicherheitsgruppe (`IT Lab Administrators`) erstellt, Mitglieder zugeordnet und Berechtigungsstruktur für die weitere RBAC-Nutzung (Modul 02) vorbereitet.

| Nachweis | Beschreibung |
| :--- | :--- |
| ![Entra Users und B2B Gast](./screenshots/01-entra-users-and-guest.png) | **01 – Benutzer & B2B-Gastkonto:** Erfolgreiche Anlage von `az104-user1` sowie Einladung des externen Gastkontos (persönlicher E-Mail-Präfix aus Datenschutzgründen unkenntlich gemacht). |
| ![Entra Security Group](./screenshots/02-entra-security-group.png) | **02 – Sicherheitsgruppe:** Angelegte Sicherheitsgruppe `IT Lab Administrators` als Basis für rollenbasierte Zugriffssteuerung (RBAC). |

---

## 4. Ausführung & Verifizierung (PowerShell / Graph SDK)

```powershell
# 1. Initialpasswort sicher abfragen (niemals im Klartext im Skript speichern)
$pw = Read-Host "Initialpasswort eingeben" -AsSecureString

# 2. Optionaler Trockenlauf (-WhatIf) vor der eigentlichen Erstellung
.\New-SkayaEntraIdentities.ps1 -InitialPassword $pw -WhatIf

# 3. Benutzer, Sicherheitsgruppen und Owner idempotent bereitstellen
.\New-SkayaEntraIdentities.ps1 -InitialPassword $pw

# 4. Schreibgeschütztes Governance-Audit ausführen & CSV-Bericht erzeugen
.\Get-SkayaEntraAudit.ps1
```

---

## 5. Lab- vs. Produktionsumgebung (Transparenz)

* **Namensgebung:** In der Microsoft-Lab-Umgebung wurden vorgegebene Testnamen (`First AAD`, `az104-user1`, `IT Lab Administrators`) verwendet. Die PowerShell-Skripte und die CSV-Datei übertragen das gleiche Konzept auf die produktive Namenskonvention der **SKAYA-IT GmbH** (`@skaya-it.de`, `SG-SKAYA-IT-Administrators`, `SG-SKAYA-Helpdesk`).
* **Datenschutz & Sicherheit:** Im Screenshot `01-entra-users-and-guest.png` wurden persönliche E-Mail-Bestandteile maskiert. Passwörter werden ausschließlich über `SecureString` abgefragt und die Graph-Sitzung am Skriptende automatisch getrennt (`Disconnect-MgGraph`).