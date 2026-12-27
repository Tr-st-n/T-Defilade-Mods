<#
Backs up, installs, repairs and removes Defilade mod packages. Each package is separate: installing, updating or removing
one leaves the others as they are.

  .\defilade-mod.ps1 status                 # -Json: for the launcher
  .\defilade-mod.ps1 install -Payload .\packages\core, .\packages\4v4
  .\defilade-mod.ps1 install                # everything in the packages folder beside this script
  .\defilade-mod.ps1 repair                 # after a Steam update: puts every installed package back
  .\defilade-mod.ps1 disable -Id four_v_four   # stays installed, but the game starts without it; enable undoes it
  .\defilade-mod.ps1 uninstall -Id four_v_four
  .\defilade-mod.ps1 uninstall              # everything

A package is a folder with:
  payload.json   {"id": "...", "name": "...", "version": "1.0.0", "supportedBuilds": ["27568766"], "requires": ["other_id"]}
  files\         copied over the game folder, same layout
payload.json may also have "about" and "neededBy", which the launcher shows, and "keepOriginalAs": {"a.dll": "b.dll"}, to keep the game's own a.dll as b.dll.

A file in the game folder is only replaced or deleted on uninstall if it is still exactly the
one this script put there. Anything Steam or the player changed since is left alone.
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0)][ValidateSet('status', 'install', 'repair', 'uninstall', 'enable', 'disable')][string]$Action = 'status',
    [string[]]$Payload,
    [string]$Id,
    [string]$GameDir,
    [string]$StateDir = (Join-Path $env:LOCALAPPDATA 'DefiladeModTool'),
    [switch]$AllowUnsupportedBuild,
    [switch]$Json
)

Set-StrictMode -Version 2
$ErrorActionPreference = 'Stop'
$AppId = '5246700'
$NeverReplace = @('Defilade.exe', 'Defilade.pck')

function Get-Sha([string]$Path) { (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash }

function Find-Game {
    $steam = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue)
    if (-not $steam) { throw 'Steam was not found. Pass -GameDir with the Defilade folder.' }
    $libs = @($steam.SteamPath)
    $vdf = Join-Path $steam.SteamPath 'steamapps\libraryfolders.vdf'
    if (Test-Path -LiteralPath $vdf) {
        $libs += [regex]::Matches([IO.File]::ReadAllText($vdf), '"path"\s+"([^"]+)"') |
            ForEach-Object { $_.Groups[1].Value -replace '\\\\', '\' }
    }
    foreach ($lib in $libs) {
        # Steam keeps libraries on drives that are gone. Join-Path fails on those, Combine does not.
        $acf = [IO.Path]::Combine($lib, "steamapps\appmanifest_$AppId.acf")
        if (Test-Path -LiteralPath $acf) {
            $m = [regex]::Match([IO.File]::ReadAllText($acf), '"installdir"\s+"([^"]+)"')
            if ($m.Success) { return (Join-Path $lib "steamapps\common\$($m.Groups[1].Value)") }
        }
    }
    throw 'Defilade was not found in any Steam library. Pass -GameDir with its folder.'
}

function Get-BuildId {
    $acf = Join-Path (Split-Path (Split-Path $GameDir)) "appmanifest_$AppId.acf"
    if (-not (Test-Path -LiteralPath $acf)) { return 'unknown' }
    $m = [regex]::Match([IO.File]::ReadAllText($acf), '"buildid"\s+"(\d+)"')
    if ($m.Success) { $m.Groups[1].Value } else { 'unknown' }
}

# The build Steam will put in when the game is next started, if an update is waiting.
function Get-NextBuildId {
    $acf = Join-Path (Split-Path (Split-Path $GameDir)) "appmanifest_$AppId.acf"
    if (-not (Test-Path -LiteralPath $acf)) { return }
    $m = [regex]::Match([IO.File]::ReadAllText($acf), '"TargetBuildID"\s+"([1-9]\d*)"')
    if ($m.Success -and $m.Groups[1].Value -ne (Get-BuildId)) { $m.Groups[1].Value }
}

function Assert-GameClosed {
    foreach ($p in @(Get-Process -Name 'Defilade' -ErrorAction SilentlyContinue)) {
        $exe = $null
        try { $exe = $p.Path } catch { }
        if (-not $exe -or $exe -eq (Join-Path $GameDir 'Defilade.exe')) {
            throw 'Defilade is running. Close it and try again.'
        }
    }
}

# Copies next to the target first, so the target is always either the old or the new file.
function Copy-Atomic([string]$From, [string]$To) {
    $tmp = "$To.defilademod.tmp"
    try {
        Copy-Item -LiteralPath $From -Destination $tmp -Force
        if ((Get-Sha $From) -ne (Get-Sha $tmp)) { throw "Copy check failed for $To" }
        if (Test-Path -LiteralPath $To) { [IO.File]::Replace($tmp, $To, [NullString]::Value) }
        else { [IO.File]::Move($tmp, $To) }
    }
    finally { if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Force } }
}

