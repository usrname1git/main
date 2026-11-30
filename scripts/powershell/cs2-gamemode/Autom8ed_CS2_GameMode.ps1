# Autom8ed_CS2_GameMode.ps1
# All-inclusive CS2 optimizer engine: CPU affinity (Win32 P-core / X3D L3 CCD minus Core 0),
# optional CS2 High priority + EcoQoS OFF, optional background browser starving (BelowNormal + EcoQoS ON),
# optional GodBrain / custom service pause, and either one-shot apply-and-exit or resident polling loop.
# Works in Windows PowerShell 5.1 and PowerShell 7+.
#
# Usage:
#   .\Autom8ed_CS2_GameMode.ps1                         # Resident polling loop (starve browsers + boost CS2)
#   .\Autom8ed_CS2_GameMode.ps1 -DryRun                 # Show detected CPU topology and target affinity mask, then exit
#   .\Autom8ed_CS2_GameMode.ps1 -LaunchCS2 -GameOn      # One-shot: launch CS2 with Steam-inherited affinity + options, then exit
#   .\Autom8ed_CS2_GameMode.ps1 -LaunchCS2 -GameOn -NoBoost -NoBrowsers # Pure non-elevated AC-safe Steam affinity launch
#   .\Autom8ed_CS2_GameMode.ps1 -LaunchCS2              # Launch CS2 with Steam-inherited affinity, then poll
#   .\Autom8ed_CS2_GameMode.ps1 -GameOn                 # One-shot: apply selected options now, then exit
#   .\Autom8ed_CS2_GameMode.ps1 -GameOff                # One-shot: restore browsers + unboost CS2, then exit
#   .\Autom8ed_CS2_GameMode.ps1 -PollSeconds 5          # Change poll interval (default 3s)

