// ============================================================================
// SKAYA-IT GmbH - Azure Bicep Vorlage: GoBD WORM Storage & Service Endpoint
// Modul: 04-network-and-gobd-resilience (Referenz: AZ-104 Lab 07)
// Beschreibung: Stellt einen geo-redundanten Storage Account (RA-GRS) mit
//               180-Tage-WORM-Aufbewahrung (GoBD), Lifecycle-Regel (Cool Tier)
//               und strikter VNet-Service-Endpoint-Isolierung (403 Deny) bereit.
// ============================================================================

targetScope = 'resourceGroup'

@description('Global eindeutiger Name des Storage Accounts (3-24 Zeichen, Kleinbuchstaben/Zahlen)')
@minLength(3)
@maxLength(24)
param storageAccountName string = 'skayagobdstor2026'

@description('Azure-Region (Produktion: germanywestcentral, Lab: eastus)')
param location string = resourceGroup().location

@description('Speicher-Redundanz für Ausfallsicherheit (Standard: RA-GRS)')
@allowed([
  'Standard_LRS'
  'Standard_ZRS'
  'Standard_GRS'
  'Standard_RAGRS'
])
param storageSku string = 'Standard_RAGRS'

@description('GoBD-Aufbewahrungsdauer für unveränderliche Blobs (WORM) in Tagen')
@minValue(1)
@maxValue(146000)
param wormRetentionDays int = 180

@description('Anzahl der Tage bis zur automatischen Verschiebung in den Cool-Tier')
@minValue(1)
param daysUntilCoolTier int = 30

@description('Name des virtuellen Netzwerks für den Service Endpoint')
param vnetName string = 'skaya-dus-gobd-vnet'

@description('Adressbereich des virtuellen Netzwerks')
param vnetAddressPrefix string = '10.70.0.0/16'

@description('Adressbereich des berechtigten Subnetzes')
param subnetAddressPrefix string = '10.70.1.0/24'

@description('Governance-Tags gemäß SKAYA-IT Policy (Modul 02 Compliance)')
param tags object = {
  'Cost Center': '000'
  Environment: 'Production'
  LocationCode: 'DUS'
  Compliance: 'GoBD-WORM'
  ManagedBy: 'Bicep'
}

var subnetName = 'default'
var blobContainerName = 'data'
var fileShareName = 'share1'

// 1. VNet & Subnetz mit aktiviertem Microsoft.Storage Service Endpoint
resource vnet 'Microsoft.Network/virtualNetworks@2023-11-01' = {
  name: vnetName
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: [
        vnetAddressPrefix
      ]
    }
    subnets: [
      {
        name: subnetName
        properties: {
          addressPrefix: subnetAddressPrefix
          serviceEndpoints: [
            {
              service: 'Microsoft.Storage'
            }
          ]
        }
      }
    ]
  }
}

// 2. Gehärteter Storage Account (Zero-Trust Netzwerkfirewall & TLS 1.2)
resource storageAccount 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: storageAccountName
  location: location
  tags: tags
  sku: {
    name: storageSku
  }
  kind: 'StorageV2'
  properties: {
    accessTier: 'Hot'
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    allowBlobPublicAccess: false
    allowSharedKeyAccess: false // Erzwingt Microsoft Entra ID / User Delegation SAS
    publicNetworkAccess: 'Enabled'
    networkAcls: {
      bypass: 'AzureServices'
      defaultAction: 'Deny' // Blockiert externen Zugriff (HTTP 403)
      virtualNetworkRules: [
        {
          id: vnet.properties.subnets[0].id
          action: 'Allow'
        }
      ]
      ipRules: []
    }
  }
}

// 3. Blob Service: Soft Delete (7 Tage) & Versionierung
resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' = {
  parent: storageAccount
  name: 'default'
  properties: {
    isVersioningEnabled: true
    deleteRetentionPolicy: {
      enabled: true
      days: 7
    }
    containerDeleteRetentionPolicy: {
      enabled: true
      days: 7
    }
  }
}

// 4. Privater Blob-Container für GoBD-Archivdaten
resource dataContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = {
  parent: blobService
  name: blobContainerName
  properties: {
    publicAccess: 'None'
  }
}

// 5. Unveränderliche Speicherpolicy (WORM - 180 Tage Time-based Retention)
resource immutabilityPolicy 'Microsoft.Storage/storageAccounts/blobServices/containers/immutabilityPolicies@2023-05-01' = {
  parent: dataContainer
  name: 'default'
  properties: {
    immutabilityPeriodSinceCreationInDays: wormRetentionDays
    allowProtectedAppendWrites: true
  }
}

// 6. Lifecycle Management: Nach 30 Tagen automatisch in den Cool-Tier verschieben
resource lifecyclePolicy 'Microsoft.Storage/storageAccounts/managementPolicies@2023-05-01' = {
  parent: storageAccount
  name: 'default'
  properties: {
    policy: {
      rules: [
        {
          name: 'Movetocool'
          enabled: true
          type: 'Lifecycle'
          definition: {
            filters: {
              blobTypes: [
                'blockBlob'
              ]
            }
            actions: {
              baseBlob: {
                tierToCool: {
                  daysAfterModificationGreaterThan: daysUntilCoolTier
                }
              }
            }
          }
        }
      ]
    }
  }
}

// 7. Azure File Share (SMB - Transaction Optimized)
resource fileService 'Microsoft.Storage/storageAccounts/fileServices@2023-05-01' = {
  parent: storageAccount
  name: 'default'
}

resource fileShare 'Microsoft.Storage/storageAccounts/fileServices/shares@2023-05-01' = {
  parent: fileService
  name: fileShareName
  properties: {
    accessTier: 'TransactionOptimized'
    enabledProtocols: 'SMB'
  }
}

@description('Ressourcen-ID des erstellten Storage Accounts')
output storageAccountId string = storageAccount.id

@description('Primärer Blob-Endpunkt des Storage Accounts')
output blobEndpoint string = storageAccount.properties.primaryEndpoints.blob

@description('Konfigurierte WORM-Aufbewahrungsdauer in Tagen')
output configuredWormDays int = wormRetentionDays