# The file that makes the loader leave a plugin out. None for the core.
function Get-OffPath($Record) {
    foreach ($f in @($Record.files)) {
        if ($f.path -match '^dfl\\plugins\\[^\\]+\\') { return (Join-Path $GameDir ($Matches[0] + 'OFF')) }
    }
}

function Get-FileState($File) {
    $t = Join-Path $GameDir $File.path
    if (-not (Test-Path -LiteralPath $t)) { 'MISSING' } elseif ((Get-Sha $t) -eq $File.installed) { 'ok' } else { 'CHANGED' }
}

function Get-RecordPath([string]$PackageId) { Join-Path $StateDir "installed\$PackageId.json" }

# What is installed, every package after the ones it requires.
function Read-Records {
    $dir = Join-Path $StateDir 'installed'
    if (-not (Test-Path -LiteralPath $dir)) { return }
    $left = @(Get-ChildItem -LiteralPath $dir -Filter '*.json' | Sort-Object Name | ForEach-Object {
            [IO.File]::ReadAllText($_.FullName) | ConvertFrom-Json
        })
    $done = @()
    while ($left.Count) {
        $next = @($left | Where-Object { -not @($_.requires | Where-Object { $_ -and $done -notcontains $_ }).Count })
        if (-not $next.Count) { $next = $left }
        $next
        $done += @($next | ForEach-Object { $_.id })
        $left = @($left | Where-Object { $done -notcontains $_.id })
    }
}

function Save-Record($Record) {
    $RecordPath = Get-RecordPath $Record.id
    New-Item -ItemType Directory -Force -Path (Split-Path $RecordPath) | Out-Null
    $tmp = "$RecordPath.new"
    [IO.File]::WriteAllText($tmp, ($Record | ConvertTo-Json -Depth 6))
    if (Test-Path -LiteralPath $RecordPath) { [IO.File]::Replace($tmp, $RecordPath, [NullString]::Value) }
    else { [IO.File]::Move($tmp, $RecordPath) }
}