[CmdletBinding()]
# PSScriptAnalyzer: disable unapproved verb warnings (this script uses system-level performance tuning verbs)
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseApprovedVerbs', '')]
param(
    [switch]$GameOn,
    [switch]$GameOff,
    [int]$PollSeconds = 3,
    [string]$SteamExe = '',
    [int]$TimeoutSeconds = 45,
    [switch]$LaunchCS2,
    [switch]$Direct,
    [switch]$NoAffinity,
    [switch]$NoBoost,
    [switch]$NoBrowsers,
    [string[]]$Browsers = @('msedge', 'brave', 'chrome', 'opera', 'firefox'),
    [switch]$PauseGodBrain,
    [string]$GodBrainRepo = '',
    [string[]]$StopServices = @(),
    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# --- Config ---
[string[]]$Browsers = @($Browsers | ForEach-Object { $_.Split(',') } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
[string[]]$StopServices = @($StopServices | ForEach-Object { $_.Split(',') } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
[string]$GameExe    = 'cs2'

$LogDir  = 'C:\Tools\autom8ed\Logs'
$LogFile = Join-Path $LogDir 'GameMode.log'

function Write-Log {
    param([string]$Message)
    if (-not (Test-Path -LiteralPath $LogDir)) {
        New-Item -Path $LogDir -ItemType Directory -Force | Out-Null
    }
    $ts = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
    "$ts $Message" | Out-File -FilePath $LogFile -Encoding UTF8 -Append -Force
}

function Resolve-SteamExe {
    param([string]$ExplicitPath)
    if ($ExplicitPath -and (Test-Path -LiteralPath $ExplicitPath)) { return $ExplicitPath }
    $reg = Get-ItemProperty -Path 'HKCU:\Software\Valve\Steam' -Name 'SteamExe' -ErrorAction SilentlyContinue
    if ($reg -and $reg.PSObject.Properties['SteamExe'] -and $reg.SteamExe -and (Test-Path -LiteralPath $reg.SteamExe)) {
        return $reg.SteamExe
    }
    foreach ($candidate in @(
        'C:\Program Files (x86)\Steam\steam.exe',
        'C:\Program Files\Steam\steam.exe'
    )) {
        if (Test-Path -LiteralPath $candidate) { return $candidate }
    }
    throw "Could not locate steam.exe. Pass -SteamExe 'C:\path\to\steam.exe'."
}

# --- Exact Win32 CPU Core & L3 Cache Topology (Intel hybrid P/E + AMD multi-CCD / X3D) ---
if (-not ('Cs2CpuTopology' -as [type])) {
    Add-Type -IgnoreWarnings -TypeDefinition @"
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

public sealed class Cs2CoreInfo {
    public ulong Mask;
    public byte EfficiencyClass;
}

public sealed class Cs2L3Info {
    public ulong Mask;
    public uint SizeBytes;
}

public static class Cs2CpuTopology {
    private const int RelationProcessorCore = 0;
    private const int RelationCache = 2;
    private const int ERROR_INSUFFICIENT_BUFFER = 122;

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool GetLogicalProcessorInformationEx(
        int relationshipType, IntPtr buffer, ref uint returnedLength);

    private static IntPtr QueryBuffer(int relation, out uint length) {
        length = 0;
        GetLogicalProcessorInformationEx(relation, IntPtr.Zero, ref length);
        if (length == 0 || Marshal.GetLastWin32Error() != ERROR_INSUFFICIENT_BUFFER) {
            throw new InvalidOperationException("GetLogicalProcessorInformationEx size query failed (" + relation + ").");
        }
        IntPtr buffer = Marshal.AllocHGlobal((int)length);
        if (!GetLogicalProcessorInformationEx(relation, buffer, ref length)) {
            Marshal.FreeHGlobal(buffer);
            throw new InvalidOperationException("GetLogicalProcessorInformationEx failed (" + relation + ").");
        }
        return buffer;
    }

    private static ulong ReadAffinityMask(IntPtr entry, int offset) {
        return IntPtr.Size == 8
            ? unchecked((ulong)Marshal.ReadInt64(entry, offset))
            : (uint)Marshal.ReadInt32(entry, offset);
    }

    public static Cs2CoreInfo[] GetCores() {
        uint length;
        IntPtr buffer = QueryBuffer(RelationProcessorCore, out length);
        try {
            var cores = new List<Cs2CoreInfo>();
            int offset = 0;
            while (offset < (int)length) {
                IntPtr entry = IntPtr.Add(buffer, offset);
                int relationship = Marshal.ReadInt32(entry, 0);
                int size = Marshal.ReadInt32(entry, 4);
                if (size <= 0) break;
                if (relationship == RelationProcessorCore) {
                    // PROCESSOR_RELATIONSHIP at +8: EfficiencyClass +9, GroupCount +30, GroupMask[0].Mask +32, Group +(32+IntPtr.Size)
                    byte eff = Marshal.ReadByte(entry, 9);
                    ushort groupCount = (ushort)Marshal.ReadInt16(entry, 30);
                    if (groupCount > 0) {
                        ushort group = (ushort)Marshal.ReadInt16(entry, 32 + IntPtr.Size);
                        if (group == 0) {
                            ulong mask = ReadAffinityMask(entry, 32);
                            if (mask != 0) cores.Add(new Cs2CoreInfo { Mask = mask, EfficiencyClass = eff });
                        }
                    }
                }
                offset += size;
            }
            return cores.ToArray();
        } finally {
            Marshal.FreeHGlobal(buffer);
        }
    }

    public static Cs2L3Info[] GetL3Caches() {
        uint length;
        IntPtr buffer = QueryBuffer(RelationCache, out length);
        try {
            var caches = new List<Cs2L3Info>();
            int offset = 0;
            while (offset < (int)length) {
                IntPtr entry = IntPtr.Add(buffer, offset);
                int relationship = Marshal.ReadInt32(entry, 0);
                int size = Marshal.ReadInt32(entry, 4);
                if (size <= 0) break;
                if (relationship == RelationCache) {
                    // CACHE_RELATIONSHIP at +8: Level +8, CacheSize +12, GroupMask.Mask +40, Group +(40+IntPtr.Size)
                    byte level = Marshal.ReadByte(entry, 8);
                    if (level == 3) {
                        ushort group = (ushort)Marshal.ReadInt16(entry, 40 + IntPtr.Size);
                        if (group == 0) {
                            uint cacheSize = (uint)Marshal.ReadInt32(entry, 12);
                            ulong mask = ReadAffinityMask(entry, 40);
                            if (mask != 0) caches.Add(new Cs2L3Info { Mask = mask, SizeBytes = cacheSize });
                        }
                    }
                }
                offset += size;
            }
            return caches.ToArray();
        } finally {
            Marshal.FreeHGlobal(buffer);
        }
    }
}
"@
}

function Get-MaskBits {
    param([uint64]$Mask)
    $bits = New-Object System.Collections.Generic.List[int]
    for ($b = 0; $b -lt 64; $b++) {
        if (($Mask -band ([uint64]1 -shl $b)) -ne 0) { $bits.Add($b) }
    }
    return $bits.ToArray()
}

function ConvertTo-AffinityIntPtr {
    param([uint64]$Mask)
    if ([IntPtr]::Size -eq 8) {
        return [IntPtr]::new([BitConverter]::ToInt64([BitConverter]::GetBytes($Mask), 0))
    }
    if ($Mask -gt [uint32]::MaxValue) {
        throw ("Affinity mask 0x{0:X} exceeds 32-bit host width. Run under 64-bit PowerShell." -f $Mask)
    }
    return [IntPtr]::new([BitConverter]::ToInt32([BitConverter]::GetBytes([uint32]$Mask), 0))
}

function ConvertFrom-AffinityIntPtr {
    param([IntPtr]$Pointer)
    if ([IntPtr]::Size -eq 8) {
        return [BitConverter]::ToUInt64([BitConverter]::GetBytes($Pointer.ToInt64()), 0)
    }
    return [uint64][BitConverter]::ToUInt32([BitConverter]::GetBytes($Pointer.ToInt32()), 0)
}

function Get-Cs2CpuTopology {
    param(
        [object[]]$Cores = $null,
        [object[]]$L3Caches = $null,
        [string]$CpuName = ''
    )
    if ([string]::IsNullOrWhiteSpace($CpuName)) {
        $cpuReg = Get-ItemProperty -Path 'HKLM:\HARDWARE\DESCRIPTION\System\CentralProcessor\0' -Name 'ProcessorNameString' -ErrorAction SilentlyContinue
        if ($cpuReg -and $cpuReg.PSObject.Properties['ProcessorNameString'] -and -not [string]::IsNullOrWhiteSpace($cpuReg.ProcessorNameString)) {
            $CpuName = $cpuReg.ProcessorNameString.Trim()
        } else {
            $CpuName = 'Unknown CPU'
        }
    }

    if ($null -eq $Cores) { $Cores = @([Cs2CpuTopology]::GetCores()) }
    if ($null -eq $L3Caches) { $L3Caches = @([Cs2CpuTopology]::GetL3Caches()) }
    if ($Cores.Count -eq 0) { throw 'Could not read CPU core topology.' }

    [uint64]$allMask = 0
    foreach ($c in $Cores) { $allMask = $allMask -bor [uint64]$c.Mask }
    $totalLogical = @(Get-MaskBits -Mask $allMask).Count

    # 1. Select P-cores (highest EfficiencyClass) on hybrid CPUs; all cores on uniform CPUs.
    $maxEff = ($Cores | Measure-Object -Property EfficiencyClass -Maximum).Maximum
    $selectedCores = @($Cores | Where-Object { $_.EfficiencyClass -eq $maxEff })
    $isHybrid = ($selectedCores.Count -lt $Cores.Count)

    # 2. On multi-CCD CPUs (multiple L3 domains overlapping selected cores), stay on one CCD (largest L3 = X3D CCD).
    [uint64]$selectedMask = 0
    foreach ($c in $selectedCores) { $selectedMask = $selectedMask -bor [uint64]$c.Mask }
    $relevantL3 = @($L3Caches | Where-Object { ([uint64]$_.Mask -band $selectedMask) -ne 0 })

    if ($relevantL3.Count -eq 0) {
        $ccdNote = 'L3 unknown'
    } elseif ($relevantL3.Count -eq 1) {
        $ccdNote = ('single L3 ({0} MB)' -f [Math]::Round($relevantL3[0].SizeBytes / 1MB))
    } else {
        $bestL3 = $relevantL3 |
            Sort-Object -Property @{ Expression = { $_.SizeBytes }; Descending = $true }, @{ Expression = { [uint64]$_.Mask }; Ascending = $true } |
            Select-Object -First 1
        $selectedCores = @($selectedCores | Where-Object { ([uint64]$_.Mask -band [uint64]$bestL3.Mask) -ne 0 })
        $ccdNote = ('multi-CCD ({0} L3 domains) -> selected {1} MB L3 CCD' -f $relevantL3.Count, [Math]::Round($bestL3.SizeBytes / 1MB))
    }

    # 3. Drop physical Core 0 (logical CPU 0 + its HT/SMT sibling if enabled) when present.
    $finalCores = @($selectedCores | Where-Object { ([uint64]$_.Mask -band [uint64]1) -eq 0 })
    if ($finalCores.Count -eq 0) { $finalCores = $selectedCores }

    [uint64]$affinityMask = 0
    foreach ($c in $finalCores) {
        $affinityMask = $affinityMask -bor [uint64]$c.Mask
    }

    $logicalIds = @(Get-MaskBits -Mask $affinityMask)
    $smtEnabled = (@($selectedCores | Where-Object { ([uint64]$_.Mask -band ([uint64]$_.Mask - 1)) -ne 0 }).Count -gt 0)

    return [pscustomobject]@{
        CpuName       = $CpuName
        PhysicalCount = $Cores.Count
        TotalLogical  = $totalLogical
        AllMask       = $allMask
        AllMaskPtr    = (ConvertTo-AffinityIntPtr -Mask $allMask)
        IsHybrid      = $isHybrid
        SmtEnabled    = $smtEnabled
        CcdNote       = $ccdNote
        FinalCores    = $finalCores
        AffinityMask  = $affinityMask
        AffinityPtr   = (ConvertTo-AffinityIntPtr -Mask $affinityMask)
        LogicalIds    = $logicalIds
    }
}

function Wait-ForProcessName {
    param(
        [string]$Name,
        [int]$Seconds,
        [switch]$ReturnProcesses
    )
    $deadline = (Get-Date).AddSeconds([Math]::Max(0, $Seconds))
    do {
        $procs = @([System.Diagnostics.Process]::GetProcessesByName($Name))
        if ($procs.Count -gt 0) {
            if ($ReturnProcesses) { return $procs }
            foreach ($p in $procs) { $p.Dispose() }
            return $true
        }
        if ((Get-Date) -ge $deadline) { break }
        Start-Sleep -Milliseconds 500
    } while ($true)
    if ($ReturnProcesses) { return @() }
    return $false
}

function Test-ProcessRunning {
    param([string]$Name)
    $procs = @([System.Diagnostics.Process]::GetProcessesByName($Name))
    try {
        return ($procs.Count -gt 0)
    } finally {
        foreach ($p in $procs) { $p.Dispose() }
    }
}

function Start-Cs2WithAffinity {
    param(
        [string]$ExplicitSteamExe,
        [int]$WaitSeconds,
        [switch]$UseDirect
    )
    $steamPath = Resolve-SteamExe -ExplicitPath $ExplicitSteamExe

    if ($UseDirect) {
        if (-not (Test-ProcessRunning -Name $GameExe)) {
            Write-Log '[*] Launching CS2 via Steam (-Direct mode)'
            Start-Process -FilePath $steamPath -ArgumentList @('-applaunch', '730')
        }
        $procs = @(Wait-ForProcessName -Name $GameExe -Seconds $WaitSeconds -ReturnProcesses)
        if ($procs.Count -eq 0) {
            Write-Warning ("cs2.exe did not start within {0}s." -f $WaitSeconds)
            Write-Log ("[!] cs2.exe did not start within {0}s (-Direct mode)" -f $WaitSeconds)
            return $false
        }
        foreach ($p in $procs) { $p.Dispose() }
        return $true
    }

    # Default (AC-friendly): inherit affinity from steam.exe, never open a handle to cs2.exe.
    if (Test-ProcessRunning -Name $GameExe) {
        Write-Warning 'cs2.exe is already running. Skipping Steam inheritance launch (close CS2 first or pass -Direct).'
        Write-Log '[*] cs2.exe already running; skipped Steam inheritance launch'
        return $true
    }

    $steamProcs = @([System.Diagnostics.Process]::GetProcessesByName('steam'))
    if ($steamProcs.Count -eq 0) {
        Write-Host '[*] Starting Steam...'
        Write-Log '[*] Starting Steam...'
        Start-Process -FilePath $steamPath
        if (-not (Wait-ForProcessName -Name 'steam' -Seconds 30)) {
            throw 'steam.exe did not start in time.'
        }
        # Allow Steam bootstrapper/updater to settle, then re-query live steam.exe PIDs.
        Start-Sleep -Seconds 3
        $steamProcs = @(Wait-ForProcessName -Name 'steam' -Seconds 15 -ReturnProcesses)
        if ($steamProcs.Count -eq 0) { throw 'steam.exe exited during startup.' }
    }

    $savedSteamAffinity = @{}
    $detected = $false
    try {
        try {
            foreach ($sp in $steamProcs) {
                $savedSteamAffinity[$sp.Id] = $sp.ProcessorAffinity
                $sp.ProcessorAffinity = $script:PCoreMask
            }
        } finally {
            foreach ($sp in $steamProcs) { $sp.Dispose() }
        }

        Write-Host ("[*] Launching CS2 via Steam (inheriting mask 0x{0:X})..." -f $script:AffinityMask)
        Write-Log ("[*] Launching CS2 via Steam (inheriting mask 0x{0:X})" -f $script:AffinityMask)
        Start-Process -FilePath $steamPath -ArgumentList @('-applaunch', '730')

        if (Wait-ForProcessName -Name $GameExe -Seconds $WaitSeconds) {
            $detected = $true
            Write-Host ("[*] cs2.exe detected with inherited mask 0x{0:X}. Restoring steam.exe affinity." -f $script:AffinityMask)
            Write-Log ("[+] cs2.exe detected with inherited mask 0x{0:X}; restoring steam.exe affinity" -f $script:AffinityMask)
        } else {
            Write-Warning ("cs2.exe did not appear within {0}s. Restoring steam.exe affinity." -f $WaitSeconds)
            Write-Log ("[!] cs2.exe did not appear within {0}s; restoring steam.exe affinity" -f $WaitSeconds)
        }
    } finally {
        foreach ($pidKey in $savedSteamAffinity.Keys) {
            $p = $null
            try {
                $p = [System.Diagnostics.Process]::GetProcessById($pidKey)
                $p.ProcessorAffinity = $savedSteamAffinity[$pidKey]
            } catch {
                Write-Warning ("Could not restore affinity on steam.exe (PID {0}): {1}" -f $pidKey, $_.Exception.Message)
                Write-Log ("[!] Could not restore affinity on steam.exe PID={0}: {1}" -f $pidKey, $_.Exception.Message)
            } finally {
                if ($null -ne $p) { $p.Dispose() }
            }
        }
    }
    return $detected
}

function Resolve-GodBrainRepo {
    param([string]$ExplicitRepo)
    $candidates = @()
    if (-not [string]::IsNullOrWhiteSpace($ExplicitRepo)) { $candidates += $ExplicitRepo }
    $candidates += @(
        (Join-Path $env:USERPROFILE 'Documents\GitHub\GodBrain'),
        (Join-Path (Split-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) -Parent) 'GodBrain')
    )
    foreach ($dir in $candidates) {
        if (-not [string]::IsNullOrWhiteSpace($dir)) {
            $helper = Join-Path $dir 'GodBrain-Cs2.ps1'
            if (Test-Path -LiteralPath $helper -PathType Leaf) {
                return [System.IO.Path]::GetFullPath($dir)
            }
        }
    }
    return $null
}

function Invoke-PauseCustomServices {
    if ($PauseGodBrain) {
        $gbRoot = Resolve-GodBrainRepo -ExplicitRepo $GodBrainRepo
        if (-not $gbRoot) {
            throw "PauseGodBrain requested, but GodBrain-Cs2.ps1 was not found. Pass -GodBrainRepo 'C:\path\to\GodBrain'."
        }
        $gbHelper = Join-Path $gbRoot 'GodBrain-Cs2.ps1'
        Write-Host ("[*] Pausing GodBrain services via {0}..." -f $gbHelper)
        Write-Log ("[*] Pausing GodBrain services via {0}" -f $gbHelper)
        & {
            . $gbHelper
            Suspend-GodBrainForCs2 $gbRoot
        }
    }
    foreach ($svcName in $StopServices) {
        $svc = Get-Service -Name $svcName -ErrorAction SilentlyContinue
        if (-not $svc) {
            Write-Warning ("Service '{0}' not found; skipping." -f $svcName)
            Write-Log ("[!] Service '{0}' not found; skipped" -f $svcName)
            continue
        }
        if ($svc.Status -ne [System.ServiceProcess.ServiceControllerStatus]::Stopped) {
            Write-Host ("[*] Stopping service '{0}'..." -f $svcName)
            Write-Log ("[*] Stopping service '{0}'" -f $svcName)
            Stop-Service -Name $svcName -Force -ErrorAction Stop
        } else {
            Write-Host ("[*] Service '{0}' is already stopped." -f $svcName)
        }
    }
}

$script:Topology        = Get-Cs2CpuTopology
$script:GameCoreIndices = $script:Topology.LogicalIds
$script:AffinityMask    = $script:Topology.AffinityMask
$script:PCoreMask       = $script:Topology.AffinityPtr

Write-Host ('CPU       : {0}' -f $script:Topology.CpuName)
Write-Host ('Topology  : {0} physical / {1} logical | Hybrid={2} | HT/SMT={3} | {4}' -f `
    $script:Topology.PhysicalCount, $script:Topology.TotalLogical, $script:Topology.IsHybrid, $script:Topology.SmtEnabled, $script:Topology.CcdNote)
Write-Host ('CS2 Cores : {0} physical cores (logical CPUs: {1}) | Mask=0x{2:X}' -f `
    $script:Topology.FinalCores.Count, ($script:Topology.LogicalIds -join ','), $script:AffinityMask)

if ($DryRun) {
    Write-Host 'DryRun: not applying settings or launching CS2.'
    exit 0
}

# --- Admin check (only required when elevated operations are selected) ---
$needsAdmin = $GameOff -or (-not $NoBrowsers) -or (-not $NoBoost) -or $Direct -or $PauseGodBrain -or ($StopServices.Count -gt 0)
if ($needsAdmin) {
    $identity  = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = [Security.Principal.WindowsPrincipal]$identity
    if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        Write-Warning 'Selected options require elevation. Run as Administrator (or use -DryRun / Steam-affinity-only mode).'
        exit 1
    }
}

Write-Log ('[*] CPU={0} | {1}P/{2}L | Hybrid={3} | SMT={4} | {5} | CS2 logical CPUs={6} (mask=0x{7:X})' -f `
    $script:Topology.CpuName, $script:Topology.PhysicalCount, $script:Topology.TotalLogical, `
    $script:Topology.IsHybrid, $script:Topology.SmtEnabled, $script:Topology.CcdNote, `
    ($script:GameCoreIndices -join ','), $script:AffinityMask)

# --- P/Invoke for EcoQoS / Process Power Throttling ---
$src = @"
using System;
using System.Runtime.InteropServices;
public static class ProcPower {
    public const int ProcessPowerThrottling = 4;  // ProcessInformationClass
    public const uint PROCESS_POWER_THROTTLING_CURRENT_VERSION = 1;
    public const uint PROCESS_POWER_THROTTLING_EXECUTION_SPEED = 0x1;

    [StructLayout(LayoutKind.Sequential)]
    public struct PROCESS_POWER_THROTTLING_STATE {
        public uint Version;
        public uint ControlMask;
        public uint StateMask;
    }

    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern bool SetProcessInformation(
        IntPtr hProcess,
        int ProcessInformationClass,
        ref PROCESS_POWER_THROTTLING_STATE ProcessInformation,
        int ProcessInformationSize);
}
"@
if (-not ('ProcPower' -as [type])) {
    Add-Type -TypeDefinition $src -Language CSharp
}

function Set-EcoQos {
    param(
        [System.Diagnostics.Process]$Proc,
        [bool]$Enable
    )
    try {
        $state = New-Object ProcPower+PROCESS_POWER_THROTTLING_STATE
        $state.Version     = [ProcPower]::PROCESS_POWER_THROTTLING_CURRENT_VERSION
        $state.ControlMask = [ProcPower]::PROCESS_POWER_THROTTLING_EXECUTION_SPEED
        $state.StateMask   = if ($Enable) { [ProcPower]::PROCESS_POWER_THROTTLING_EXECUTION_SPEED } else { 0 }
        $size = [System.Runtime.InteropServices.Marshal]::SizeOf([type][ProcPower+PROCESS_POWER_THROTTLING_STATE])
        $ok = [ProcPower]::SetProcessInformation(
            $Proc.Handle,
            [ProcPower]::ProcessPowerThrottling,
            [ref]$state,
            $size)
        if (-not $ok) {
            $err = [System.Runtime.InteropServices.Marshal]::GetLastWin32Error()
            Write-Log "[!] EcoQoS($Enable) failed for $($Proc.ProcessName) PID=$($Proc.Id) Win32Error=$err"
        }
    } catch {
        Write-Log "[!] EcoQoS($Enable) exception for $($Proc.ProcessName) PID=$($Proc.Id): $($_.Exception.Message)"
    }
}

function Get-TargetBrowserProcesses {
    $list = New-Object System.Collections.Generic.List[System.Diagnostics.Process]
    foreach ($name in $Browsers) {
        foreach ($p in @([System.Diagnostics.Process]::GetProcessesByName($name))) {
            $list.Add($p)
        }
    }
    return $list.ToArray()
}

# --- Apply / Restore functions ---
function Invoke-StarveBrowsers {
    param([switch]$OnlyUnthrottled)
    $procs = @(Get-TargetBrowserProcesses)
    try {
        foreach ($p in $procs) {
            try {
                if ($OnlyUnthrottled -and $p.PriorityClass -eq [System.Diagnostics.ProcessPriorityClass]::BelowNormal) {
                    continue
                }
                if ($p.PriorityClass -ne [System.Diagnostics.ProcessPriorityClass]::BelowNormal) {
                    $p.PriorityClass = [System.Diagnostics.ProcessPriorityClass]::BelowNormal
                }
                Set-EcoQos -Proc $p -Enable $true
                Write-Log "[-] STARVE $($p.ProcessName) PID=$($p.Id)"
            } catch {
                Write-Log "[!] STARVE fail $($p.ProcessName) PID=$($p.Id): $($_.Exception.Message)"
            }
        }
    } finally {
        foreach ($p in $procs) { $p.Dispose() }
    }
}

function Invoke-RestoreBrowsers {
    $procs = @(Get-TargetBrowserProcesses)
    try {
        foreach ($p in $procs) {
            try {
                if ($p.PriorityClass -ne [System.Diagnostics.ProcessPriorityClass]::Normal) {
                    $p.PriorityClass = [System.Diagnostics.ProcessPriorityClass]::Normal
                }
                Set-EcoQos -Proc $p -Enable $false
                Write-Log "[+] RESTORE $($p.ProcessName) PID=$($p.Id)"
            } catch {
                Write-Log "[!] RESTORE fail $($p.ProcessName) PID=$($p.Id): $($_.Exception.Message)"
            }
        }
    } finally {
        foreach ($p in $procs) { $p.Dispose() }
    }
}

function Invoke-BoostGame {
    if ($NoBoost -and ($NoAffinity -or -not $Direct)) {
        # Zero cs2.exe handle opens when boost is disabled and affinity is either off or inherited via steam.exe
        return
    }
    $procs = @([System.Diagnostics.Process]::GetProcessesByName($GameExe))
    try {
        foreach ($p in $procs) {
            if (-not $NoBoost) {
                try {
                    if ($p.PriorityClass -ne [System.Diagnostics.ProcessPriorityClass]::High) {
                        $p.PriorityClass = [System.Diagnostics.ProcessPriorityClass]::High
                        Write-Log "[+] CS2 PID=$($p.Id) -> High priority"
                    }
                } catch {
                    Write-Log "[!] BOOST priority fail PID=$($p.Id): $($_.Exception.Message)"
                }

                Set-EcoQos -Proc $p -Enable $false
            }

            if (-not $NoAffinity) {
                try {
                    $currentMask = ConvertFrom-AffinityIntPtr -Pointer $p.ProcessorAffinity
                    if ($currentMask -ne $script:AffinityMask) {
                        $p.ProcessorAffinity = $script:PCoreMask
                        Write-Log ("[+] CS2 PID={0} -> Affinity set to logical CPUs {1} (mask=0x{2:X})" -f $p.Id, ($script:GameCoreIndices -join ','), $script:AffinityMask)
                    } else {
                        Write-Log ("[*] CS2 PID={0} already pinned to mask=0x{1:X}" -f $p.Id, $script:AffinityMask)
                    }
                } catch {
                    Write-Log "[!] BOOST affinity fail PID=$($p.Id): $($_.Exception.Message) (may be protected by kernel AC; use -LaunchCS2 without -Direct to inherit from steam.exe)"
                }
            }
        }
    } finally {
        foreach ($p in $procs) { $p.Dispose() }
    }
}

function Invoke-UnboostGame {
    $procs = @([System.Diagnostics.Process]::GetProcessesByName($GameExe))
    try {
        foreach ($p in $procs) {
            try {
                $p.PriorityClass = [System.Diagnostics.ProcessPriorityClass]::Normal
                $p.ProcessorAffinity = $script:Topology.AllMaskPtr
                Write-Log ("[*] CS2 PID={0} -> Restored Normal priority and all-cores mask=0x{1:X}" -f $p.Id, $script:Topology.AllMask)
            } catch {
                Write-Log "[!] UNBOOST CS2 fail PID=$($p.Id): $($_.Exception.Message)"
            }
        }
    } finally {
        foreach ($p in $procs) { $p.Dispose() }
    }
}

# --- One-shot restore mode ---
if ($GameOff) {
    Write-Log '[cmd] GameOff (manual)'
    if (-not $NoBrowsers) { Invoke-RestoreBrowsers }
    if (-not $NoBoost -or -not $NoAffinity) { Invoke-UnboostGame }
    Write-Log '[+] GameOff applied. Exiting.'
    exit 0
}

# --- Optional pre-launch GodBrain / custom service pause ---
if ($PauseGodBrain -or $StopServices.Count -gt 0) {
    Invoke-PauseCustomServices
}

# --- Optional launch via Steam (inherited affinity unless -NoAffinity or -Direct) ---
if ($LaunchCS2) {
    if ($NoAffinity) {
        if (-not (Test-ProcessRunning -Name $GameExe)) {
            $steamPath = Resolve-SteamExe -ExplicitPath $SteamExe
            Write-Host '[*] Launching CS2 via Steam (CPU affinity unchanged)...'
            Write-Log '[*] Launching CS2 via Steam (-NoAffinity)'
            Start-Process -FilePath $steamPath -ArgumentList @('-applaunch', '730')
            $null = Wait-ForProcessName -Name $GameExe -Seconds $TimeoutSeconds
        }
    } else {
        $null = Start-Cs2WithAffinity -ExplicitSteamExe $SteamExe -WaitSeconds $TimeoutSeconds -UseDirect:$Direct
    }
}

# --- One-shot apply-and-exit mode ---
if ($GameOn) {
    Write-Log '[cmd] GameOn (one-shot)'
    if (-not $NoBrowsers) { Invoke-StarveBrowsers }
    Invoke-BoostGame
    Write-Log '[+] GameOn applied. Exiting.'
    exit 0
}

# --- Polling loop: auto-detect CS2 start/stop ---
Write-Log "[*] Autom8ed_CS2_GameMode starting in auto-detect mode (poll=${PollSeconds}s)"
Write-Host "[*] Autom8ed CS2 GameMode active. Polling every ${PollSeconds}s for $GameExe. Press Ctrl+C to stop."

$script:Gaming = $false
$script:BoostedPIDs = @{}   # Track PIDs we've already configured

try {
    while ($true) {
        $cs2 = @([System.Diagnostics.Process]::GetProcessesByName($GameExe))
        try {
            $cs2Ids = @($cs2 | ForEach-Object { $_.Id })
        } finally {
            foreach ($p in $cs2) { $p.Dispose() }
        }

        if ($cs2Ids.Count -gt 0 -and -not $script:Gaming) {
            # CS2 just started
            $script:Gaming = $true
            $script:BoostedPIDs = @{}
            Write-Log '[*] CS2 DETECTED -> Entering game mode'
            Write-Host '[*] CS2 detected! Applying selected CS2 GameMode options...'
            if (-not $NoBrowsers) { Invoke-StarveBrowsers }
            Invoke-BoostGame
            foreach ($procId in $cs2Ids) { $script:BoostedPIDs[$procId] = $true }
        }
        elseif ($cs2Ids.Count -gt 0 -and $script:Gaming) {
            # CS2 still running - check for new PIDs and re-apply to new browser instances
            $needsBoost = $false
            foreach ($procId in $cs2Ids) {
                if (-not $script:BoostedPIDs.ContainsKey($procId)) {
                    $needsBoost = $true
                    $script:BoostedPIDs[$procId] = $true
                }
            }
            if ($needsBoost) { Invoke-BoostGame }
            if (-not $NoBrowsers) { Invoke-StarveBrowsers -OnlyUnthrottled }
        }
        elseif ($cs2Ids.Count -eq 0 -and $script:Gaming) {
            # CS2 just exited
            $script:Gaming = $false
            $script:BoostedPIDs = @{}
            Write-Log '[*] CS2 EXITED -> Restoring browsers'
            Write-Host '[*] CS2 exited. Restoring browser priorities...'
            if (-not $NoBrowsers) { Invoke-RestoreBrowsers }
        }

        Start-Sleep -Seconds $PollSeconds
    }
} finally {
    # Ctrl+C or termination: clean up
    if ($script:Gaming -and -not $NoBrowsers) {
        Write-Log '[*] Script interrupted during game mode. Restoring browsers.'
        Invoke-RestoreBrowsers
    }
    Write-Log '[*] Autom8ed_CS2_GameMode stopped.'
    Write-Host '[*] GameMode stopped.'
}
