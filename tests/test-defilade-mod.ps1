# Runs defilade-mod.ps1 against a fake Steam library in a temp folder. Never touches the real game.
Set-StrictMode -Version 2
$ErrorActionPreference = 'Stop'
$tool = Join-Path (Split-Path $PSScriptRoot) 'defilade-mod.ps1'
$root = Join-Path ([IO.Path]::GetTempPath()) ("defilade-test-" + [guid]::NewGuid().ToString('N'))
$game = "$root\steamapps\common\Defilade"
$state = "$root\state"
$pay = "$root\payload"
$dll = "$game\steam.dll"
$script:failed = 0

function Put($Path, $Text) {
    New-Item -ItemType Directory -Force -Path (Split-Path $Path) | Out-Null
    [IO.File]::WriteAllText($Path, $Text)
}
function Text($Path) { if (Test-Path -LiteralPath $Path) { [IO.File]::ReadAllText($Path) } else { '<none>' } }
function Set-Build($Id) { Put "$root\steamapps\appmanifest_5246700.acf" "`"buildid`"  `"$Id`"" }
function Check($Name, $Ok) {
    if ($Ok) { Write-Host "PASS $Name" } else { Write-Host "FAIL $Name"; $script:failed++ }
}
function Tool { param([string]$Action, [hashtable]$More = @{}) & $tool $Action -GameDir $game -StateDir $state @More 6>$null 3>$null }
function Fails([scriptblock]$Do, $Like) {
    try { & $Do; $false } catch { $_.Exception.Message -like $Like }
}
function Reset {
    if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force }
    Set-Build 100
    Put "$game\Defilade.exe" 'exe'; Put "$game\Defilade.pck" 'pck'; Put $dll 'original'
    Put "$pay\payload.json" '{"id":"test","name":"Test","version":"1.0.0","supportedBuilds":["100","101"]}'
    Put "$pay\files\steam.dll" 'hook'; Put "$pay\files\mods\four\main.gd" 'mod'
}
$P = @{ Payload = $pay }

