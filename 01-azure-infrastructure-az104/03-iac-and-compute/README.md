# Modul 03: Infrastructure as Code (Bicep) & Ausfallsichere Compute-Systeme

> **Projektkontext:** SKAYA-IT GmbH (Standort Düsseldorf / Hub-Infrastruktur)  
> **Zertifizierungsbezug:** Microsoft Azure Administrator (`AZ-104` – Lab 03 & Lab 08)  
> **Status:** ✅ Abgeschlossen (inkl. Bicep-Vorlagen & Praxistests)

---

## 1. Problem & Lösung (In 2 Minuten erklärt)

**Das Problem im IT-Alltag:**  
Wenn Server und Datenträger immer manuell im Azure-Portal geklickt werden, entstehen schnell Fehler (z. B. vergessene Kostenstellen-Tags oder offene Netzwerkzugänge). Außerdem fallen einzelne Server bei einem Rechenzentrumsproblem aus oder werden bei hoher Last zu langsam.

**Meine Lösung für die SKAYA-IT GmbH:**
1. **Wiederverwendbarer Code (IaC mit Azure Bicep):** Standardisierte Vorlagen sorgen dafür, dass neue Ressourcen automatisch mit den Pflicht-Tags (`Cost Center: 000`) und ohne öffentlichen Netzwerkzugriff erstellt werden.
2. **Hohe Verfügbarkeit (Availability Zones):** Wichtige virtuelle Maschinen werden auf verschiedene Zonen verteilt (`Zone 1` & `Zone 2` für 99,99 % SLA).
3. **Vertikale & Horizontale Skalierung:** Einzelne VMs und Datenträger lassen sich gezielt vergrößern (`Standard HDD` → `Standard SSD`, `D2s_v5` → `D4s_v5`). Für schwankende Lasten übernimmt ein **Virtual Machine Scale Set (VMSS)** das automatische Hinzufügen und Entfernen von Servern nach CPU-Auslastung.

---

## 2. Dateien in diesem Modul

| Datei | Zweck | Referenz |
| :--- | :--- | :--- |
| [`managed-disk.bicep`](./managed-disk.bicep) | Produktionsreife Bicep-Vorlage für verschlüsselte Managed Disks mit Pflicht-Tags (`Cost Center: 000`) und deaktiviertem öffentlichem Zugriff (`DenyAll`). | AZ-104 Lab 03 |
| [`vmss-autoscale-dus.bicep`](./vmss-autoscale-dus.bicep) | Vollständige Bicep-Vorlage für ein 3-Zonen-VMSS inkl. VNet (`10.82.0.0/20`), NSG (`allow-http`), Standard Load Balancer und CPU-Autoscale (`> 70 %` / `< 30 %`). | AZ-104 Lab 08 |
| [`screenshots/`](./screenshots/) | 7 bereinigte Nachweise aus Azure CLI, Azure PowerShell und dem Azure-Portal. | Lab 03 & Lab 08 |

---

## 3. Durchgeführte Praxis-Schritte & Nachweise

### Teil A: ARM-Vorlagen, Bicep & Härtung (AZ-104 Lab 03)
* Bereitstellung von 5 verwalteten Datenträgern (`az104-disk1` bis `az104-disk5`) per Portal, ARM-JSON, PowerShell, Azure CLI und Bicep.
* Rückumwandlung einer ARM-JSON-Vorlage in Bicep (`az bicep decompile`) und Vergleich der Code-Länge (36 Zeilen JSON vs. 24 Zeilen Bicep).
* Erweiterung der Vorlage für die SKAYA-IT GmbH (`skaya-dus-disk01`) mit `publicNetworkAccess: Disabled` und Governance-Tags.

| Nachweis | Beschreibung |
| :--- | :--- |
| ![Lab 03 CLI](./screenshots/01-lab03-arm-bicep-disks-cli.png) | **01 – Azure CLI Übersicht:** Alle 5 Datenträger erfolgreich in `az104-rg3` bereitgestellt (`Standard_LRS` & `StandardSSD_LRS`). |
| ![Lab 03 Portal](./screenshots/02-lab03-rg3-resources-overview.png) | **02 – Portal-Ansicht:** Ressourcenübersicht der erstellten Managed Disks in der Ressourcengruppe. |
| ![Lab 03 Bicep Hardening](./screenshots/03-lab03-bicep-decompile-and-hardening.png) | **03 – Bicep-Decompile & Härtung:** Nachweis `PublicAccess: Disabled` für `skaya-dus-disk01` sowie Zeilenvergleich nach `az bicep decompile`. |

---

