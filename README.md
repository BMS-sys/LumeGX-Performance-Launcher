# LumeGX Performance Launcher & Optimization Suite

A clean, open-source **Windows GUI + CLI Launcher**, **Prerequisite Checker / Official Downloader**, and **PresentMon-Verified Preset Pack** engineered to extract maximum CPU, GPU, and VRAM performance from **LumeGX 1.0.8** on **AMD RDNA 1 (RX 5700 XT 8 GB)**, **RDNA 2/3/4**, **NVIDIA RTX**, and **multi-core Ryzen / Intel CPUs**.

> **Disclaimer:** This repository contains **only original PowerShell/Python launcher scripts, benchmark tools, and configuration presets**. It does **not** include or redistribute any game files, copyrighted assets, `larp.exe`, DirectX SDK binaries, or AMD FidelityFX DLLs. Use the built-in prerequisite checker to fetch official Microsoft/AMD runtimes from their official sources.

---

## Highlights

- **Modern English GUI + CLI Launcher** (`Launch-LumeGX.cmd` / `LumeGX-Launcher.ps1`)
- **Built-in Dependency Checker & Official Downloader** (`scripts/Setup-Prerequisites.ps1`):
  - Checks hardware (CPU cores/threads, GPU model, true >4 GB VRAM via registry, RAM, Windows Power Plan).
  - Auto-checks and can install **Visual C++ 2015–2022 Redistributable (x64)** from Microsoft (`aka.ms`).
  - Auto-checks and can download **DirectX 12 Agility SDK (`D3D12Core.dll`)** from official Microsoft NuGet.
  - Verifies **AMD FidelityFX SDK / FSR 3.1.6** (`amd_fidelityfx_loader_dx12.dll`, `amd_fidelityfx_upscaler_dx12.dll`, `amd_fidelityfx_framegeneration_dx12.dll`) and links directly to AMD GPUOpen releases.
  - Checks optional QA/benchmarking tools (**PresentMon**, **FFmpeg**, **Python 3**).
- **Automatic Hardware Scaling:** Automatically tunes `LARP_SUBRENDER_WORKERS` (`5` / `6` / `8`), `LARP_HEAP_PASS_THREADS` (`1` / `2` / `4`), `LARP_DSTORAGE_WORKERS`, `LARP_KEPT_MIPS_MB`, and stream/card VRAM budgets to match the host PC.
- **5 PresentMon-Verified Presets (Zero `settings.ini` Warnings):** From **75+ FPS Max Performance** and **68–70 FPS Ultra Visuals** to **125% Packed City** and **Native 1080p Locked 30 FPS (No-FG + Anti-Lag 2)**.
- **RDNA 1 Indoor Lighting & White-Speckle Fix:** Eliminates indoor white-speckle artifacts (`LARP_SCREEN_PROBES_TRACE=0`) and bright white-room exposure blowout (`LARP_EXPOSURE_CEILING=-1.6`, `LARP_AMBIENT_FLOOR=0.002`, `LARP_RT_MISS_INTERIOR=1`) without darkening outdoor sunlight.

---

## PresentMon v2 Benchmark Results

**Reference Test Rig:**
- **CPU:** AMD Ryzen 7 5700X3D (8 Cores / 16 Threads, 96 MB 3D V-Cache)
- **GPU:** AMD Radeon RX 5700 XT (8 GB GDDR6, RDNA 1 — no hardware DXR / no mesh shaders)
- **RAM:** 32 GB DDR4 | **OS:** Windows 11 (`Ultimate Performance` power plan)
- **Methodology:** Deterministic scripted walk + 360° camera pan across three saves (`Downtown City`, `Street Daylight`, `House Interior`), measured over a fixed 39-second gameplay window using **PresentMon 2.3.1 (`--v2_metrics`)** and `play.log` telemetry.

### Downtown City Optimization Progression (`1920×1080`)

