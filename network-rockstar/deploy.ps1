
Connect-AzAccount -Environment AzureCloud -UseDeviceAuthentication

$rgName = 'rg-rockstar2'
New-AzResourceGroupDeployment -ResourceGroupName $rgName -TemplateFile .\network-rockstar\avm-netrockstar.bicep -verbose