### Teil B: Zone-Resilient VMs, Skalierung & VMSS Autoscale (AZ-104 Lab 08)
* **Availability Zones & Resize:** Zwei Windows-Server-2025-VMs (`az104-vm1` in Zone 1, `az104-vm2` in Zone 2) bereitgestellt; `az104-vm1` gestoppt (*deallocated*) und von `Standard_D2s_v5` auf `Standard_D4s_v5` skaliert.
* **Disk-Upgrade ohne Datenverlust:** 32-GiB-Datenträger (`vm1-disk1`) als `Standard HDD` angelegt, getrennt (*Detach*), auf `Standard SSD` umgestellt und wieder verbunden.
* **Automatisierung (PowerShell & CLI):** Zusätzliche VMs per Azure PowerShell (`New-AzVm` / `myPSVM`) und Azure CLI (`az vm create` / `myCLIVM`) erstellt und zur Kostenkontrolle wieder gestoppt (*deallocated*).
* **VMSS & Custom Autoscale:** Scale Set (`vmss1`) über Zones 1–3 hinter einem Azure Load Balancer (`vmss-lb`) und NSG (`allow-http`) aufgebaut. Automatische Skalierungsregeln eingerichtet:
  * **Scale Out:** Durchschnittliche CPU `> 70 %` über 10 Min. → Instanzen um **+50 %** erhöhen (Cooldown: 5 Min.).
  * **Scale In:** Durchschnittliche CPU `< 30 %` über 10 Min. → Instanzen um **-50 %** reduzieren (Cooldown: 5 Min.).
  * **Grenzen:** Minimum `2`, Maximum `10`, Standard `2` Instanzen.

| Nachweis | Beschreibung |
| :--- | :--- |
| ![Lab 08 Disk Upgrade](./screenshots/04-lab08-vm-disk-tier-upgrade.png) | **04 – Disk-Skalierung:** `vm1-disk1` erfolgreich von `Standard HDD` auf `Standard SSD LRS` (32 GiB) umgestellt und neu verbunden. |
| ![Lab 08 Zones & PowerShell](./screenshots/05-lab08-vm-zones-resize-powershell.png) | **05 – Zonen, Resize & PowerShell:** `Get-AzVM -Status` zeigt `az104-vm1` (Zone 1, `D4s_v5`), `az104-vm2` (Zone 2, `D2s_v5`) und `myPSVM`. |
| ![Lab 08 VMSS Autoscale](./screenshots/06-lab08-vmss-autoscale-rules.png) | **06 – VMSS Autoscale-Regeln:** Gespeicherte Regeln (`CPU > 70 %` / `CPU < 30 %`) sowie Instanzgrenzen (`Min: 2`, `Max: 10`, `Default: 2`). |
| ![Lab 08 VMSS Instances](./screenshots/07-lab08-vmss-instances.png) | **07 – Laufende VMSS-Instanzen:** Beide Basis-Instanzen (`vmss1_0`, `vmss1_1`) laufen fehlerfrei (`Running / Succeeded`). |

---

## 4. Beispiel für die Bereitstellung (Azure CLI)

Die Bicep-Vorlagen können ohne manuelle Klicks direkt über die Azure CLI geprüft (*What-If*) und ausgerollt werden:

```bash
# 1. Managed Disk mit SKAYA-IT Governance-Tags bereitstellen
az deployment group create \
  --resource-group rg-skaya-dus-compute \
  --template-file managed-disk.bicep \
  --parameters managedDiskName=skaya-dus-disk01 skuName=StandardSSD_ZRS availabilityZone=1

# 2. Zone-Resilient VMSS inkl. Autoscale-Regeln bereitstellen (Passwort sicher übergeben)
az deployment group create \
  --resource-group rg-skaya-dus-compute \
  --template-file vmss-autoscale-dus.bicep \
  --parameters vmssName=skaya-dus-vmss01 adminUsername=localadmin
```

---

## 5. Lab- vs. Produktionsumgebung (Transparenz)

* **Regionen:** Die Lab-Übungen liefen aus Kontingentgründen in `East US` (Lab 03) und `East US 2` (Lab 08). Im produktiven Betrieb der SKAYA-IT GmbH werden beide Bicep-Vorlagen DSGVO-konform in **`germanywestcentral` (Frankfurt)** ausgerollt.
* **Speicher-Redundanz:** In den Labs wurden aus Kostengründen `LRS`-Datenträger getestet. Produktiv sieht die Vorlage `managed-disk.bicep` optional **`StandardSSD_ZRS`** (zonenredundant) vor.
* **Netzwerksicherheit:** Im Lab wurde HTTP (Port 80) zu Testzwecken auf der NSG freigegeben. Produktiv wird der Zugriff über HTTPS (Port 443) und eine vorgeschaltete WAF / Azure Bastion abgesichert.