function Read-Payload([string]$Dir) {
    $Dir = (Resolve-Path -LiteralPath $Dir).ProviderPath.TrimEnd('\')
    $info = [IO.File]::ReadAllText((Join-Path $Dir 'payload.json')) | ConvertFrom-Json
    if ("$($info.id)" -notmatch '^[a-z0-9_]+$') { throw "$Dir has no valid id in payload.json." }
    $root = Join-Path $Dir 'files'
    $files = @(Get-ChildItem -LiteralPath $root -Recurse -File -Force | ForEach-Object {
            [pscustomobject]@{ Path = $_.FullName.Substring($root.Length + 1); Source = $_.FullName }
        })
    if ($files.Count -eq 0) { throw 'The payload has no files.' }
    # Game files the payload replaces but still needs, kept beside the new ones under another name.
    # They come first, so they are copied before anything replaces them.
    if ($info.PSObject.Properties['keepOriginalAs']) {
        $kept = @($info.keepOriginalAs.PSObject.Properties | ForEach-Object {
                [pscustomobject]@{ Path = $_.Value; Source = (Join-Path $GameDir $_.Name) }
            })
        $files = $kept + $files
    }
    foreach ($f in $files) {
        if ($NeverReplace -contains $f.Path) { throw "The payload may not replace $($f.Path)." }
    }
    $build = Get-BuildId
    if (@($info.supportedBuilds) -notcontains $build) {
        $msg = "$($info.name) $($info.version) does not list game build $build as supported."
        if (-not $AllowUnsupportedBuild) { throw "$msg Nothing was changed." }
        Write-Warning $msg
    }
    $requires = if ($info.PSObject.Properties['requires']) { @($info.requires) } else { @() }
    [pscustomobject]@{ Id = $info.id; Requires = $requires; Dir = $Dir; Name = $info.name; Version = $info.version; Files = $files; Build = $build }
}

function Uninstall-Mod($Record) {
    # Check every backup that will be needed before touching anything.
    $steps = foreach ($f in @($Record.files)) {
        $target = Join-Path $GameDir $f.path
        $now = if (Test-Path -LiteralPath $target) { Get-Sha $target } else { $null }
        $do = 'keep'
        if ($now -eq $f.installed) { $do = if ($f.original) { 'restore' } else { 'delete' } }
        elseif ($null -eq $now -and $f.original -and $Record.build -eq (Get-BuildId)) { $do = 'restore' }
        if ($f.original -and $f.original -eq $f.installed) { $do = 'keep' }
        $backup = if ($f.original) { Join-Path $Record.backupDir $f.path } else { $null }
        if ($do -eq 'restore' -and (-not (Test-Path -LiteralPath $backup) -or (Get-Sha $backup) -ne $f.original)) {
            throw "The backup of $($f.path) is missing or damaged. Nothing was changed. Use Steam's 'Verify integrity of game files'."
        }
        [pscustomobject]@{ File = $f; Target = $target; Now = $now; Do = $do; Backup = $backup }
    }
    foreach ($s in $steps) {
        switch ($s.Do) {
            'restore' {
                New-Item -ItemType Directory -Force -Path (Split-Path $s.Target) | Out-Null
                Copy-Atomic $s.Backup $s.Target
            }
            'delete' { Remove-Item -LiteralPath $s.Target -Force }
            'keep' {
                if ($s.Now -and $s.Now -ne $s.File.original) {
                    Write-Host "  left alone (changed since install): $($s.File.path)"
                }
            }
        }
    }
    foreach ($d in @($Record.createdDirs) | Sort-Object Length -Descending) {
        $full = Join-Path $GameDir $d
        if ((Test-Path -LiteralPath $full) -and @(Get-ChildItem -LiteralPath $full -Force).Count -eq 0) {
            Remove-Item -LiteralPath $full -Force
        }
    }
    Remove-Item -LiteralPath (Get-RecordPath $Record.id) -Force      # the backups themselves are kept
}

function Install-Mod($Pack, $KnownDirs) {
    $backupDir = Join-Path $StateDir ("backups\{0}\build-{1}_{2}" -f $Pack.Id, $Pack.Build, (Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
    New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
    $dirs = @($KnownDirs | Where-Object { $_ })      # made by an earlier version of this package
    $files = foreach ($f in $Pack.Files) {
        $target = Join-Path $GameDir $f.Path
        $original = $null
        if (Test-Path -LiteralPath $target) {
            $backup = Join-Path $backupDir $f.Path
            New-Item -ItemType Directory -Force -Path (Split-Path $backup) | Out-Null
            Copy-Item -LiteralPath $target -Destination $backup
            $original = Get-Sha $target
            if ((Get-Sha $backup) -ne $original) { throw "Backup check failed for $($f.Path). Nothing was changed." }
        }
        $d = Split-Path $f.Path
        while ($d) {
            if (-not (Test-Path -LiteralPath (Join-Path $GameDir $d)) -and $dirs -notcontains $d) { $dirs += $d }
            $d = Split-Path $d
        }
        [pscustomobject]@{ path = $f.Path; installed = (Get-Sha $f.Source); original = $original }
    }
    # Saved before the first change, so an interrupted install can still be undone.
    $record = [pscustomobject]@{
        id = $Pack.Id; requires = @($Pack.Requires); name = $Pack.Name; version = $Pack.Version; build = $Pack.Build; gameDir = $GameDir
        payload = $Pack.Dir; backupDir = $backupDir; createdDirs = @($dirs); files = @($files)
    }
    Save-Record $record
    try {
        foreach ($f in $Pack.Files) {
            $target = Join-Path $GameDir $f.Path
            New-Item -ItemType Directory -Force -Path (Split-Path $target) | Out-Null
            Copy-Atomic $f.Source $target
        }
    }
    catch {
        $why = $_.Exception.Message
        Write-Warning 'Install failed, undoing it.'
        Uninstall-Mod $record
        throw "Install failed and was undone: $why"
    }
}

# --- main ---
if (-not $GameDir) { $GameDir = Find-Game }
$GameDir = (Resolve-Path -LiteralPath $GameDir).ProviderPath.TrimEnd('\')
foreach ($n in $NeverReplace) {
    if (-not (Test-Path -LiteralPath (Join-Path $GameDir $n))) { throw "$GameDir is not a Defilade folder: $n is missing." }
}
if (Test-Path -LiteralPath (Join-Path $StateDir 'installed.json')) {
    throw 'An older version of this script installed something. Remove it with that version first.'
}
$records = @(Read-Records)
foreach ($r in $records) {
    if ($r.gameDir -ne $GameDir) { throw "$($r.name) is installed in another folder: $($r.gameDir). Uninstall it there first." }
}

switch ($Action) {
    'status' {
        if ($Json) {
            $list = @($records | ForEach-Object {
                    $off = Get-OffPath $_
                    [pscustomobject]@{
                        id = $_.id; name = $_.name; version = $_.version; build = $_.build; payload = $_.payload
                        plugin = [bool]$off; on = -not ($off -and (Test-Path -LiteralPath $off))
                        broken = @($_.files | Where-Object { (Get-FileState $_) -ne 'ok' } | ForEach-Object { $_.path })
                    }
                })
            ConvertTo-Json -Depth 5 ([pscustomobject]@{ gameDir = $GameDir; build = (Get-BuildId); nextBuild = [string](Get-NextBuildId); installed = $list })
            break
        }
        Write-Host "Game:  $GameDir"
        Write-Host "Build: $(Get-BuildId)"
        if (-not $records.Count) { Write-Host 'Nothing is installed.' }
        foreach ($r in $records) {
            Write-Host "$($r.id): $($r.name) $($r.version), installed on build $($r.build)"
            foreach ($f in @($r.files)) {
                Write-Host "  $(Get-FileState $f)  $($f.path)"
            }
            $off = Get-OffPath $r
            if ($off -and (Test-Path -LiteralPath $off)) { Write-Host '  turned off' }
        }
    }
    { $_ -in 'enable', 'disable' } {
        $r = $records | Where-Object { $_.id -eq $Id }
        if (-not $r) { throw "'$Id' is not installed." }
        $off = Get-OffPath $r
        if (-not $off) { throw "$($r.name) can't be turned off by itself." }
        # On goes with what it requires, off with what requires it.
        $go = @($r); $grew = $true
        while ($grew) {
            $more = @($records | Where-Object {
                    $x = $_; $go -notcontains $x -and (Get-OffPath $x) -and $(if ($Action -eq 'enable') { @($go | Where-Object { @($_.requires) -contains $x.id }).Count } else { @($go | Where-Object { @($x.requires) -contains $_.id }).Count }) })
            $go += $more; $grew = $more.Count -gt 0
        }
        foreach ($x in $go) {
            $off = Get-OffPath $x
            if ($Action -eq 'enable') { if (Test-Path -LiteralPath $off) { Remove-Item -LiteralPath $off -Force } }
            else {
                New-Item -ItemType Directory -Force -Path (Split-Path $off) | Out-Null
                [IO.File]::WriteAllText($off, '')
            }
            Write-Host "$($x.name) is $(if ($Action -eq 'enable') { 'on' } else { 'off' }) from the next start of the game."
        }
    }
    'uninstall' {
        $go = @($records | Where-Object { -not $Id -or $_.id -eq $Id })
        if (-not $go.Count) { Write-Host 'Nothing to remove.'; break }
        foreach ($r in $records) {
            if ($Id -and $r.id -ne $Id -and @($r.requires) -contains $Id) { throw "$($r.name) needs $Id. Remove $($r.id) first, or everything." }
        }
        Assert-GameClosed
        [array]::Reverse($go)
        foreach ($r in $go) {
            $off = Get-OffPath $r
            if ($off -and (Test-Path -LiteralPath $off)) { Remove-Item -LiteralPath $off -Force }
            Uninstall-Mod $r
            Write-Host "Removed $($r.name) $($r.version)."
        }
        # Folders that the first package made and a later one still used.
        foreach ($d in @($go | ForEach-Object { $_.createdDirs } | Where-Object { $_ } | Sort-Object Length -Descending | Select-Object -Unique)) {
            $full = Join-Path $GameDir $d
            if ((Test-Path -LiteralPath $full) -and -not @(Get-ChildItem -LiteralPath $full -Force).Count) { Remove-Item -LiteralPath $full -Force }
        }
    }
    default {
        if ($Action -eq 'repair') {
            if (-not $records.Count) { throw 'Nothing is installed, so there is nothing to repair.' }
            $Payload = @($records | ForEach-Object { $_.payload })
        }
        if (-not $Payload) {
            # Everything in the packages folder beside this script, the core first.
            $Payload = @(Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot 'packages') -Directory |
                    Sort-Object @{ Expression = { $_.Name -ne 'core' } }, Name | ForEach-Object { $_.FullName })
        }
        if (-not $Payload.Count) { throw 'No packages were found. Unzip the whole download, then try again.' }
        # Everything is checked before the first change.
        # powershell -File hands over a list as one text with commas
        $packs = @($Payload | ForEach-Object { if (Test-Path -LiteralPath $_) { $_ } else { $_ -split ',' } } | Where-Object { $_.Trim() } | ForEach-Object { Read-Payload $_.Trim() })
        $have = @($records | ForEach-Object { $_.id })
        # Every package after the ones it requires, otherwise in the order they came in.
        $left = $packs; $packs = @()
        while ($left.Count) {
            $ids = @($left | ForEach-Object { $_.Id })
            $next = @($left | Where-Object { -not @($_.Requires | Where-Object { $ids -contains $_ }).Count } | Select-Object -First 1)
            if (-not $next.Count) { throw "$($left[0].Name) and what it needs require each other." }
            $packs += $next; $left = @($left | Where-Object { $_ -ne $next[0] })
        }
        $owner = @{}
        foreach ($r in $records) { foreach ($f in @($r.files)) { $owner[$f.path] = $r.id } }
        foreach ($p in $packs) {
            foreach ($need in $p.Requires) { if ($have -notcontains $need) { throw "$($p.Name) needs $need. Install that first, or list it before." } }
            foreach ($f in $p.Files) {
                if ($owner[$f.Path] -and $owner[$f.Path] -ne $p.Id) { throw "$($p.Name) and $($owner[$f.Path]) both have $($f.Path)." }
                $owner[$f.Path] = $p.Id
            }
            $have += $p.Id
        }
        Assert-GameClosed
        foreach ($p in $packs) {
            $old = $records | Where-Object { $_.id -eq $p.Id }
            if ($old) { Uninstall-Mod $old }
            Install-Mod $p $(if ($old) { $old.createdDirs })
            Write-Host "Installed $($p.Name) $($p.Version) on build $($p.Build)."
        }
    }
}
