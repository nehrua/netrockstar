
Connect-AzAccount -Environment AzureCloud -UseDeviceAuthentication

# only need to run once
Register-AzProviderFeature -FeatureName "EncryptionAtHost" -ProviderNamespace "Microsoft.Compute"
 
$rgName = 'rg-rockstar2'
New-AzResourceGroupDeployment -ResourceGroupName $rgName -TemplateFile .\network-rockstar\avm-netrockstar.bicep -verbose