
Connect-AzAccount -UseDeviceAuthentication

# only need to run once
Register-AzProviderFeature -FeatureName "EncryptionAtHost" -ProviderNamespace "Microsoft.Compute"

$resourceGroupName = "rg-avm-netrockstar"
New-AzResourceGroupDeployment -ResourceGroupName $resourceGroupName -TemplateFile .\network-rockstar\avm-netrockstar.bicep -verbose