| Stage / Preset | Resolution / FG | Avg FPS | `1% Low` | `p50` | `p99` | CPU / GPU ms | VRAM Used (Free) | Warnings |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| **01. Starting Baseline** *(legacy keys, 5 threads)* | Native 1080p / Off | `20.14` | `11.85` | `48.13 ms` | `76.38 ms` | `49.5 / 31.6 ms` | `5935 MB (+972)` | `15` |
| **02. Fixed Zero-Warning LumeGX Keys** | Native 1080p / Off | `30.98` | `22.02` | `32.13 ms` | `42.88 ms` | `32.0 / 29.0 ms` | `5564 MB (+1332)` | `0` |
| **08. Deep CPU Trim + FSR Quality** *(5 threads)* | FSR 3.1.6 Quality / Off | `34.05` | `24.49` | `29.41 ms` | `38.85 ms` | `29.1 / 21.8 ms` | `5138 MB (+2244)` | `0` |
| **15. Unlocked 8-Thread Engine (`Sub8 + Heap4 + BindNew + FramePrio`)** | FSR 3.1.6 Quality / Off | `37.83` | `27.88` | `26.44 ms` | `34.43 ms` | `26.2 / 20.8 ms` | `5280 MB (+1631)` | `0` |
| **Preset 05 — Native 1080p No-FG** *(uncapped test)* | Native 1080p / Off | **`37.30`** | **`27.13`** | `26.47 ms` | `35.79 ms` | **`26.5 / 26.5 ms`** | `5872 MB (+1036)` | `0` |
| **Preset 04 — Native 1080p 65 FPS** | Native 1080p / **FSR FG 2x** | **`64.77`** | **`42.76`** | `15.11 ms` | `22.68 ms` | `15.3 / 14.5 ms` | `6072 MB (+839)` | `0` |
| **Preset 03 — Max Performance 75+ FPS** | FSR Quality / **FSR FG 2x** | **`74.35`** | **`47.82`** | `13.40 ms` | `19.94 ms` | `13.3 / 11.5 ms` | `5495 MB (+1442)` | `0` |
| **Preset 02 — Ultra Visuals Balanced** | FSR Quality / **FSR FG 2x** | **`68.47`** | **`42.82`** | `14.79 ms` | `22.25 ms` | `14.6 / 12.5 ms` | `6381 MB (+583)` | `0` |
| **Preset 01 — Ultra Packed World 125%** | FSR Quality / **FSR FG 2x** | **`55.03`** *(75 peak)* | **`22.39`** | `17.22 ms` | `35.83 ms` | `18.0 / 14.2 ms` | `6698 MB (+284)` | `0` |

### Cross-Scene Verification (Street & House Interior)

| Scene | Preset | Avg FPS | `1% Low` | `p50` | `p99` | Free VRAM | Visual QA |
|---|---|---:|---:|---:|---:|---:|---|
| **Street Daylight** | Deep CPU FSR Quality (No-FG) | `33.71` *(41 peak)* | `19.94` | `29.65 ms` | `46.50 ms` | `+1241 MB` | Zero tree cracks, clean lighting |
| **House Interior** | Preset 03 (`Max FPS FG 2x`) | **`78.26`** | **`42.01`** | `12.83 ms` | `20.30 ms` | `+1013 MB` | Zero white speckles, clean HUDLess FG |
| **House Interior** | Preset 02 (`Ultra Visuals FG 2x`) | **`70.16`** | **`38.69`** | `14.24 ms` | `23.72 ms` | `+259 MB` | Fixed natural indoor exposure |

---

## Visual Verification Gallery

### 1. Downtown FPS Scaling: `20 FPS` Baseline → `37 FPS` Native → `65 FPS` Native FG → `74 FPS` FSR Quality FG
![Downtown Hardware Extraction Comparison](docs/images/downtown_fps_progression.jpg)

### 2. Fixing the 15 Ignored Legacy Keys (`20.1 FPS → 31.0 FPS` at Native 1080p, Identical Image)
![CPU Keys Fix Before and After](docs/images/cpu_keys_fix_before_after.jpg)

### 3. Indoor Lighting Fix (Before vs After Exposure & Stencil Interior Mask)
![House Exposure Comparison](docs/images/house_exposure_comparison.jpg)

### 4. Final Verified Indoor + Outdoor Balance (`ceiling=-1.6`, `floor=0.002`, `mask=true`)
![Indoor and Outdoor Final Balance](docs/images/indoor_lighting_fix.jpg)

### 5. Preset 01: Ultra Packed World (`125%` Crowd & Traffic, `55–75 FPS`)
![Packed World 125% Downtown](docs/images/packed_world_125pct.jpg)

---

## Supported Hardware & Compatibility Matrix

This launcher automatically scales worker threads and VRAM budgets for your PC. Below is what to expect across different hardware tiers:

