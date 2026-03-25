targetScope = 'resourceGroup'

@description('Azure region')
param location string = resourceGroup().location

@description('On-premises VNet name')
param onPremVnetName string = 'vnet-onprem'

@description('Cloud Hub VNet name')
param hubVNetName string = 'vnet-cloud-hub'

@description('Cloud Spoke VNet name')
param spokeVnetName string = 'vnet-cloud-spoke'

@description('Address space for VNet onprem')
param onPremVnetAddressPrefixes array = [
  '172.16.0.0/16'
]

@description('Address space for Hub VNet')
param hubVNetAddressPrefixes array = [
  '10.0.0.0/16'
]

@description('Address space for Cloud Spoke VNet')
param spokeVnetAddressPrefixes array = [
  '10.50.0.0/16'
]

@description('Default subnet prefix for OnPrem VNet')
param onPremVnetSubnetPrefix string = '172.16.1.0/24'

@description('Default subnet prefix for Cloud Spoke VNet')
param spokeVnetSubnetPrefix string = '10.50.1.0/24'

@description('Default subnet prefix for Hub VNet')
param hubVNetSubnetPrefix string = '10.0.1.0/24'

@description('VM admin username')
param vmAdminUsername string = 'ladmin'

@description('VM size - low end general purpose')
param vmSize string = 'Standard_D2s_v6'  // Standard_D2_v5 and Standard_D2s_v6 for MDX

var keyVaultName = 'kv-netrockstar-${take(uniqueString(resourceGroup().id), 3)}'

@description('Key Vault secret name for VM admin password')
param vmAdminSecretName string = 'vm-local-admin-password'

@secure()
@description('VM admin password - will be stored in Key Vault and passed securely to VMs at deployment time. If not provided, a random password will be generated.')
param vmAdminPassword string = '${uniqueString(newGuid())}!Ab${take(newGuid(), 8)}'


// --------------------
// Network Security Groups for default subnets
// --------------------
module nsgCloud 'br/public:avm/res/network/network-security-group:0.5.0' = {
  name: 'deploy-nsg-cloud-default'
  params: {
    name: 'nsg-cloud-default'
    location: location
    enableTelemetry: true
  }
}

module nsgOnprem 'br/public:avm/res/network/network-security-group:0.5.0' = {
  name: 'deploy-nsg-onprem-default'
  params: {
    name: 'nsg-onprem-default'
    location: location
    enableTelemetry: true
  }
}

// --------------------
// Deploy Cloud Spoke VNet first (so we can pass its resourceId to OnPrem VNet peering)
// --------------------
module spokeVnet 'br/public:avm/res/network/virtual-network:0.7.2' = {
  name: 'deploy-vnet-spoke'
  params: {
    name: spokeVnetName
    location: location
    addressPrefixes: spokeVnetAddressPrefixes
    subnets: [
      {
        name: 'default'
        addressPrefix: spokeVnetSubnetPrefix
        networkSecurityGroupResourceId: nsgCloud.outputs.resourceId
      }
    ]
    dnsServers: [
      '10.0.3.4'   // DNS resolver inbound endpoint in hub VNet
    ]
    // optional AVM telemetry
    enableTelemetry: true
  }
}

// --------------------
// Deploy OnPrem VNet (no direct peering to Cloud Spoke VNet)
// --------------------
module onPremVnet 'br/public:avm/res/network/virtual-network:0.7.2' = {
  name: 'deploy-vnet-a'
  params: {
    name: onPremVnetName
    location: location
    addressPrefixes: onPremVnetAddressPrefixes
    subnets: [
      {
        name: 'default'
        addressPrefix: onPremVnetSubnetPrefix
        networkSecurityGroupResourceId: nsgOnprem.outputs.resourceId
      }
    ]
    dnsServers: [
      '172.16.1.4'   // Pointing to the Windows DNS server we'll set up on the vm-onprem Vnet
    ]
    enableTelemetry: true
  }
}

