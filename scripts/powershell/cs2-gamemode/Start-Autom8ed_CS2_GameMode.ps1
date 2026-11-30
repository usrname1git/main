# Start-Autom8ed_CS2_GameMode.ps1
# All-inclusive CS2 GameMode launcher with a native dark-mode options window.
# Supports one-shot apply-and-exit (like Start-CS2-Affinity.ps1), resident polling loop,
# or instant restore, plus CLI bypass (-NoGui / -GameOn / -GameOff / -DryRun / -NoCS2).
# Works in Windows PowerShell 5.1 and PowerShell 7+.
#
# Usage:
#   .\Start-Autom8ed_CS2_GameMode.ps1                 # Open dark-mode options dialog
#   .\Start-Autom8ed_CS2_GameMode.ps1 -NoGui          # Headless default polling loop (auto-elevates)
#   .\Start-Autom8ed_CS2_GameMode.ps1 -NoCS2          # Headless polling loop without launching CS2
#   .\Start-Autom8ed_CS2_GameMode.ps1 -GameOn         # Headless one-shot apply + exit
#   .\Start-Autom8ed_CS2_GameMode.ps1 -GameOff        # Headless one-shot restore + exit
#   .\Start-Autom8ed_CS2_GameMode.ps1 -DryRun         # Show CPU topology & mask without launching

