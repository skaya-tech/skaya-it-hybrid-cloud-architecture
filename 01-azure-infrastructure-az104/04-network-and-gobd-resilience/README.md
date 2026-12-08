# Modul 04: Netzwerksegmentierung, GoBD-Resilienz, Backup/DR & Monitoring

> **Projektkontext:** SKAYA-IT GmbH (Standort Düsseldorf / Hub-Spoke-Architektur & GoBD-Archiv)  
> **Zertifizierungsbezug:** Microsoft Azure Administrator (`AZ-104` – Lab 04, 05, 07, 10 & 11)  
> **Status:** ✅ Abgeschlossen (inkl. Bicep-Vorlage, KQL-Abfragen, PowerShell-Testskript & 11 Nachweisen)

---

## 1. Problem & Lösung (In 2 Minuten erklärt)

**Das Problem im IT-Alltag:**  
Flache Unternehmensnetzwerke erleichtern die Ausbreitung von Angriffen (*Lateral Movement*). Gleichzeitig drohen bei Ransomware, versehentlichen Löschungen oder regionalen Rechenzentrumsausfällen schwerwiegende Datenverluste und Verstöße gegen gesetzliche Aufbewahrungspflichten (GoBD). Ohne proaktives Monitoring bleiben kritische Eingriffe wie das Löschen produktiver Server unbemerkt.

**Meine Lösung für die SKAYA-IT GmbH:**
1. **Netzwerksegmentierung & Zero-Trust-Filterung:** Getrennte VNets (`CoreServicesVnet` & `ManufacturingVnet`), NSG/ASG-Regeln (`AllowASG` auf Port 80/443, `DenyInternetOutbound`), sicheres VNet-Peering sowie benutzerdefinierte Routen (UDR) über eine Perimeter-NVA.
2. **GoBD-konformer WORM-Speicher:** Geo-redundanter Speicher (`RA-GRS`) mit **180 Tagen unveränderlicher Aufbewahrung** (*Immutable Blob Storage / Time-based retention*), automatischem Lifecycle-Management (Cool-Tier nach 30 Tagen) und strikter Abschottung über **Service Endpoints** (`HTTP 403` von außen).
3. **Datensicherung & Geo-Disaster-Recovery:** Tägliche VM-Backups über einen **Recovery Services Vault** sowie regionsübergreifende Live-Replikation mit **Azure Site Recovery (ASR)** in eine sekundäre Azure-Region.
4. **Proaktives Monitoring & Alert-Hygiene:** Automatische E-Mail-Alarmierung bei VM-Löschvorgängen (`VM was deleted`), geplante Benachrichtigungsunterdrückung für Wartungsfenster (`Planned Maintenance`) und KQL-Telemetrieanalysen in Log Analytics.

---

## 2. Dateien in diesem Modul

| Datei | Zweck | Referenz |
| :--- | :--- | :--- |
| [`storage-gobd-worm.bicep`](./storage-gobd-worm.bicep) | Produktionsreife Bicep-Vorlage für einen gehärteten `RA-GRS`-Storage-Account mit 180-Tage-WORM-Policy, Lifecycle-Regel (`Movetocool`) und `Microsoft.Storage`-Service-Endpoint. | AZ-104 Lab 07 |
| [`monitoring-alerts-and-kql.kql`](./monitoring-alerts-and-kql.kql) | KQL-Abfragen für `Heartbeat`, VM Insights CPU (`InsightsMetrics`), VM-Löschungen (`AzureActivity`) und Backup-Jobs sowie CLI-Referenz für Wartungsunterdrückung. | AZ-104 Lab 10 & 11 |
| [`Test-SkayaNetworkConnectivity.ps1`](./Test-SkayaNetworkConnectivity.ps1) | PowerShell-Prüfskript zur automatisierten Verifizierung von Azure DNS (`nslookup`), VNet-Peering (`TCP 3389`) und Storage-Firewall (`HTTP 403`). | AZ-104 Lab 04, 05 & 07 |
| [`screenshots/`](./screenshots/) | 11 bereinigte Nachweise aus Azure Portal, Run Command, CMD und Log Analytics. | Lab 04, 05, 07, 10 & 11 |

---

## 3. Durchgeführte Praxis-Schritte & Nachweise

### Teil A: Virtuelle Netzwerke, NSG/ASG & Azure DNS (AZ-104 Lab 04)
* Bereitstellung zweier segmentierter VNets (`CoreServicesVnet` `10.20.0.0/16` per Portal und `ManufacturingVnet` `10.30.0.0/16` per angepasster ARM-Vorlage) mit dedizierten Subnetzen.
* Einrichtung einer Application Security Group (`asg-web`) und Network Security Group (`myNSGSecure`) auf `SharedServicesSubnet`:
  * **Inbound (`AllowASG`, Priorität `100`):** Erlaubt ausschließlich TCP `80,443` aus `asg-web`.
  * **Outbound (`DenyInternetOutbound`, Priorität `4096`):** Blockiert jeglichen ausgehenden Internetverkehr (`Service Tag: Internet`).