// --------------------
// Deploy Hub VNet + peering to OnPrem VNet and Cloud Spoke VNet
// --------------------
module hubVNet 'br/public:avm/res/network/virtual-network:0.7.2' = {
  name: 'deploy-vnet-cloud-hub'
  params: {
    name: hubVNetName
    location: location
    addressPrefixes: hubVNetAddressPrefixes
    subnets: [
      {
        name: 'default'
        addressPrefix: hubVNetSubnetPrefix
      }
      {
        name: 'snet-dns-inbound'
        addressPrefix: '10.0.3.0/28'
        delegation: 'Microsoft.Network/dnsResolvers'
      }
      {
        name: 'snet-dns-outbound'
        addressPrefix: '10.0.4.0/28'
        delegation: 'Microsoft.Network/dnsResolvers'
      }
      {
        name: 'AzureBastionSubnet'
        addressPrefix: '10.0.2.0/26'
      }
    ]
    dnsServers: [
      '10.0.3.4'   // DNS resolver inbound endpoint in hub VNet
    ]

    peerings: [
      {
        // Hub -> OnPrem VNet (onprem)
        remoteVirtualNetworkResourceId: onPremVnet.outputs.resourceId
        allowVirtualNetworkAccess: true
        allowForwardedTraffic: true
        allowGatewayTransit: false
        useRemoteGateways: false
        remotePeeringEnabled: true
        remotePeeringAllowVirtualNetworkAccess: true
        remotePeeringAllowForwardedTraffic: true
        remotePeeringAllowGatewayTransit: false
        remotePeeringUseRemoteGateways: false
      }
      {
        // Hub -> Cloud Spoke VNet (cloud)
        remoteVirtualNetworkResourceId: spokeVnet.outputs.resourceId
        allowVirtualNetworkAccess: true
        allowForwardedTraffic: true
        allowGatewayTransit: false
        useRemoteGateways: false
        remotePeeringEnabled: true
        remotePeeringAllowVirtualNetworkAccess: true
        remotePeeringAllowForwardedTraffic: true
        remotePeeringAllowGatewayTransit: false
        remotePeeringUseRemoteGateways: false
      }
    ]

    enableTelemetry: true
  }
}

// Helpful outputs
output onPremVnetId string = onPremVnet.outputs.resourceId
output spokeVnetId string = spokeVnet.outputs.resourceId
output hubVNetId string = hubVNet.outputs.resourceId
output nsgOnpremId string = nsgOnprem.outputs.resourceId
output nsgCloudId string = nsgCloud.outputs.resourceId

// --------------------
// Key Vault for VM admin password
// --------------------
resource uami 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: 'myIdentity-${uniqueString(resourceGroup().id)}'
  location: resourceGroup().location
}

module keyVault 'br/public:avm/res/key-vault/vault:0.10.0' = {
  name: 'deploy-kv'
  params: {
    name: keyVaultName
    location: location
    enableTelemetry: true
    enablePurgeProtection: false
    enableSoftDelete: false
    enableRbacAuthorization: false
    accessPolicies: [
        {
          tenantId: tenant().tenantId
          objectId: uami.properties.principalId
          permissions: {
            secrets: [
              'get'
              'set'
              'list'
            ]
          }
        }
        {
          tenantId: tenant().tenantId
          objectId: '63e3f821-906d-4978-ad76-93ef066b384b'     // 434d5ac7-1a17-42a5-aef4-231fbc9e3bae or 63e3f821-906d-4978-ad76-93ef066b384b for MDX
          permissions: {
            secrets: [
              'get'
              'set'
              'list'
            ]
          }
        }
    ]
  }
}


module kvsecret 'br/public:avm/res/key-vault/vault/secret:0.1.0' = {
  params: {
    keyVaultName: keyVaultName
    name: vmAdminSecretName
    value: vmAdminPassword
  }
  dependsOn: [
    keyVault
  ]
}

