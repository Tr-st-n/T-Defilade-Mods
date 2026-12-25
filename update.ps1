<#
Looks for a newer release of T Defilade Mods on GitHub, and puts it in place of the files in this folder.
  update.ps1 check    prints {"version": ..., "url": ..., "sha256": ...} if there is a newer one, otherwise nothing
  update.ps1 get      downloads it, checks it against the SHA-256 GitHub gives for it, and swaps the files
Nothing in the game folder is touched here: that is up to defilade-mod.ps1. -Feed is for tests.
#>
param([Parameter(Mandatory = $true)][ValidateSet('check', 'get')][string]$Action, [string]$Feed)

Set-StrictMode -Version 2
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$Repo = 'Tr-st-n/T-Defilade-Mods'
$From = "https://github.com/$Repo/releases/download/"
if ($Feed) { $From = $Feed.Substring(0, $Feed.LastIndexOf('/') + 1) } else { $Feed = "https://api.github.com/repos/$Repo/releases/latest" }
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

function Save-Url([string]$Url, [string]$Path, [int]$Seconds) {
    $ask = [Net.WebRequest]::Create($Url)
    $ask.Timeout = $Seconds * 1000
    if ($ask -is [Net.HttpWebRequest]) { $ask.UserAgent = 'T-Defilade-Mods'; $ask.ReadWriteTimeout = $Seconds * 1000 }
    $answer = $ask.GetResponse()
    try {
        $file = [IO.File]::Create($Path)
        try { $answer.GetResponseStream().CopyTo($file) } finally { $file.Dispose() }
    }
    finally { $answer.Dispose() }
}

# The newest release, if it is newer than this folder's.
function Find-Newer([string]$Work) {
    $mine = Join-Path $PSScriptRoot 'VERSION'
    if (-not (Test-Path -LiteralPath $mine)) { return }        # a working copy, not a download
    $list = Join-Path $Work 'latest.json'
    Save-Url $Feed $list 10
    $latest = [IO.File]::ReadAllText($list) | ConvertFrom-Json
    if ("$($latest.tag_name)" -notmatch '^v(\d+\.\d+\.\d+)$') { return }
    $version = $Matches[1]
    if ([version]$version -le [version][IO.File]::ReadAllText($mine).Trim()) { return }
    $zip = @($latest.assets | Where-Object { $_.name -eq "T-Defilade-Mods-$version.zip" })
    if ($zip.Count -ne 1 -or "$($zip[0].digest)" -notmatch '^sha256:([0-9a-f]{64})$') { return }
    $sha = $Matches[1]
    if (-not "$($zip[0].browser_download_url)".StartsWith($From)) { return }
    [pscustomobject]@{ version = $version; url = $zip[0].browser_download_url; sha256 = $sha }
}

$work = Join-Path ([IO.Path]::GetTempPath()) ('t-defilade-mods-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $work | Out-Null
try {
    $new = Find-Newer $work
    if ($Action -eq 'check') { if ($new) { ConvertTo-Json $new }; return }
    if (-not $new) { throw 'There is no newer version.' }
    $zip = Join-Path $work 'new.zip'
    Save-Url $new.url $zip 120
    if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ne $new.sha256) { throw 'The download was damaged. Nothing was changed. Try again.' }
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [IO.Compression.ZipFile]::ExtractToDirectory($zip, (Join-Path $work 'new'))
    $dir = Join-Path $work "new\T-Defilade-Mods-$($new.version)"
    foreach ($f in 'VERSION', 'LAUNCHER.bat', 'launcher.ps1', 'update.ps1', 'defilade-mod.ps1', 'packages\core\payload.json') {
        if (-not (Test-Path -LiteralPath (Join-Path $dir $f))) { throw "The new version is incomplete: $f is missing. Nothing was changed." }
    }
    # First next to the old files, then swapped by renaming. If one can't be swapped, the ones before it go back.
    $items = @(Get-ChildItem -LiteralPath $dir -Force | ForEach-Object { $_.Name })
    foreach ($n in $items) {
        foreach ($end in '.new', '.old') {
            $left = Join-Path $PSScriptRoot "$n$end"
            if (Test-Path -LiteralPath $left) { Remove-Item -LiteralPath $left -Recurse -Force }
        }
        Copy-Item -LiteralPath (Join-Path $dir $n) -Destination (Join-Path $PSScriptRoot "$n.new") -Recurse
    }
    $done = @()
    try {
        foreach ($n in $items) {
            $at = Join-Path $PSScriptRoot $n
            $had = Test-Path -LiteralPath $at
            if ($had) { Move-Item -LiteralPath $at -Destination "$at.old" }
            $done += , @($at, $had)
            Move-Item -LiteralPath "$at.new" -Destination $at
        }
    }
    catch {
        $why = $_.Exception.Message
        [array]::Reverse($done)
        foreach ($d in $done) {
            if (Test-Path -LiteralPath $d[0]) { Remove-Item -LiteralPath $d[0] -Recurse -Force }
            if ($d[1]) { Move-Item -LiteralPath "$($d[0]).old" -Destination $d[0] }
        }
        foreach ($n in $items) { Remove-Item -LiteralPath (Join-Path $PSScriptRoot "$n.new") -Recurse -Force -ErrorAction SilentlyContinue }
        throw "The update was undone: $why"
    }
    foreach ($n in $items) { Remove-Item -LiteralPath (Join-Path $PSScriptRoot "$n.old") -Recurse -Force -ErrorAction SilentlyContinue }
    Write-Output "Now version $($new.version)"
}
finally { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
