# Compiles hook\hook.c into the payload. Needs Visual Studio with the C++ tools.
$ErrorActionPreference = 'Stop'
$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
$vs = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if (-not $vs) { throw 'Visual Studio C++ tools were not found.' }
$obj = Join-Path $PSScriptRoot 'build'
New-Item -ItemType Directory -Force -Path $obj | Out-Null
$out = Join-Path $PSScriptRoot 'packages\core\files\libgodotsteam.windows.template_release.x86_64.dll'
$bat = Join-Path $obj 'cl.bat'
@"
@call "$vs\VC\Auxiliary\Build\vcvars64.bat" >nul || exit /b 1
@cl /nologo /utf-8 /std:c11 /O2 /W4 /WX /wd4152 /D_CRT_SECURE_NO_WARNINGS /MT /LD "$PSScriptRoot\hook\hook.c" /Fo"$obj\\" /Fe"$out" /link /Brepro /IMPLIB:"$obj\hook.lib"
"@ | Set-Content -LiteralPath $bat -Encoding ascii
& $env:ComSpec /c $bat
if ($LASTEXITCODE) { throw 'The build failed.' }
Get-FileHash -LiteralPath $out -Algorithm SHA256 | Format-List Hash, Path