// We need an existing resource handle to call getSecret().
// getSecret is used to pass a Key Vault secret value into a secure parameter during deployment. [2](https://learn.microsoft.com/en-us/azure/azure-resource-manager/bicep/key-vault-parameter)[10](https://stackoverflow.com/questions/69461223/retrieve-a-secret-from-keyvault-in-bicep-and-use-as-input-for-synapse-workspace)
resource kvRef 'Microsoft.KeyVault/vaults@2025-05-01' existing = {
  name: keyVaultName
  dependsOn: [
    kvsecret
  ]
}


// --------------------
// Deploy Virtual Machines to each subnet
// --------------------
module vmOpDNS 'br/public:avm/res/compute/virtual-machine:0.11.0' = {
  name: 'deploy-vm-dns'
  params: {
    name: 'vm-opdns'
    location: location
    managedIdentities: {
      userAssignedResourceIds: [
        uami.id
      ]
    }
    adminUsername: vmAdminUsername
    adminPassword: kvRef.getSecret(vmAdminSecretName)   // getSecret is the supported approach to pass KV secrets into secure parameters. [2](https://learn.microsoft.com/en-us/azure/azure-resource-manager/bicep/key-vault-parameter)[10](https://stackoverflow.com/questions/69461223/retrieve-a-secret-from-keyvault-in-bicep-and-use-as-input-for-synapse-workspace)
    imageReference: {
      publisher: 'MicrosoftWindowsServer'
      offer: 'WindowsServer'
      sku: '2022-datacenter-azure-edition-core'
      version: 'latest'
    }
    osType: 'Windows'
    vmSize: vmSize
    zone: 0
    osDisk: {
      caching: 'ReadWrite'
      createOption: 'FromImage'
      deleteOption: 'Delete'
      diskSizeGB: 127
      managedDisk: {
        storageAccountType: 'Standard_LRS'
      }
    }
    nicConfigurations: [
      {
        nicSuffix: '-nic'
        deleteOption: 'Delete'
        ipConfigurations: [
          {
            name: 'ipconfig1'
            subnetResourceId: '${onPremVnet.outputs.resourceId}/subnets/default'
          }
        ]
      }
    ]
    enableTelemetry: true
  }
}

// --------------------
// Install DNS Server role and configure conditional forwarder on vm-onprem-dns
// --------------------
resource vmOnpremDnsRef 'Microsoft.Compute/virtualMachines@2024-07-01' existing = {
  name: 'vm-opdns'
}

resource installAndConfigureDns 'Microsoft.Compute/virtualMachines/runCommands@2024-07-01' = {
  parent: vmOnpremDnsRef
  name: 'install-and-configure-dns'
  location: location
  properties: {
    source: {
      script: 'Install-WindowsFeature -Name DNS -IncludeManagementTools; Set-NetFirewallProfile -Profile Public -Enabled False; Add-DnsServerConditionalForwarderZone -Name "onprem.local" -MasterServers "168.63.129.16" -PassThru; Add-DnsServerConditionalForwarderZone -Name "cloud.local" -MasterServers "10.0.3.4" -PassThru; Add-DnsServerConditionalForwarderZone -Name "blob.core.windows.net" -MasterServers "10.0.3.4" -PassThru; Add-DnsServerConditionalForwarderZone -Name "file.core.windows.net" -MasterServers "10.0.3.4" -PassThru'
    }
  }
  dependsOn: [
    vmOpDNS
  ]
}

