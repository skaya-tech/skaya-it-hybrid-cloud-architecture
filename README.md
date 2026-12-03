# SKAYA-IT GmbH – Hybrid Cloud & Modern Workplace (Referenzprojekt)

![Azure AZ-104](https://img.shields.io/badge/Azure-AZ--104-0078D4?style=flat-square&logo=microsoftazure)
![Microsoft 365 MS-102](https://img.shields.io/badge/Microsoft%20365-MS--102-D83B01?style=flat-square&logo=microsoft)
![Intune MD-102](https://img.shields.io/badge/Intune-MD--102-00A4EF?style=flat-square&logo=microsoft)
![Automation](https://img.shields.io/badge/Automation-Bicep%20%7C%20PowerShell%20%7C%20KQL-2EA44F?style=flat-square)
![Compliance](https://img.shields.io/badge/Fokus-DSGVO%20%7C%20GoBD%20%7C%20Zero--Trust-5C2D91?style=flat-square)

> **Capstone- und Praxisprojekt** im Rahmen des Programms *Kiron „Skill IT Up“ (IT Operations & AI Support Specialist)*  
> **Erstellt von:** S. Kaya (`@skaya-tech`) · **Rolle im Projekt:** Cloud- & M365-Infrastrukturarchitekt

---

## 1. Über das Projekt und das Modellunternehmen

Die **SKAYA-IT GmbH** ist ein **fiktives Modellunternehmen**. Ich habe dieses Szenario selbst entworfen, um die Inhalte aus **AZ-104 (Azure)**, **MS-102 (Microsoft 365)** und **MD-102 (Intune / Endpoint Management)** zusammenhängend in der Praxis umzusetzen – anstatt nur einzelne, getrennte Laborübungen zu machen.

Das Modellunternehmen ist ein mittelständisches IT-Systemhaus mit **85 Mitarbeitenden** an zwei Standorten in Nordrhein-Westfalen:

| Standort | Mitarbeitende | Teams / Abteilungen | Aufgaben & Technik |
| :--- | :---: | :--- | :--- |
| **Düsseldorf (Hauptsitz)** | 55 | Geschäftsführung, Cloud & IT-Betrieb, IT-Sicherheit, Finanzen & Personal | Lokales Active Directory (`skaya-it.local` / `DUS-DC01`), Azure Hub-Netzwerk (`10.10.0.0/16`), zentrale Dienste & GoBD-Archiv |
| **Köln (Niederlassung)** | 30 | Vertrieb, 1st-/2nd-Level Helpdesk, Außendienst / Beratung | Azure Spoke-Netzwerk (`10.20.0.0/16`), Windows-11-Laptops, mobile iOS-/iPadOS-Geräte (Firma & BYOD) |

**Ziel des Projekts:** Aufbau einer sicheren und gut dokumentierten Hybrid-Cloud-Umgebung für die Domain **`skaya-it.de`** in der Azure-Region **`germanywestcentral` (Frankfurt)**. Wichtige Anforderungen dabei sind **Zero-Trust**, **DSGVO**, **GoBD** und die Orientierung am **BSI IT-Grundschutz**.

---

## 2. Welche Probleme löst dieses Projekt?

In diesem Projekt geht es nicht um reines Klicken im Portal, sondern um praktische Lösungen für sechs typische Probleme im IT-Alltag:

| Nr. | Typisches Problem im IT-Alltag | Meine Lösung im Projekt (SKAYA-IT GmbH) | Bereich |
| :---: | :--- | :--- | :---: |
| **1** | **Einzelne Systeme ohne Zusammenhang:** Netzwerk, Benutzerkonten und Endgeräte werden oft getrennt geplant und passen später schlecht zusammen. | Azure-Infrastruktur, Hybrid-Identitäten, M365-Sicherheit und Intune-Geräteverwaltung arbeiten in einem gemeinsamen Konzept zusammen. | `AZ-104` · `MS-102` · `MD-102` |
| **2** | **Fehler durch manuelle Klicks im Portal:** Wer Ressourcen und Benutzer immer per Hand anlegt, macht leichter Fehler und verliert viel Zeit. | Ich verwende wiederverwendbare Vorlagen (**Azure Bicep**, **ARM JSON**) sowie **PowerShell**- und **Azure-CLI**-Skripte. | `AZ-104` · `MS-102` |
| **3** | **Zu viele dauerhafte Admin-Rechte:** Viele ständige Global Admins und unklare Gastzugänge sind ein großes Sicherheitsrisiko. | Strenge Rechtevergabe (*Least Privilege*) mit Custom RBAC (`NotActions`), B2B-Gästen, Conditional Access MFA und **PIM** (Admin-, Selbst- und Team-Freigabe). | `AZ-104` · `MS-102` |
| **4** | **Sync-Fehler und veraltete GPOs:** Fehlerhafte AD-Daten stören den Cloud-Sync, und unverwaltete Geräte gefährden Firmendaten. | Prüfung mit **IdFix**, **Entra Connect Sync**, **Group Policy Analytics** (GPO zu Intune), **Compliance + Conditional Access**, **BitLocker** und **Windows Autopilot**. | `MS-102` · `MD-102` |
| **5** | **Unklare Kosten und Compliance-Risiken:** Ohne feste Tags fehlen Kostenstellen; ohne Löschschutz können wichtige Daten verloren gehen. | Pflicht-Tags (`Kostenstelle`, `Standort`) per **Azure Policy** inkl. automatischer Korrektur, **Resource Locks**, **180-Tage WORM-Speicher** (GoBD), Backup/DR und **KQL-Alarme**. | `AZ-104` |
| **6** | **Wissen hängt an einzelnen Personen:** Wenn Anleitungen fehlen, dauert die Einarbeitung neuer Kolleg:innen lange und Störungen sind schwer zu lösen. | Klare `README.md`-Dateien in jedem Modul, reine Prüfskripte (`Audit-*.ps1`) und einfache deutsche **Runbooks** für den Support. | `ITIL` · `Betrieb` |

---

## 3. Architektur im Überblick

Das Diagramm zeigt, wie das lokale Netzwerk, Azure, Microsoft 365 und Intune miteinander verbunden sind:

```mermaid
flowchart TB
    subgraph OnPrem["Lokale Umgebung (Düsseldorf HQ · Köln)"]
        AD["Windows Server AD DS<br/>skaya-it.local · DUS-DC01<br/>GPOs & lokales DNS"]
        IDFIX["Microsoft IdFix<br/>Prüfung von UPN & Attributen"]
        SYNC["Microsoft Entra Connect Sync<br/>PHS / PTA & Password Writeback"]
        AD --> IDFIX --> SYNC
    end

    subgraph LayerMS102["Ebene 2: Hybrid Identity, M365 & Sicherheit (MS-102)"]
        ENTRA["Microsoft Entra ID<br/>Tenant: skaya-it.de<br/>Benutzer, B2B-Gäste & Gruppen"]
        CA_PIM["Zugriffsschutz (Zero-Trust)<br/>Conditional Access MFA · Smart Lockout<br/>PIM (Global / Helpdesk / Intune)"]
        DEF["Defender XDR & Purview<br/>Safe Links · Safe Attachments<br/>eDiscovery-Alarme · Phishing-Test"]
        MAIL["Exchange Online & DNS<br/>TXT · MX · SPF · Autodiscover<br/>Message Trace & NDR-Prüfung"]
        ENTRA --- CA_PIM
        ENTRA --> DEF
        ENTRA --> MAIL
    end

    subgraph LayerAZ104["Ebene 1: Azure-Infrastruktur · germanywestcentral (AZ-104)"]
        GOV["Governance & Kostenkontrolle<br/>Management Groups · Custom RBAC<br/>Azure Policy Kostenstelle · Locks"]
        subgraph NET["Hub-and-Spoke-Netzwerk"]
            HUB["VNet Düsseldorf HQ<br/>10.10.0.0/16 · Core & DMZ/UDR<br/>ASG / NSG · Private DNS"]
            SPOKE["VNet Köln Niederlassung<br/>10.20.0.0/16 · Filiale & Apps"]
            HUB <-->|"VNet Peering"| SPOKE
        end
        WORKLOAD["Server, Apps & Lastverteilung<br/>Bicep IaC · Load Balancer L4 · App Gateway L7<br/>VMSS Autoscale · Web App Slots · Container Apps"]
        DATA["Datenschutz, Backup & Monitoring<br/>180 Tage GoBD WORM Blob · Service Endpoints<br/>Azure Backup & Site Recovery · Monitor KQL"]
        GOV --> NET
        NET --> WORKLOAD
        WORKLOAD --> DATA
    end

    subgraph LayerMD102["Ebene 3: Endgeräte & Modern Workplace (MD-102)"]
        INTUNE["Microsoft Intune (MDM & MAM)<br/>Auto-Enrollment · GPO Analytics<br/>Gerätelimits & Plattformregeln"]
        WIN["Firmen-Geräte (Windows 11)<br/>Entra Join / Hybrid Join · Autopilot<br/>BitLocker · Defender Tamper Protection"]
        MOB["Private Geräte / BYOD (iOS & iPadOS)<br/>Entra Registered · Outlook App Protection<br/>Kein Copy/Paste & kein iCloud-Backup"]
        COMP["Compliance-Richtlinie<br/>OS-Version & Antivirus-Prüfung"]
        INTUNE --> WIN
        INTUNE --> MOB
        WIN --> COMP
    end

    SYNC ==> ENTRA
    ENTRA ==> GOV
    ENTRA ==> INTUNE
    COMP -.->|"Nur sichere Geräte erhalten Zugriff"| CA_PIM
```

---

## 4. Ordnerstruktur und aktueller Stand

Die Ordner sind nach technischen Ebenen sortiert (`Azure` → `M365 & Identität` → `Endgeräte` → `Dokumentation`). Die Umsetzung erfolgt schrittweise in drei Sprints:

| Ordner | Zertifizierung | Inhalte | Status |
| :--- | :---: | :--- | :---: |
| [`01-azure-infrastructure-az104/`](./01-azure-infrastructure-az104/) | **AZ-104** | **01** Entra-Grundlagen (`✅`) · **02** Custom RBAC, Policy & Locks (`🔄`) · **03** Bicep & Compute · **04** Netzwerk, Peering & LB/AppGW · **05** WORM-Speicher, Backup/DR & KQL | 🔄 In Arbeit (Sprint 1) |
| [`02-hybrid-identity-and-m365-ms102/`](./02-hybrid-identity-and-m365-ms102/) | **MS-102** | Custom DNS & Mail-Analyse · IdFix & Entra Connect Sync · Conditional Access, Smart Lockout & PIM · Defender XDR & Purview | 📋 Geplant (Sprint 3) |
| [`03-modern-workplace-intune-md102/`](./03-modern-workplace-intune-md102/) | **MD-102** | Entra/Hybrid Join (`dsregcmd`) & Enrollment · GPO-Migration (Analytics) · Compliance + CA, BitLocker & iOS MAM · Windows Autopilot | 📋 Geplant (Sprint 2) |
| [`docs/`](./docs/) | **Betrieb** | `ARCHITECTURE-OVERVIEW-DE.md` · `PROBLEM-SOLUTION-MATRIX.md` · `RUNBOOKS-DE.md` · `CAPSTONE-PRESENTATION-OUTLINE.md` | 📋 Laufend |

### Bereits fertige Module
* **[`01-azure-infrastructure-az104/01-identity-governance/`](./01-azure-infrastructure-az104/01-identity-governance/):** PowerShell-Skripte mit Microsoft Graph für neue IT-Admin-Konten (Düsseldorf & Köln), B2B-Gäste, statische und dynamische Sicherheitsgruppen sowie ein separates Prüfskript (nur Lesezugriff).

---

## 5. Verwendete Technologien

* **Azure & Automatisierung:** Microsoft Azure, Azure Bicep, ARM-Vorlagen (JSON), Azure CLI, Azure PowerShell
* **Identität & Sicherheit:** Microsoft Entra ID, Microsoft Graph PowerShell, Entra Connect Sync, IdFix, PIM, Conditional Access, Microsoft Defender XDR, Microsoft Purview
* **Endgeräte & Modern Workplace:** Microsoft Intune (MDM/MAM), Group Policy Analytics, Windows Autopilot, BitLocker, Windows 11, Windows Server AD DS
* **Monitoring & Datensicherung:** Azure Monitor, Log Analytics (KQL), Network Watcher, Azure Backup, Azure Site Recovery, Immutable Blob Storage (WORM)

---

## 6. Wichtige Hinweise (Modellunternehmen, Sicherheit & Lizenz)

* **Hinweis zum Modellunternehmen:** Die **SKAYA-IT GmbH** sowie alle genannten Personen, Standorte und E-Mail-Adressen sind frei erfunden. Das Unternehmen dient ausschließlich als realistisches Lern-, Demonstrations- und Portfolioprojekt. Es besteht keine Verbindung zu einer realen Firma.
* **Keine sensiblen Daten:** In diesem Repository sind keine echten Passwörter, Tenant-IDs, Abonnement-IDs oder persönlichen Daten gespeichert. Alle Skripte arbeiten mit Parametern und bereinigten Beispielausgaben.
* **Klare Trennung der Rechte:** Skripte für Änderungen (`New-*.ps1` / `Set-*.ps1`) sind bewusst von reinen Prüfskripten (`Audit-*.ps1`) getrennt (*Least Privilege*).
* **Lizenz:** Dieses Projekt steht unter der [MIT-Lizenz](./LICENSE).

---

## Kontakt

**S. Kaya** · Düsseldorf, Nordrhein-Westfalen  
GitHub: [`@skaya-tech`](https://github.com/skaya-tech)
