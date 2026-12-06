// ============================================================================
// SKAYA-IT GmbH - Azure Bicep Vorlage: Zone-Resilient VMSS & Autoscale
// Modul: 03-compute-and-iac (Referenz: AZ-104 Lab 08 - vmss1 & Custom Autoscale)
// Beschreibung: Stellt ein Virtual Machine Scale Set über 3 Availability Zones
//               inkl. VNet, NSG (HTTP), Load Balancer und CPU-Autoscale bereit.
// ============================================================================

targetScope = 'resourceGroup'

@description('Name des Virtual Machine Scale Sets')
@minLength(3)
@maxLength(64)
param vmssName string = 'skaya-dus-vmss01'

@description('Azure-Region (Produktion: germanywestcentral, Lab: eastus2)')
param location string = resourceGroup().location

@description('VM-Größe für die Scale-Set-Instanzen')
param vmSku string = 'Standard_D2s_v5'

@description('Standardanzahl der VM-Instanzen beim Start')
@minValue(2)
@maxValue(10)
param defaultCapacity int = 2

@description('Lokaler Admin-Benutzername')
param adminUsername string = 'localadmin'

@description('Sicheres Passwort für den lokalen Administrator (niemals fest im Code speichern)')
@secure()
param adminPassword string

@description('Adressbereich für das virtuelle Netzwerk')
param vnetAddressPrefix string = '10.82.0.0/20'

@description('Adressbereich für das Subnetz')
param subnetAddressPrefix string = '10.82.0.0/24'

@description('Governance-Tags gemäß SKAYA-IT Policy (Modul 02 Compliance)')
param tags object = {
  'Cost Center': '000'
  Environment: 'Production'
  LocationCode: 'DUS'
  ManagedBy: 'Bicep'
}

var vnetName = '${vmssName}-vnet'
var subnetName = 'subnet0'
var nsgName = '${vmssName}-nsg'
var lbName = '${vmssName}-lb'
var publicIpName = '${vmssName}-lb-pip'

// 1. Network Security Group (nur HTTP-Zugriff erlaubt)
resource nsg 'Microsoft.Network/networkSecurityGroups@2023-11-01' = {
  name: nsgName
  location: location
  tags: tags
  properties: {
    securityRules: [
      {
        name: 'allow-http'
        properties: {
          priority: 1010
          protocol: 'Tcp'
          access: 'Allow'
          direction: 'Inbound'
          sourceAddressPrefix: '*'
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRange: '80'
        }
      }
    ]
  }
}

// 2. Virtuelles Netzwerk & Subnetz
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
          networkSecurityGroup: {
            id: nsg.id
          }
        }
      }
    ]
  }
}

// 3. Öffentliche IP (Standard, zonenredundant) für den Load Balancer
resource lbPublicIp 'Microsoft.Network/publicIPAddresses@2023-11-01' = {
  name: publicIpName
  location: location
  tags: tags
  sku: {
    name: 'Standard'
  }
  zones: [
    '1'
    '2'
    '3'
  ]
  properties: {
    publicIPAllocationMethod: 'Static'
  }
}

// 4. Azure Load Balancer (Standard)
resource loadBalancer 'Microsoft.Network/loadBalancers@2023-11-01' = {
  name: lbName
  location: location
  tags: tags
  sku: {
    name: 'Standard'
  }
  properties: {
    frontendIPConfigurations: [
      {
        name: 'LoadBalancerFrontEnd'
        properties: {
          publicIPAddress: {
            id: lbPublicIp.id
          }
        }
      }
    ]
    backendAddressPools: [
      {
        name: 'bepool'
      }
    ]
    probes: [
      {
        name: 'http-probe'
        properties: {
          protocol: 'Tcp'
          port: 80
          intervalInSeconds: 15
          numberOfProbes: 2
        }
      }
    ]
    loadBalancingRules: [
      {
        name: 'http-lb-rule'
        properties: {
          frontendIPConfiguration: {
            id: resourceId('Microsoft.Network/loadBalancers/frontendIPConfigurations', lbName, 'LoadBalancerFrontEnd')
          }
          backendAddressPool: {
            id: resourceId('Microsoft.Network/loadBalancers/backendAddressPools', lbName, 'bepool')
          }
          probe: {
            id: resourceId('Microsoft.Network/loadBalancers/probes', lbName, 'http-probe')
          }
          protocol: 'Tcp'
          frontendPort: 80
          backendPort: 80
          enableFloatingIP: false
          idleTimeoutInMinutes: 4
        }
      }
    ]
  }
}

