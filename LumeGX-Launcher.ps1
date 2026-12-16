<#
.SYNOPSIS
  LumeGX Performance Launcher (English GUI + CLI)
  Multi-threaded Ryzen/Intel CPU + AMD RDNA / NVIDIA GPU Optimizer with 5 Verified Presets,
  Hardware Auto-Scaling, Indoor Lighting Fix, and One-Click Prerequisite Checker/Downloader.
#>
param(
    [ValidateSet(
        'Ultra_Packed_125pct_FG2x',
        'Ultra_Visuals_70fps_FG2x',
        'Max_FPS_75fps_FG2x',
        'Native_1080p_65fps_FG2x',
        'Native_1080p_30fps_NoFG'
    )]
    [string]$Preset = '',
    [string]$ConfigPath = '',
    [switch]$NoGui,
    [switch]$CheckOnly,
    [switch]$CheckDeps,
    [switch]$InstallPrereqs
)
$ErrorActionPreference = 'Stop'
$RepoRoot = $PSScriptRoot
if (-not $ConfigPath) { $ConfigPath = Join-Path $RepoRoot 'config.json' }

$PresetMeta = [ordered]@{
    'Ultra_Packed_125pct_FG2x' = [pscustomobject]@{
        File        = 'presets\01_Ultra_Packed_125pct_FG2x.ini'
        DisplayName = '1. Ultra Packed World 125% (FSR Quality + FG 2x) - ~55-75 FPS'
        Summary     = '125% Crowd & Traffic | Ultra Soft Shadows, POM, Tessellation, SSRO 4x, Ultra Peds/Vehicles | Fixed Indoor Lighting | Safe 8GB VRAM (+284 MB free)'
    }
    'Ultra_Visuals_70fps_FG2x' = [pscustomobject]@{
        File        = 'presets\02_Ultra_Visuals_70fps_FG2x.ini'
        DisplayName = '2. Ultra Visuals Balanced (FSR Quality + FG 2x) - ~68-70 FPS'
        Summary     = 'Best Graphics-to-FPS Ratio | Ultra Shadows/POM/Tessellation/SSRO 4x/Ultra Peds | 68.5 FPS Downtown, 70.2 FPS House | +466-583 MB VRAM free'
    }
    'Max_FPS_75fps_FG2x' = [pscustomobject]@{
        File        = 'presets\03_Max_FPS_75fps_FG2x.ini'
        DisplayName = '3. Max Performance 75+ FPS (FSR Quality + FG 2x) - ~74-78 FPS'
        Summary     = 'Highest Frame Rate & Smoothest Pacing | 74.4 FPS Downtown (1% Low 47.8), 78.3 FPS House | Ultra Characters | +1,442 MB VRAM free'
    }
    'Native_1080p_65fps_FG2x' = [pscustomobject]@{
        File        = 'presets\04_Native_1080p_65fps_FG2x.ini'
        DisplayName = '4. Native 1080p 65 FPS (Native + FSR FG 2x) - ~65 FPS'
        Summary     = 'Zero Upscaling Blur (1920x1072 -> 1080p) + FSR 3.1.6 Frame Gen 2x | 64.8 FPS Downtown (1% Low 42.8) | +839 MB VRAM free'
    }
    'Native_1080p_30fps_NoFG' = [pscustomobject]@{
        File        = 'presets\05_Native_1080p_30fps_NoFG.ini'
        DisplayName = '5. Native 1080p Locked 30 FPS (No-FG + Anti-Lag 2) - 30 FPS Lock'
        Summary     = 'Zero Frame Gen Latency | 37.3 FPS Uncapped -> Rock-Solid 30 FPS Lock | 100% CPU=GPU Balance | AMD Anti-Lag 2 ON | +1,036 MB VRAM free'
    }
}

