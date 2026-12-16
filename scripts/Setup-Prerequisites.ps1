<#
.SYNOPSIS
  Prerequisite checker & official dependency downloader for LumeGX Performance Launcher.
.DESCRIPTION
  Checks hardware capabilities, Visual C++ 2015-2022 Redistributable, DirectX 12 Agility SDK,
  AMD FidelityFX SDK (FSR 3.1.6 Upscaler + Frame Generation), LumeGX runtime, and optional
  benchmarking tools (PresentMon, FFmpeg, Python).
  With -InstallOfficial, automatically downloads official Microsoft packages (VC++ Redist and
  DirectX Agility SDK from official Microsoft / NuGet endpoints) and opens official AMD GPUOpen
  links for FidelityFX SDK DLLs. Never distributes proprietary third-party binaries.
#>
param(
    [string]$LumeGxDir = "",
    [string]$GameDir = "",
    [switch]$InstallOfficial,
    [switch]$OpenOfficialLinks
)
$ErrorActionPreference = 'Stop'

function Write-Status([string]$Tag, [string]$Item, [string]$Detail) {
    $color = switch ($Tag) {
        'OK'   { 'Green' }
        'WARN' { 'Yellow' }
        'MISS' { 'Red' }
        default { 'Cyan' }
    }
    Write-Host ("[{0,-4}] {1,-36} : {2}" -f $Tag, $Item, $Detail) -ForegroundColor $color
}

Write-Host "========================================================================" -ForegroundColor Cyan
Write-Host "  LumeGX Performance Launcher - System & Dependency Diagnostics" -ForegroundColor Cyan
Write-Host "========================================================================" -ForegroundColor Cyan

# 1. Hardware Detection
$cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
$gpu = Get-CimInstance Win32_VideoController | Sort-Object AdapterRAM -Descending | Select-Object -First 1
$os  = Get-CimInstance Win32_OperatingSystem
$ramGb = [math]::Round($os.TotalVisibleMemorySize / 1MB, 1)

# Accurate GPU VRAM detection via registry (Win32_VideoController caps at 4GB uint32)
$vramGb = [math]::Round($gpu.AdapterRAM / 1GB, 1)
try {
    $qw = Get-ItemProperty 'HKLM:\SYSTEM\ControlSet001\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}\0*' -Name 'HardwareInformation.qwMemorySize' -ErrorAction SilentlyContinue |
          Sort-Object 'HardwareInformation.qwMemorySize' -Descending | Select-Object -First 1
    if ($qw.'HardwareInformation.qwMemorySize') {
        $vramGb = [math]::Round($qw.'HardwareInformation.qwMemorySize' / 1GB, 1)
    }
} catch {}

Write-Status "INFO" "CPU" "$($cpu.Name) ($($cpu.NumberOfCores)C / $($cpu.NumberOfLogicalProcessors)T)"
Write-Status "INFO" "GPU" "$($gpu.Name) (~${vramGb} GB VRAM, Driver $($gpu.DriverVersion))"
Write-Status "INFO" "System RAM" "${ramGb} GB"
$pwr = (powercfg /getactivescheme) -join ' '
Write-Status "INFO" "Windows Power Plan" $pwr

# Recommended auto-scaling preview
$recSub  = if ($cpu.NumberOfCores -ge 8) { 8 } elseif ($cpu.NumberOfCores -ge 6) { 6 } else { 5 }
$recHeap = if ($cpu.NumberOfLogicalProcessors -ge 12) { 4 } elseif ($cpu.NumberOfLogicalProcessors -ge 8) { 2 } else { 1 }
$recDs   = [math]::Min([math]::Max([int]$cpu.NumberOfCores, 4), 12)
$recMips = if ($vramGb -le 8.5) { 512 } elseif ($vramGb -le 12.5) { 1024 } else { 2048 }
Write-Status "INFO" "Recommended Engine Tuning" "SUBRENDER=$recSub, HEAP_PASS=$recHeap, DSTORAGE=$recDs, KEPT_MIPS_MB=$recMips"
Write-Host ""

# 2. Visual C++ Redistributable 2015-2022 (x64)
$vcDll = Join-Path $env:WINDIR "System32\vcruntime140_1.dll"
if (Test-Path $vcDll) {
    $vcVer = (Get-Item $vcDll).VersionInfo.FileVersion
    Write-Status "OK" "Visual C++ 2015-2022 Redist (x64)" "Installed ($vcVer)"
} else {
    Write-Status "MISS" "Visual C++ 2015-2022 Redist (x64)" "Missing! Required by LumeGX & FidelityFX"
    if ($InstallOfficial) {
        $dl = Join-Path $env:TEMP "vc_redist.x64.exe"
        Write-Host "  -> Downloading official Microsoft VC++ Redistributable..." -ForegroundColor Yellow
        Invoke-WebRequest -Uri "https://aka.ms/vs/17/release/vc_redist.x64.exe" -OutFile $dl
        Start-Process -FilePath $dl -ArgumentList "/install /passive /norestart" -Wait
        Write-Status "OK" "Visual C++ 2015-2022 Redist (x64)" "Installed via official Microsoft installer"
    }
}

