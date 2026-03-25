connect-AzAccount -Environment AzureCloud -UseDeviceAuthentication

# VARIABLES
$onpremDns = '172.16.1.4'
$azureDns = '168.63.129.16'
$saName = 'sanetrockstar6elbanuad6w'
$rgName = 'rg-rockstar'
$PeBobName = 'pe-blob'
$PefileName = 'pe-file'

# VERIFY PRIVATE ENDPOINTS
Get-AzPrivateEndpoint -ResourceGroupName $rgName -Name $PeBobName | Select-Object Name, ProvisioningState, Subnet, PrivateLinkServiceConnections
Get-AzPrivateEndpoint -ResourceGroupName $rgName -Name $PefileName | Select-Object Name, ProvisioningState, Subnet, PrivateLinkServiceConnections

## Get the list of configured DNS Zones on the Server
Get-DnsServerZone | where-object {$_.ZoneType -eq "Forwarder"}
Get-DnsServerZone -Name 'onprem.local' | select *
Get-DnsServerZone -Name 'cloud.local' | select *
Get-DnsServerZone -Name 'blob.core.windows.net' | select *
Get-DnsServerZone -Name 'file.core.windows.net' | select *


## Validate that the DNS server can resolve Azure platform-specific DNS records
Resolve-DnsName vm-opdns.onprem.local -Server $azureDns -DnsOnly -v
Resolve-DnsName vm-op.onprem.local -Server $azureDns -DnsOnly
Resolve-DnsName vm-az1.cloud.local -Server $azureDns -DnsOnly
Resolve-DnsName vm-az2.cloud.local -Server $azureDns -DnsOnly

## Validate that the DNS server can resolve Azure platform-specific DNS records
Resolve-DnsName vm-opdns.onprem.local -Server $onpremDns -DnsOnly
Resolve-DnsName vm-op.onprem.local -Server $onpremDns -DnsOnly
Resolve-DnsName vm-az1.cloud.local -Server $onpremDns -DnsOnly
Resolve-DnsName vm-az2.cloud.local -Server $onpremDns -DnsOnly

# DNS Validation
nslookup "$saName.blob.core.windows.net"
nslookup "$saName.file.core.windows.net"



# # DNS SERVER
# Get-Service -Name DNS -ErrorAction SilentlyContinue | Select-Object Name, Status, StartType
# Get-Module -ListAvailable DnsServer

# ## Validate DNS Server functionality by querying the local DNS server
# Test-DnsServer -IPAddress $dnsServer

# ## Validate Forwarder and Root Hints configuration
# Test-DnsServer -IPAddress $dnsServer -Context Forwarder
# Test-DnsServer -IPAddress $dnsServer -Context RootHints

# ## Get the list of configured forwarders to validate that the on-prem DNS server is forwarding queries to the correct upstream DNS servers 
# Get-DnsServerForwarder


# ## Validate that the DNS server can resolve specific zone names (e.g., onprem.local)
# Test-DnsServer -IPAddress $dnsServer -ZoneName "onprem.local"

# ## Get DNS server statistics to check for query counts, forwarder usage, etc.
# Get-DnsServerStatistics -ZoneName "onprem.local"



# ## If you have a VM in the on-premises environment, validate that it can resolve names through the on-prem DNS server
# Resolve-DnsName vm01.corp.internal -Server <your-windows-dns-ip> -DnsOnly

# ## Validate that the local resolver on the DNS server can resolve names
# Resolve-DnsName vm01.corp.internal -DnsOnly

# #####################################################################################
# # CLIENT
# $dnsServer = "10.0.1.4" 

# Get-DnsClientServerAddress -AddressFamily IPv4 

# ## Validate DNS resolution using the default resolver
# Resolve-DnsName -Name www.microsoft.com -DnsOnly

# ## Validate DNS resolution using the custom resolver (vm-onprem-dns)
# Resolve-DnsName -Name www.microsoft.com -Server $dnsServer -DnsOnly

# ## Query Azure platform-specific DNS records to validate resolution through the Azure-provided DNS server
# Resolve-DnsName -Name "<some-private-record.yourzone>" -Server 168.63.129.16 -DnsOnly

# ## Validate connectivity to the DNS server on port 53
# Test-NetConnection -ComputerName $dnsServer -Port 53

Clear-DnsClientCache


####################################################################
# # PRIVATE ENDPOINT TEST VALIDATION
# $saName = 'stnetrockstaruuoy2zuc7kz'
# $rgName = 'rg-rockstar'
# $PeBobName = 'pe-blob'
# $PefileName = 'pe-file'