| Tier | CPU | GPU | VRAM | RAM | Recommended Preset | Expected 1080p FPS |
|---|---|---|---|---|---|---|
| **Minimum** | 4C/8T (i3-12100 / R5 3500X) | RX 5600 XT / RTX 2060 / RX 6600 | 6–8 GB | 16 GB | Preset 03 (`Max FPS FG 2x`) + `Auto-Scale` (`sub=5, heap=1`) | `45–55 FPS` (FG 2x) / `25–30` real |
| **Recommended (Tested)** | 6C/12T – 8C/16T (R5 5600 / R7 5700X3D / i5-12400) | **RX 5700 / RX 5700 XT** / RX 6650 XT / RTX 3060 | **8 GB** | **32 GB** *(16 GB min)* | **Preset 01 (`Packed 125%`)** or **Preset 02 (`Ultra 70 FPS`)** | **`55–75+ FPS`** (FG 2x) / **`34–40`** real |
| **Optimal 1080p/1440p** | 8C/16T+ (R7 5800X3D / 7800X3D / i7-13700K) | RX 6700 XT / RX 6800 / RTX 3070 / RTX 4060 Ti | 12–16 GB | 32 GB | Preset 01 (`Packed 125%`) or Preset 04 (`Native FG 2x`) @ 1440p | **`75–100+ FPS`** (FG 2x) |
| **High-End 1440p/4K** | 8C/16T – 16C/32T (7800X3D / 9800X3D / i9-14900K) | RX 7800 XT / 7900 XTX / RTX 4070 Ti – 5090 | 16–24 GB | 32–64 GB | Preset 01 @ 1440p/4K *(can disable RDNA1 indoor workaround on HW RT GPUs)* | **`90–140+ FPS`** |

> **Important Note on Hardware RT GPUs (RX 6000/7000/9000 & RTX 20/30/40/50):**
> Uncheck **"Indoor Lighting & RDNA1 Exposure Fix"** in the Launcher GUI if your GPU supports hardware DXR (`tier 1.1` inline ray queries), as that workaround is specifically tuned for cards without hardware ray tracing (such as RX 5000 / RDNA 1).

---

## Everything You Need to Download & Setup

