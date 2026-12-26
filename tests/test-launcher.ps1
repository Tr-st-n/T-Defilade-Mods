# Presses the launcher's buttons against a fake game in a temp folder, without opening a window. -Shots saves pictures.
param([string]$Shots)
Set-StrictMode -Version 2
$ErrorActionPreference = 'Stop'
$base = Join-Path ([IO.Path]::GetTempPath()) ("defilade launcher's test-" + [guid]::NewGuid().ToString('N'))
$home2 = "$base\tool"; $game = "$base\steamapps\common\Defilade"; $state = "$base\state"; $dll = "$game\steam.dll"
$failed = 0
function Put($Path, $Text) { New-Item -ItemType Directory -Force -Path (Split-Path $Path) | Out-Null; [IO.File]::WriteAllText($Path, $Text) }
function Text($Path) { if (Test-Path -LiteralPath $Path) { [IO.File]::ReadAllText($Path) } else { '<none>' } }
function Set-Build($Id, $Next = 0) { Put "$base\steamapps\appmanifest_5246700.acf" "`"buildid`" `"$Id`" `"TargetBuildID`" `"$Next`"" }
function Check($Name, $Ok) { if ($Ok) { Write-Host "PASS $Name" } else { Write-Host "FAIL $Name  [$($UI.Head.Text) / $($UI.Detail.Text)]"; $script:failed++ } }
function Wait-Idle {
    $until = (Get-Date).AddSeconds(40)
    do {
        $frame = New-Object Windows.Threading.DispatcherFrame
        $t = New-Object Windows.Threading.DispatcherTimer; $t.Interval = [TimeSpan]::FromMilliseconds(100)
        $t.Add_Tick({ $frame.Continue = $false }.GetNewClosure()); $t.Start()
        [Windows.Threading.Dispatcher]::PushFrame($frame); $t.Stop()
    } while ($App.Busy -and (Get-Date) -lt $until)
}
function Press($Button) {
    if (-not $Button.IsEnabled) { throw "button is off: $($Button.Content)" }
    $Button.RaiseEvent((New-Object Windows.RoutedEventArgs ([Windows.Controls.Primitives.ButtonBase]::ClickEvent))); Wait-Idle
}
function Flip($Id) { $b = $App.Switches[$Id]; $b.IsChecked = -not $b.IsChecked; Press $b }
function Shot($Name) {
    if (-not $Shots) { return }
    $root = $Window.Content; $size = New-Object Windows.Size 720, 530
    $root.Measure($size); $root.Arrange((New-Object Windows.Rect $size)); $root.UpdateLayout()
    $v = New-Object Windows.Media.DrawingVisual; $dc = $v.RenderOpen()
    $all = New-Object Windows.Rect 0, 0, 720, 530
    $dc.DrawRectangle($Window.Background, $null, $all)
    $vb = New-Object Windows.Media.VisualBrush $root; $vb.Stretch = 'None'; $vb.AlignmentX = 'Left'; $vb.AlignmentY = 'Top'
    $vb.ViewboxUnits = 'Absolute'; $vb.Viewbox = $all
    $dc.DrawRectangle($vb, $null, $all); $dc.Close()
    $bmp = New-Object Windows.Media.Imaging.RenderTargetBitmap 1080, 795, 144, 144, ([Windows.Media.PixelFormats]::Pbgra32)
    $bmp.Render($v)
    $png = New-Object Windows.Media.Imaging.PngBitmapEncoder; $png.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bmp))
    $out = [IO.File]::Create((Join-Path $Shots "$Name.png")); $png.Save($out); $out.Close()
}

try {
    $src = Split-Path $PSScriptRoot
    Put "$game\Defilade.exe" 'exe'; Put "$game\Defilade.pck" 'pck'; Put $dll 'original'; Set-Build 100
    New-Item -ItemType Directory -Force $home2 | Out-Null
    Copy-Item "$src\launcher.ps1", "$src\defilade-mod.ps1", "$src\update.ps1" $home2; Put "$home2\VERSION" "1.0.0`n"; Put "$home2\my notes.txt" 'mine'
    $feedDir = "$base\feed"; $feedUrl = ([uri]"$feedDir/latest.json").AbsoluteUri
    function Pack($Folder, $Json, $File, $Text) { Put "$home2\packages\$Folder\payload.json" $Json; Put "$home2\packages\$Folder\files\$File" $Text }
    Pack 'core' '{"id":"core","name":"Loader","version":"1.0.0","supportedBuilds":["100","101"]}' 'steam.dll' 'hook'
    Put "$home2\packages\core\files\dfl\games.json" '{"x":"v0.1, build 100"}'
    $four = '{"id":"four","name":"4v4","version":"1.0.0","about":"Four players a side in Skirmish RTS and Frontlines lobbies.","neededBy":"Everyone in a 4v4 lobby","supportedBuilds":["100","101"],"requires":["core"]}'
    Pack 'four' $four 'dfl\plugins\four\main.gd' 'mod'

    . "$home2\launcher.ps1" -NoShow -GameDir $game -StateDir $state -Feed $feedUrl
    $App.Running = $false       # the real game may be open while this runs
    Update-Status; Wait-Idle
    Check 'offers to install' ($UI.Fix.Content -eq 'INSTALL' -and -not $UI.Remove.IsEnabled -and -not $App.Switches['four'].IsEnabled)
    Check 'shows its own version' ($UI.Version.Text -eq '1.0.0')
    Check 'names the game version' ($UI.Build.Text -eq 'Game v0.1'); Shot 'install'
    Press $UI.Fix
    Check 'installs' ((Text $dll) -eq 'hook' -and $UI.Head.Text -eq 'Ready to play with mods' -and $App.Switches['four'].IsChecked); Shot 'ready'
    Flip 'four'
    Check 'switches a plugin off' ((Test-Path "$game\dfl\plugins\four\OFF") -and $UI.Head.Text -eq 'All mods are turned off'); Shot 'off'
    Press $UI.Repair
    Check 'repair leaves it off' ((Test-Path "$game\dfl\plugins\four\OFF") -and -not $App.Switches['four'].IsChecked)
    Flip 'four'
    Check 'and on again' (-not (Test-Path "$game\dfl\plugins\four\OFF") -and $App.Switches['four'].IsChecked)
    Put $dll 'steam-update'; Update-Status; Wait-Idle
    Check 'sees a replaced file' ($UI.Fix.Content -eq 'REPAIR')
    Press $UI.Fix
    Check 'repairs it' ((Text $dll) -eq 'hook')
    Pack 'four' $four.Replace('1.0.0', '1.1.0') 'dfl\plugins\four\main.gd' 'mod2'; Read-Packs; Show-State
    Check 'offers an update' ($UI.Fix.Content -eq 'UPDATE')
    Press $UI.Fix
    Check 'updates' ((Text "$game\dfl\plugins\four\main.gd") -eq 'mod2' -and $UI.Head.Text -eq 'Ready to play with mods')
    Pack 'four' $four 'dfl\plugins\four\main.gd' 'mod'; Read-Packs; Show-State
    Check 'an older launcher offers no downgrade' ($UI.Fix.Visibility -eq 'Collapsed')
    Set-Build 100 999; Update-Status; Wait-Idle
    Check 'warns of a waiting game update' ($UI.Head.Text -like 'Steam has a game update*'); Shot 'waiting'
    Set-Build 999; Update-Status; Wait-Idle
    Check 'says when the game is too new' ($UI.Head.Text -like "The mods aren't tested*" -and -not $UI.Repair.IsEnabled -and $UI.Play.IsEnabled); Shot 'untested'
    Set-Build 100; Update-Status; Wait-Idle
    $App.Running = $true; Show-State
    Check 'nothing can be changed while the game runs' (-not ($UI.Play.IsEnabled -or $UI.Repair.IsEnabled -or $UI.Remove.IsEnabled -or $App.Switches['four'].IsEnabled))
    $App.Running = $false; Show-State
    $StartGame = { $script:started = $true }; $started = $false
    Press $UI.Play
    Check 'play starts the game' $started
    # updates of the launcher itself, from a made-up release
    function Look { $App.Newer = $null; Find-Update; while ($NewsTimer.IsEnabled) { Wait-Idle } }
    function Release($Version, $Leave, $Sha) {
        $new = "$base\made\T-Defilade-Mods-$Version"
        if (Test-Path "$base\made") { Remove-Item "$base\made" -Recurse -Force }
        foreach ($f in 'launcher.ps1', 'update.ps1', 'defilade-mod.ps1', 'LAUNCHER.bat', 'VERSION') { if ($f -ne $Leave) { Put "$new\$f" "$f $Version" } }
        Put "$new\VERSION" $Version; Put "$new\packages\core\payload.json" '{}'
        New-Item -ItemType Directory -Force $feedDir | Out-Null
        $zip = "$feedDir\T-Defilade-Mods-$Version.zip"; Compress-Archive -LiteralPath $new -DestinationPath $zip -Force
        if (-not $Sha) { $Sha = (Get-FileHash $zip).Hash.ToLower() }
        Put "$feedDir\latest.json" ('{{"tag_name":"v{0}","assets":[{{"name":"T-Defilade-Mods-{0}.zip","digest":"sha256:{1}","browser_download_url":"{2}"}}]}}' -f $Version, $Sha, ([uri]$zip).AbsoluteUri)
    }
    $again = 0; $StartAgain = { $script:again++ }
    Look; Check 'no internet is no problem' (-not $App.Newer -and -not $App.Error)
    Release '1.0.0'; Look; Check 'the same version is not news' (-not $App.Newer)
    Release '1.2.0' $null ('0' * 64); Look
    Check 'offers a new release' ($UI.Head.Text -eq 'T Defilade Mods 1.2.0 is out' -and $UI.Fix.Content -eq 'UPDATE'); Shot 'newer'
    $before = Text "$home2\launcher.ps1"
    Press $UI.Fix
    Check 'refuses a damaged download' ($UI.Detail.Text -like '*was damaged*' -and (Text "$home2\launcher.ps1") -eq $before -and -not $again)
    Release '1.2.0' 'launcher.ps1'; $App.Error = $null; Show-State; Press $UI.Fix
    Check 'refuses an incomplete one' ($UI.Detail.Text -like '*incomplete*' -and (Text "$home2\launcher.ps1") -eq $before -and -not $again)
    Release '1.2.0'; $App.Error = $null; Show-State
    $held = [IO.File]::Open("$home2\VERSION", 'Open', 'Read', 'Read')
    try { Press $UI.Fix } finally { $held.Dispose() }
    Check 'an update that gets stuck is undone' ($UI.Detail.Text -like '*was undone*' -and (Text "$home2\launcher.ps1") -eq $before -and (Test-Path "$home2\packages\four") -and -not @(Get-ChildItem $home2 | Where-Object { $_.Name -match '\.(new|old)$' }).Count)
    Copy-Item $home2 "$base\keep" -Recurse
    $App.Error = $null; Show-State; Press $UI.Fix
    Check 'updates itself and starts again' ($again -eq 1 -and (Text "$home2\launcher.ps1") -eq 'launcher.ps1 1.2.0' -and (Text "$home2\VERSION") -eq '1.2.0' -and -not (Test-Path "$home2\packages\four"))
    Check 'and leaves other files alone' ((Text "$home2\my notes.txt") -eq 'mine' -and -not @(Get-ChildItem $home2 | Where-Object { $_.Name -match '\.(new|old)$' }).Count)
    Remove-Item $home2 -Recurse -Force; Copy-Item "$base\keep" $home2 -Recurse
    Pack 'four' $four.Replace('1.0.0', '1.3.0') 'dfl\plugins\four\main.gd' 'mod3'; Read-Packs; $Updated = $true; $App.Error = $null; Update-Status; Wait-Idle
    Check 'after that the new mods go in by themselves' ((Text "$game\dfl\plugins\four\main.gd") -eq 'mod3')

    $lock = [IO.File]::Open($dll, 'Open', 'Read', 'Read')
    try { Press $UI.Remove; $asked = (Text $dll) -eq 'hook' -and $UI.Remove.Content -eq 'Click again to remove'; Press $UI.Remove } finally { $lock.Dispose() }
    Check 'uninstall asks first' $asked
    Check 'shows why something failed' ($UI.Head.Text -eq "That didn't work" -and $UI.Detail.Text -like 'The process cannot access*'); Shot 'failed'
    $App.Error = $null; Show-State
    Check 'a half-removed install is not called an update' ($UI.Head.Text -eq 'Some of the mods are not installed')
    Press $UI.Remove; Press $UI.Remove
    Check 'uninstalls' ((Text $dll) -eq 'steam-update' -and -not (Test-Path "$game\dfl") -and $UI.Fix.Content -eq 'INSTALL')
    Remove-Item "$game\Defilade.pck"; Update-Status; Wait-Idle
    Check 'says when there is no game' ($UI.Head.Text -eq "Couldn't read your game" -and $UI.Detail.Text -like '*not a Defilade folder*')
}
finally { if (Test-Path -LiteralPath $base) { Remove-Item -LiteralPath $base -Recurse -Force } }
if ($failed) { Write-Host "$failed failed"; exit 1 }
Write-Host 'All passed'