// 5. Virtual Machine Scale Set (Zones 1, 2, 3 | Uniform)
resource vmss 'Microsoft.Compute/virtualMachineScaleSets@2024-03-01' = {
  name: vmssName
  location: location
  tags: tags
  zones: [
    '1'
    '2'
    '3'
  ]
  sku: {
    name: vmSku
    tier: 'Standard'
    capacity: defaultCapacity
  }
  properties: {
    orchestrationMode: 'Uniform'
    upgradePolicy: {
      mode: 'Manual'
    }
    virtualMachineProfile: {
      osProfile: {
        computerNamePrefix: 'skayavmss'
        adminUsername: adminUsername
        adminPassword: adminPassword
      }
      storageProfile: {
        imageReference: {
          publisher: 'MicrosoftWindowsServer'
          offer: 'WindowsServer'
          sku: '2025-datacenter-azure-edition'
          version: 'latest'
        }
        osDisk: {
          createOption: 'FromImage'
          caching: 'ReadWrite'
          managedDisk: {
            storageAccountType: 'Premium_LRS'
          }
        }
      }
      networkProfile: {
        networkInterfaceConfigurations: [
          {
            name: '${vmssName}-nic'
            properties: {
              primary: true
              networkSecurityGroup: {
                id: nsg.id
              }
              ipConfigurations: [
                {
                  name: 'ipconfig1'
                  properties: {
                    subnet: {
                      id: vnet.properties.subnets[0].id
                    }
                    loadBalancerBackendAddressPools: [
                      {
                        id: loadBalancer.properties.backendAddressPools[0].id
                      }
                    ]
                  }
                }
              ]
            }
          }
        ]
      }
      diagnosticsProfile: {
        bootDiagnostics: {
          enabled: false
        }
      }
    }
  }
}

// 6. Custom Autoscale (CPU > 70% -> +50% | CPU < 30% -> -50% | Min 2, Max 10)
resource autoscaleSetting 'Microsoft.Insights/autoscalesettings@2022-10-01' = {
  name: '${vmssName}-autoscale'
  location: location
  tags: tags
  properties: {
    enabled: true
    targetResourceUri: vmss.id
    profiles: [
      {
        name: 'Auto created default scale condition'
        capacity: {
          minimum: '2'
          maximum: '10'
          default: string(defaultCapacity)
        }
        rules: [
          {
            metricTrigger: {
              metricName: 'Percentage CPU'
              metricNamespace: 'microsoft.compute/virtualmachinescalesets'
              metricResourceUri: vmss.id
              timeGrain: 'PT1M'
              statistic: 'Average'
              timeWindow: 'PT10M'
              timeAggregation: 'Average'
              operator: 'GreaterThan'
              threshold: 70
            }
            scaleAction: {
              direction: 'Increase'
              type: 'PercentChangeCount'
              value: '50'
              cooldown: 'PT5M'
            }
          }
          {
            metricTrigger: {
              metricName: 'Percentage CPU'
              metricNamespace: 'microsoft.compute/virtualmachinescalesets'
              metricResourceUri: vmss.id
              timeGrain: 'PT1M'
              statistic: 'Average'
              timeWindow: 'PT10M'
              timeAggregation: 'Average'
              operator: 'LessThan'
              threshold: 30
            }
            scaleAction: {
              direction: 'Decrease'
              type: 'PercentChangeCount'
              value: '50'
              cooldown: 'PT5M'
            }
          }
        ]
      }
    ]
  }
}

@description('Ressourcen-ID des erstellten VM Scale Sets')
output vmssId string = vmss.id

@description('Öffentliche IP-Adresse des Load Balancers')
output loadBalancerPublicIp string = lbPublicIp.properties.ipAddress