### Required External Components (Official Sources)
1. **Windows 10/11 (64-bit)** with **High / Ultimate Performance** power plan enabled.
2. **Microsoft Visual C++ 2015–2022 Redistributable (x64):**
   - Official download: `https://aka.ms/vs/17/release/vc_redist.x64.exe` *(auto-installed by the launcher's "Download Missing Prereqs" button)*
3. **Latest GPU Driver:**
   - AMD Adrenalin: `https://www.amd.com/en/support/download/drivers.html`
   - NVIDIA Game Ready: `https://www.nvidia.com/Download/index.aspx`
4. **DirectX 12 Agility SDK (`D3D12Core.dll` v1.614+ / 1.620):**
   - Official Microsoft NuGet: `https://www.nuget.org/packages/Microsoft.Direct3D.D3D12` *(auto-downloaded and extracted into `<LumeGX>\bin\D3D12\` by the launcher!)*
5. **AMD FidelityFX SDK (FSR 3.1.6 Upscaler + Frame Generation):**
   - Official AMD GPUOpen Releases: `https://github.com/GPUOpen-LibrariesAndSDKs/FidelityFX-SDK/releases`
   - Place these 3 DLLs into `<LumeGX>\bin\fsr\`:
     - `amd_fidelityfx_loader_dx12.dll`
     - `amd_fidelityfx_upscaler_dx12.dll`
     - `amd_fidelityfx_framegeneration_dx12.dll` *(required for FG 2x presets)*
6. **LumeGX 1.0.8 Runtime (`larp.exe`)** and your local retail `1.0.2.1` title directory.

### Optional Benchmarking Tools
- **Intel PresentMon:** `https://github.com/GameTechDev/PresentMon/releases`
- **Python 3.10+** (`winget install Python.Python.3.12`) for `scripts/analyze_benchmarks.py`
- **FFmpeg** (`winget install Gyan.FFmpeg`) for automated screenshot capture

### Quick Start
1. Clone or download this repository.
2. Double-click **`Launch-LumeGX.cmd`**.
3. Browse to your **LumeGX folder** and **Game folder**.
4. Click **`Check Dependencies`** (or **`Download Missing Prereqs`** to fetch official VC++ Redist + DirectX Agility SDK automatically).
5. Pick one of the **5 verified presets** and click **`LAUNCH GAME`**!

### CLI Usage
```powershell
# Check hardware & dependencies
powershell -ExecutionPolicy Bypass -File .\LumeGX-Launcher.ps1 -CheckDeps

# Dry-validate config without launching
powershell -ExecutionPolicy Bypass -File .\LumeGX-Launcher.ps1 -Preset Ultra_Packed_125pct_FG2x -CheckOnly

# Launch headless with a specific preset
powershell -ExecutionPolicy Bypass -File .\LumeGX-Launcher.ps1 -Preset Ultra_Visuals_70fps_FG2x -NoGui

# Analyze PresentMon v2 benchmark folders
python .\scripts\analyze_benchmarks.py C:\path\to\qa-runs
```

---

## Engineering Deep-Dive: What Worked vs What Was Rejected

### Proven Winners (Included)
1. **Zero-Warning LumeGX 1.0.8 `settings.ini` Migration:** Replaced 15 legacy keys that LumeGX silently ignored (`object_detail_distance` → `lod_scale`, `people_texture_limit` → `ped_max_texture_quality`, `shadow_grass_shadows=off` → `low`, `upscaler_sharpening=0.15` → `0.2/0.3`, `texture_upgrades_a_frame` → `max_tex_upgrades_per_frame`, etc.) → **+53.8% FPS (`20.14 → 30.98 FPS`)** at identical visuals.
2. **8-Core / 16-Thread CPU Unlock (`LARP_SUBRENDER_WORKERS=8`):** The default `5` keeps the console's 5-thread limit. Setting `8` patches 100 internal setters to run 8 parallel recording threads, combined with `LARP_HEAP_PASS_THREADS=4`, `LARP_BIND_HEAD=new`, `LARP_TABLE_SHELF=8`, `LARP_FRAME_THREADS=frame`, and `LARP_DSTORAGE_WORKERS=8` → **`+4.3 FPS` avg & `+6.9 FPS` 1% Low** (`33.5 → 37.8 FPS` real base, `0` audio starvation).
3. **AMD FSR 3.1.6 Frame Generation (`2x`) with `HUDLess`:** Adding the matching FidelityFX FG DLL turned `37.8 FPS` base into **`74.35 FPS` displayed (`1% Low 47.82`, `p99 19.94 ms`, `0` late frames, `0` dropped generated frames)**.
4. **8 GB VRAM Safety (`LARP_KEPT_MIPS_MB=512`):** Prevents streamed-mip heap growth over long sessions without causing texture re-read thrashing (tested `384 MB` and confirmed `384 MB` caused thrashing down to `51 FPS` indoors, while `512 MB` kept `69–70+ FPS`).
5. **Indoor Lighting Mathematical Fix:** Setting `LARP_EXPOSURE_CEILING=-0.5` while leaving `LARP_AMBIENT_FLOOR` at its `0.1` default multiplied indoor floor brightness by `0.1 / 2^(-0.5) = 0.141` (**11.3× brighter** than at `ceiling=3.0`!), blowing out white rooms. Setting **`LARP_EXPOSURE_CEILING=-1.6` + `LARP_AMBIENT_FLOOR=0.002` + `LARP_AMBIENT_FILL=0.03` + `LARP_AMBIENT_AO=2.5` + `LARP_RT_MISS_INTERIOR=1` (`mask=true`) + `LARP_SCREEN_PROBES_TRACE=0`** completely eliminated indoor washout and white speckles while leaving sunny exteriors untouched.

### Scientifically Tested & Rejected
- **`LARP_ONE_QUEUE=1` & `LARP_FRAME_THREADS=frame+bg`:** Caused a `1,177 ms` stall (`1% Low` dropped from `22.0 → 6.5 FPS`) and starved background pipeline builders (`10,643` pipelines left compiling). **Rejected.**
- **`LARP_MESH_RECORDS_BATCH=256`:** Only added `+0.10 FPS` while lowering `1% Low` (`24.49 → 23.24 FPS`). Keeping the default `128` yielded the smoothest frame pacing. **Rejected.**
- **`texture_quality = ultra` + `100%` LOD on 8 GB VRAM:** Exceeded the 8 GB budget (`8,951 MB`, `-1,995 MB` overflow), forcing automatic texture downgrades (`textures 1 down`). **Rejected for 8 GB cards.**
- **`LARP_KEPT_MIPS_MB=384`:** Too aggressive on 8 GB cards; caused constant texture re-reads indoors (`69 → 51 FPS`). **`512 MB` kept instead.**

---

## License

MIT License — see [LICENSE](LICENSE).
