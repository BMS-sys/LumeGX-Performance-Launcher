#!/usr/bin/env python3
"""
PresentMon v2 + LumeGX play.log Benchmark Analyzer.
Computes Average FPS, Displayed FPS (for FSR Frame Generation 2x), 1% Low FPS,
p50/p99 Frame Times, CPU/GPU Busy ms, Draw Calls/frame, Peak VRAM, Free Headroom,
and Settings.ini Warning count.
"""
import csv
import json
import os
import re
import sys


def analyze_case(case_dir: str) -> dict:
    name = os.path.basename(case_dir)
    clock_path = os.path.join(case_dir, "clock.json")
    clock = json.load(open(clock_path, encoding="utf-8"))
    offset = clock["offset"]
    w0, w1 = clock["winStart"], clock["winEnd"]

    frames_csv = os.path.join(case_dir, "frames.csv")
    ft, cpu_busy, gpu_busy, disp = [], [], [], []
    if os.path.exists(frames_csv):
        with open(frames_csv, newline="", encoding="utf-8", errors="ignore") as f:
            for row in csv.DictReader(f):
                try:
                    t = float(row["CPUStartTime"]) / 1000.0 + offset
                    if w0 <= t <= w1:
                        ms = float(row["FrameTime"])
                        if ms > 0:
                            ft.append(ms)
                        cb = row.get("CPUBusy")
                        gb = row.get("GPUBusy")
                        dt = row.get("DisplayedTime")
                        if cb and cb != "NA":
                            cpu_busy.append(float(cb))
                        if gb and gb != "NA":
                            gpu_busy.append(float(gb))
                        if dt and dt != "NA" and float(dt) > 0:
                            disp.append(float(dt))
                except Exception:
                    pass

    log_path = os.path.join(case_dir, "play.log")
    log = open(log_path, encoding="utf-8", errors="ignore").read() if os.path.exists(log_path) else ""
    settings_warns = re.findall(r"WARN larp_hle::settings:.*", log)
    draws = [int(x) for x in re.findall(r"(\d+) draws/frame", log)]
    vrams = [
        (int(a), int(b))
        for a, b in re.findall(r"the card's own (\d+) MB in use of a budget of (\d+) MB", log)
    ]

    if not ft:
        return {"name": name, "error": "no frames in measurement window"}

    ft_sorted = sorted(ft)
    n = len(ft_sorted)
    avg_ms = sum(ft_sorted) / n
    fps = 1000.0 / avg_ms
    p50 = ft_sorted[int(n * 0.50)]
    p99 = ft_sorted[min(n - 1, int(n * 0.99))]
    top1 = ft_sorted[max(0, int(n * 0.99)):]
    low1_fps = 1000.0 / (sum(top1) / len(top1)) if top1 else 0.0
    avg_cpu = sum(cpu_busy) / len(cpu_busy) if cpu_busy else 0.0
    avg_gpu = sum(gpu_busy) / len(gpu_busy) if gpu_busy else 0.0
    disp_fps = 1000.0 / (sum(disp) / len(disp)) if disp else fps

    tail_draws = draws[-6:] if len(draws) >= 6 else draws
    avg_draws = int(sum(tail_draws) / len(tail_draws)) if tail_draws else 0
    tail_vram = vrams[-4:] if len(vrams) >= 4 else vrams
    vram_use = max(a for a, _ in tail_vram) if tail_vram else 0
    vram_bud = tail_vram[-1][1] if tail_vram else 0

    return {
        "name": name,
        "frames": n,
        "fps": round(fps, 2),
        "disp_fps": round(disp_fps, 2),
        "low1": round(low1_fps, 2),
        "p50_ms": round(p50, 2),
        "p99_ms": round(p99, 2),
        "cpu_ms": round(avg_cpu, 2),
        "gpu_ms": round(avg_gpu, 2),
        "draws": avg_draws,
        "vram_mb": vram_use,
        "headroom_mb": vram_bud - vram_use if vram_bud else 0,
        "warns": len(settings_warns),
    }


def main():
    if len(sys.argv) < 2:
        print("Usage: python analyze_benchmarks.py <qa_runs_dir> [case1 case2 ...]")
        sys.exit(1)
    root = sys.argv[1]
    cases = (
        sys.argv[2:]
        if len(sys.argv) > 2
        else sorted(
            d
            for d in os.listdir(root)
            if os.path.isdir(os.path.join(root, d))
            and os.path.exists(os.path.join(root, d, "clock.json"))
        )
    )
    print(
        f"{'Case':28s} | {'FPS':>6s} | {'Disp':>6s} | {'1%Low':>6s} | "
        f"{'p50':>6s} | {'p99':>6s} | {'CPUms':>6s} | {'GPUms':>6s} | "
        f"{'Draws':>5s} | {'VRAM':>5s} | {'Free':>5s} | {'Warn':>4s}"
    )
    print("-" * 118)
    for c in cases:
        res = analyze_case(os.path.join(root, c))
        if "error" in res:
            print(f"{c:28s} | ERROR: {res['error']}")
        else:
            print(
                f"{res['name']:28s} | {res['fps']:6.2f} | {res['disp_fps']:6.2f} | "
                f"{res['low1']:6.2f} | {res['p50_ms']:6.2f} | {res['p99_ms']:6.2f} | "
                f"{res['cpu_ms']:6.2f} | {res['gpu_ms']:6.2f} | {res['draws']:5d} | "
                f"{res['vram_mb']:5d} | {res['headroom_mb']:+5d} | {res['warns']:4d}"
            )


if __name__ == "__main__":
    main()