* Konfiguration einer öffentlichen Azure-DNS-Zone (`skaya-it.com`) inkl. A-Record (`www` → `10.1.1.4`) und privater DNS-Zone mit VNet-Verknüpfung; Verifizierung über `nslookup` gegen den Azure-Nameserver.

| Nachweis | Beschreibung |
| :--- | :--- |
| ![Lab 04 NSG ASG](./screenshots/01-lab04-nsg-asg-rules.png) | **01 – NSG & ASG Sicherheitsregeln:** `myNSGSecure` mit eingehender Regel `AllowASG` (Port `80,443`) und ausgehender Sperre `DenyInternetOutbound` (Priorität `4096`). |
| ![Lab 04 DNS](./screenshots/02-lab04-dns-nslookup.png) | **02 – Azure DNS Auflösung:** `nslookup www.skaya-it.com ns1-09.azure-dns.com.` löst erfolgreich auf `10.1.1.4` auf. |

---

### Teil B: VNet-Peering, Konnektivitätstest & Custom Routing (AZ-104 Lab 05)
* Aufbau getrennter Netzwerke (`CoreServicesVnet` `10.0.0.0/16` mit `CoreServicesVM` und `ManufacturingVnet` `172.16.0.0/16` mit `ManufacturingVM`); Ausgangsprüfung via Network Watcher bestätigt zunächst `Unreachable`.
* Einrichtung eines bidirektionalen VNet-Peerings (`CoreServicesVnet-to-ManufacturingVnet` ↔ `ManufacturingVnet-to-CoreServicesVnet`) mit aktiviertem Forwarded Traffic.
* Erfolgreicher TCP-Verbindungstest per Azure VM Run Command (`Test-NetConnection 10.0.0.4 -Port 3389` von `172.16.0.4`) sowie Anlage einer benutzerdefinierten Route (`rt-CoreServices` / `PerimetertoCore` → Next Hop `Virtual Appliance 10.0.1.7`).

| Nachweis | Beschreibung |
| :--- | :--- |
| ![Lab 05 Peering](./screenshots/03-lab05-vnet-peering-connected.png) | **03 – VNet Peering Status:** Bidirektionale Verbindung `CoreServicesVnet-to-ManufacturingVnet` ist `Fully Synchronized` und `Connected`. |
| ![Lab 05 TNC](./screenshots/04-lab05-tnc-port3389-success.png) | **04 – PowerShell Verbindungstest:** `RunPowerShellScript` auf `ManufacturingVM` (`172.16.0.4`) erreicht `CoreServicesVM` (`10.0.0.4:3389`) mit `TcpTestSucceeded : True`. |

---

### Teil C: GoBD-WORM-Speicher, SAS & Service Endpoints (AZ-104 Lab 07)
* Bereitstellung eines geo-redundanten Storage Accounts (`skayagobdstor2026`, `RA-GRS`) mit Lifecycle-Regel (`Movetocool` nach 30 Tagen) und privatem Container `data`.
* Aktivierung einer **Immutable Blob Storage Policy** (*Time-based retention*, **180 Tage**) zum Schutz vor Manipulation und vorzeitiger Löschung (GoBD-Anforderung).
* Validierung von **User Delegation SAS** (zeitlich begrenzte Lesezugriffe ohne Shared Key) sowie Netzwerkhärtung über `Microsoft.Storage`-Service-Endpoint auf `vnet1/default`, wodurch externe Zugriffe im Storage Browser mit **HTTP 403** blockiert werden.

| Nachweis | Beschreibung |
| :--- | :--- |
| ![Lab 07 WORM](./screenshots/05-lab07-immutable-worm-180d.png) | **05 – Immutable Blob Storage (GoBD):** Zeitbasierte Aufbewahrungsrichtlinie (`Time-based retention`, `180 days`) auf Container `data` aktiv. |
| ![Lab 07 Firewall 403](./screenshots/06-lab07-service-endpoint-403-deny.png) | **06 – Service Endpoint Isolation:** Externer Zugriff auf `skayagobdstor2026` wird nach Aktivierung der VNet-Firewall zuverlässig mit `Error code 403` abgewiesen. |

---

### Teil D: Azure Backup & Disaster Recovery mit Site Recovery (AZ-104 Lab 10)
* Einrichtung des primären Recovery Services Vault (`az104-rsv-region1`, `Geo-redundant`, `Soft Delete: 14 Tage`) sowie einer täglichen VM-Backup-Richtlinie (`az104-backup`, 2 Tage Instant-Restore-Snapshots) für `az104-10-vm0`.
* Bereitstellung eines sekundären Vaults (`az104-rsv-region2`) in einer zweiten Azure-Region und Aktivierung von **Azure Site Recovery (ASR)** für regionsübergreifende Replikation.