module vmOp 'br/public:avm/res/compute/virtual-machine:0.11.0' = {
  name: 'deploy-vm-a'
  params: {
    name: 'vm-op' 
    location: location
    managedIdentities: {
      userAssignedResourceIds: [
        uami.id
      ]
    }
    adminUsername: vmAdminUsername
    adminPassword: vmAdminPassword
    imageReference: {
      publisher: 'MicrosoftWindowsServer'
      offer: 'WindowsServer'
      sku: '2022-datacenter-azure-edition-core'
      version: 'latest'
    }
    osType: 'Windows'
    vmSize: vmSize
    zone: 0
    osDisk: {
      caching: 'ReadWrite'
      createOption: 'FromImage'
      deleteOption: 'Delete'
      diskSizeGB: 127
      managedDisk: {
        storageAccountType: 'Standard_LRS'
      }
    }
    nicConfigurations: [
      {
        nicSuffix: '-nic'
        deleteOption: 'Delete'
        ipConfigurations: [
          {
            name: 'ipconfig1'
            subnetResourceId: '${onPremVnet.outputs.resourceId}/subnets/default'
          }
        ]
      }
    ]
    enableTelemetry: true
  }
  dependsOn: [
    vmOpDNS
  ]
}

module vmAz1 'br/public:avm/res/compute/virtual-machine:0.11.0' = {
  name: 'deploy-vm-b'
  params: {
    name: 'vm-az1'
    location: location
    managedIdentities: {
      userAssignedResourceIds: [
        uami.id
      ]
    }
    adminUsername: vmAdminUsername
    adminPassword: vmAdminPassword
    imageReference: {
      publisher: 'MicrosoftWindowsServer'
      offer: 'WindowsServer'
      sku: '2022-datacenter-azure-edition-core'
      version: 'latest'
    }
    osType: 'Windows'
    vmSize: vmSize
    zone: 0
    osDisk: {
      caching: 'ReadWrite'
      createOption: 'FromImage'
      deleteOption: 'Delete'
      diskSizeGB: 127
      managedDisk: {
        storageAccountType: 'Standard_LRS'
      }
    }
    nicConfigurations: [
      {
        nicSuffix: '-nic'
        deleteOption: 'Delete'
        ipConfigurations: [
          {
            name: 'ipconfig1'
            subnetResourceId: '${spokeVnet.outputs.resourceId}/subnets/default'
          }
        ]
      }
    ]
    enableTelemetry: true
  }
}

module vmAz2 'br/public:avm/res/compute/virtual-machine:0.11.0' = {
  name: 'deploy-vm-c'
  params: {
    name: 'vm-az2'
    location: location
    managedIdentities: {
      userAssignedResourceIds: [
        uami.id
      ]
    }
    adminUsername: vmAdminUsername
    adminPassword: vmAdminPassword
    imageReference: {
      publisher: 'MicrosoftWindowsServer'
      offer: 'WindowsServer'
      sku: '2022-datacenter-azure-edition-core'
      version: 'latest'
    }
    osType: 'Windows'
    vmSize: vmSize
    zone: 0
    osDisk: {
      caching: 'ReadWrite'
      createOption: 'FromImage'
      deleteOption: 'Delete'
      diskSizeGB: 127
      managedDisk: {
        storageAccountType: 'Standard_LRS'
      }
    }
    nicConfigurations: [
      {
        nicSuffix: '-nic'
        deleteOption: 'Delete'
        ipConfigurations: [
          {
            name: 'ipconfig1'
            subnetResourceId: '${spokeVnet.outputs.resourceId}/subnets/default'
          }
        ]
      }
    ]
    enableTelemetry: true
  }
  dependsOn: [
    vmAz1
  ]
}

resource vmOnpremRef 'Microsoft.Compute/virtualMachines@2024-07-01' existing = {
  name: 'vm-op'
}

resource disableFwOnprem 'Microsoft.Compute/virtualMachines/runCommands@2024-07-01' = {
  parent: vmOnpremRef
  name: 'disable-fw-public'
  location: location
  properties: {
    source: {
      script: 'Set-NetFirewallProfile -Profile Public -Enabled False'
    }
  }
  dependsOn: [
    vmOp
  ]
}

resource vmAzureRef 'Microsoft.Compute/virtualMachines@2024-07-01' existing = {
  name: 'vm-az1'
}

resource disableFwAzure 'Microsoft.Compute/virtualMachines/runCommands@2024-07-01' = {
  parent: vmAzureRef
  name: 'disable-fw-public'
  location: location
  properties: {
    source: {
      script: 'Set-NetFirewallProfile -Profile Public -Enabled False'
    }
  }
  dependsOn: [
    vmAz1
  ]
}