[CmdletBinding()]
param(
    [switch]$NoGui,
    [switch]$NoCS2,
    [switch]$GameOn,
    [switch]$GameOff,
    [switch]$DryRun,
    [switch]$Direct,
    [switch]$NoAffinity,
    [switch]$NoBoost,
    [switch]$NoBrowsers,
    [switch]$PauseGodBrain,
    [string]$GodBrainRepo = '',
    [string[]]$StopServices = @(),
    [int]$PollSeconds = 3,
    [string]$SteamExe = '',
    [int]$TimeoutSeconds = 45,
    [switch]$TestGuiBuild
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$ScriptDir = if (-not [string]::IsNullOrWhiteSpace($PSScriptRoot)) {
    $PSScriptRoot
} else {
    Split-Path -Parent $MyInvocation.MyCommand.Definition
}
$GameMode = Join-Path $ScriptDir 'Autom8ed_CS2_GameMode.ps1'
if (-not (Test-Path -LiteralPath $GameMode -PathType Leaf)) {
    throw "Missing engine script: $GameMode"
}

$PrefsDir  = Join-Path $env:LOCALAPPDATA 'Autom8ed'
$PrefsFile = Join-Path $PrefsDir 'cs2-gamemode-prefs.json'

function Test-IsAdministrator {
    $identity  = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = [Security.Principal.WindowsPrincipal]$identity
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-PowerShellHostExe {
    $exe = (Get-Process -Id $PID).MainModule.FileName
    if (-not [string]::IsNullOrWhiteSpace($exe) -and (Test-Path -LiteralPath $exe -PathType Leaf)) {
        return $exe
    }
    if ($PSVersionTable.PSEdition -eq 'Core') { return 'pwsh.exe' }
    return 'powershell.exe'
}

function Find-DefaultGodBrainRepo {
    $candidates = @()
    if (-not [string]::IsNullOrWhiteSpace($GodBrainRepo)) { $candidates += $GodBrainRepo }
    $candidates += @(
        (Join-Path $env:USERPROFILE 'Documents\GitHub\GodBrain'),
        (Join-Path (Split-Path (Split-Path (Split-Path $ScriptDir -Parent) -Parent) -Parent) 'GodBrain')
    )
    foreach ($dir in $candidates) {
        if (-not [string]::IsNullOrWhiteSpace($dir) -and
            (Test-Path -LiteralPath (Join-Path $dir 'GodBrain-Cs2.ps1') -PathType Leaf)) {
            return [System.IO.Path]::GetFullPath($dir)
        }
    }
    return ''
}

function Get-DefaultPreferences {
    return [ordered]@{
        RunMode       = 'OneShot'       # OneShot | Poll | Restore
        PollSeconds   = 3
        LaunchCS2     = $true
        PinAffinity   = $true
        DirectMode    = $false
        BoostCS2      = $false          # Off by default to avoid opening cs2.exe handles under kernel AC
        StarveBrowsers = $true
        Browsers      = 'msedge, brave, chrome, opera, firefox'
        PauseGodBrain = $false
        GodBrainRepo  = (Find-DefaultGodBrainRepo)
        StopServices  = ''
        TimeoutSeconds = 45
    }
}

function Read-Preferences {
    $prefs = Get-DefaultPreferences
    if (-not (Test-Path -LiteralPath $PrefsFile -PathType Leaf)) { return $prefs }
    try {
        $raw = Get-Content -LiteralPath $PrefsFile -Raw -ErrorAction Stop
        $saved = $raw | ConvertFrom-Json -ErrorAction Stop
        foreach ($key in @($prefs.Keys)) {
            if ($null -ne $saved.PSObject.Properties[$key]) {
                $prefs[$key] = $saved.$key
            }
        }
        if ([string]::IsNullOrWhiteSpace([string]$prefs.GodBrainRepo)) {
            $prefs.GodBrainRepo = Find-DefaultGodBrainRepo
        }
    } catch {
        Write-Warning ("Could not read saved preferences ({0}); using defaults." -f $_.Exception.Message)
    }
    return $prefs
}

function Save-Preferences {
    param([System.Collections.IDictionary]$Prefs)
    if (-not (Test-Path -LiteralPath $PrefsDir)) {
        $null = New-Item -Path $PrefsDir -ItemType Directory -Force
    }
    $tmp = "$PrefsFile.tmp"
    $utf8 = New-Object System.Text.UTF8Encoding $false
    [System.IO.File]::WriteAllText($tmp, ($Prefs | ConvertTo-Json -Depth 4), $utf8)
    Move-Item -LiteralPath $tmp -Destination $PrefsFile -Force
}

function ConvertTo-EngineArguments {
    param([System.Collections.IDictionary]$Config)
    $params = [ordered]@{}
    $cliTokens = New-Object System.Collections.Generic.List[string]

    if ($Config.RunMode -eq 'Restore') {
        $params['GameOff'] = $true
        $cliTokens.Add('-GameOff')
        if (-not $Config.StarveBrowsers) {
            $params['NoBrowsers'] = $true
            $cliTokens.Add('-NoBrowsers')
        }
    } else {
        if ($Config.RunMode -eq 'OneShot') {
            $params['GameOn'] = $true
            $cliTokens.Add('-GameOn')
        } else {
            $poll = [Math]::Max(1, [int]$Config.PollSeconds)
            $params['PollSeconds'] = $poll
            $cliTokens.Add('-PollSeconds')
            $cliTokens.Add([string]$poll)
        }

        if ($Config.LaunchCS2) {
            $params['LaunchCS2'] = $true
            $cliTokens.Add('-LaunchCS2')
        }
        if (-not $Config.PinAffinity) {
            $params['NoAffinity'] = $true
            $cliTokens.Add('-NoAffinity')
        } elseif ($Config.DirectMode) {
            $params['Direct'] = $true
            $cliTokens.Add('-Direct')
        }
        if (-not $Config.BoostCS2) {
            $params['NoBoost'] = $true
            $cliTokens.Add('-NoBoost')
        }
        if (-not $Config.StarveBrowsers) {
            $params['NoBrowsers'] = $true
            $cliTokens.Add('-NoBrowsers')
        } else {
            $browserList = @(([string]$Config.Browsers).Split(',') | ForEach-Object { $_.Trim() } | Where-Object { $_ })
            if ($browserList.Count -gt 0) {
                $params['Browsers'] = $browserList
                $cliTokens.Add('-Browsers')
                $cliTokens.Add(($browserList -join ','))
            }
        }
        if ($Config.PauseGodBrain) {
            $params['PauseGodBrain'] = $true
            $cliTokens.Add('-PauseGodBrain')
            if (-not [string]::IsNullOrWhiteSpace([string]$Config.GodBrainRepo)) {
                $params['GodBrainRepo'] = [string]$Config.GodBrainRepo
                $cliTokens.Add('-GodBrainRepo')
                $cliTokens.Add([string]$Config.GodBrainRepo)
            }
        }
        $svcList = @(([string]$Config.StopServices).Split(',') | ForEach-Object { $_.Trim() } | Where-Object { $_ })
        if ($svcList.Count -gt 0) {
            $params['StopServices'] = $svcList
            $cliTokens.Add('-StopServices')
            $cliTokens.Add(($svcList -join ','))
        }
        if (-not [string]::IsNullOrWhiteSpace($SteamExe)) {
            $params['SteamExe'] = $SteamExe
            $cliTokens.Add('-SteamExe')
            $cliTokens.Add($SteamExe)
        }
        $timeout = [Math]::Max(5, [int]$Config.TimeoutSeconds)
        if ($timeout -ne 45) {
            $params['TimeoutSeconds'] = $timeout
            $cliTokens.Add('-TimeoutSeconds')
            $cliTokens.Add([string]$timeout)
        }
    }

    $needsAdmin = ($Config.RunMode -eq 'Restore') -or
        [bool]$Config.StarveBrowsers -or
        [bool]$Config.BoostCS2 -or
        ([bool]$Config.PinAffinity -and [bool]$Config.DirectMode) -or
        [bool]$Config.PauseGodBrain -or
        (@(([string]$Config.StopServices).Split(',') | ForEach-Object { $_.Trim() } | Where-Object { $_ }).Count -gt 0)

    return [pscustomobject]@{
        Params     = $params
        CliTokens  = $cliTokens.ToArray()
        NeedsAdmin = $needsAdmin
    }
}

function Format-CliArg([string]$Value) {
    if ($Value -match '[\s"`$]') {
        return '"' + ($Value -replace '"', '\"') + '"'
    }
    return $Value
}

function Invoke-GameModeEngine {
    param([pscustomobject]$Spec)

    if ($Spec.NeedsAdmin -and -not (Test-IsAdministrator)) {
        $hostExe = Get-PowerShellHostExe
        $quotedArgs = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Format-CliArg $GameMode))
        foreach ($tok in $Spec.CliTokens) {
            $quotedArgs += Format-CliArg $tok
        }
        Write-Host '[*] Selected options require Administrator privileges; requesting UAC elevation...'
        Start-Process -FilePath $hostExe -ArgumentList ($quotedArgs -join ' ') -Verb RunAs
        return
    }

    $engineParams = $Spec.Params
    & $GameMode @engineParams
}

