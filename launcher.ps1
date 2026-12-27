<#
The launcher: shows which mods are installed and on, and starts the game. Everything it changes, it changes through
defilade-mod.ps1 beside it. It is optional: the game starts the same way from Steam.
When it opens it asks GitHub for the newest version (update.ps1), and downloads one only when told to.

-GameDir and -StateDir are passed on to defilade-mod.ps1. -NoShow loads everything without opening the window, and -Feed
is for update.ps1 (tests). -Updated is how it starts again after an update of itself.
#>
param([string]$GameDir, [string]$StateDir, [string]$Feed, [switch]$Updated, [switch]$NoShow)

Set-StrictMode -Version 2
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
$Here = Split-Path -Parent $MyInvocation.MyCommand.Path
$Tool = Join-Path $Here 'defilade-mod.ps1'
$Updater = Join-Path $Here 'update.ps1'
# The release this launcher came in. The main menu of the game shows the one that is installed there.
$Release = @('VERSION', 'release\VERSION' | ForEach-Object { Join-Path $Here $_ } | Where-Object { Test-Path -LiteralPath $_ } |
        ForEach-Object { [IO.File]::ReadAllText($_).Trim() }) + '' | Select-Object -First 1

[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="T Defilade Mods" Width="720" Height="560" MinWidth="600" MinHeight="460" WindowStartupLocation="CenterScreen"
        Background="#0E0F10" FontFamily="Bahnschrift, Segoe UI" FontSize="14" Foreground="#E9E5DB" UseLayoutRounding="True">
  <Window.Resources>
    <Style x:Key="Flat" TargetType="Button">
      <Setter Property="Foreground" Value="#B9B5AB"/><Setter Property="Background" Value="Transparent"/>
      <Setter Property="Padding" Value="14,9"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
        <Border x:Name="b" Background="{TemplateBinding Background}" BorderThickness="1" BorderBrush="Transparent" Padding="{TemplateBinding Padding}">
          <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Opacity" Value="0.82"/></Trigger>
          <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#E9E5DB"/></Trigger>
          <Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.35"/></Trigger>
        </ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="Amber" TargetType="Button" BasedOn="{StaticResource Flat}">
      <Setter Property="Background" Value="#EDB854"/><Setter Property="Foreground" Value="#17130A"/><Setter Property="FontWeight" Value="SemiBold"/>
    </Style>
    <Style x:Key="Switch" TargetType="CheckBox">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="CheckBox">
        <Border x:Name="t" Width="46" Height="24" CornerRadius="12" Background="#34363A" BorderThickness="1" BorderBrush="Transparent">
          <Ellipse x:Name="k" Width="16" Height="16" Margin="3,0" Fill="#9B988F" HorizontalAlignment="Left"/></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsChecked" Value="True"><Setter TargetName="t" Property="Background" Value="#EDB854"/>
            <Setter TargetName="k" Property="Fill" Value="#17130A"/><Setter TargetName="k" Property="HorizontalAlignment" Value="Right"/></Trigger>
          <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="t" Property="BorderBrush" Value="#E9E5DB"/></Trigger>
          <Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.4"/></Trigger>
        </ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
    </Style>
  </Window.Resources>
  <Grid Margin="32,26,32,24" x:Name="Page">
    <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
    <DockPanel>
      <TextBlock x:Name="Build" DockPanel.Dock="Right" VerticalAlignment="Bottom" Foreground="#85837C" FontSize="13" Margin="0,0,0,4"/>
      <TextBlock DockPanel.Dock="Left" FontSize="28" FontWeight="Bold">T DEFILADE <Run Foreground="#EDB854" FontWeight="Normal">MODS</Run></TextBlock>
      <TextBlock x:Name="Version" VerticalAlignment="Bottom" Foreground="#B9B5AB" FontSize="16" Margin="10,0,0,4"/>
    </DockPanel>
    <Border Grid.Row="1" x:Name="Bar" Background="#1A1B1D" BorderThickness="4,0,0,0" BorderBrush="#85837C" Padding="16,13" Margin="0,18,0,22">
      <DockPanel>
        <Button x:Name="Fix" DockPanel.Dock="Right" Style="{StaticResource Amber}" Margin="16,0,0,0" VerticalAlignment="Center" Visibility="Collapsed"/>
        <StackPanel VerticalAlignment="Center">
          <TextBlock x:Name="Head" FontSize="16" FontWeight="SemiBold" TextWrapping="Wrap"/>
          <TextBlock x:Name="Detail" Foreground="#B9B5AB" TextWrapping="Wrap" Margin="0,3,0,0"/>
        </StackPanel>
      </DockPanel>
    </Border>
    <ScrollViewer Grid.Row="2" VerticalScrollBarVisibility="Auto"><StackPanel x:Name="List"/></ScrollViewer>
    <DockPanel Grid.Row="3" Margin="0,18,0,0">
      <Button x:Name="Play" DockPanel.Dock="Right" Style="{StaticResource Amber}" FontSize="20" Padding="46,13">PLAY</Button>
      <Button x:Name="Repair" Style="{StaticResource Flat}" Margin="-14,0,0,0">Repair</Button>
      <Button x:Name="Remove" Style="{StaticResource Flat}">Uninstall</Button>
      <TextBlock/>
    </DockPanel>
  </Grid>
</Window>
'@
$Window = [Windows.Markup.XamlReader]::Load((New-Object Xml.XmlNodeReader $xaml))
$Window.Height = [Math]::Min(850, [Windows.SystemParameters]::WorkArea.Height)
$UI = @{}
foreach ($n in 'Page', 'Version', 'Build', 'Bar', 'Fix', 'Head', 'Detail', 'List', 'Play', 'Repair', 'Remove') { $UI[$n] = $Window.FindName($n) }

$App = @{ Status = $null; Busy = $false; Running = $false; Packs = @(); Names = @{}; Sure = $false; FixDo = $null; Error = $null; Note = $null; Newer = $null; Switches = @{} }
function Brush([string]$Color) { (New-Object Windows.Media.BrushConverter).ConvertFromString($Color) }

# --- defilade-mod.ps1, in a process of its own so the window stays alive ---
function Quote([string]$Text) { "'" + $Text.Replace("'", "''") + "'" }
function Start-Script([string]$File, [string]$Arguments) {
    $code = "`$ProgressPreference='SilentlyContinue'; [Console]::OutputEncoding=[Text.Encoding]::UTF8; try { & $(Quote $File) $Arguments 3>`$null 6>`$null } " +
    "catch { `$e = `$_.Exception; while (`$e.InnerException) { `$e = `$e.InnerException }; [Console]::Out.Write('<error>' + `$e.Message); exit 1 }"
    $info = New-Object Diagnostics.ProcessStartInfo 'powershell.exe'
    $info.Arguments = '-NoProfile -NonInteractive -ExecutionPolicy Bypass -EncodedCommand ' + [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($code))
    $info.UseShellExecute = $false; $info.CreateNoWindow = $true
    $info.RedirectStandardOutput = $true; $info.StandardOutputEncoding = [Text.Encoding]::UTF8
    $process = [Diagnostics.Process]::Start($info)
    @{ Process = $process; Text = $process.StandardOutput.ReadToEndAsync() }
}
function Start-Work([string]$File, [string]$Arguments, [scriptblock]$Then) {
    $script:Job = Start-Script $File $Arguments
    $script:Job.Then = $Then
    $App.Busy = $true
    $JobTimer.Start()
}
function Start-Tool([string]$Arguments, [scriptblock]$Then) {
    if ($GameDir) { $Arguments += ' -GameDir ' + (Quote $GameDir) }
    if ($StateDir) { $Arguments += ' -StateDir ' + (Quote $StateDir) }
    Start-Work $Tool $Arguments $Then
}
$JobTimer = New-Object Windows.Threading.DispatcherTimer
$JobTimer.Interval = [TimeSpan]::FromMilliseconds(80)
$JobTimer.Add_Tick({
        if (-not $script:Job.Process.HasExited -or -not $script:Job.Text.IsCompleted) { return }
        $JobTimer.Stop()
        $App.Busy = $false
        $text = $script:Job.Text.Result
        $App.Error = $null
        if ($script:Job.Process.ExitCode -ne 0) {
            $App.Error = if ($text -match '(?s)<error>(.+)$') { $Matches[1].Trim() } else { 'The mod tool stopped without saying why.' }
        }
        & $script:Job.Then $text
    })

function Update-Status {
    Start-Tool 'status -Json' {
        param($text)
        $App.Status = if ($App.Error) { $null } else { $text | ConvertFrom-Json }
        Show-State
        # Right after an update of the launcher the new mods go in without another click.
        if ($script:Updated -and -not $App.Running) {
            $script:Updated = $false
            if ((Get-Situation) -eq 'update') { Invoke-Action 'install' 'Updating the mods...' $null }
        }
    }
    Show-State
}
# Runs one action, then reads the state again. An error stays on screen until the next action.
function Invoke-Action([string]$Arguments, [string]$Doing, [string]$Done) {
    if ($App.Busy) { return }
    $App.Sure = $false; $App.Note = $Doing
    $script:DoneText = $Done
    Start-Tool $Arguments {
        $script:ActionError = $App.Error
        $App.Note = if ($App.Error) { $null } else { $script:DoneText }
        Start-Tool 'status -Json' {
            param($text)
            if (-not $App.Error) { $App.Status = $text | ConvertFrom-Json }
            if ($script:ActionError) { $App.Error = $script:ActionError }
            Show-State
        }
        Show-State
    }
    Show-State
}

# --- newer versions on GitHub ---
# Asked for on the side, so nothing waits for it. No answer, or no internet, is the same as nothing new.
$FeedArgument = if ($Feed) { ' -Feed ' + (Quote $Feed) } else { '' }
$NewsTimer = New-Object Windows.Threading.DispatcherTimer
$NewsTimer.Interval = [TimeSpan]::FromMilliseconds(200)
$NewsTimer.Add_Tick({
        if (-not $script:News.Process.HasExited -or -not $script:News.Text.IsCompleted) { return }
        $NewsTimer.Stop()
        if ($script:News.Process.ExitCode -eq 0 -and $script:News.Text.Result.Trim()) {
            $App.Newer = ($script:News.Text.Result | ConvertFrom-Json).version
            $App.Note = $null
            Show-State
        }
    })
function Find-Update {
    $script:News = Start-Script $Updater "check$FeedArgument"
    $NewsTimer.Start()
}
$StartAgain = {
    Start-Process powershell -WindowStyle Hidden -ArgumentList "-NoProfile -STA -ExecutionPolicy Bypass -File `"$Here\launcher.ps1`" -Updated"
    $Window.Close()
}
function Get-Update {
    if ($App.Busy) { return }
    $App.Note = 'Downloading...'; $App.Error = $null
    Start-Work $Updater "get$FeedArgument" {
        $App.Note = $null
        if (-not $App.Error) { $App.Newer = $null; & $StartAgain }
        Show-State
    }
    Show-State
}

# --- what comes with this launcher ---
function Read-Packs {
    $dir = Join-Path $Here 'packages'
    $App.Packs = @(if (Test-Path -LiteralPath $dir) {
            Get-ChildItem -LiteralPath $dir -Directory | ForEach-Object { [IO.File]::ReadAllText((Join-Path $_.FullName 'payload.json')) | ConvertFrom-Json }
        })
    $games = Join-Path $dir 'core\files\dfl\games.json'
    if (Test-Path -LiteralPath $games) {
        foreach ($p in ([IO.File]::ReadAllText($games) | ConvertFrom-Json).PSObject.Properties) {
            if ($p.Value -match '^(.+), build (\d+)$') { $App.Names[$Matches[2]] = $Matches[1] }
        }
    }
}
function Test-Supported([string]$Build) { -not @($App.Packs | Where-Object { @($_.supportedBuilds) -notcontains $Build }).Count }
function Get-Field($Object, [string]$Name) { if ($Object -and $Object.PSObject.Properties[$Name]) { $Object.$Name } }

# One word for the state of things, most pressing first.
function Get-Situation {
    if (-not $App.Status) { return $(if ($App.Error) { 'error' } else { 'reading' }) }
    $have = @($App.Status.installed)
    if (-not (Test-Supported $App.Status.build)) { return 'untested' }
    if (-not $have.Count) { return 'none' }
    foreach ($p in $App.Packs) {
        $mine = $have | Where-Object { $_.id -eq $p.id }
        if (-not $mine) { return 'partial' }
        if ([version]$mine.version -lt [version]$p.version) { return 'update' }
    }
    if (@($have | Where-Object { @($_.broken).Count }).Count) { return 'broken' }
    if ($App.Status.nextBuild -and -not (Test-Supported $App.Status.nextBuild)) { return 'waiting' }
    'fine'
}

function Set-Bar([string]$Color, [string]$Head, [string]$Detail, [string]$Fix, [string]$Do) {
    $UI.Bar.BorderBrush = Brush $Color
    $UI.Head.Text = $Head
    $UI.Detail.Text = $Detail
    $UI.Detail.Visibility = if ($Detail) { 'Visible' } else { 'Collapsed' }
    $UI.Fix.Content = $Fix
    $UI.Fix.Visibility = if ($Fix) { 'Visible' } else { 'Collapsed' }
    $App.FixDo = $Do
}

function Show-State {
    $amber = '#EDB854'; $green = '#7FA65A'; $red = '#CF5B45'; $grey = '#85837C'
    $s = $App.Status
    $have = @(if ($s) { $s.installed })
    $plugins = @($have | Where-Object { $_.plugin })
    $on = @($plugins | Where-Object { $_.on })
    $UI.Version.Text = $Release
    $UI.Build.Text = if (-not $s) { '' } elseif ($App.Names[$s.build]) { "Game $($App.Names[$s.build])" } else { "Game build $($s.build)" }

    $now = Get-Situation
    switch ($now) {
        'reading' { Set-Bar $grey 'Looking at your game...' '' }
        'error' { Set-Bar $red "Couldn't read your game" $App.Error 'TRY AGAIN' 'status' }
        'untested' {
            if ($have.Count) { Set-Bar $amber "The mods aren't tested on this version of the game" "They stay off, and the game works as usual. Get the new version of the mods to turn them on again." }
            else { Set-Bar $amber "These mods don't support your version of the game" 'Get the newest version of the mods, or let Steam update the game.' }
        }
        'none' { Set-Bar $amber 'The mods are not installed yet' 'The one game file they replace is backed up first.' 'INSTALL' 'install' }
        'update' { Set-Bar $amber 'A newer version of the mods is ready' 'It came with this launcher.' 'UPDATE' 'install' }
        'partial' { Set-Bar $amber 'Some of the mods are not installed' '' 'INSTALL' 'install' }
        'broken' { Set-Bar $amber 'Some mod files are missing or changed' 'A game update or a file check in Steam can do that.' 'REPAIR' 'install' }
        'waiting' { Set-Bar $amber 'Steam has a game update waiting' "The mods aren't tested on it. They will stay off after the update until there is a new version of them." }
        'fine' {
            if ($on.Count) { Set-Bar $green 'Ready to play with mods' ((@($on | ForEach-Object { $_.name }) -join ', ') + ' will be on.') }
            else { Set-Bar $grey 'All mods are turned off' 'The game starts without them.' }
        }
    }
    if ($App.Newer) { Set-Bar $amber "T Defilade Mods $($App.Newer) is out" 'It downloads from GitHub. Your choices below stay as they are.' 'UPDATE' 'get' }
    if ($now -ne 'error' -and $App.Error) { Set-Bar $red "That didn't work" $App.Error $UI.Fix.Content $App.FixDo }
    elseif ($App.Running) { Set-Bar $grey 'Defilade is running' 'Close it to change mods.' }
    elseif ($App.Note) { $UI.Head.Text = $App.Note }

    $UI.List.Children.Clear()
    $App.Switches = @{}
    $rows = @($plugins) + @($App.Packs | Where-Object { $_.id -ne 'core' -and @($have | ForEach-Object { $_.id }) -notcontains $_.id })
    foreach ($r in $rows) { if ($r) { Add-Row $r } }

    $free = -not $App.Busy -and -not $App.Running
    $UI.Fix.IsEnabled = $free
    $UI.Repair.IsEnabled = $free -and $have.Count -and $now -ne 'untested'
    $UI.Remove.IsEnabled = $free -and $have.Count
    $UI.Remove.Content = if ($App.Sure) { 'Click again to remove' } else { 'Uninstall' }
    $UI.Remove.Foreground = Brush $(if ($App.Sure) { '#E88470' } else { '#B9B5AB' })
    $UI.Play.IsEnabled = $free
}

function Add-Row($Item) {
    $pack = $App.Packs | Where-Object { $_.id -eq $Item.id }
    $installed = [bool]$Item.PSObject.Properties['on']
    $row = New-Object Windows.Controls.DockPanel
    $row.Margin = '0,0,0,20'
    $box = New-Object Windows.Controls.CheckBox
    $box.Style = $Window.FindResource('Switch')
    $box.IsChecked = $installed -and $Item.on
    $box.IsEnabled = $installed -and -not $App.Busy -and -not $App.Running
    $box.VerticalAlignment = 'Top'; $box.Margin = '0,1,18,0'; $box.Tag = $Item.id
    [Windows.Automation.AutomationProperties]::SetName($box, "$($Item.name) on or off")
    $box.Add_Click({
            param($from)
            $to = if ($from.IsChecked) { 'enable' } else { 'disable' }
            Invoke-Action "$to -Id $($from.Tag)" 'Saving...' $null
        })
    $App.Switches[$Item.id] = $box
    [Windows.Controls.DockPanel]::SetDock($box, 'Left')
    [void]$row.Children.Add($box)
    $text = New-Object Windows.Controls.StackPanel
    $lines = @(, @($Item.name, 17, '#E9E5DB'))
    if (Get-Field $pack 'about') { $lines += , @($pack.about, 14, '#B9B5AB') }
    $small = "Version $($Item.version)"
    if (Get-Field $pack 'neededBy') { $small += "   |   Needed by: $($pack.neededBy.Substring(0, 1).ToLower() + $pack.neededBy.Substring(1))" }
    $needs = @(Get-Field $pack 'requires' | Where-Object { $_ -and $_ -ne 'core' } | ForEach-Object { $n = $_; $App.Packs | Where-Object { $_.id -eq $n } | ForEach-Object { $_.name } })
    if ($needs.Count) { $small += "   |   Works on top of: $($needs -join ', ')" }
    $lines += , @($small, 13, '#85837C')
    foreach ($l in $lines) {
        $t = New-Object Windows.Controls.TextBlock
        $t.Text = $l[0]; $t.FontSize = $l[1]; $t.Foreground = Brush $l[2]; $t.TextWrapping = 'Wrap'; $t.Margin = '0,0,0,4'
        [void]$text.Children.Add($t)
    }
    [void]$row.Children.Add($text)
    [void]$UI.List.Children.Add($row)
}

function Test-Running {
    foreach ($p in @(Get-Process -Name 'Defilade' -ErrorAction SilentlyContinue)) {
        $exe = $null
        try { $exe = $p.Path } catch { }
        if (-not $exe -or ($App.Status -and $exe -eq (Join-Path $App.Status.gameDir 'Defilade.exe'))) { return $true }
    }
    $false
}

$UI.Fix.Add_Click({
        if ($App.FixDo -eq 'get') { Get-Update } elseif ($App.FixDo -eq 'install') { Invoke-Action 'install' 'Working on it...' $null } else { $App.Error = $null; Update-Status }
    })
$UI.Repair.Add_Click({
        # From this launcher's own packages, unless something newer is installed.
        $newer = @($App.Status.installed | Where-Object { $i = $_; @($App.Packs | Where-Object { $_.id -eq $i.id -and [version]$_.version -lt [version]$i.version }).Count })
        Invoke-Action $(if ($newer.Count) { 'repair' } else { 'install' }) 'Repairing...' 'Repaired'
    })
$UI.Remove.Add_Click({
        if ($App.Sure) { Invoke-Action 'uninstall' 'Removing...' $null } else { $App.Sure = $true; Show-State }
    })
$StartGame = { Start-Process 'steam://rungameid/5246700' }
$UI.Play.Add_Click({
        $App.Note = 'Starting through Steam...'; $App.Error = $null
        try { & $StartGame } catch { $App.Note = $null; $App.Error = "Steam didn't open. Start Defilade from your Steam library." }
        Show-State
    })
# Notices when the game opens or closes, and looks again after it closed: Steam may have updated it.
$GameTimer = New-Object Windows.Threading.DispatcherTimer
$GameTimer.Interval = [TimeSpan]::FromSeconds(2)
$GameTimer.Add_Tick({
        if ($App.Busy) { return }
        $was = $App.Running
        $App.Running = Test-Running
        if ($was -ne $App.Running) { $App.Note = $null; $App.Sure = $false; if ($App.Running) { Show-State } else { Update-Status } }
    })

Read-Packs
$App.Running = Test-Running
if (-not $NoShow) {
    $Window.Add_Loaded({ Update-Status; Find-Update; $GameTimer.Start() })
    [void]$Window.ShowDialog()
}
