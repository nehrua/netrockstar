
param([Parameter(Mandatory=$true)][string] $rgName)
New-AzResourceGroupDeployment -ResourceGroupName $rgName -TemplateFile .\network-rockstar\avm-netrockstar.bicep -verbose