<#
.SYNOPSIS
    Validiert DNS-Auflösung, VNet-Peering-Konnektivität (TCP 3389) und
    Storage-Account-Firewall-Sperre (HTTP 403) für die SKAYA-IT GmbH.

.DESCRIPTION
    Modul: 04-network-and-gobd-resilience (Referenz: AZ-104 Lab 04, 05 & 07)
    Prüft automatisiert:
      1. Öffentliche Azure-DNS-Auflösung gegen den autoritativen Nameserver.
      2. TCP-Konnektivität über VNet-Peering (z. B. ManufacturingVM -> CoreServicesVM).
      3. Externe Zugriffssperre (HTTP 403 Forbidden) auf den GoBD-WORM-Speicher.
      4. Optional: VNet-Peering-Status direkt über Azure PowerShell (Az.Network).

.EXAMPLE
    .\Test-SkayaNetworkConnectivity.ps1 -TargetVmPrivateIp "10.0.0.4" -StorageAccountName "skayagobdstor2026"
#>

[CmdletBinding()]
param (
    [Parameter(Mandatory = $false)]
    [string]$DnsHostname = "www.skaya-it.com",

    [Parameter(Mandatory = $false)]
    [string]$AzureDnsNameServer = "ns1-09.azure-dns.com",

    [Parameter(Mandatory = $false)]
    [string]$TargetVmPrivateIp = "10.0.0.4",

    [Parameter(Mandatory = $false)]
    [int]$TargetPort = 3389,

    [Parameter(Mandatory = $false)]
    [string]$StorageAccountName = "skayagobdstor2026",

    [Parameter(Mandatory = $false)]
    [string]$ContainerName = "data",

    [Parameter(Mandatory = $false)]
    [string]$ResourceGroupName = "",

    [Parameter(Mandatory = $false)]
    [string]$VNetName = "CoreServicesVnet"
)

Write-Host "=== SKAYA-IT GmbH | Netzwerk- & GoBD-Sicherheitsprüfung ===" -ForegroundColor Cyan
$results = @()

# 1. Azure DNS Namensauflösung prüfen (Lab 04)
Write-Host "`n[1/4] Prüfe Azure DNS ($DnsHostname @ $AzureDnsNameServer)..." -ForegroundColor Yellow
try {
    $dnsResult = Resolve-DnsName -Name $DnsHostname -Server $AzureDnsNameServer -Type A -ErrorAction Stop
    $resolvedIp = ($dnsResult | Where-Object { $_.QueryType -eq 'A' } | Select-Object -First 1).IPAddress
    $results += [PSCustomObject]@{
        Pruefung = "Azure DNS (A-Record)"
        Ziel     = $DnsHostname
        Ergebnis = "Erfolgreich ($resolvedIp)"
        Status   = "PASS"
    }
}
catch {
    $results += [PSCustomObject]@{
        Pruefung = "Azure DNS (A-Record)"
        Ziel     = $DnsHostname
        Ergebnis = "Fehler: $($_.Exception.Message)"
        Status   = "FAIL"
    }
}

# 2. VNet-Peering TCP-Verbindungstest (Lab 05)
Write-Host "[2/4] Prüfe TCP-Verbindung über VNet-Peering ($TargetVmPrivateIp`:$TargetPort)..." -ForegroundColor Yellow
$tnc = Test-NetConnection -ComputerName $TargetVmPrivateIp -Port $TargetPort -WarningAction SilentlyContinue
$results += [PSCustomObject]@{
    Pruefung = "VNet Peering TCP"
    Ziel     = "${TargetVmPrivateIp}:${TargetPort}"
    Ergebnis = "TcpTestSucceeded = $($tnc.TcpTestSucceeded)"
    Status   = if ($tnc.TcpTestSucceeded) { "PASS" } else { "FAIL" }
}

# 3. Storage Firewall Test: Externer Zugriff muss mit HTTP 403 blockiert werden (Lab 07)
Write-Host "[3/4] Prüfe Storage-Firewall-Sperre (erwartet: HTTP 403 Forbidden)..." -ForegroundColor Yellow
$storageUrl = "https://$StorageAccountName.blob.core.windows.net/$ContainerName`?restype=container"
try {
    $null = Invoke-WebRequest -Uri $storageUrl -Method Head -TimeoutSec 10 -ErrorAction Stop
    $results += [PSCustomObject]@{
        Pruefung = "Storage Service Endpoint"
        Ziel     = "$StorageAccountName.blob.core.windows.net"
        Ergebnis = "WARNUNG: Öffentlicher Zugriff möglich!"
        Status   = "FAIL"
    }
}
catch {
    $statusCode = $_.Exception.Response.StatusCode.value__
    if ($statusCode -eq 403) {
        $results += [PSCustomObject]@{
            Pruefung = "Storage Service Endpoint"
            Ziel     = "$StorageAccountName.blob.core.windows.net"
            Ergebnis = "HTTP 403 Forbidden (Firewall aktiv)"
            Status   = "PASS"
        }
    }
    else {
        $results += [PSCustomObject]@{
            Pruefung = "Storage Service Endpoint"
            Ziel     = "$StorageAccountName.blob.core.windows.net"
            Ergebnis = "Antwortcode: $statusCode ($($_.Exception.Message))"
            Status   = "INFO"
        }
    }
}

# 4. Optional: VNet-Peering-Status via Az.Network abfragen (wenn angemeldet)
Write-Host "[4/4] Prüfe Azure VNet-Peering-Status (optional)..." -ForegroundColor Yellow
if (-not [string]::IsNullOrWhiteSpace($ResourceGroupName) -and (Get-Command Get-AzVirtualNetworkPeering -ErrorAction SilentlyContinue)) {
    try {
        $peerings = Get-AzVirtualNetworkPeering -ResourceGroupName $ResourceGroupName -VirtualNetworkName $VNetName -ErrorAction Stop
        foreach ($p in $peerings) {
            $results += [PSCustomObject]@{
                Pruefung = "Az Peering State"
                Ziel     = $p.Name
                Ergebnis = "$($p.PeeringState) / $($p.PeeringSyncLevel)"
                Status   = if ($p.PeeringState -eq "Connected") { "PASS" } else { "FAIL" }
            }
        }
    }
    catch {
        $results += [PSCustomObject]@{
            Pruefung = "Az Peering State"
            Ziel     = $VNetName
            Ergebnis = "Übersprungen ($($_.Exception.Message))"
            Status   = "INFO"
        }
    }
}
else {
    $results += [PSCustomObject]@{
        Pruefung = "Az Peering State"
        Ziel     = $VNetName
        Ergebnis = "Übersprungen (kein -ResourceGroupName oder Az-Kontext)"
        Status   = "INFO"
    }
}

Write-Host "`n=== Prüfbericht ===" -ForegroundColor Cyan
$results | Format-Table -AutoSize