| Nachweis | Beschreibung |
| :--- | :--- |
| ![Lab 10 Backup](./screenshots/07-lab10-backup-job-status.png) | **07 – Azure Backup Jobs:** Erfolgreiche Backup-Konfiguration (`Configure backup: Completed`) und laufender Sicherungsauftrag für `az104-10-vm0` in `az104-rsv-region1`. |
| ![Lab 10 ASR](./screenshots/08-lab10-asr-replication-healthy.png) | **08 – Azure Site Recovery:** `az104-10-vm0` repliziert regionsübergreifend in `az104-rsv-region2` mit Status `Replication Health: Healthy` (`Enabling protection`). |

---

### Teil E: Azure Monitor Alerts, Wartungsunterdrückung & KQL (AZ-104 Lab 11)
* Aktivierung von **VM Insights** auf `az104-vm0` zur Erfassung von System- und Leistungsdaten im Log Analytics Workspace (`az104-law11`).
* Erstellung einer Activity-Log-Alarmregel (`VM was deleted`, Signal: `Delete Virtual Machine`) mit zugehöriger Action Group (`AlertOpsTeam` – E-Mail-Benachrichtigung) und erfolgreiche Auslösung durch Löschung der Test-VMs.
* Konfiguration einer **Alert Processing Rule** (`Planned Maintenance`, `Suppression` für das Wartungsfenster `22:00 – 07:00`) sowie Ausführung von KQL-Abfragen (`InsightsMetrics` / `UtilizationPercentage` als `timechart`).

| Nachweis | Beschreibung |
| :--- | :--- |
| ![Lab 11 Alert Fired](./screenshots/09-lab11-vm-delete-alert-triggered.png) | **09 – Ausgelöster VM-Löschalarm:** `Monitor \| Alerts` dokumentiert ausgelöste Alarme (`VM was deleted`, `Alert condition: Fired`, `Severity: 4 - Verbose`) für `az104-vm0` und `test-alert-vm`. |
| ![Lab 11 Suppression](./screenshots/10-lab11-maintenance-suppression-rule.png) | **10 – Wartungsunterdrückung:** Alert Processing Rule `Planned Maintenance` (`Rule type: Suppression`, zeitgesteuert) ist aktiv (`Enabled`). |
| ![Lab 11 KQL](./screenshots/11-lab11-kql-heartbeat-metrics.png) | **11 – Log Analytics KQL-Auswertung:** Live-Abfrage auf `InsightsMetrics` (`UtilizationPercentage`) im KQL-Modus mit gerendertem `timechart`. |

---


## 4. Beispiel für die Bereitstellung & Verifizierung

```bash
# 1. GoBD-WORM Storage Account inkl. Service Endpoint via Bicep bereitstellen
az deployment group create \
  --resource-group rg-skaya-dus-gobd \
  --template-file storage-gobd-worm.bicep \
  --parameters storageAccountName=skayagobdstor2026 wormRetentionDays=180
```

```powershell
# 2. Netzwerk-, DNS- und Storage-Firewall-Verifizierung ausführen
.\Test-SkayaNetworkConnectivity.ps1 `
  -DnsHostname "www.skaya-it.com" `
  -AzureDnsNameServer "ns1-09.azure-dns.com" `
  -TargetVmPrivateIp "10.0.0.4" `
  -StorageAccountName "skayagobdstor2026"
```

---

## 5. Lab- vs. Produktionsumgebung (Transparenz)

* **Regionen & DSGVO:** Die Lab-Übungen liefen in `East US` und `Central US` (Sandbox-Kontingente). Produktiv nutzt die SKAYA-IT GmbH ausschließlich das deutsche Regionenpaar **`germanywestcentral` (Frankfurt)** als Primärregion und **`germanynorth` (Berlin)** für Geo-Redundanz (`RA-GRS`) und Azure Site Recovery.
* **WORM-Sperrstatus (`Unlocked` vs. `Locked`):** Im Lab blieb die 180-Tage-Richtlinie im Zustand `Unlocked`, damit die Sandbox bereinigt werden konnte. Für rechtskonforme GoBD-Archivierung wird die Policy produktiv nach der Erstprüfung unwiderruflich auf **`Locked`** gesetzt (inkl. gesetzlicher Fristen von 6 bis 10 Jahren).
* **Service Endpoints vs. Private Endpoints:** Im Lab wurde der Speicher über VNet Service Endpoints abgesichert (`HTTP 403` von außen). In der Produktivumgebung wird dies durch **Azure Private Endpoints** (private IP im VNet + Private DNS Zone `privatelink.blob.core.windows.net`) ergänzt, um öffentlichen Endpunktverkehr vollständig zu eliminieren.