resource vmAzure1Ref 'Microsoft.Compute/virtualMachines@2024-07-01' existing = {
  name: 'vm-az2'
}

resource disableFwAzure1 'Microsoft.Compute/virtualMachines/runCommands@2024-07-01' = {
  parent: vmAzure1Ref
  name: 'disable-fw-public'
  location: location
  properties: {
    source: {
      script: 'Set-NetFirewallProfile -Profile Public -Enabled False'
    }
  }
  dependsOn: [
    vmAz2
  ]
}

// --------------------
// Azure Private DNS Zone - onprem.local
// --------------------
module OnprenmPrivateDnsZone 'br/public:avm/res/network/private-dns-zone:0.6.0' = {
  name: 'deploy-dns-zone-onprem'
  params: {
    name: 'onprem.local'
    location: 'global'
    virtualNetworkLinks: [
      {
        virtualNetworkResourceId: onPremVnet.outputs.resourceId
        registrationEnabled: true
      }
    ]
    enableTelemetry: true
  }
}

// // DNS Zone outputs
// output OnpremPrivateDnsZoneId string = OnpremPrivateDnsZone.outputs.resourceId
// output OnpremPrivateDnsZoneName string = OnpremPrivateDnsZone.outputs.name

// --------------------
// Azure Private DNS Zone - cloud.local
// --------------------
module CloudPrivateDnsZone 'br/public:avm/res/network/private-dns-zone:0.6.0' = {
  name: 'deploy-dns-zone-cloud'
  params: {
    name: 'cloud.local'
    location: 'global'
    virtualNetworkLinks: [
      {
        virtualNetworkResourceId: spokeVnet.outputs.resourceId
        registrationEnabled: true
      }
      {
        virtualNetworkResourceId: hubVNet.outputs.resourceId
        registrationEnabled: false
      }
    ]
    enableTelemetry: true
  }
}

// // DNS Zone outputs
// output CloudPrivateDnsZoneId string = CloudPrivateDnsZone.outputs.resourceId
// output CloudPrivateDnsZoneName string = CloudPrivateDnsZone.outputs.name

// --------------------
// Azure Bastion - Basic SKU
// --------------------
module bastionHost 'br/public:avm/res/network/bastion-host:0.8.2' = {
  params: {
    name: 'bas-hub'
    virtualNetworkResourceId: hubVNet.outputs.resourceId
    location: location
    skuName: 'Basic'
    enableTelemetry: true
  }
}

// --------------------
// Azure Private DNS Resolver
// --------------------
module dnsResolver 'br/public:avm/res/network/dns-resolver:0.5.6' = {
  params: {
    name: 'dnspr-hub'
    virtualNetworkResourceId: hubVNet.outputs.resourceId
    location: location
    inboundEndpoints: [
      {
        name: 'inbound-endpoint'
        subnetResourceId: '${hubVNet.outputs.resourceId}/subnets/snet-dns-inbound'
      }
    ]
    outboundEndpoints: [
      {
        name: 'outbound-endpoint'
        subnetResourceId: '${hubVNet.outputs.resourceId}/subnets/snet-dns-outbound'
      }
    ]
    enableTelemetry: true
  }
}

// --------------------
// DNS Forwarding Ruleset - forward onprem.local to on-prem DNS (172.16.1.4)
// --------------------
resource dnsResolverRef 'Microsoft.Network/dnsResolvers@2022-07-01' existing = {
  name: 'dnspr-hub'
  dependsOn: [
    dnsResolver
  ]
}

resource outboundEndpointRef 'Microsoft.Network/dnsResolvers/outboundEndpoints@2022-07-01' existing = {
  parent: dnsResolverRef
  name: 'outbound-endpoint'
}

