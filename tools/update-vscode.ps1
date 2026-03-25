$url = "https://update.code.visualstudio.com/latest/win32-x64/stable"
$output = "C:\Labs\Content\tools\VSCodeSetup.exe"  

Write-Output "Downloading Visual Studio Code..."
Invoke-WebRequest -Uri $url -OutFile $output
Write-Output "Download complete."  

Write-Output "Updating Visual Studio Code to the latest release..."
Start-Process -FilePath $output -ArgumentList "/VERYSILENT /MERGETASKS=!runcode" -NoNewWindow -Wait
Write-Output "Installation complete."  

Write-Output "Cleaning up..."
Remove-Item $output
Write-Output "Update process finished." 