# 3. LumeGX Runtime & Local Components
if ($LumeGxDir) {
    $binDir = Join-Path $LumeGxDir "bin"
    $exe    = Join-Path $binDir "larp.exe"
    if (Test-Path $exe) {
        Write-Status "OK" "LumeGX Runtime (larp.exe)" $exe
    } else {
        Write-Status "MISS" "LumeGX Runtime (larp.exe)" "Not found at $exe (place your LumeGX 1.0.8 build here)"
    }

    # DirectX 12 Agility SDK (D3D12Core.dll)
    $d3dCore = Join-Path $binDir "D3D12\D3D12Core.dll"
    if (Test-Path $d3dCore) {
        $ver = (Get-Item $d3dCore).VersionInfo.FileVersion
        Write-Status "OK" "DirectX 12 Agility SDK" "Found ($ver)"
    } else {
        Write-Status "MISS" "DirectX 12 Agility SDK" "Missing $d3dCore (recommended: Agility SDK 1.614+ / 1.620)"
        if ($InstallOfficial) {
            Write-Host "  -> Downloading official Microsoft.Direct3D.D3D12 NuGet package..." -ForegroundColor Yellow
            $nupkg = Join-Path $env:TEMP "Microsoft.Direct3D.D3D12.zip"
            $extDir = Join-Path $env:TEMP "d3d12_agility_extract"
            if (Test-Path $extDir) { Remove-Item $extDir -Recurse -Force }
            Invoke-WebRequest -Uri "https://www.nuget.org/api/v2/package/Microsoft.Direct3D.D3D12" -OutFile $nupkg
            Expand-Archive -Path $nupkg -DestinationPath $extDir -Force
            $srcDlls = Join-Path $extDir "build\native\bin\x64"
            if (Test-Path $srcDlls) {
                $dstD3d = Join-Path $binDir "D3D12"
                New-Item -ItemType Directory -Force $dstD3d | Out-Null
                Copy-Item "$srcDlls\D3D12Core.dll" $dstD3d -Force
                if (Test-Path "$srcDlls\d3d12SDKLayers.dll") { Copy-Item "$srcDlls\d3d12SDKLayers.dll" $dstD3d -Force }
                Write-Status "OK" "DirectX 12 Agility SDK" "Installed official Microsoft D3D12Core.dll into $dstD3d"
            }
        }
    }

    # AMD FidelityFX SDK (FSR 3.1.6 Upscaler + Frame Generation)
    $fsrDir = Join-Path $binDir "fsr"
    $fsrFiles = @(
        "amd_fidelityfx_loader_dx12.dll",
        "amd_fidelityfx_upscaler_dx12.dll",
        "amd_fidelityfx_framegeneration_dx12.dll"
    )
    $missingFsr = @()
    foreach ($f in $fsrFiles) {
        $fp = Join-Path $fsrDir $f
        if (Test-Path $fp) {
            Write-Status "OK" "FidelityFX ($f)" ("{0:N1} MB" -f ((Get-Item $fp).Length / 1MB))
        } else {
            Write-Status "MISS" "FidelityFX ($f)" "Missing from $fsrDir (needed for FSR 3.1.6 Upscaling / FG 2x)"
            $missingFsr += $f
        }
    }
    if ($missingFsr.Count -gt 0) {
        Write-Host "  -> Official AMD FidelityFX SDK (GPUOpen): https://github.com/GPUOpen-LibrariesAndSDKs/FidelityFX-SDK/releases" -ForegroundColor Yellow
        if ($OpenOfficialLinks -or $InstallOfficial) {
            Start-Process "https://github.com/GPUOpen-LibrariesAndSDKs/FidelityFX-SDK/releases"
        }
    }
} else {
    Write-Status "WARN" "LumeGX Directory" "Not configured yet. Select your LumeGX folder in the Launcher."
}

# 4. Game Directory
if ($GameDir -and (Test-Path (Join-Path $GameDir "game_scarlett_master.exe"))) {
    Write-Status "OK" "Game Directory" $GameDir
} else {
    Write-Status "WARN" "Game Directory" "Point to your local retail build 1.0.2.1 folder in the Launcher."
}

# 5. Optional QA / Benchmarking Tools
$py = Get-Command python -ErrorAction SilentlyContinue
if ($py) { Write-Status "OK" "Python 3 (Benchmark Analyzer)" $py.Source }
else     { Write-Status "WARN" "Python 3 (Optional)" "Install via: winget install Python.Python.3.12" }

$ff = Get-Command ffmpeg -ErrorAction SilentlyContinue
if ($ff) { Write-Status "OK" "FFmpeg (QA Capture)" $ff.Source }
else     { Write-Status "WARN" "FFmpeg (Optional)" "Install via: winget install Gyan.FFmpeg" }

$pmPaths = @(
    "C:\Program Files (x86)\RivaTuner Statistics Server\Plugins\Client\PresentMonDataProvider\PresentMon-2.3.1-x64.exe",
    "C:\Program Files\Intel\PresentMon\PresentMon.exe"
)
$pmFound = $pmPaths | Where-Object { Test-Path $_ } | Select-Object -First 1
if ($pmFound) { Write-Status "OK" "PresentMon (Benchmarking)" $pmFound }
else          { Write-Status "WARN" "PresentMon (Optional)" "Download from: https://github.com/GameTechDev/PresentMon/releases" }

Write-Host ""
Write-Host "Official Download Links:" -ForegroundColor Cyan
Write-Host "  1. Microsoft VC++ Redistributable : https://aka.ms/vs/17/release/vc_redist.x64.exe"
Write-Host "  2. DirectX 12 Agility SDK (NuGet) : https://www.nuget.org/packages/Microsoft.Direct3D.D3D12"
Write-Host "  3. AMD FidelityFX SDK (FSR 3.1.6) : https://github.com/GPUOpen-LibrariesAndSDKs/FidelityFX-SDK/releases"
Write-Host "  4. AMD Adrenalin GPU Drivers      : https://www.amd.com/en/support/download/drivers.html"
Write-Host "  5. Intel PresentMon (Benchmarks)  : https://github.com/GameTechDev/PresentMon/releases"
Write-Host "========================================================================" -ForegroundColor Cyan
