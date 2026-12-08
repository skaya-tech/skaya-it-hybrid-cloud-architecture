# Azure Infrastructure & Governance — AZ-104

![Status](https://img.shields.io/badge/Status-Abgeschlossen-2ea44f?style=flat-square)
![Cert](https://img.shields.io/badge/AZ--104-Azure_Administrator-0078D4?style=flat-square&logo=microsoftazure&logoColor=white)
![IaC](https://img.shields.io/badge/IaC-Bicep_%7C_ARM-00599C?style=flat-square)
![Automation](https://img.shields.io/badge/Ops-PowerShell_%7C_CLI_%7C_KQL-5391FE?style=flat-square)
![Compliance](https://img.shields.io/badge/Compliance-DSGVO_%7C_GoBD-6f42c1?style=flat-square)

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
flowchart LR
    subgraph M1["01 · Identity Governance"]
        direction TB
        A1("Entra ID Konten & B2B-Gäste")
        A2("Sicherheitsgruppen & Owners")
        A3("CSV-Massenanlage (PowerShell)")
    end

    subgraph M2["02 · RBAC, Policy & Locks"]
        direction TB
        B1("Management Group (az104-mg1)")
        B2("Custom RBAC (NotActions)")
        B3("Azure Policy (Deny & Modify)")
        B4("Delete Locks")
    end

    subgraph M3["03 · IaC & Compute"]
        direction TB
        C1("ARM JSON & Azure Bicep")
        C2("Zone-Resiliente VMs (99,99 % SLA)")
        C3("VMSS Autoscale (CPU >70 % / <30 %)")
    end

    subgraph M4["04 · Network, GoBD & Ops"]
        direction TB
        D1("VNet-Peering, NSG/ASG, DNS, UDR")
        D2("RA-GRS WORM (180d) & Service EP")
        D3("Azure Backup & Site Recovery (DR)")
        D4("Monitor Alerts, Maintenance & KQL")
    end

    M1 --> M2
    M2 --> M3
    M2 --> M4
    M3 <--> M4

    classDef nodeCard fill:#ffffff,stroke:#0078D4,stroke-width:1.5px,color:#1f2328
    class A1,A2,A3,B1,B2,B3,B4,C1,C2,C3,D1,D2,D3,D4 nodeCard

    style M1 fill:#f0f6fc,stroke:#0078D4,stroke-width:2px,color:#0a3069
    style M2 fill:#f0f6fc,stroke:#0078D4,stroke-width:2px,color:#0a3069
    style M3 fill:#f0f6fc,stroke:#0078D4,stroke-width:2px,color:#0a3069
    style M4 fill:#f0f6fc,stroke:#0078D4,stroke-width:2px,color:#0a3069
