// ============================================================================
// SKAYA-IT GmbH - Wiederverwendbares Azure Bicep Modul: Managed Disk
// Modul: 03-compute-and-iac (Referenz: AZ-104 Lab 03 - azuredeploydisk.bicep)
// Beschreibung: Erweiterte, produktionsreife Version der Lab-Vorlage inkl.
//               Governance-Tags, Netzwerkisolierung und bedingtem IOPS/MBps-Tuning.
// ============================================================================

targetScope = 'resourceGroup'

@description('Name des verwalteten Datenträgers (Lab 03 Referenz: az104-disk5)')
@minLength(3)
@maxLength(80)
param managedDiskName string = 'skaya-dus-disk01'

@description('Azure-Region für den Datenträger')
param location string = resourceGroup().location

@description('Storage-SKU für Leistung und Redundanz')
@allowed([
  'Standard_LRS'
  'StandardSSD_LRS'
  'Premium_LRS'
  'StandardSSD_ZRS'
  'PremiumV2_LRS'
  'UltraSSD_LRS'
])
param skuName string = 'StandardSSD_LRS'

@description('Kapazität des Datenträgers in GiB (Lab 03 Referenz: 32 GiB)')
@minValue(4)
@maxValue(65536)
param diskSizeinGiB int = 32

@description('Disk IOPS-Wert (wird nur bei UltraSSD_LRS oder PremiumV2_LRS angewendet)')
@minValue(100)
@maxValue(160000)
param diskIopsReadWrite int = 100

@description('Disk-Durchsatz in MBps (wird nur bei UltraSSD_LRS oder PremiumV2_LRS angewendet)')
@minValue(1)
@maxValue(2000)
param diskMbpsReadWrite int = 10

@description('Optional: Availability Zone für zonale Ausfallsicherheit')
@allowed([
  ''
  '1'
  '2'
  '3'
])
param availabilityZone string = ''

@description('Governance-Tags gemäß SKAYA-IT Policy (Modul 02 Compliance)')
param tags object = {
  'Cost Center': '000'
  Environment: 'Production'
  LocationCode: 'DUS'
  ManagedBy: 'Bicep'
}

var supportsCustomPerformance = skuName == 'UltraSSD_LRS' || skuName == 'PremiumV2_LRS'

resource managedDisk 'Microsoft.Compute/disks@2024-03-02' = {
  name: managedDiskName
  location: location
  tags: tags
  zones: !empty(availabilityZone) ? [availabilityZone] : null
  sku: {
    name: skuName
  }
  properties: {
    creationData: {
      createOption: 'Empty'
    }
    diskSizeGB: diskSizeinGiB
    diskIOPSReadWrite: supportsCustomPerformance ? diskIopsReadWrite : null
    diskMBpsReadWrite: supportsCustomPerformance ? diskMbpsReadWrite : null
    publicNetworkAccess: 'Disabled'
    networkAccessPolicy: 'DenyAll'
  }
}

@description('Ressourcen-ID des erstellten Managed Disks')
output diskId string = managedDisk.id

@description('Name des erstellten Managed Disks')
output diskName string = managedDisk.name

@description('Bereitgestellte Storage-SKU')
output diskSku string = managedDisk.sku.name