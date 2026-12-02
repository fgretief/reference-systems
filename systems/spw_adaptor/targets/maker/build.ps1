# Automate firmware compile + Libero project create / synth / P&R.
#
# Usage (from anywhere):
#   powershell -File systems/spw_adaptor/targets/maker/build.ps1
#
# Switches:
#   -FirmwareOnly   Only rebuild Cortex-M3 hex/bin
#   -SkipFirmware   Skip make (hex must already exist)
#   -SkipProject    Do not delete/recreate libero_out (P&R only)
#   -ParOnly        Alias for -SkipFirmware -SkipProject
#   -LiberoPath     Override libero.exe path
#   -LicenseFile    Override LM_LICENSE_FILE

[CmdletBinding()]
param(
    [switch]$FirmwareOnly,
    [switch]$SkipFirmware,
    [switch]$SkipProject,
    [switch]$ParOnly,
    [string]$LiberoPath = "",
    [string]$LicenseFile = ""
)

$ErrorActionPreference = "Stop"

if ($ParOnly) {
    $SkipFirmware = $true
    $SkipProject = $true
}

$MakerDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$TclDir = Join-Path $MakerDir "tcl"
$FwDir = Join-Path $MakerDir "firmware"
$RepoRoot = (Resolve-Path (Join-Path $MakerDir "..\..\..\..")).Path
$LogDir = Join-Path $RepoRoot "libero_out"
$HexPath = Join-Path $FwDir "build\spw_adaptor.hex"
$BinPath = Join-Path $FwDir "build\spw_adaptor.bin"

function Write-Step([string]$msg) {
    Write-Host ""
    Write-Host "==> $msg" -ForegroundColor Cyan
}

function Find-Libero {
    if ($LiberoPath -ne "" -and (Test-Path $LiberoPath)) { return (Resolve-Path $LiberoPath).Path }
    if ($env:LIBERO_EXE -and (Test-Path $env:LIBERO_EXE)) { return (Resolve-Path $env:LIBERO_EXE).Path }
    $candidates = @(
        "C:\Programs\Microchip\Libero_SoC_2026.1\Libero_SoC\Designer\bin\libero.exe",
        "C:\Microsemi\Libero_SoC_2026.1\Libero_SoC\Designer\bin\libero.exe",
        "C:\Programs\Microchip\Libero_SoC_2025.2\Libero_SoC\Designer\bin\libero.exe"
    )
    foreach ($c in $candidates) {
        if (Test-Path $c) { return $c }
    }
    $found = Get-Command libero.exe -ErrorAction SilentlyContinue
    if ($found) { return $found.Source }
    throw "libero.exe not found. Pass -LiberoPath or set LIBERO_EXE."
}

function Ensure-License {
    [CmdletBinding()]
    param (
        [string]$LicenseFile = "",
        [string[]]$FallbackPaths = @(
            "C:\Programs\Microchip\License.dat",
            "C:\Microsemi\License.dat"
        )
    )

    if ($LicenseFile -match '[^;\s]') {
        $env:LM_LICENSE_FILE = $LicenseFile
        return
    }

    if ($env:LM_LICENSE_FILE -match '[^;\s]') {
        return
    }

    $fallback = $FallbackPaths | Where-Object { Test-Path $_ -PathType Leaf } | Select-Object -First 1

    if ($fallback) {
        $env:LM_LICENSE_FILE = $fallback
        Write-Verbose "LM_LICENSE_FILE was empty; using fallback: $fallback"
        return
    }

    throw "LM_LICENSE_FILE is not set and no License.dat file was found."
}

