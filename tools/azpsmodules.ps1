$toolsPath = "c:\labs\content\tools"
$logFilePath = Join-Path $toolsPath "azpsmodules.log"

$moduleName = "Az.Resources"
Write-Output "- Installing Az PowerShell Module..."
Install-Module $moduleName -SkipPublisherCheck -Force
Write-Output "- Finished Installing Az PowerShell Module..."