function Get-HardwareProfile {
    $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
    $gpu = Get-CimInstance Win32_VideoController | Sort-Object AdapterRAM -Descending | Select-Object -First 1
    $os  = Get-CimInstance Win32_OperatingSystem
    $vramGb = [math]::Round($gpu.AdapterRAM / 1GB, 1)
    try {
        $qw = Get-ItemProperty 'HKLM:\SYSTEM\ControlSet001\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}\0*' -Name 'HardwareInformation.qwMemorySize' -ErrorAction SilentlyContinue |
              Sort-Object 'HardwareInformation.qwMemorySize' -Descending | Select-Object -First 1
        if ($qw.'HardwareInformation.qwMemorySize') {
            $vramGb = [math]::Round($qw.'HardwareInformation.qwMemorySize' / 1GB, 1)
        }
    } catch {}
    $cores   = [int]$cpu.NumberOfCores
    $threads = [int]$cpu.NumberOfLogicalProcessors
    $ramGb   = [math]::Round($os.TotalVisibleMemorySize / 1MB, 1)

    $subWorkers  = if ($cores -ge 8) { '8' } elseif ($cores -ge 6) { '6' } else { '5' }
    $heapThreads = if ($threads -ge 12) { '4' } elseif ($threads -ge 8) { '2' } else { '1' }
    $dsWorkers   = [string]([math]::Min([math]::Max($cores, 4), 12))
    $keptMips    = if ($vramGb -le 8.5) { '512' } elseif ($vramGb -le 12.5) { '1024' } else { '2048' }
    $streamBud   = if ($vramGb -le 8.5) { 2944 } elseif ($vramGb -le 12.5) { 4096 } else { 6144 }
    $cardBud     = if ($vramGb -le 8.5) { 4864 } elseif ($vramGb -le 12.5) { 7680 } else { 10240 }
    $isRdna1     = ($gpu.Name -match 'RX 5\d00')

    [pscustomobject]@{
        CpuName     = $cpu.Name.Trim()
        Cores       = $cores
        Threads     = $threads
        GpuName     = $gpu.Name.Trim()
        VramGb      = $vramGb
        RamGb       = $ramGb
        IsRdna1     = $isRdna1
        SubWorkers  = $subWorkers
        HeapThreads = $heapThreads
        DsWorkers   = $dsWorkers
        KeptMipsMb  = $keptMips
        StreamMb    = $streamBud
        CardMb      = $cardBud
    }
}