function Invoke-MakeFirmware {
    Write-Step "Firmware: make"
    $make = $null
    foreach ($c in @(
        "C:\Programs\msys64\usr\bin\make.exe",
        "C:\msys64\usr\bin\make.exe"
    )) {
        if (Test-Path $c) { $make = $c; break }
    }
    if (-not $make) {
        $cmd = Get-Command make.exe -ErrorAction SilentlyContinue
        if ($cmd) { $make = $cmd.Source }
    }
    if (-not $make) { throw "make.exe not found (tried msys64 and PATH)." }

    $gcc = Get-Command arm-none-eabi-gcc -ErrorAction SilentlyContinue
    if (-not $gcc) {
        throw "arm-none-eabi-gcc not on PATH. Add the GNU Arm Embedded toolchain first."
    }

    # Prefer msys rm/mkdir semantics used by the firmware Makefile.
    $msysBin = Split-Path -Parent $make
    $env:Path = "$msysBin;" + $env:Path

    Push-Location $FwDir
    try {
        & $make clean
        if ($LASTEXITCODE -ne 0) { throw "make clean failed ($LASTEXITCODE)" }
        & $make
        if ($LASTEXITCODE -ne 0) { throw "make failed ($LASTEXITCODE)" }
    } finally {
        Pop-Location
    }

    if (-not (Test-Path $HexPath) -or -not (Test-Path $BinPath)) {
        throw "Firmware build did not produce hex/bin under $FwDir\build"
    }
    Write-Host "Firmware OK: $HexPath"
}

function Invoke-Libero([string]$ScriptName) {
    $libero = Find-Libero
    Ensure-License -LicenseFile $LicenseFile
    if (-not (Test-Path $LogDir)) { New-Item -ItemType Directory -Path $LogDir | Out-Null }

    $script = (Resolve-Path (Join-Path $TclDir $ScriptName)).Path
    $fwd = ($script -replace "\\", "/")
    $stamp = Get-Date -Format "yyyyMMdd_HHmmss"
    $base = [IO.Path]::GetFileNameWithoutExtension($ScriptName)
    $outLog = Join-Path $LogDir "${base}_$stamp.out.log"
    $errLog = Join-Path $LogDir "${base}_$stamp.err.log"

    Write-Step "Libero: $ScriptName"
    Write-Host "  exe: $libero"
    Write-Host "  script: $fwd"
    Write-Host "  log: $outLog"

    $p = Start-Process -FilePath $libero `
        -ArgumentList @("-batch", "SCRIPT:$fwd") `
        -Wait -PassThru -NoNewWindow `
        -RedirectStandardOutput $outLog `
        -RedirectStandardError $errLog

    if ($p.ExitCode -ne 0) {
        Write-Host "--- stderr (tail) ---" -ForegroundColor Red
        if (Test-Path $errLog) { Get-Content $errLog -Tail 40 }
        Write-Host "--- stdout (tail) ---" -ForegroundColor Red
        if (Test-Path $outLog) { Get-Content $outLog -Tail 40 }
        throw "Libero $ScriptName failed with exit $($p.ExitCode)"
    }
    Write-Host "Libero $ScriptName OK (exit 0)"
}

$sw = [Diagnostics.Stopwatch]::StartNew()

if (-not $SkipFirmware) {
    Invoke-MakeFirmware
} elseif (-not (Test-Path $HexPath)) {
    throw "Hex missing ($HexPath). Run without -SkipFirmware / -ParOnly first."
}

if ($FirmwareOnly) {
    Write-Step "Done (firmware only) in $([int]$sw.Elapsed.TotalSeconds)s"
    exit 0
}

if (-not $SkipProject) {
    Invoke-Libero "build.tcl"
}

Invoke-Libero "par.tcl"

Write-Step "Done in $([int]$sw.Elapsed.TotalSeconds)s"
$ProjectPath = Join-Path $RepoRoot "libero_out\spw_adaptor\spw_adaptor.prjx"
$ExportDir = Join-Path $RepoRoot "libero_out\spw_adaptor\export"
Write-Host "Project:  $ProjectPath"
Write-Host "Firmware: $HexPath"
if (Test-Path $ExportDir) {
    Get-ChildItem $ExportDir -File | ForEach-Object {
        Write-Host ("Bitstream: {0} ({1:N0} bytes)" -f $_.FullName, $_.Length)
    }
} else {
    Write-Warning "No export/ directory yet — check par.tcl log for bitstream export."
}
