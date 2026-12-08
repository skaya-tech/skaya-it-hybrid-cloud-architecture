# Azure Infrastructure & Governance — AZ-104

![Status](https://img.shields.io/badge/Status-Abgeschlossen-2ea44f?style=flat-square)
![Certification](https://img.shields.io/badge/Microsoft_Certified-AZ--104_Azure_Administrator-0078D4?style=flat-square&logo=microsoftazure&logoColor=white)
![IaC](https://img.shields.io/badge/IaC-Azure_Bicep_%7C_ARM-00599C?style=flat-square)
![Automation](https://img.shields.io/badge/Automation-PowerShell_7_%7C_Azure_CLI_%7C_KQL-5391FE?style=flat-square&logo=powershell&logoColor=white)
![Compliance](https://img.shields.io/badge/Compliance-DSGVO_%7C_GoBD_WORM-6f42c1?style=flat-square)

**Referenzarchitektur der SKAYA-IT GmbH** für eine DSGVO- und GoBD-konforme **Azure Landing Zone**.  
Dieser Bereich überführt zehn zentrale **AZ-104-Praxislabs** in vier produktionsnahe Enterprise-Module – vollständig dokumentiert mit Bicep-Vorlagen, PowerShell-Skripten (`StrictMode`), KQL-Abfragen und datenschutzbereinigten Nachweisen.

---

## Executive Summary

| Dimension | Umgesetzter Zielzustand |
| :--- | :--- |
| **Identität & Zugriff** | Rollenbasierte Verwaltung (RBAC nach *Least Privilege*), Management-Group-Vererbung, automatisierte Entra-ID-Benutzeranlage per CSV/PowerShell. |
| **Governance & Schutz** | Präventive Tag-Erzwingung (`Deny`), automatische Remediation (`Modify`) sowie `CanNotDelete`-Ressourcensperren gegen Fehlbedienung. |
| **Automatisierung & Skalierung** | Deklaratives Infrastructure-as-Code (**Azure Bicep**), zonenredundante Compute-Architektur (`99,99 %` SLA) und metrikbasiertes VMSS-Autoscale. |
| **Netzwerk & GoBD-Resilienz** | Hub-Spoke-Segmentierung (VNet-Peering, NSG/ASG, DNS, UDR), **180-Tage-WORM-Speicher** (`RA-GRS`) mit Service-Endpoint-Sperre (`HTTP 403`). |
| **Backup, DR & Operations** | Geo-redundante VM-Backups, regionsübergreifende Live-Replikation (**Azure Site Recovery**), Activity-Log-Alerts, Wartungsunterdrückung & KQL-Telemetrie. |

---

## Architekturüberblick (Azure Landing Zone)

```mermaid
flowchart TB
    subgraph M1["01 · Identity Governance (Entra ID)"]
        direction LR
        A1["Benutzer & B2B-Gäste"]
        A2["Sicherheitsgruppen & Owners"]
        A3["CSV-Massenanlage (PowerShell)"]
    end

    subgraph M2["02 · RBAC, Policy & Resource Locks"]
        direction LR
        B1["Management Group (az104-mg1)"]
        B2["Custom RBAC (NotActions)"]
        B3["Azure Policy (Deny & Remediation)"]
        B4["Delete Locks"]
    end

    subgraph M3["03 · IaC & High-Availability Compute"]
        direction LR
        C1["ARM JSON & Azure Bicep"]
        C2["Zone-Resiliente VMs (99,99 % SLA)"]
        C3["VMSS Autoscale (CPU >70 % / <30 %)"]
    end

    subgraph M4["04 · Network, GoBD-Resilienz & Monitoring"]
        direction LR
        D1["VNet-Peering, NSG/ASG, DNS & UDR"]
        D2["RA-GRS WORM (180d) & Service EP (403)"]
        D3["Azure Backup & Site Recovery (DR)"]
        D4["Monitor Alerts, Maintenance Rule & KQL"]
    end

    M1 --> M2
    M2 --> M3
    M2 --> M4
    M3 <--> M4