function Get-TopologySummaryText {
    try {
        $lines = & $GameMode -DryRun 6>&1 | ForEach-Object { $_.ToString() } | Where-Object { $_ -notmatch '^DryRun:' }
        if ($lines) { return ($lines -join [Environment]::NewLine) }
    } catch {
        return ('Topology probe failed: {0}' -f $_.Exception.Message)
    }
    return 'Topology unavailable'
}

# --- Headless / CLI bypass ---
$headlessRequested = $NoGui -or $NoCS2 -or $GameOn -or $GameOff -or $DryRun
if ($headlessRequested -and -not $TestGuiBuild) {
    if ($DryRun) {
        & $GameMode -DryRun
        exit $LASTEXITCODE
    }
    $cliConfig = Get-DefaultPreferences
    if ($GameOff) {
        $cliConfig.RunMode = 'Restore'
    } elseif ($GameOn) {
        $cliConfig.RunMode = 'OneShot'
    } else {
        $cliConfig.RunMode = 'Poll'
    }
    $cliConfig.PollSeconds    = $PollSeconds
    $cliConfig.LaunchCS2      = (-not $NoCS2) -and (-not $GameOff)
    $cliConfig.PinAffinity    = (-not $NoAffinity)
    $cliConfig.DirectMode     = [bool]$Direct
    $cliConfig.BoostCS2       = (-not $NoBoost)
    $cliConfig.StarveBrowsers = (-not $NoBrowsers)
    $cliConfig.PauseGodBrain  = [bool]$PauseGodBrain
    if (-not [string]::IsNullOrWhiteSpace($GodBrainRepo)) { $cliConfig.GodBrainRepo = $GodBrainRepo }
    $cliConfig.StopServices   = ($StopServices -join ', ')
    $cliConfig.TimeoutSeconds = $TimeoutSeconds

    $spec = ConvertTo-EngineArguments -Config $cliConfig
    Invoke-GameModeEngine -Spec $spec
    exit $LASTEXITCODE
}

# --- Native Dark-Mode WinForms Options Dialog ---
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

if (-not ('Autom8edDarkDwm' -as [type])) {
    Add-Type -IgnoreWarnings -TypeDefinition @"
using System;
using System.Runtime.InteropServices;

public static class Autom8edDarkDwm {
    private const int DWMWA_USE_IMMERSIVE_DARK_MODE_BEFORE_20H1 = 19;
    private const int DWMWA_USE_IMMERSIVE_DARK_MODE = 20;

    [DllImport("dwmapi.dll")]
    private static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int attrValue, int attrSize);

    public static void EnableDarkTitleBar(IntPtr hwnd) {
        if (hwnd == IntPtr.Zero) return;
        int dark = 1;
        if (DwmSetWindowAttribute(hwnd, DWMWA_USE_IMMERSIVE_DARK_MODE, ref dark, sizeof(int)) != 0) {
            DwmSetWindowAttribute(hwnd, DWMWA_USE_IMMERSIVE_DARK_MODE_BEFORE_20H1, ref dark, sizeof(int));
        }
    }
}
"@
}

