# Builds the zip for players: release\T-Defilade-Mods-<release\VERSION>.zip
$ErrorActionPreference = 'Stop'
$version = (Get-Content -Raw "$PSScriptRoot\release\VERSION").Trim()
# The game's main menu shows this one.
if ((Get-Content -Raw "$PSScriptRoot\packages\core\files\dfl\RELEASE").Trim() -ne $version) { throw "packages\core\files\dfl\RELEASE doesn't say $version" }
$name = "T-Defilade-Mods-$version"
$stage = Join-Path $PSScriptRoot "build\$name"
if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
New-Item -ItemType Directory -Force -Path "$stage\hook" | Out-Null
Copy-Item "$PSScriptRoot\release\LAUNCHER.bat", "$PSScriptRoot\launcher.ps1", "$PSScriptRoot\update.ps1", "$PSScriptRoot\release\VERSION", "$PSScriptRoot\LICENSE", "$PSScriptRoot\release\INSTALL.bat", "$PSScriptRoot\release\UNINSTALL.bat", "$PSScriptRoot\release\README.txt", "$PSScriptRoot\defilade-mod.ps1" $stage
Copy-Item "$PSScriptRoot\hook\hook.c" "$stage\hook"
Copy-Item "$PSScriptRoot\packages" $stage -Recurse
$zip = Join-Path $PSScriptRoot "release\$name.zip"
Compress-Archive -LiteralPath $stage -DestinationPath $zip -Force
Get-FileHash -LiteralPath $zip -Algorithm SHA256 | Format-List Hash, Path
