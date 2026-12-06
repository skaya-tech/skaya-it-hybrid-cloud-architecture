# SKAYA-IT GmbH – Hybrid Cloud, IT-Sicherheit & Modern Workplace

![Azure AZ-104](https://img.shields.io/badge/Azure-AZ--104-0078D4?style=flat-square&logo=microsoftazure)
![Microsoft 365 MS-102](https://img.shields.io/badge/Microsoft%20365-MS--102-D83B01?style=flat-square&logo=microsoft)
![Intune MD-102](https://img.shields.io/badge/Intune-MD--102-00A4EF?style=flat-square&logo=microsoft)
![Automation](https://img.shields.io/badge/Automation-Bicep%20%7C%20PowerShell%20%7C%20KQL-2EA44F?style=flat-square)
![Compliance](https://img.shields.io/badge/Fokus-DSGVO%20%7C%20GoBD%20%7C%20Zero--Trust-5C2D91?style=flat-square)

> **Simuliertes Praxis- & Architekturprojekt** im Rahmen von *Kiron „Skill IT Up“ (IT, Cloud Security & AI Governance)*<br>
> **Erstellt von:** S. Kaya ([`@skaya-tech`](https://github.com/skaya-tech)) · **Projektfokus:** Cloud, Microsoft 365 & IT-Sicherheit<br>
> **Projektstatus:** Aktiv im Aufbau (Phase 1: Azure-Infrastruktur & Governance). Bereits fertige Module sind direkt verlinkt; weitere Module folgen schrittweise.

---

## 1. Über das Projekt (In 2 Minuten erklärt)

Die **SKAYA-IT GmbH** ist ein **fiktives Modellunternehmen**. Ich habe dieses Szenario entworfen, um die Themen aus **AZ-104 (Azure)**, **MS-102 (Microsoft 365)** und **MD-102 (Intune)** nicht nur in einzelnen Übungen, sondern als zusammenhängende Unternehmens-IT umzusetzen.

**Das Problem im IT-Alltag:**  
In vielen mittelständischen Firmen wachsen lokale Server und Cloud-Dienste getrennt voneinander. Dadurch entstehen typische Risiken: unklare Cloud-Kosten, zu viele dauerhafte Admin-Rechte, manuelle Laptop-Installationen sowie fehlender Schutz gegen Phishing und Datenverlust.

**Meine Lösung:**  
Ich plane und baue eine klare, automatisierte IT-Struktur für **85 Mitarbeitende** an zwei Standorten in NRW – mit Fokus auf **Zero-Trust**, **DSGVO**, **GoBD** und verständlicher Dokumentation für den IT-Betrieb.

| Standort | Mitarbeitende | Teams / Abteilungen | Aufgaben & Technik |
| :--- | :---: | :--- | :--- |
| **Düsseldorf (Hauptsitz)** | 55 | Geschäftsführung, IT-Betrieb, IT-Sicherheit, Finanzen & HR | Lokales Active Directory (`skaya-it.local`), Azure Hub-Netz (`10.10.0.0/16`), zentrale Dienste & GoBD-Archiv |
| **Köln (Niederlassung)** | 30 | Vertrieb, 1st-/2nd-Level Helpdesk, Außendienst | Azure Spoke-Netz (`10.20.0.0/16`), Windows-11-Laptops, mobile iOS-/iPadOS-Geräte (Firma & BYOD) |

---

## 2. Die 5 Kernszenarien: Problem, Lösung & Status

| Nr. | Bereich | Problem & Risiko | Umgesetzte / Geplante Lösung | Status & Ordner |
| :---: | :--- | :--- | :--- | :--- |
| **01** | **Azure-Regeln & Kosten** | Unklare Cloud-Kosten und zu weitreichende Rechte für den Helpdesk | Pflicht-Tag (`Cost Center: 000`) per Azure Policy (`Deny` & `Modify`), Löschsperren (`CanNotDelete`) und angepasste Helpdesk-Rolle per `NotActions` | **Online:**<br>[01-identity-governance](01-azure-infrastructure-az104/01-identity-governance/)<br>[02-rbac-policy-and-locks](01-azure-infrastructure-az104/02-rbac-policy-and-locks/) |
| **02** | **IaC & Ausfallsicherheit** | Manuelle Einrichtung führt zu Fehlern; Server fallen bei hoher Last aus | Wiederverwendbare Bicep-Vorlagen (`managed-disk.bicep`), Verteilung auf Availability Zones und automatische Skalierung (VMSS) nach CPU-Last | **In Arbeit:**<br>`03-compute-and-iac` |
| **03** | **Netzwerk, GoBD & Backup** | Offene Netze, Ransomware-Risiko und gesetzliche Aufbewahrungspflichten | Getrennte Netze (VNet/NSG), 180 Tage unveränderlicher Speicher (WORM), Notfall-Replikation (ASR) und KQL-Alarme | **Geplant:**<br>`04-network-and-gobd-resilience` |
| **04** | **Hybrid-Identität, JML & PIM** | Alte Konten bleiben aktiv; zu viele dauerhafte Global Admins (8 statt 2–4) | Fester Ablauf für Eintritt/Wechsel/Austritt (JML), Zugriffs-Check für 35 fiktive Nutzer (Access Review), Smart Lockout und 3-stufiges PIM | **Geplant:**<br>`02-m365-identity-and-jml-ms102` |
| **05** | **Bedrohungsschutz & Clients** | Phishing, unverschlüsselte Laptops und Datenabfluss auf Smartphones | Defender Safe Links/Attachments, Purview-Alarme, Windows Autopilot, BitLocker-PIN, Geräte-Compliance und iOS App-Schutz (MAM) | **Geplant:**<br>`03-endpoint-security-intune-md102` |

---

## 3. Architektur im Überblick

Das Diagramm zeigt, wie das lokale Netzwerk, Microsoft Entra ID, Azure, Microsoft 365 und Intune zusammenarbeiten:

```mermaid
flowchart LR
    subgraph ONPREM["Lokal (DUS & CGN)"]
        AD["Windows Server AD DS<br/>skaya-it.local<br/>IdFix & Entra Connect"]
    end

    subgraph HUB["Zentrale Identität"]
        ENTRA["Microsoft Entra ID<br/>Tenant: skaya-it.de<br/>Benutzer · B2B · Gruppen"]
    end

    subgraph AZ104["Ebene 1: Azure (AZ-104)"]
        GOV["Governance & Netzwerk<br/>Custom RBAC · Policy · Locks<br/>VNet DUS ↔ CGN · NSG"]
        WORK["IaC, Daten & Monitoring<br/>Bicep · VMSS Autoscale<br/>180d WORM · Backup · KQL"]
        GOV --> WORK
    end

    subgraph MS102["Ebene 2: M365 & Sicherheit (MS-102)"]
        CA["Zero-Trust, JML & PIM<br/>Access Review · CA MFA<br/>Smart Lockout · 3-Stufen-PIM"]
        DEF["Defender XDR & Purview<br/>Safe Links & Attachments<br/>Audit-Alarme · Custom DNS"]
        CA --> DEF
    end

    subgraph MD102["Ebene 3: Endgeräte (MD-102)"]
        INTUNE["Microsoft Intune (MDM/MAM)<br/>Auto-Enrollment · Limits<br/>GPO Analytics (GPO → MDM)"]
        DEV["Windows 11 & BYOD iOS<br/>Autopilot · BitLocker PIN<br/>Compliance & Outlook MAM"]
        INTUNE --> DEV
    end

    AD ==> ENTRA
    ENTRA ==> GOV
    ENTRA ==> CA
    ENTRA ==> INTUNE

    classDef onprem fill:#f3f4f6,stroke:#6b7280,color:#1f2328,stroke-width:1.5px;
    classDef hub fill:#ede9fe,stroke:#6d28d9,color:#1f2328,stroke-width:2px;
    classDef az fill:#eff6ff,stroke:#0078d4,color:#1f2328,stroke-width:1.5px;
    classDef ms fill:#fff7ed,stroke:#d83b01,color:#1f2328,stroke-width:1.5px;
    classDef md fill:#ecfeff,stroke:#0284c7,color:#1f2328,stroke-width:1.5px;

    class AD onprem;
    class ENTRA hub;
    class GOV,WORK az;
    class CA,DEF ms;
    class INTUNE,DEV md;

    style ONPREM fill:none,stroke:#9ca3af,stroke-dasharray:4 4;
    style HUB fill:none,stroke:#7c3aed,stroke-dasharray:4 4;
    style AZ104 fill:none,stroke:#0078d4,stroke-dasharray:4 4;
    style MS102 fill:none,stroke:#d83b01,stroke-dasharray:4 4;
    style MD102 fill:none,stroke:#0284c7,stroke-dasharray:4 4;
```

---

## 4. Aktuell verfügbare Nachweise (Direkteinstieg)

* **[`01-azure-infrastructure-az104/01-identity-governance/`](01-azure-infrastructure-az104/01-identity-governance/):**  
  Automatisierte Benutzeranlage per CSV-Import (`New-SkayaEntraIdentities.ps1`), B2B-Gastzugang, Sicherheitsgruppen sowie ein separates Prüfskript (`Get-SkayaEntraAudit.ps1`) mit reinem Lesezugriff.
* **[`01-azure-infrastructure-az104/02-rbac-policy-and-locks/`](01-azure-infrastructure-az104/02-rbac-policy-and-locks/):**  
  Benutzerdefinierte Helpdesk-Rolle (`custom-helpdesk-rbac.json` mit `NotActions`), Azure Policies für das Pflicht-Tag `Cost Center: 000` (`Deny` & `Modify`), Löschsperren (`Set-SkayaResourceLocks.ps1`) und Activity-Log-Nachweise.
* **Nächste geplante Erweiterungen:**  
  `03-compute-and-iac` (Bicep & VMSS), `04-network-and-gobd-resilience` (VNet, WORM & Backup), `02-m365-identity-and-jml-ms102` (JML, Access Review & PIM), `03-endpoint-security-intune-md102` (Autopilot & BitLocker) sowie die deutschen Betriebshandbücher im Ordner `docs/`.

---

## 5. Lab- vs. Produktionsumgebung (Transparenz)

Testumgebungen haben technische Grenzen. Deshalb dokumentiere ich in den Modulen klar, was im echten Betrieb der SKAYA-IT GmbH anders umgesetzt würde:

* **Azure-Region (DSGVO):** Wegen Kontingenten in der Lab-Umgebung werden Ressourcen teilweise in `East US` bereitgestellt. Im produktiven Betrieb liegen alle Dienste DSGVO-konform in Deutschland (`germanywestcentral` / Frankfurt).
* **MFA ohne Ausnahmen:** Für schnelle Testläufe können kleine Pilotgruppen zeitweise von der MFA-Pflicht ausgenommen sein. Produktiv gilt MFA für alle Konten (abgesichert durch zwei geschützte Notfallkonten / Break-Glass).
* **Speicher & Redundanz:** Im Lab kommen aus Kostengründen günstige `LRS`-Datenträger zum Einsatz. Für wichtige Produktionsserver in Düsseldorf wird zonenredundanter Speicher (`ZRS`) verwendet.

---

## 6. Wichtige Hinweise (Sicherheit & Lizenz)

* **Fiktives Modellunternehmen:** Die **SKAYA-IT GmbH** sowie alle genannten Personen und E-Mail-Adressen sind frei erfunden. Es besteht keine Verbindung zu einem realen Unternehmen.
* **Keine sensiblen Daten:** Im Repository sind keine echten Passwörter, Tenant-IDs, Abonnement-IDs oder persönlichen Daten gespeichert. Alle Skripte nutzen Parameter und bereinigte Beispielausgaben.
* **Trennung der Rechte (*Least Privilege*):** Skripte für Änderungen (`New-*.ps1` / `Set-*.ps1`) sind bewusst von reinen Prüfskripten (`Get-*Audit.ps1`) getrennt.
* **Lizenz:** Dieses Projekt steht unter der [MIT-Lizenz](./LICENSE).

---

## Kontakt

**S. Kaya** · Düsseldorf, Nordrhein-Westfalen  
GitHub: [`@skaya-tech`](https://github.com/skaya-tech)