function Load-LauncherConfig {
    if (Test-Path $ConfigPath) {
        return (Get-Content -LiteralPath $ConfigPath -Raw -Encoding UTF8 | ConvertFrom-Json)
    }
    $ex = Get-Content -LiteralPath (Join-Path $RepoRoot 'config.example.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    # Convenience: if a local S:\games\Larp-LumeGX exists on the machine, pre-fill it
    if (Test-Path 'S:\games\Larp-LumeGX\bin\larp.exe') {
        $ex.lumeGxDir = 'S:\games\Larp-LumeGX'
        if (Test-Path 'S:\games\Larp-LumeGX\profile.json') {
            $lp = Get-Content 'S:\games\Larp-LumeGX\profile.json' -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($lp.gameDir) { $ex.gameDir = $lp.gameDir }
        }
    }
    return $ex
}

function Save-LauncherConfig($Cfg) {
    $Cfg | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $ConfigPath -Encoding UTF8
}

function Invoke-LumeLaunch {
    param(
        $Cfg,
        [string]$SelectedPreset,
        [switch]$DryCheckOnly
    )
    $hw = Get-HardwareProfile
    $lumeDir = $Cfg.lumeGxDir
    $gameDir = $Cfg.gameDir
    $binDir  = Join-Path $lumeDir 'bin'
    $exe     = Join-Path $binDir 'larp.exe'
    $gameExe = Join-Path $gameDir 'game_scarlett_master.exe'
    $iniSrc  = Join-Path $RepoRoot $PresetMeta[$SelectedPreset].File
    $iniDst  = Join-Path $lumeDir 'data\7952987A\settings.ini'
    $logDir  = Join-Path $lumeDir 'logs'

    $required = @(
        $exe,
        $gameExe,
        (Join-Path $binDir 'D3D12\D3D12Core.dll'),
        (Join-Path $binDir 'fsr\amd_fidelityfx_loader_dx12.dll'),
        $iniSrc
    )
    if ($SelectedPreset -match 'FG2x') {
        $required += (Join-Path $binDir 'fsr\amd_fidelityfx_framegeneration_dx12.dll')
    }
    foreach ($req in $required) {
        if (!(Test-Path -LiteralPath $req -PathType Leaf)) {
            throw "Missing required file: $req`nRun 'Check Dependencies' or 'Auto-Download Missing Prereqs' first."
        }
    }

    # Clean existing LARP_* env variables
    Get-ChildItem Env: | Where-Object { $_.Name -match '^(LARP_|MESHEMU_)' } | ForEach-Object {
        [Environment]::SetEnvironmentVariable($_.Name, $null, 'Process')
    }

    # Base environment from config
    if ($Cfg.environmentOverrides) {
        foreach ($p in $Cfg.environmentOverrides.PSObject.Properties) {
            [Environment]::SetEnvironmentVariable($p.Name, [string]$p.Value, 'Process')
        }
    }

    # Hardware Auto-Scaling
    $streamBud = [int]$Cfg.streamBudgetMb
    $cardBud   = [int]$Cfg.cardBudgetMb
    if ($Cfg.autoHardwareScale) {
        $env:LARP_SUBRENDER_WORKERS    = $hw.SubWorkers
        $env:LARP_HEAP_PASS_THREADS    = $hw.HeapThreads
        $env:LARP_DSTORAGE_WORKERS     = $hw.DsWorkers
        $env:LARP_DSTORAGE_STAGING_MB  = '64'
        $env:LARP_KEPT_MIPS_MB         = $hw.KeptMipsMb
        $env:LARP_BIND_HEAD            = 'new'
        $env:LARP_TABLE_SHELF          = '8'
        $env:LARP_FRAME_THREADS        = 'frame'
        $streamBud = $hw.StreamMb
        $cardBud   = $hw.CardMb
    }

    # Indoor Lighting & RDNA1 Exposure Fix toggle
    if ($Cfg.enableIndoorLightingFix) {
        $env:LARP_SCREEN_PROBES_TRACE = '0'
        $env:LARP_AMBIENT_DAYLIGHT    = '0'
        $env:LARP_EXPOSURE_CEILING    = '-1.6'
        $env:LARP_AMBIENT_FILL        = '0.03'
        $env:LARP_AMBIENT_FLOOR       = '0.002'
        $env:LARP_AMBIENT_AO          = '2.5'
        $env:LARP_AMBIENT_SKY         = '0.22'
        $env:LARP_RT_MISS_INTERIOR    = '1'
    } else {
        foreach ($v in @('LARP_SCREEN_PROBES_TRACE','LARP_AMBIENT_DAYLIGHT','LARP_EXPOSURE_CEILING','LARP_AMBIENT_FILL','LARP_AMBIENT_FLOOR','LARP_AMBIENT_AO','LARP_AMBIENT_SKY','LARP_RT_MISS_INTERIOR')) {
            [Environment]::SetEnvironmentVariable($v, $null, 'Process')
        }
    }

    $env:LARP_PERF_OVERLAY   = if ($Cfg.enablePerfOverlay) { '1' } else { '0' }
    $env:LARP_GAME_DIR       = $gameDir
    $env:LARP_RESOLUTION     = $Cfg.resolution
    $env:LARP_MNK_BINDINGS   = Join-Path $gameDir 'bindings.ini'
    $env:LARP_DATA_DIR       = Join-Path $lumeDir 'data'
    $env:LARP_CACHE_DIR      = Join-Path $lumeDir 'cache'
    $env:LARP_SHADER_REPLACE = Join-Path $binDir 'shader-replace'
    $env:LARP_FSR_PATH       = Join-Path $binDir 'fsr'
    $env:NO_COLOR            = '1'
    if (Test-Path (Join-Path $lumeDir 'resume.txt')) {
        $env:LARP_INPUT_SCRIPT = Join-Path $lumeDir 'resume.txt'
    }

    $consoleArg = if ($Cfg.consoleMode) { $Cfg.consoleMode } else { 'series-s' }
    $gameArgs = @(
        'run', ('"' + $gameExe + '"'), '--execute',
        '--console', $consoleArg,
        '--card-budget', [string]$cardBud,
        '--stream-budget', [string]$streamBud,
        '--', '-skipToIIS'
    )

    if ($DryCheckOnly) {
        return ("OK [Preset={0}] {1} | Res={2} | CPU={3}C/{4}T (sub={5}, heap={6}, ds={7}) | GPU={8} (~{9}GB, stream={10}MB, card={11}MB, keptMips={12}MB) | IndoorFix={13}" -f `
            $SelectedPreset, $exe, $env:LARP_RESOLUTION, $hw.Cores, $hw.Threads, `
            $env:LARP_SUBRENDER_WORKERS, $env:LARP_HEAP_PASS_THREADS, $env:LARP_DSTORAGE_WORKERS, `
            $hw.GpuName, $hw.VramGb, $streamBud, $cardBud, $env:LARP_KEPT_MIPS_MB, [bool]$Cfg.enableIndoorLightingFix)
    }

    if (Get-Process -Name larp, vodka -ErrorAction SilentlyContinue) {
        throw 'Game is already running (larp.exe). Please close it before launching.'
    }

    # Backup and apply selected 0-warning preset
    New-Item -ItemType Directory -Force (Split-Path $iniDst -Parent) | Out-Null
    New-Item -ItemType Directory -Force $logDir | Out-Null
    if (Test-Path $iniDst) {
        Copy-Item $iniDst ($iniDst + '.launcher.bak') -Force
    }
    Copy-Item $iniSrc $iniDst -Force

    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
    $guardScript = Join-Path $lumeDir 'VramGuard.ps1'
    $guardLog = Join-Path $logDir "$stamp-vramguard.log"
    if ($Cfg.enableVramGuard -and (Test-Path $guardScript)) {
        & $guardScript -PreBoot -RootDir $lumeDir -GuardLog $guardLog
    }

    $proc = Start-Process -FilePath $exe -WorkingDirectory $binDir -ArgumentList $gameArgs -PassThru `
        -RedirectStandardError (Join-Path $logDir "$stamp-play.log") `
        -RedirectStandardOutput (Join-Path $logDir "$stamp-startup.log")

    if ($proc.WaitForExit(4500)) {
        throw "larp.exe exited early (code $($proc.ExitCode)). Inspect $logDir\$stamp-play.log"
    }

    if ($Cfg.enableVramGuard -and (Test-Path $guardScript)) {
        $gArgs = @('-NoLogo','-NoProfile','-ExecutionPolicy','Bypass','-File',$guardScript,'-WatchPid',[string]$proc.Id,'-RootDir',$lumeDir,'-PlayLog',(Join-Path $logDir "$stamp-play.log"),'-GuardLog',$guardLog)
        Start-Process -FilePath 'powershell.exe' -ArgumentList $gArgs -WindowStyle Hidden | Out-Null
    }

    return "Launched LumeGX PID=$($proc.Id) | Preset=$SelectedPreset | Logs: $logDir\$stamp-play.log"
}

# ==============================================================================
# CLI Mode Entry Points
# ==============================================================================
$cfg = Load-LauncherConfig
if ($CheckDeps -or $InstallPrereqs) {
    $sp = Join-Path $RepoRoot 'scripts\Setup-Prerequisites.ps1'
    & $sp -LumeGxDir $cfg.lumeGxDir -GameDir $cfg.gameDir -InstallOfficial:$InstallPrereqs
    exit 0
}

if ($CheckOnly -or $NoGui) {
    $chosen = if ($Preset) { $Preset } else { $cfg.defaultPreset }
    $msg = Invoke-LumeLaunch -Cfg $cfg -SelectedPreset $chosen -DryCheckOnly:$CheckOnly
    Write-Output $msg
    exit 0
}

# ==============================================================================
# Modern Dark-Theme Windows Forms GUI (100% English)
# ==============================================================================
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$hw = Get-HardwareProfile
$bgDark   = [System.Drawing.Color]::FromArgb(22, 24, 30)
$bgPanel  = [System.Drawing.Color]::FromArgb(32, 36, 46)
$fgLight  = [System.Drawing.Color]::FromArgb(238, 240, 245)
$fgMuted  = [System.Drawing.Color]::FromArgb(165, 175, 192)
$accent   = [System.Drawing.Color]::FromArgb(56, 189, 248)
$btnGreen = [System.Drawing.Color]::FromArgb(22, 163, 74)
$btnBlue  = [System.Drawing.Color]::FromArgb(37, 99, 235)
$btnGray  = [System.Drawing.Color]::FromArgb(55, 65, 81)

$form = New-Object System.Windows.Forms.Form
$form.Text = 'LumeGX Performance Launcher (v1.0) - Multi-Core & FSR 3.1.6 Optimizer'
$form.Size = New-Object System.Drawing.Size(780, 680)
$form.StartPosition = 'CenterScreen'
$form.BackColor = $bgDark
$form.ForeColor = $fgLight
$form.FormBorderStyle = 'FixedSingle'
$form.MaximizeBox = $false
$form.Font = New-Object System.Drawing.Font('Segoe UI', 9.5)

# Header Banner
$lblTitle = New-Object System.Windows.Forms.Label
$lblTitle.Text = 'LumeGX Performance Launcher'
$lblTitle.Font = New-Object System.Drawing.Font('Segoe UI', 16, [System.Drawing.FontStyle]::Bold)
$lblTitle.ForeColor = $accent
$lblTitle.Location = New-Object System.Drawing.Point(20, 14)
$lblTitle.AutoSize = $true
$form.Controls.Add($lblTitle)

$lblHw = New-Object System.Windows.Forms.Label
$lblHw.Text = "Detected Hardware: $($hw.CpuName) ($($hw.Cores)C/$($hw.Threads)T)  |  $($hw.GpuName) (~$($hw.VramGb) GB VRAM)  |  $($hw.RamGb) GB RAM"
$lblHw.ForeColor = $fgMuted
$lblHw.Location = New-Object System.Drawing.Point(22, 48)
$lblHw.Size = New-Object System.Drawing.Size(730, 20)
$form.Controls.Add($lblHw)

# Paths Panel
$grpPaths = New-Object System.Windows.Forms.GroupBox
$grpPaths.Text = ' Installation Paths '
$grpPaths.ForeColor = $accent
$grpPaths.BackColor = $bgPanel
$grpPaths.Location = New-Object System.Drawing.Point(20, 78)
$grpPaths.Size = New-Object System.Drawing.Size(725, 96)
$form.Controls.Add($grpPaths)

$lblLume = New-Object System.Windows.Forms.Label
$lblLume.Text = 'LumeGX Folder:'
$lblLume.ForeColor = $fgLight
$lblLume.Location = New-Object System.Drawing.Point(14, 28)
$lblLume.Size = New-Object System.Drawing.Size(110, 22)
$grpPaths.Controls.Add($lblLume)

$txtLume = New-Object System.Windows.Forms.TextBox
$txtLume.Text = $cfg.lumeGxDir
$txtLume.BackColor = $bgDark; $txtLume.ForeColor = $fgLight
$txtLume.Location = New-Object System.Drawing.Point(126, 25)
$txtLume.Size = New-Object System.Drawing.Size(495, 24)
$grpPaths.Controls.Add($txtLume)

$btnBrowseLume = New-Object System.Windows.Forms.Button
$btnBrowseLume.Text = 'Browse...'
$btnBrowseLume.BackColor = $btnGray; $btnBrowseLume.ForeColor = $fgLight; $btnBrowseLume.FlatStyle = 'Flat'
$btnBrowseLume.Location = New-Object System.Drawing.Point(628, 24)
$btnBrowseLume.Size = New-Object System.Drawing.Size(82, 26)
$btnBrowseLume.Add_Click({
    $fbd = New-Object System.Windows.Forms.FolderBrowserDialog
    if ($fbd.ShowDialog() -eq 'OK') { $txtLume.Text = $fbd.SelectedPath }
})
$grpPaths.Controls.Add($btnBrowseLume)

$lblGame = New-Object System.Windows.Forms.Label
$lblGame.Text = 'Game Folder:'
$lblGame.ForeColor = $fgLight
$lblGame.Location = New-Object System.Drawing.Point(14, 60)
$lblGame.Size = New-Object System.Drawing.Size(110, 22)
$grpPaths.Controls.Add($lblGame)

$txtGame = New-Object System.Windows.Forms.TextBox
$txtGame.Text = $cfg.gameDir
$txtGame.BackColor = $bgDark; $txtGame.ForeColor = $fgLight
$txtGame.Location = New-Object System.Drawing.Point(126, 57)
$txtGame.Size = New-Object System.Drawing.Size(495, 24)
$grpPaths.Controls.Add($txtGame)

$btnBrowseGame = New-Object System.Windows.Forms.Button
$btnBrowseGame.Text = 'Browse...'
$btnBrowseGame.BackColor = $btnGray; $btnBrowseGame.ForeColor = $fgLight; $btnBrowseGame.FlatStyle = 'Flat'
$btnBrowseGame.Location = New-Object System.Drawing.Point(628, 56)
$btnBrowseGame.Size = New-Object System.Drawing.Size(82, 26)
$btnBrowseGame.Add_Click({
    $fbd = New-Object System.Windows.Forms.FolderBrowserDialog
    if ($fbd.ShowDialog() -eq 'OK') { $txtGame.Text = $fbd.SelectedPath }
})
$grpPaths.Controls.Add($btnBrowseGame)

# Preset & Options Panel
$grpPreset = New-Object System.Windows.Forms.GroupBox
$grpPreset.Text = ' Verified Performance & Graphics Presets (0 Settings Warnings) '
$grpPreset.ForeColor = $accent
$grpPreset.BackColor = $bgPanel
$grpPreset.Location = New-Object System.Drawing.Point(20, 184)
$grpPreset.Size = New-Object System.Drawing.Size(725, 190)
$form.Controls.Add($grpPreset)

$cmbPreset = New-Object System.Windows.Forms.ComboBox
$cmbPreset.DropDownStyle = 'DropDownList'
$cmbPreset.BackColor = $bgDark; $cmbPreset.ForeColor = $fgLight
$cmbPreset.Location = New-Object System.Drawing.Point(16, 28)
$cmbPreset.Size = New-Object System.Drawing.Size(692, 28)
$presetKeys = @($PresetMeta.Keys)
foreach ($k in $presetKeys) { [void]$cmbPreset.Items.Add($PresetMeta[$k].DisplayName) }
$defIdx = [Array]::IndexOf($presetKeys, $cfg.defaultPreset)
$cmbPreset.SelectedIndex = if ($defIdx -ge 0) { $defIdx } else { 0 }
$grpPreset.Controls.Add($cmbPreset)

$lblSummary = New-Object System.Windows.Forms.Label
$lblSummary.ForeColor = [System.Drawing.Color]::FromArgb(134, 239, 172)
$lblSummary.Location = New-Object System.Drawing.Point(16, 62)
$lblSummary.Size = New-Object System.Drawing.Size(692, 36)
$lblSummary.Text = $PresetMeta[$presetKeys[$cmbPreset.SelectedIndex]].Summary
$grpPreset.Controls.Add($lblSummary)

$cmbPreset.Add_SelectedIndexChanged({
    $k = $presetKeys[$cmbPreset.SelectedIndex]
    $lblSummary.Text = $PresetMeta[$k].Summary
})

# Resolution & Toggles
$lblRes = New-Object System.Windows.Forms.Label
$lblRes.Text = 'Output Resolution:'
$lblRes.ForeColor = $fgLight
$lblRes.Location = New-Object System.Drawing.Point(16, 110)
$lblRes.Size = New-Object System.Drawing.Size(120, 22)
$grpPreset.Controls.Add($lblRes)

$cmbRes = New-Object System.Windows.Forms.ComboBox
$cmbRes.DropDownStyle = 'DropDownList'
$cmbRes.BackColor = $bgDark; $cmbRes.ForeColor = $fgLight
$cmbRes.Location = New-Object System.Drawing.Point(140, 107)
$cmbRes.Size = New-Object System.Drawing.Size(130, 26)
foreach ($r in @('1920x1080', '2560x1440', '3840x2160', '1664x936', '1280x720')) { [void]$cmbRes.Items.Add($r) }
$cmbRes.SelectedItem = if ($cmbRes.Items.Contains($cfg.resolution)) { $cfg.resolution } else { '1920x1080' }
$grpPreset.Controls.Add($cmbRes)

$chkAutoHw = New-Object System.Windows.Forms.CheckBox
$chkAutoHw.Text = "Auto-Scale CPU/VRAM (sub=$($hw.SubWorkers), heap=$($hw.HeapThreads), ds=$($hw.DsWorkers), mips=$($hw.KeptMipsMb)MB)"
$chkAutoHw.Checked = [bool]$cfg.autoHardwareScale
$chkAutoHw.ForeColor = $fgLight
$chkAutoHw.Location = New-Object System.Drawing.Point(290, 108)
$chkAutoHw.Size = New-Object System.Drawing.Size(420, 24)
$grpPreset.Controls.Add($chkAutoHw)

$chkIndoor = New-Object System.Windows.Forms.CheckBox
$chkIndoor.Text = 'Indoor Lighting & RDNA1 Exposure Fix (Zero Blowout / Zero Speckles)'
$chkIndoor.Checked = [bool]$cfg.enableIndoorLightingFix
$chkIndoor.ForeColor = $fgLight
$chkIndoor.Location = New-Object System.Drawing.Point(16, 146)
$chkIndoor.Size = New-Object System.Drawing.Size(440, 24)
$grpPreset.Controls.Add($chkIndoor)

$chkOverlay = New-Object System.Windows.Forms.CheckBox
$chkOverlay.Text = 'Show In-Game Perf Overlay'
$chkOverlay.Checked = [bool]$cfg.enablePerfOverlay
$chkOverlay.ForeColor = $fgLight
$chkOverlay.Location = New-Object System.Drawing.Point(470, 146)
$chkOverlay.Size = New-Object System.Drawing.Size(230, 24)
$grpPreset.Controls.Add($chkOverlay)

# Action Buttons
$btnDeps = New-Object System.Windows.Forms.Button
$btnDeps.Text = 'Check Dependencies'
$btnDeps.BackColor = $btnGray; $btnDeps.ForeColor = $fgLight; $btnDeps.FlatStyle = 'Flat'
$btnDeps.Location = New-Object System.Drawing.Point(20, 386)
$btnDeps.Size = New-Object System.Drawing.Size(165, 38)
$form.Controls.Add($btnDeps)

$btnInstall = New-Object System.Windows.Forms.Button
$btnInstall.Text = 'Download Missing Prereqs'
$btnInstall.BackColor = $btnBlue; $btnInstall.ForeColor = $fgLight; $btnInstall.FlatStyle = 'Flat'
$btnInstall.Location = New-Object System.Drawing.Point(195, 386)
$btnInstall.Size = New-Object System.Drawing.Size(185, 38)
$form.Controls.Add($btnInstall)

$btnVerify = New-Object System.Windows.Forms.Button
$btnVerify.Text = 'Verify Setup'
$btnVerify.BackColor = $btnGray; $btnVerify.ForeColor = $fgLight; $btnVerify.FlatStyle = 'Flat'
$btnVerify.Location = New-Object System.Drawing.Point(390, 386)
$btnVerify.Size = New-Object System.Drawing.Size(130, 38)
$form.Controls.Add($btnVerify)

$btnLaunch = New-Object System.Windows.Forms.Button
$btnLaunch.Text = 'LAUNCH GAME'
$btnLaunch.Font = New-Object System.Drawing.Font('Segoe UI', 11, [System.Drawing.FontStyle]::Bold)
$btnLaunch.BackColor = $btnGreen; $btnLaunch.ForeColor = [System.Drawing.Color]::White; $btnLaunch.FlatStyle = 'Flat'
$btnLaunch.Location = New-Object System.Drawing.Point(530, 386)
$btnLaunch.Size = New-Object System.Drawing.Size(215, 38)
$form.Controls.Add($btnLaunch)

# Output Console Box
$txtLog = New-Object System.Windows.Forms.TextBox
$txtLog.Multiline = $true
$txtLog.ReadOnly = $true
$txtLog.ScrollBars = 'Vertical'
$txtLog.BackColor = [System.Drawing.Color]::FromArgb(14, 16, 20)
$txtLog.ForeColor = [System.Drawing.Color]::FromArgb(203, 213, 225)
$txtLog.Font = New-Object System.Drawing.Font('Consolas', 9)
$txtLog.Location = New-Object System.Drawing.Point(20, 436)
$txtLog.Size = New-Object System.Drawing.Size(725, 190)
$txtLog.Text = "Ready. Select a preset and click 'Check Dependencies' or 'LAUNCH GAME'.`r`n"
$form.Controls.Add($txtLog)

function Sync-UiToConfig {
    $cfg.lumeGxDir               = $txtLume.Text.Trim()
    $cfg.gameDir                 = $txtGame.Text.Trim()
    $cfg.resolution              = [string]$cmbRes.SelectedItem
    $cfg.defaultPreset           = $presetKeys[$cmbPreset.SelectedIndex]
    $cfg.autoHardwareScale       = $chkAutoHw.Checked
    $cfg.enableIndoorLightingFix = $chkIndoor.Checked
    $cfg.enablePerfOverlay       = $chkOverlay.Checked
    Save-LauncherConfig $cfg
}

$btnDeps.Add_Click({
    Sync-UiToConfig
    $sp = Join-Path $RepoRoot 'scripts\Setup-Prerequisites.ps1'
    $out = powershell -NoProfile -ExecutionPolicy Bypass -File $sp -LumeGxDir $cfg.lumeGxDir -GameDir $cfg.gameDir 2>&1 | Out-String
    $txtLog.Text = $out
})

$btnInstall.Add_Click({
    Sync-UiToConfig
    $sp = Join-Path $RepoRoot 'scripts\Setup-Prerequisites.ps1'
    $txtLog.Text = "Running official prerequisite downloader (VC++ Redist + DirectX Agility SDK + GPUOpen FSR link)...`r`n"
    $form.Refresh()
    $out = powershell -NoProfile -ExecutionPolicy Bypass -File $sp -LumeGxDir $cfg.lumeGxDir -GameDir $cfg.gameDir -InstallOfficial 2>&1 | Out-String
    $txtLog.Text += $out
})

$btnVerify.Add_Click({
    try {
        Sync-UiToConfig
        $res = Invoke-LumeLaunch -Cfg $cfg -SelectedPreset $cfg.defaultPreset -DryCheckOnly
        $txtLog.Text = "[VERIFY PASSED]`r`n$res`r`n"
    } catch {
        $txtLog.Text = "[VERIFY FAILED]`r`n$($_.Exception.Message)`r`n"
    }
})

$btnLaunch.Add_Click({
    try {
        Sync-UiToConfig
        $res = Invoke-LumeLaunch -Cfg $cfg -SelectedPreset $cfg.defaultPreset
        $txtLog.Text = "[LAUNCHED]`r`n$res`r`n"
    } catch {
        $txtLog.Text = "[LAUNCH ERROR]`r`n$($_.Exception.Message)`r`n"
        [System.Windows.Forms.MessageBox]::Show($_.Exception.Message, 'Launch Error', 'OK', 'Error') | Out-Null
    }
})

[void]$form.ShowDialog()