function New-GameModeLauncherForm {
    param(
        [System.Collections.IDictionary]$InitialPrefs,
        [string]$TopologyText
    )

    $bgMain    = [System.Drawing.Color]::FromArgb(20, 23, 29)
    $bgCard    = [System.Drawing.Color]::FromArgb(30, 35, 44)
    $bgInput   = [System.Drawing.Color]::FromArgb(17, 20, 26)
    $fgText    = [System.Drawing.Color]::FromArgb(230, 237, 243)
    $fgMuted   = [System.Drawing.Color]::FromArgb(148, 163, 184)
    $fgAccent  = [System.Drawing.Color]::FromArgb(88, 166, 255)
    $btnGreen  = [System.Drawing.Color]::FromArgb(35, 134, 54)
    $btnSec    = [System.Drawing.Color]::FromArgb(45, 51, 59)
    $borderClr = [System.Drawing.Color]::FromArgb(55, 65, 81)

    $fontUi    = New-Object System.Drawing.Font('Segoe UI', 9.5)
    $fontBold  = New-Object System.Drawing.Font('Segoe UI', 9.5, [System.Drawing.FontStyle]::Bold)
    $fontTitle = New-Object System.Drawing.Font('Segoe UI', 12, [System.Drawing.FontStyle]::Bold)
    $fontMono  = New-Object System.Drawing.Font('Consolas', 8.75)

    $form = New-Object System.Windows.Forms.Form
    $form.Text = 'Autom8ed CS2 GameMode Launcher'
    $form.StartPosition = [System.Windows.Forms.FormStartPosition]::CenterScreen
    $form.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::FixedDialog
    $form.MaximizeBox = $false
    $form.MinimizeBox = $true
    $form.ClientSize = New-Object System.Drawing.Size(740, 676)
    $form.BackColor = $bgMain
    $form.ForeColor = $fgText
    $form.Font = $fontUi
    $form.Add_HandleCreated(({ param($s, $e) [Autom8edDarkDwm]::EnableDarkTitleBar($s.Handle) }).GetNewClosure())

    function New-Card([int]$y, [int]$h, [string]$title) {
        $p = New-Object System.Windows.Forms.Panel
        $p.Location = New-Object System.Drawing.Point(16, $y)
        $p.Size = New-Object System.Drawing.Size(708, $h)
        $p.BackColor = $bgCard
        $p.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
        if (-not [string]::IsNullOrEmpty($title)) {
            $lbl = New-Object System.Windows.Forms.Label
            $lbl.UseMnemonic = $false
            $lbl.Text = $title
            $lbl.Font = $fontBold
            $lbl.ForeColor = $fgAccent
            $lbl.AutoSize = $true
            $lbl.Location = New-Object System.Drawing.Point(12, 8)
            $p.Controls.Add($lbl)
        }
        $form.Controls.Add($p)
        return $p
    }

    function New-DarkButton([string]$text, [int]$x, [int]$y, [int]$w, [int]$h, [System.Drawing.Color]$back) {
        $b = New-Object System.Windows.Forms.Button
        $b.UseMnemonic = $false
        $b.Text = $text
        $b.Location = New-Object System.Drawing.Point($x, $y)
        $b.Size = New-Object System.Drawing.Size($w, $h)
        $b.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
        $b.FlatAppearance.BorderColor = $borderClr
        $b.FlatAppearance.BorderSize = 1
        $b.BackColor = $back
        $b.ForeColor = $fgText
        $b.Font = $fontBold
        $b.Cursor = [System.Windows.Forms.Cursors]::Hand
        return $b
    }

    # --- Header ---
    $lblHeader = New-Object System.Windows.Forms.Label
    $lblHeader.UseMnemonic = $false
    $lblHeader.Text = 'CS2 GameMode — All-Inclusive Launcher'
    $lblHeader.Font = $fontTitle
    $lblHeader.ForeColor = $fgText
    $lblHeader.AutoSize = $true
    $lblHeader.Location = New-Object System.Drawing.Point(16, 12)
    $form.Controls.Add($lblHeader)

    $lblSub = New-Object System.Windows.Forms.Label
    $lblSub.UseMnemonic = $false
    $lblSub.Text = 'Select options for this session (one-shot apply & exit, resident polling loop, or instant restore).'
    $lblSub.ForeColor = $fgMuted
    $lblSub.AutoSize = $true
    $lblSub.Location = New-Object System.Drawing.Point(16, 36)
    $form.Controls.Add($lblSub)

    # --- Card 1: Live CPU Topology ---
    $cardTopo = New-Card -y 62 -h 104 -title 'Detected CPU Topology (Win32 GetLogicalProcessorInformationEx)'
    $txtTopo = New-Object System.Windows.Forms.TextBox
    $txtTopo.Multiline = $true
    $txtTopo.ReadOnly = $true
    $txtTopo.WordWrap = $true
    $txtTopo.BorderStyle = [System.Windows.Forms.BorderStyle]::None
    $txtTopo.BackColor = $bgCard
    $txtTopo.ForeColor = $fgText
    $txtTopo.Font = $fontMono
    $txtTopo.Location = New-Object System.Drawing.Point(12, 30)
    $txtTopo.Size = New-Object System.Drawing.Size(684, 66)
    $txtTopo.Text = $TopologyText
    $txtTopo.TabStop = $false
    $cardTopo.Controls.Add($txtTopo)

    # --- Card 2: Run Mode ---
    $cardMode = New-Card -y 176 -h 110 -title 'Run Mode'
    $rbOneShot = New-Object System.Windows.Forms.RadioButton
    $rbOneShot.UseMnemonic = $false
    $rbOneShot.Text = 'Apply once & exit (no background polling loop — like Start-CS2-Affinity.ps1)'
    $rbOneShot.AutoSize = $true
    $rbOneShot.Location = New-Object System.Drawing.Point(14, 30)
    $rbOneShot.Checked = ($InitialPrefs.RunMode -eq 'OneShot')
    $cardMode.Controls.Add($rbOneShot)

    $rbPoll = New-Object System.Windows.Forms.RadioButton
    $rbPoll.UseMnemonic = $false
    $rbPoll.Text = 'Resident polling loop (re-starve new browser tabs & auto-restore on CS2 exit)'
    $rbPoll.AutoSize = $true
    $rbPoll.Location = New-Object System.Drawing.Point(14, 54)
    $rbPoll.Checked = ($InitialPrefs.RunMode -eq 'Poll')
    $cardMode.Controls.Add($rbPoll)

    $lblPoll = New-Object System.Windows.Forms.Label
    $lblPoll.UseMnemonic = $false
    $lblPoll.Text = 'Poll (s):'
    $lblPoll.ForeColor = $fgMuted
    $lblPoll.AutoSize = $true
    $lblPoll.Location = New-Object System.Drawing.Point(588, 56)
    $cardMode.Controls.Add($lblPoll)

    $numPoll = New-Object System.Windows.Forms.NumericUpDown
    $numPoll.Minimum = 1
    $numPoll.Maximum = 60
    $numPoll.Value = [Math]::Min(60, [Math]::Max(1, [int]$InitialPrefs.PollSeconds))
    $numPoll.Location = New-Object System.Drawing.Point(642, 52)
    $numPoll.Size = New-Object System.Drawing.Size(50, 23)
    $numPoll.BackColor = $bgInput
    $numPoll.ForeColor = $fgText
    $cardMode.Controls.Add($numPoll)

    $rbRestore = New-Object System.Windows.Forms.RadioButton
    $rbRestore.UseMnemonic = $false
    $rbRestore.Text = 'Restore now (GameOff — restore browsers to Normal + EcoQoS OFF, reset CS2)'
    $rbRestore.AutoSize = $true
    $rbRestore.Location = New-Object System.Drawing.Point(14, 78)
    $rbRestore.Checked = ($InitialPrefs.RunMode -eq 'Restore')
    $cardMode.Controls.Add($rbRestore)

    # --- Card 3: CS2 Launch & CPU Affinity ---
    $cardCs2 = New-Card -y 296 -h 136 -title 'CS2 Launch, Affinity & Priority'
    $chkLaunch = New-Object System.Windows.Forms.CheckBox
    $chkLaunch.UseMnemonic = $false
    $chkLaunch.Text = 'Launch CS2 via Steam (-applaunch 730)'
    $chkLaunch.AutoSize = $true
    $chkLaunch.Location = New-Object System.Drawing.Point(14, 30)
    $chkLaunch.Checked = [bool]$InitialPrefs.LaunchCS2
    $cardCs2.Controls.Add($chkLaunch)

    $chkAffinity = New-Object System.Windows.Forms.CheckBox
    $chkAffinity.UseMnemonic = $false
    $chkAffinity.Text = 'Pin CS2 CPU affinity (P-cores / primary X3D CCD minus Core 0)'
    $chkAffinity.AutoSize = $true
    $chkAffinity.Location = New-Object System.Drawing.Point(14, 54)
    $chkAffinity.Checked = [bool]$InitialPrefs.PinAffinity
    $cardCs2.Controls.Add($chkAffinity)

    $pnlAffMode = New-Object System.Windows.Forms.Panel
    $pnlAffMode.Location = New-Object System.Drawing.Point(34, 78)
    $pnlAffMode.Size = New-Object System.Drawing.Size(660, 24)
    $pnlAffMode.BackColor = $bgCard
    $cardCs2.Controls.Add($pnlAffMode)

    $rbInherit = New-Object System.Windows.Forms.RadioButton
    $rbInherit.UseMnemonic = $false
    $rbInherit.Text = 'Steam inheritance (AC-safe, zero cs2.exe handles)'
    $rbInherit.AutoSize = $true
    $rbInherit.Location = New-Object System.Drawing.Point(0, 1)
    $rbInherit.Checked = (-not [bool]$InitialPrefs.DirectMode)
    $pnlAffMode.Controls.Add($rbInherit)

    $rbDirect = New-Object System.Windows.Forms.RadioButton
    $rbDirect.UseMnemonic = $false
    $rbDirect.Text = 'Direct (-Direct, opens cs2.exe handle)'
    $rbDirect.AutoSize = $true
    $rbDirect.Location = New-Object System.Drawing.Point(368, 1)
    $rbDirect.Checked = [bool]$InitialPrefs.DirectMode
    $pnlAffMode.Controls.Add($rbDirect)

    $chkBoost = New-Object System.Windows.Forms.CheckBox
    $chkBoost.UseMnemonic = $false
    $chkBoost.Text = 'Boost CS2 process (High priority + EcoQoS OFF — opens cs2.exe handle)'
    $chkBoost.AutoSize = $true
    $chkBoost.Location = New-Object System.Drawing.Point(14, 104)
    $chkBoost.Checked = [bool]$InitialPrefs.BoostCS2
    $cardCs2.Controls.Add($chkBoost)

    # --- Card 4: Browsers & Host Services ---
    $cardSys = New-Card -y 442 -h 172 -title 'Background Browsers & Custom Services'
    $chkBrowsers = New-Object System.Windows.Forms.CheckBox
    $chkBrowsers.UseMnemonic = $false
    $chkBrowsers.Text = 'Starve background browsers (BelowNormal priority + Win11 EcoQoS ON)'
    $chkBrowsers.AutoSize = $true
    $chkBrowsers.Location = New-Object System.Drawing.Point(14, 30)
    $chkBrowsers.Checked = [bool]$InitialPrefs.StarveBrowsers
    $cardSys.Controls.Add($chkBrowsers)

    $txtBrowsers = New-Object System.Windows.Forms.TextBox
    $txtBrowsers.Location = New-Object System.Drawing.Point(34, 54)
    $txtBrowsers.Size = New-Object System.Drawing.Size(656, 24)
    $txtBrowsers.BackColor = $bgInput
    $txtBrowsers.ForeColor = $fgText
    $txtBrowsers.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
    $txtBrowsers.Text = [string]$InitialPrefs.Browsers
    $cardSys.Controls.Add($txtBrowsers)

    $chkGodBrain = New-Object System.Windows.Forms.CheckBox
    $chkGodBrain.UseMnemonic = $false
    $chkGodBrain.Text = 'Pause GodBrain before launch (stop GPU models/RustDesk/ClipShare, pause gym/Watch, Tailscale down)'
    $chkGodBrain.AutoSize = $true
    $chkGodBrain.Location = New-Object System.Drawing.Point(14, 84)
    $chkGodBrain.Checked = [bool]$InitialPrefs.PauseGodBrain
    $cardSys.Controls.Add($chkGodBrain)

    $txtGbRepo = New-Object System.Windows.Forms.TextBox
    $txtGbRepo.Location = New-Object System.Drawing.Point(34, 108)
    $txtGbRepo.Size = New-Object System.Drawing.Size(566, 24)
    $txtGbRepo.BackColor = $bgInput
    $txtGbRepo.ForeColor = $fgText
    $txtGbRepo.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
    $txtGbRepo.Text = [string]$InitialPrefs.GodBrainRepo
    $cardSys.Controls.Add($txtGbRepo)

    $btnBrowseGb = New-DarkButton -text 'Browse...' -x 608 -y 107 -w 82 -h 25 -back $btnSec
    $btnBrowseGb.Font = $fontUi
    $btnBrowseGb.Add_Click(({
        $fbd = New-Object System.Windows.Forms.FolderBrowserDialog
        $fbd.Description = 'Select GodBrain repository root (containing GodBrain-Cs2.ps1)'
        if (-not [string]::IsNullOrWhiteSpace($txtGbRepo.Text) -and (Test-Path -LiteralPath $txtGbRepo.Text)) {
            $fbd.SelectedPath = $txtGbRepo.Text
        }
        if ($fbd.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
            $txtGbRepo.Text = $fbd.SelectedPath
        }
        $fbd.Dispose()
    }).GetNewClosure())
    $cardSys.Controls.Add($btnBrowseGb)

    $lblSvcs = New-Object System.Windows.Forms.Label
    $lblSvcs.UseMnemonic = $false
    $lblSvcs.Text = 'Stop extra services (optional, comma-separated):'
    $lblSvcs.ForeColor = $fgMuted
    $lblSvcs.AutoSize = $true
    $lblSvcs.Location = New-Object System.Drawing.Point(14, 139)
    $cardSys.Controls.Add($lblSvcs)

    $txtSvcs = New-Object System.Windows.Forms.TextBox
    $txtSvcs.Location = New-Object System.Drawing.Point(308, 136)
    $txtSvcs.Size = New-Object System.Drawing.Size(382, 24)
    $txtSvcs.BackColor = $bgInput
    $txtSvcs.ForeColor = $fgText
    $txtSvcs.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
    $txtSvcs.Text = [string]$InitialPrefs.StopServices
    $cardSys.Controls.Add($txtSvcs)

    # --- Footer ---
    $chkSave = New-Object System.Windows.Forms.CheckBox
    $chkSave.UseMnemonic = $false
    $chkSave.Text = 'Save selections as default'
    $chkSave.AutoSize = $true
    $chkSave.ForeColor = $fgMuted
    $chkSave.Location = New-Object System.Drawing.Point(16, 634)
    $chkSave.Checked = $true
    $form.Controls.Add($chkSave)

    $btnPreview = New-DarkButton -text 'Dry Run Preview' -x 354 -y 626 -w 134 -h 34 -back $btnSec
    $btnLaunch  = New-DarkButton -text 'Launch / Apply'  -x 498 -y 626 -w 130 -h 34 -back $btnGreen
    $btnCancel  = New-DarkButton -text 'Cancel'          -x 638 -y 626 -w 86  -h 34 -back $btnSec
    $form.Controls.Add($btnPreview)
    $form.Controls.Add($btnLaunch)
    $form.Controls.Add($btnCancel)
    $form.AcceptButton = $btnLaunch
    $form.CancelButton = $btnCancel

    $readCurrentConfig = ({
        $mode = if ($rbRestore.Checked) { 'Restore' } elseif ($rbPoll.Checked) { 'Poll' } else { 'OneShot' }
        return [ordered]@{
            RunMode        = $mode
            PollSeconds    = [int]$numPoll.Value
            LaunchCS2      = $chkLaunch.Checked
            PinAffinity    = $chkAffinity.Checked
            DirectMode     = $rbDirect.Checked
            BoostCS2       = $chkBoost.Checked
            StarveBrowsers = $chkBrowsers.Checked
            Browsers       = $txtBrowsers.Text
            PauseGodBrain  = $chkGodBrain.Checked
            GodBrainRepo   = $txtGbRepo.Text.Trim()
            StopServices   = $txtSvcs.Text
            TimeoutSeconds = [int]$InitialPrefs.TimeoutSeconds
        }
    }).GetNewClosure()

    $syncUi = ({
        $isRestore = $rbRestore.Checked
        $numPoll.Enabled     = $rbPoll.Checked
        $chkLaunch.Enabled   = -not $isRestore
        $chkAffinity.Enabled = -not $isRestore
        $pnlAffMode.Enabled  = (-not $isRestore) -and $chkAffinity.Checked
        $chkBoost.Enabled    = -not $isRestore
        $txtBrowsers.Enabled = $chkBrowsers.Checked
        $chkGodBrain.Enabled = -not $isRestore
        $txtGbRepo.Enabled   = (-not $isRestore) -and $chkGodBrain.Checked
        $btnBrowseGb.Enabled = (-not $isRestore) -and $chkGodBrain.Checked
        $txtSvcs.Enabled     = -not $isRestore
        $btnLaunch.Text      = if ($isRestore) { 'Restore Now' } elseif ($chkLaunch.Checked) { 'Launch CS2' } else { 'Apply Now' }
    }).GetNewClosure()

    $rbOneShot.Add_CheckedChanged($syncUi)
    $rbPoll.Add_CheckedChanged($syncUi)
    $rbRestore.Add_CheckedChanged($syncUi)
    $chkLaunch.Add_CheckedChanged($syncUi)
    $chkAffinity.Add_CheckedChanged($syncUi)
    $chkBrowsers.Add_CheckedChanged($syncUi)
    $chkGodBrain.Add_CheckedChanged($syncUi)
    & $syncUi

    $enginePath = $GameMode
    $btnPreview.Add_Click(({
        $cfg = & $readCurrentConfig
        $spec = ConvertTo-EngineArguments -Config $cfg
        $argStr = ($spec.CliTokens | ForEach-Object { Format-CliArg $_ }) -join ' '
        $elevNote = if ($spec.NeedsAdmin) { 'Yes (Admin / UAC if not elevated)' } else { 'No (runs as standard user)' }
        $msg = "Topology:`r`n$TopologyText`r`n`r`nRequires Elevation: $elevNote`r`n`r`nCommand:`r`n`"$enginePath`" $argStr"
        [System.Windows.Forms.MessageBox]::Show($form, $msg, 'CS2 GameMode — Dry Run Preview',
            [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Information) | Out-Null
    }).GetNewClosure())

    $resultHolder = [pscustomobject]@{ Accepted = $false; Config = $null; SavePrefs = $true }
    $btnLaunch.Add_Click(({
        $cfg = & $readCurrentConfig
        if ($cfg.RunMode -ne 'Restore' -and $cfg.PauseGodBrain) {
            if ([string]::IsNullOrWhiteSpace($cfg.GodBrainRepo) -or
                -not (Test-Path -LiteralPath (Join-Path $cfg.GodBrainRepo 'GodBrain-Cs2.ps1') -PathType Leaf)) {
                [System.Windows.Forms.MessageBox]::Show(
                    $form,
                    'Pause GodBrain is checked, but GodBrain-Cs2.ps1 was not found in the specified repo path.',
                    'GodBrain Repo Not Found',
                    [System.Windows.Forms.MessageBoxButtons]::OK,
                    [System.Windows.Forms.MessageBoxIcon]::Warning) | Out-Null
                return
            }
        }
        $resultHolder.Accepted  = $true
        $resultHolder.Config    = $cfg
        $resultHolder.SavePrefs = $chkSave.Checked
        $form.DialogResult = [System.Windows.Forms.DialogResult]::OK
        $form.Close()
    }).GetNewClosure())
    $btnCancel.Add_Click(({
        $form.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
        $form.Close()
    }).GetNewClosure())

    return [pscustomobject]@{
        Form         = $form
        ResultHolder = $resultHolder
        ReadConfig   = $readCurrentConfig
    }
}

$prefs = Read-Preferences
$topoText = Get-TopologySummaryText
$ui = New-GameModeLauncherForm -InitialPrefs $prefs -TopologyText $topoText

if ($TestGuiBuild) {
    try {
        $cfg = & $ui.ReadConfig
        $spec = ConvertTo-EngineArguments -Config $cfg
        Write-Output ("GUI-TEST-OK mode={0} launch={1} affinity={2} direct={3} boost={4} browsers={5} admin={6}" -f `
            $cfg.RunMode, $cfg.LaunchCS2, $cfg.PinAffinity, $cfg.DirectMode, $cfg.BoostCS2, $cfg.StarveBrowsers, $spec.NeedsAdmin)
    } finally {
        $ui.Form.Dispose()
    }
    exit 0
}

try {
    $dialogResult = $ui.Form.ShowDialog()
    if ($dialogResult -ne [System.Windows.Forms.DialogResult]::OK -or -not $ui.ResultHolder.Accepted) {
        exit 0
    }
    $chosen = $ui.ResultHolder.Config
    if ($ui.ResultHolder.SavePrefs) {
        Save-Preferences -Prefs $chosen
    }
} finally {
    $ui.Form.Dispose()
}

$spec = ConvertTo-EngineArguments -Config $chosen
Invoke-GameModeEngine -Spec $spec
exit $LASTEXITCODE

# ─────────────────────────────────────────────────────────
# DESKTOP SHORTCUT SETUP (one-time, run from this script's directory):
#
#   $ScriptDir = $PSScriptRoot
#   $ws = New-Object -ComObject WScript.Shell
#   $sc = $ws.CreateShortcut("$env:USERPROFILE\Desktop\CS2 GameMode.lnk")
#   $sc.TargetPath       = "powershell.exe"   # or C:\pwsh\pwsh.exe
#   $sc.Arguments         = "-NoProfile -ExecutionPolicy Bypass -File `"$ScriptDir\Start-Autom8ed_CS2_GameMode.ps1`""
#   $sc.WorkingDirectory  = $ScriptDir
#   $sc.Description       = "Launch CS2 + Autom8ed GameMode (Options UI)"
#   $sc.Save()
# ─────────────────────────────────────────────────────────