module dnsForwardingRuleset 'br/public:avm/res/network/dns-forwarding-ruleset:0.5.0' = {
  name: 'deploy-dns-forwarding-ruleset'
  params: {
    name: 'dnsfrs-hub'
    location: location
    dnsForwardingRulesetOutboundEndpointResourceIds: [
      outboundEndpointRef.id
    ]
    forwardingRules: [
      {
        name: 'fwd-onprem-local'
        domainName: 'onprem.local.'
        targetDnsServers: [
          {
            ipAddress: '172.16.1.4'
            port: 53
          }
        ]
        forwardingRuleState: 'Enabled'
      }
    ]
    virtualNetworkLinks: [
      {
        virtualNetworkResourceId: hubVNet.outputs.resourceId
      }
      {
        virtualNetworkResourceId: spokeVnet.outputs.resourceId
      }
    ]
    enableTelemetry: true
  }
}

// Bastion & DNS Resolver outputs
output bastionHostId string = bastionHost.outputs.resourceId
output bastionHostName string = bastionHost.outputs.name
output dnsResolverId string = dnsResolver.outputs.resourceId
output dnsResolverName string = dnsResolver.outputs.name
output dnsForwardingRulesetId string = dnsForwardingRuleset.outputs.resourceId
output dnsForwardingRulesetName string = dnsForwardingRuleset.outputs.name

// --------------------
// Storage Account with Private Endpoints for Blob and File
// --------------------
module storageAccount 'br/public:avm/res/storage/storage-account:0.15.0' = {
  name: 'deploy-storage-account'
  params: {
    name: take('sanetrockstar${uniqueString(resourceGroup().id)}', 24)
    location: location
    kind: 'StorageV2'
    skuName: 'Standard_LRS'
    publicNetworkAccess: 'Disabled'
    networkAcls: {
      defaultAction: 'Deny'
      bypass: 'AzureServices'
    }
    privateEndpoints: [
      {
        name: 'pe-blob'
        service: 'blob'
        subnetResourceId: '${spokeVnet.outputs.resourceId}/subnets/default'
        privateDnsZoneGroup: {
          privateDnsZoneGroupConfigs: [
            {
              privateDnsZoneResourceId: privateDnsZoneBlob.outputs.resourceId
            }
          ]
        }
      }
      {
        name: 'pe-file'
        service: 'file'
        subnetResourceId: '${spokeVnet.outputs.resourceId}/subnets/default'
        privateDnsZoneGroup: {
          privateDnsZoneGroupConfigs: [
            {
              privateDnsZoneResourceId: privateDnsZoneFile.outputs.resourceId
            }
          ]
        }
      }
    ]
    blobServices: {
      containers: [
        {
          name: 'scripts'
          publicAccess: 'None'
        }
        {
          name: 'logs'
          publicAccess: 'None'
        }
      ]
    }
    enableTelemetry: true
  }
}

// --------------------
// Private DNS Zone - Blob
// --------------------
module privateDnsZoneBlob 'br/public:avm/res/network/private-dns-zone:0.6.0' = {
  name: 'deploy-dns-zone-blob'
  params: {
    name: 'privatelink.blob.${environment().suffixes.storage}'
    location: 'global'
    virtualNetworkLinks: [
      {
        virtualNetworkResourceId: hubVNet.outputs.resourceId
        registrationEnabled: false
      }
    ]
    enableTelemetry: true
  }
}

// --------------------
// Private DNS Zone - File
// --------------------
module privateDnsZoneFile 'br/public:avm/res/network/private-dns-zone:0.6.0' = {
  name: 'deploy-dns-zone-file'
  params: {
    name: 'privatelink.file.${environment().suffixes.storage}'
    location: 'global'
    virtualNetworkLinks: [
      {
        virtualNetworkResourceId: hubVNet.outputs.resourceId
        registrationEnabled: false
      }
    ]
    enableTelemetry: true
  }
}

// Storage outputs
output storageAccountId string = storageAccount.outputs.resourceId
output storageAccountName string = storageAccount.outputs.name
