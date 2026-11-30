@echo off
setlocal EnableExtensions

set "SCRIPT_DIR=%~dp0"
if "%SCRIPT_DIR:~-1%"=="\" set "SCRIPT_DIR=%SCRIPT_DIR:~0,-1%"

set "CHOICE=%~1"
set "CUSTOM_DESKTOP=%~2"
set "INTERACTIVE=0"

if not "%CHOICE%"=="" goto :RUN

set "INTERACTIVE=1"
echo ============================================================
echo   CS2 GameMode - Desktop Shortcut Creator
echo ============================================================
echo.
echo Script folder: %SCRIPT_DIR%
echo.
echo Which Desktop shortcut would you like to create?
echo.
echo   [1] Simple CPU Affinity only (Start-CS2-Affinity.ps1)
echo       Zero background loop, no UAC, AC-safe Steam inheritance
echo.
echo   [2] All-Inclusive Launcher + Dark-Mode Options UI (Start-Autom8ed_CS2_GameMode.ps1)
echo       One-shot or polling loop, affinity, browser EcoQoS, GodBrain/service pause
echo.
echo   [3] Both shortcuts
echo.
echo   [Q] Cancel
echo.

:ASK
set /p "CHOICE=Enter choice [1/2/3/Q]: "
if /i "%CHOICE%"=="Q" exit /b 0
if "%CHOICE%"=="1" goto :RUN
if "%CHOICE%"=="2" goto :RUN
if "%CHOICE%"=="3" goto :RUN
echo Invalid choice. Please enter 1, 2, 3, or Q.
goto :ASK

:RUN
set "CS2_SHORTCUT_DIR=%SCRIPT_DIR%"
set "CS2_SHORTCUT_CHOICE=%CHOICE%"
set "CS2_SHORTCUT_DESKTOP=%CUSTOM_DESKTOP%"

powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -Command ^
  "$ErrorActionPreference = 'Stop';" ^
  "$scriptDir = $env:CS2_SHORTCUT_DIR;" ^
  "$choice = $env:CS2_SHORTCUT_CHOICE;" ^
  "$desktop = if (-not [string]::IsNullOrWhiteSpace($env:CS2_SHORTCUT_DESKTOP)) { $env:CS2_SHORTCUT_DESKTOP } else { [Environment]::GetFolderPath('Desktop') };" ^
  "if (-not (Test-Path -LiteralPath $desktop -PathType Container)) { throw ('Desktop folder not found: ' + $desktop) };" ^
  "$psExe = if (Test-Path -LiteralPath 'C:\pwsh\pwsh.exe' -PathType Leaf) { 'C:\pwsh\pwsh.exe' } elseif ($c = Get-Command pwsh.exe -ErrorAction SilentlyContinue) { $c.Source } else { 'powershell.exe' };" ^
  "$targets = @();" ^
  "if ($choice -eq '1' -or $choice -eq '3') { $targets += [pscustomobject]@{ Link = 'CS2 Affinity.lnk'; File = 'Start-CS2-Affinity.ps1'; Desc = 'Launch CS2 with CPU Affinity (P-cores / primary CCD minus Core 0)' } };" ^
  "if ($choice -eq '2' -or $choice -eq '3') { $targets += [pscustomobject]@{ Link = 'CS2 GameMode.lnk'; File = 'Start-Autom8ed_CS2_GameMode.ps1'; Desc = 'Launch CS2 + Autom8ed GameMode (Options UI)' } };" ^
  "if ($targets.Count -eq 0) { throw ('Unsupported choice: ' + $choice) };" ^
  "$ws = New-Object -ComObject WScript.Shell;" ^
  "foreach ($t in $targets) {" ^
  "  $scriptPath = Join-Path $scriptDir $t.File;" ^
  "  if (-not (Test-Path -LiteralPath $scriptPath -PathType Leaf)) { throw ('Missing script: ' + $scriptPath) };" ^
  "  $lnkPath = Join-Path $desktop $t.Link;" ^
  "  $sc = $ws.CreateShortcut($lnkPath);" ^
  "  $sc.TargetPath = $psExe;" ^
  "  $sc.Arguments = '-NoProfile -ExecutionPolicy Bypass -File \"' + $scriptPath + '\"';" ^
  "  $sc.WorkingDirectory = $scriptDir;" ^
  "  $sc.Description = $t.Desc;" ^
  "  $sc.Save();" ^
  "  Write-Host ('[+] Created shortcut: ' + $lnkPath + ' -> ' + $t.File + ' (' + $psExe + ')');" ^
  "}"

set "RC=%ERRORLEVEL%"
if not "%RC%"=="0" (
    echo.
    echo [!] Failed to create shortcut ^(exit code %RC%^).
)
if "%INTERACTIVE%"=="1" (
    echo.
    pause
)
exit /b %RC%