try {
    Reset; Tool install $P
    Check 'install replaces and adds files' ((Text $dll) -eq 'hook' -and (Text "$game\mods\four\main.gd") -eq 'mod')
    Tool uninstall
    Check 'uninstall restores the original' ((Text $dll) -eq 'original')
    Check 'uninstall removes added files and folders' (-not (Test-Path "$game\mods"))

    Reset; Tool install $P; Tool install $P; Tool uninstall
    Check 'installing twice keeps the real original' ((Text $dll) -eq 'original')

    Reset; Tool install $P; Put $dll 'steam-update'; Set-Build 101; Tool uninstall
    Check 'uninstall never puts an old file over an updated one' ((Text $dll) -eq 'steam-update')

    Reset; Tool install $P; Put $dll 'steam-update'; Set-Build 101; Tool repair
    Check 'repair reinstalls after an update' ((Text $dll) -eq 'hook')
    Tool uninstall
    Check 'uninstall after repair gives the updated file' ((Text $dll) -eq 'steam-update')

    Reset; Tool install $P; Put "$game\mods\other\main.gd" 'someone else'; Put "$game\mods\four\main.gd" 'edited'; Tool uninstall
    Check 'other mods and edited files are kept' ((Text "$game\mods\other\main.gd") -eq 'someone else' -and (Text "$game\mods\four\main.gd") -eq 'edited')

    Reset; Put "$pay\payload.json" '{"id":"test","name":"Test","version":"1.0.0","supportedBuilds":["100","101"],"keepOriginalAs":{"steam.dll":"kept.dll"}}'
    Tool install $P; Tool install $P
    Check 'the replaced file is kept under its other name' ((Text $dll) -eq 'hook' -and (Text "$game\kept.dll") -eq 'original')
    Put $dll 'steam-update'; Set-Build 101; Tool repair
    Check 'repair keeps the updated file under its other name' ((Text $dll) -eq 'hook' -and (Text "$game\kept.dll") -eq 'steam-update')
    Tool uninstall
    Check 'uninstall removes the kept copy' ((Text $dll) -eq 'steam-update' -and -not (Test-Path "$game\kept.dll"))

    $plug = "$root\plugin"; $both = @{ Payload = @($pay, $plug) }
    function Reset-Two {
        Reset
        Put "$plug\payload.json" '{"id":"plug","name":"Plug","version":"1.0.0","supportedBuilds":["100","101"],"requires":["test"]}'
        Put "$plug\files\mods\plug\main.gd" 'plug'
    }
    Reset-Two; Tool install $both; Tool uninstall @{ Id = 'plug' }
    Check 'removing a plugin keeps the core' ((Text $dll) -eq 'hook' -and (Text "$game\mods\four\main.gd") -eq 'mod' -and -not (Test-Path "$game\mods\plug"))
    Reset-Two; Tool install $both; Put "$pay\files\steam.dll" 'hook2'; Tool install $P
    Check 'updating the core keeps the plugin' ((Text $dll) -eq 'hook2' -and (Text "$game\mods\plug\main.gd") -eq 'plug')
    Check 'the core stays while a plugin needs it' ((Fails { Tool uninstall @{ Id = 'test' } } '*needs test*') -and (Text $dll) -eq 'hook2')
    Tool uninstall
    Check 'removing everything leaves nothing' ((Text $dll) -eq 'original' -and -not (Test-Path "$game\mods"))
    Reset-Two; Tool install $both; Put $dll 'steam-update'; Set-Build 101; Tool repair
    Check 'repair puts every package back' ((Text $dll) -eq 'hook' -and (Text "$game\mods\plug\main.gd") -eq 'plug')
    Tool uninstall
    Check 'and removes cleanly after' ((Text $dll) -eq 'steam-update' -and -not (Test-Path "$game\mods"))
    Reset-Two
    Check 'a plugin without its core is refused' ((Fails { Tool install @{ Payload = $plug } } '*needs test*') -and -not (Test-Path "$game\mods"))
    Reset-Two; Put "$plug\files\steam.dll" 'other'
    Check 'two packages with one file are refused' ((Fails { Tool install $both } '*both have*') -and (Text $dll) -eq 'original')

    Reset-Two; Put "$plug\files\dfl\plugins\plug\main.gd" 'plug'; $offFile = "$game\dfl\plugins\plug\OFF"
    function State { (& $tool status -Json -GameDir $game -StateDir $state) -join "`n" | ConvertFrom-Json }
    Check 'status as data, with nothing installed' ((State).build -eq '100' -and @((State).installed).Count -eq 0)
    Tool install $both; Tool disable @{ Id = 'plug' }
    $s = (State).installed | Where-Object { $_.id -eq 'plug' }
    Check 'a plugin can be turned off' ((Test-Path $offFile) -and $s.plugin -and -not $s.on -and -not @($s.broken).Count)
    Tool install $both
    Check 'an update leaves it off' (Test-Path $offFile)
    Tool enable @{ Id = 'plug' }
    Check 'and on again' (-not (Test-Path $offFile) -and ((State).installed | Where-Object { $_.id -eq 'plug' }).on)
    Check 'the core has no switch' (Fails { Tool disable @{ Id = 'test' } } "*can't be turned off*")
    Put $dll 'steam-update'
    Check 'status names a changed file' (@(((State).installed | Where-Object { $_.id -eq 'test' }).broken) -contains 'steam.dll')
    Put $dll 'hook'; Tool disable @{ Id = 'plug' }; Tool uninstall
    Check 'removing one that is off leaves nothing' (-not (Test-Path "$game\dfl") -and (Text $dll) -eq 'original')

    # top requires plug, which requires test
    function Reset-Three {
        Reset-Two; Put "$plug\files\dfl\plugins\plug\main.gd" 'plug'
        Put "$root\top\payload.json" '{"id":"top","name":"Top","version":"1.0.0","supportedBuilds":["100","101"],"requires":["test","plug"]}'
        Put "$root\top\files\dfl\plugins\top\main.gd" 'top'
    }
    function On { @((State).installed | Where-Object { $_.plugin -and $_.on } | ForEach-Object { $_.id } | Sort-Object) -join ' ' }
    Reset-Three; Tool install @{ Payload = @($pay, "$root\top", $plug) }
    Check 'packages go in after the ones they need' ((On) -eq 'plug top')
    Tool disable @{ Id = 'plug' }
    Check 'turning one off turns off what needs it' ((On) -eq '')
    Tool enable @{ Id = 'plug' }
    Check 'turning it on leaves the other off' ((On) -eq 'plug')
    Tool disable @{ Id = 'plug' }; Tool enable @{ Id = 'top' }
    Check 'turning one on turns on what it needs' ((On) -eq 'plug top')
    Tool disable @{ Id = 'top' }
    Check 'turning that off leaves what it needs on' ((On) -eq 'plug')
    Reset-Three; Put "$plug\payload.json" '{"id":"plug","name":"Plug","version":"1.0.0","supportedBuilds":["100","101"],"requires":["top"]}'
    Check 'packages that need each other are refused' ((Fails { Tool install @{ Payload = @($pay, "$root\top", $plug) } } '*require each other*') -and (Text $dll) -eq 'original')
    Reset; Set-Build 999
    Check 'unsupported build is refused' ((Fails { Tool install $P } '*does not list game build*') -and (Text $dll) -eq 'original')
    Reset; Tool install $P; Set-Build 999
    Check 'refused repair leaves the install intact' ((Fails { Tool repair } '*does not list*') -and (Text $dll) -eq 'hook' -and (Test-Path "$state\installed\test.json"))
    Set-Build 100

    Reset; Put "$pay\files\Defilade.pck" 'bad'
    Check 'replacing the game package is refused' ((Fails { Tool install $P } '*may not replace*') -and (Text "$game\Defilade.pck") -eq 'pck')

    Reset; $lock = [IO.File]::Open($dll, 'Open', 'Read', 'Read')
    try { $ok = Fails { Tool install $P } '*was undone*' } finally { $lock.Dispose() }
    Check 'a failed install is rolled back' ($ok -and (Text $dll) -eq 'original' -and -not (Test-Path "$game\mods") -and -not (Test-Path "$state\installed\test.json"))
    Check 'no temp files are left' (@(Get-ChildItem $game -Recurse -Filter '*.tmp').Count -eq 0)

    Reset; Tool install $P
    Get-ChildItem "$state\backups" -Recurse -File | ForEach-Object { [IO.File]::WriteAllText($_.FullName, 'damaged') }
    Check 'a damaged backup is never restored' ((Fails { Tool uninstall } '*missing or damaged*') -and (Text $dll) -eq 'hook')
    # Find-Game on its own, with a made-up Steam that lists a library on a drive that does not exist, before the real one.
    Reset
    $find = [Management.Automation.Language.Parser]::ParseFile($tool, [ref]$null, [ref]$null).Find({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Find-Game' }, $true)
    $gone = [string](90..68 | ForEach-Object { [char]$_ } | Where-Object { -not (Test-Path -LiteralPath "${_}:\") } | Select-Object -First 1)
    Put "$root\steam\steamapps\libraryfolders.vdf" ("`"path`" `"${gone}:\\SteamLibrary`"`n`"path`" `"" + $root.Replace('\', '\\') + '"')
    Put "$root\steamapps\appmanifest_5246700.acf" '"installdir" "Defilade"'
    $found = & { function Get-ItemProperty { [pscustomobject]@{ SteamPath = "$root\steam" } }; $AppId = '5246700'; . ([scriptblock]::Create($find.Extent.Text)); try { Find-Game } catch { "$_" } }
    Check 'a Steam library on a missing drive is skipped' ($found -eq $game)
}
finally { if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force } }

if ($script:failed) { Write-Host "$($script:failed) failed"; exit 1 }
Write-Host 'All passed'
