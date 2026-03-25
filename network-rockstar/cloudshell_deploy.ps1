
$rgName = 'rg-netrockstar'
New-AzResourceGroupDeployment -ResourceGroupName $rgName -TemplateFile .\network-rockstar\avm-netrockstar.bicep -verbose