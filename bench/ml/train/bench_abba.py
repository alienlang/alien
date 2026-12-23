#!/usr/bin/env python3
"""bench/ml/train/bench_abba.py -- Balanced ABBA/BAAB Interleaved Benchmark Runner.

Runs AlienTrain-GPU (compiled Pure-Alien + direct CUDA 13 single binary) head-to-head
against tuned PyTorch 2.x + torch.compile in isolated OS processes with:
- Balanced ABBA / BAAB block interleaving (>= 5 blocks -> >= 10 isolated runs/arm)
- Clean-cache and warm-cache cold-start separation (isolated TORCHINDUCTOR/TRITON/CUDA caches)
- Bootstrap 95% confidence intervals resampled over blocks
- Live GPU telemetry (name, clocks, power, temperature) recorded per block
- Writes complete machine-readable bench/ml/train/results.json
"""

from __future__ import annotations

import argparse
import json
import math
import os
import random
import shutil
import statistics
import subprocess
import sys
import tempfile
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _bench_common import write_compact_json


WORKLOAD_ARGS = {
    "W1_1B_none": dict(preset=1, mode=0, B=4, T=2048, K=1, r=0, ckpt=0),
    "W1_1B_full": dict(preset=1, mode=0, B=4, T=2048, K=1, r=0, ckpt=1),
    "W2_3B_full": dict(preset=2, mode=0, B=2, T=2048, K=1, r=0, ckpt=1),
    "W3_8B_lora": dict(preset=3, mode=1, B=4, T=2048, K=1, r=16, ckpt=1),
    "W4_8B_grpo": dict(preset=3, mode=2, B=32, T=512, K=1, r=16, ckpt=1),
}


def query_gpu_telemetry(peak_override: float | None = None) -> dict:
    from gpu_specs import detect_gpu_spec, query_nvidia_smi_by_selector
    spec = detect_gpu_spec(peak_override=peak_override)
    uuid = spec.get("gpu_uuid")
    smi = query_nvidia_smi_by_selector(uuid if (uuid and uuid != "unknown") else None)
    if smi:
        return {
            "gpu_name": spec["gpu_name"] if spec["gpu_name"] != "unknown" else smi["gpu_name"],
            "gpu_uuid": smi["gpu_uuid"],
            "driver": smi["driver"],
            "sm_arch": spec["sm_arch"],
            "compute_cap": spec["compute_cap"],
            "total_vram_gib": spec.get("total_vram_gib") or smi["total_vram_gib"],
            "peak_bf16_tflops": spec["peak_bf16_tflops"],
            "peak_fp8_tflops": spec.get("peak_fp8_tflops"),
            "power_limit_w": smi["power_limit_w"],
            "power_draw_w": smi["power_draw_w"],
            "temp_c": smi["temp_c"],
            "sm_mhz": smi["sm_mhz"],
            "mem_mhz": smi["mem_mhz"],
        }
    return {**spec, "telemetry_status": "nvidia_smi_unavailable_or_unmapped"}


def bootstrap_ci(vals: list[float], n_boot: int = 2000, seed: int = 42) -> tuple[float, float]:
    if not vals:
        return (0.0, 0.0)
    if len(vals) == 1:
        return (vals[0], vals[0])
    rng = random.Random(seed)
    n = len(vals)
    meds = []
    for _ in range(n_boot):
        sample = [vals[rng.randrange(n)] for _ in range(n)]
        meds.append(statistics.median(sample))
    meds.sort()
    return (round(meds[int(0.025 * n_boot)], 3), round(meds[int(0.975 * n_boot)], 3))


def bootstrap_block_speedup_ci(block_ratios: list[float], n_boot: int = 2000, seed: int = 42) -> tuple[float, float]:
    """Resample paired ABBA/BAAB blocks (not individual runs) for block-preserving 95% CI."""
    return bootstrap_ci(block_ratios, n_boot=n_boot, seed=seed)


def compute_useful_flops(wname: str, beta_kl: float = 0.04) -> float:
    from bench_pytorch_ref import PRESETS, compute_useful_flops as _pt_flops
    return _pt_flops(PRESETS[wname], beta_kl=beta_kl)


def run_alien(
    alien_bin: str, wname: str, warmup: int, steps: int,
    peak_bf16_tflops: float, det: int = 0, fp8: int = 0,
    peak_fp8_tflops: float | None = None,
) -> dict:
    w = WORKLOAD_ARGS[wname]
    cmd = [
        alien_bin,
        "--workload", wname,
        "--preset", str(w["preset"]),
        "--mode", str(w["mode"]),
        "--batch", str(w["B"]),
        "--seq-len", str(w["T"]),
        "--grad-accum", str(w["K"]),
        "--lora-r", str(w["r"]),
        "--ckpt-mode", str(w["ckpt"]),
        "--graph", "1",
        "--deterministic", str(det),
        "--fp8", str(fp8),
        "--warmup", str(warmup),
        "--steps", str(steps),
    ]
    res = None
    total_wall = 0.0
    warmup_retries = 0
    for attempt in range(2):
        t0 = time.perf_counter()
        res = subprocess.run(cmd, capture_output=True, text=True, timeout=600)
        total_wall = time.perf_counter() - t0
        if res.returncode == 0:
            break
        if "warmup_unstable" in (res.stdout + res.stderr) and attempt == 0:
            warmup_retries += 1
            continue
        res.check_returncode()
    for line in reversed(res.stdout.strip().splitlines()):
        if line.startswith("{"):
            data = json.loads(line)
            data["proc_total_s"] = round(total_wall, 4)
            data["warmup_retries"] = warmup_retries
            step_ms = float(data["step_ms"])
            useful_flops = compute_useful_flops(wname)
            mfu_bf16 = round(100.0 * (useful_flops / (step_ms * 1e-3)) / (peak_bf16_tflops * 1e12), 2)
            data["mfu_bf16_equiv_pct"] = mfu_bf16
            if fp8:
                if peak_fp8_tflops is None:
                    raise RuntimeError("Unknown GPU FP8 dense peak TFLOPS for --fp8 1 run")
                mfu_fp8 = round(100.0 * (useful_flops / (step_ms * 1e-3)) / (peak_fp8_tflops * 1e12), 2)
                data["mfu_fp8_peak_pct"] = mfu_fp8
                data["mfu_pct"] = mfu_fp8
                data["mfu_peak_basis"] = "fp8_dense"
            else:
                data["mfu_fp8_peak_pct"] = None
                data["mfu_pct"] = mfu_bf16
                data["mfu_peak_basis"] = "bf16_dense"
            return data
    raise RuntimeError(f"No JSON line in AlienTrain output:\n{res.stdout}\n{res.stderr}")


def run_pytorch(
    py_bin: str, pt_script: str, wname: str, compile_mode: str,
    chunked: int, pure_bf16: int, warmup: int, steps: int, cache_dir: str,
    peak_tflops: float | None = None, fresh_cache_per_attempt: bool = False,
    fp8: int = 0,
) -> dict:
    res = None
    warmup_retries = 0
    for attempt in range(2):
        run_cache = tempfile.mkdtemp(prefix=f"pt_cold_{wname}_") if fresh_cache_per_attempt else cache_dir
        try:
            env = os.environ.copy()
            env["TORCHINDUCTOR_CACHE_DIR"] = os.path.join(run_cache, "inductor")
            env["TRITON_CACHE_DIR"] = os.path.join(run_cache, "triton")
            env["CUDA_CACHE_PATH"] = os.path.join(run_cache, "cuda")
            os.makedirs(env["TORCHINDUCTOR_CACHE_DIR"], exist_ok=True)
            os.makedirs(env["TRITON_CACHE_DIR"], exist_ok=True)
            os.makedirs(env["CUDA_CACHE_PATH"], exist_ok=True)
            t0 = time.perf_counter()
            cmd = [
                py_bin, pt_script,
                "--workload", wname,
                "--compile-mode", compile_mode,
                "--chunked", str(chunked),
                "--pure-bf16", str(pure_bf16),
                "--fp8", str(fp8),
                "--warmup", str(warmup),
                "--steps", str(steps),
                "--t0-monotonic", f"{t0:.6f}",
            ]
            if peak_tflops is not None:
                cmd.extend(["--peak-tflops", repr(float(peak_tflops))])
            res = subprocess.run(cmd, capture_output=True, text=True, env=env, timeout=900)
            if res.returncode == 0:
                if fresh_cache_per_attempt and cache_dir:
                    shutil.copytree(run_cache, cache_dir, dirs_exist_ok=True)
                break
            if res.returncode == 2 and attempt == 0:
                warmup_retries += 1
                continue
            res.check_returncode()
        finally:
            if fresh_cache_per_attempt:
                shutil.rmtree(run_cache, ignore_errors=True)
    for line in reversed(res.stdout.strip().splitlines()):
        if line.startswith("{"):
            data = json.loads(line)
            data["warmup_retries"] = warmup_retries
            return data
    raise RuntimeError(f"No JSON line in PyTorch output:\n{res.stdout}\n{res.stderr}")


def summarize_arm(runs: list[dict], key: str) -> dict:
    vals = [float(r[key]) for r in runs]
    med = statistics.median(vals)
    q1 = statistics.quantiles(vals, n=4)[0] if len(vals) >= 4 else min(vals)
    q3 = statistics.quantiles(vals, n=4)[2] if len(vals) >= 4 else max(vals)
    lo, hi = bootstrap_ci(vals)
    return {"median": round(med, 3), "iqr": round(q3 - q1, 3), "ci95": [lo, hi], "n": len(vals)}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--alien-bin", required=True)
    ap.add_argument("--py-bin", required=True)
    ap.add_argument("--pt-script", required=True)
    ap.add_argument("--workloads", default="W1_1B_none,W2_3B_full,W3_8B_lora,W4_8B_grpo")
    ap.add_argument("--blocks", type=int, default=5)
    ap.add_argument("--warmup", type=int, default=10)
    ap.add_argument("--steps", type=int, default=30)
    ap.add_argument("--compile-mode", default="default")
    ap.add_argument("--fp8", type=int, default=0, choices=(0, 1), help="1 to benchmark Hopper FP8 (Alien FP8 vs PyTorch torchao Float8)")
    ap.add_argument("--peak-tflops", type=float, default=None, help="Optional BF16 dense peak TFLOPS override")
    ap.add_argument("--out", required=True)
    args = ap.parse_args()

    hw_info = query_gpu_telemetry(peak_override=args.peak_tflops)
    if hw_info.get("peak_bf16_tflops") is None:
        raise RuntimeError("Unknown GPU BF16 peak TFLOPS; pass --peak-tflops explicitly")
    peak_tflops = float(hw_info["peak_bf16_tflops"])
    peak_fp8_tflops = hw_info.get("peak_fp8_tflops")
    if args.fp8 and peak_fp8_tflops is None:
        raise RuntimeError("Unknown GPU FP8 dense peak TFLOPS for --fp8 1 run")
    workloads = [w.strip() for w in args.workloads.split(",") if w.strip()]
    results = {
        "benchmark": "alien-train-gpu",
        "hardware": hw_info,
        "protocol": {
            "blocks": args.blocks,
            "warmup_steps": args.warmup,
            "timed_steps": args.steps,
            "pt_compile_mode": args.compile_mode,
            "fp8": bool(args.fp8),
            "mfu_peak_basis": "fp8_dense" if args.fp8 else "bf16_dense",
            "mfu_peak_tflops": float(peak_fp8_tflops) if args.fp8 else peak_tflops,
        },
        "workloads": {},
    }

    global_torchao_ver: str | None = None
    global_fp8_base_recipe: dict | None = None
    from bench_pytorch_ref import PRESETS as _PT_PRESETS

    for wname in workloads:
        print(f"=== Benchmarking {wname} ({args.blocks} ABBA/BAAB blocks) ===", flush=True)
        warm_cache_dir = tempfile.mkdtemp(prefix=f"pt_warm_{wname}_")
        alien_runs, pt_chunked_runs = [], []
        block_telemetry = []
        block_speedups = []
        try:
            # 1 clean-cache cold start + priming warm cache for PyTorch
            pt_cold_clean = run_pytorch(
                args.py_bin, args.pt_script, wname, args.compile_mode, 1, 0, args.warmup, 5, warm_cache_dir,
                peak_tflops=peak_tflops, fresh_cache_per_attempt=True, fp8=args.fp8,
            )
            for blk in range(args.blocks):
                order = ("A", "B", "B", "A") if (blk % 2 == 0) else ("B", "A", "A", "B")
                block_telemetry.append({"block": blk, "order": "".join(order), "gpu": query_gpu_telemetry(peak_override=peak_tflops)})
                blk_a, blk_p = [], []
                for arm in order:
                    if arm == "A":
                        r = run_alien(
                            args.alien_bin, wname, args.warmup, args.steps,
                            peak_bf16_tflops=peak_tflops, det=0, fp8=args.fp8,
                            peak_fp8_tflops=peak_fp8_tflops,
                        )
                        alien_runs.append(r)
                        blk_a.append(r["tok_per_s"])
                    else:
                        r = run_pytorch(
                            args.py_bin, args.pt_script, wname, args.compile_mode,
                            1, 0, args.warmup, args.steps, warm_cache_dir,
                            peak_tflops=peak_tflops, fp8=args.fp8,
                        )
                        pt_chunked_runs.append(r)
                        blk_p.append(r["tok_per_s"])
                if blk_a and blk_p and statistics.median(blk_p) > 0:
                    block_speedups.append(statistics.median(blk_a) / statistics.median(blk_p))
            # Companion unchunked standard CE reference (1 run)
            try:
                pt_std_ce = run_pytorch(
                    args.py_bin, args.pt_script, wname, args.compile_mode,
                    0, 0, args.warmup, args.steps, warm_cache_dir,
                    peak_tflops=peak_tflops, fp8=args.fp8,
                )
            except Exception as e:
                pt_std_ce = {"error": str(e)}
        finally:
            shutil.rmtree(warm_cache_dir, ignore_errors=True)

        a_tps = summarize_arm(alien_runs, "tok_per_s")
        p_tps = summarize_arm(pt_chunked_runs, "tok_per_s")
        if args.fp8:
            exp_conv = 4 * int(_PT_PRESETS[wname]["L"])
            all_pt_runs = [("clean_cold", pt_cold_clean)] + [(f"timed_{i}", r) for i, r in enumerate(pt_chunked_runs)]
            if isinstance(pt_std_ce, dict) and "error" not in pt_std_ce:
                all_pt_runs.append(("std_ce", pt_std_ce))
            for r_tag, r_pt in all_pt_runs:
                ver = r_pt.get("torchao_version")
                rec = r_pt.get("fp8_recipe")
                if not isinstance(ver, str) or not ver.strip():
                    raise RuntimeError(f"Missing torchao_version on {wname} ({r_tag})")
                if not isinstance(rec, dict) or rec.get("recipe") != "tensorwise":
                    raise RuntimeError(f"Missing or non-tensorwise fp8_recipe on {wname} ({r_tag}): {rec!r}")
                if rec.get("converted_linears") != exp_conv:
                    raise RuntimeError(f"Expected {exp_conv} converted_linears on {wname} ({r_tag}), got {rec.get('converted_linears')}")
                base_rec = {k: v for k, v in rec.items() if k != "converted_linears"}
                if global_torchao_ver is None:
                    global_torchao_ver = ver
                    global_fp8_base_recipe = base_rec
                elif ver != global_torchao_ver or base_rec != global_fp8_base_recipe:
                    raise RuntimeError(
                        f"Inconsistent torchao FP8 metadata on {wname} ({r_tag}): "
                        f"({ver}, {base_rec}) != ({global_torchao_ver}, {global_fp8_base_recipe})"
                    )
        pooled_speedup = round(a_tps["median"] / p_tps["median"], 4) if p_tps["median"] > 0 else 0.0
        block_speedup_med = round(statistics.median(block_speedups), 4) if block_speedups else pooled_speedup
        results["workloads"][wname] = {
            "alien": {
                "tok_per_s": a_tps,
                "step_ms": summarize_arm(alien_runs, "step_ms"),
                "mfu_pct": summarize_arm(alien_runs, "mfu_pct"),
                "mfu_bf16_equiv_pct": summarize_arm(alien_runs, "mfu_bf16_equiv_pct"),
                "mfu_peak_basis": alien_runs[0].get("mfu_peak_basis", "bf16_dense"),
                "cold_start_s": summarize_arm(alien_runs, "cold_start_s"),
                "host_submit_us": summarize_arm(alien_runs, "host_submit_us"),
                "slab_gib": round(statistics.median([r["slab_gib"] for r in alien_runs]), 3),
                "driver_delta_gib": round(statistics.median([r["driver_delta_gib"] for r in alien_runs]), 3),
                "committed_steps_total": sum(int(r.get("committed_steps", args.steps)) for r in alien_runs),
                "found_nonfinite_total": sum(int(r.get("found_nonfinite", 0)) for r in alien_runs),
                "warmup_retries": sum(int(r.get("warmup_retries", 0)) for r in alien_runs),
            },
            "pytorch_chunked_compiled": {
                "tok_per_s": p_tps,
                "step_ms": summarize_arm(pt_chunked_runs, "step_ms"),
                "mfu_pct": summarize_arm(pt_chunked_runs, "mfu_pct"),
                "mfu_bf16_equiv_pct": summarize_arm(pt_chunked_runs, "mfu_bf16_equiv_pct"),
                "mfu_peak_basis": pt_chunked_runs[0].get("mfu_peak_basis", "bf16_dense"),
                "compile_scope": pt_chunked_runs[0].get("compile_scope", "unknown"),
                "torchao_version": pt_chunked_runs[0].get("torchao_version"),
                "fp8_recipe": pt_chunked_runs[0].get("fp8_recipe"),
                "grpo_head_logit_dtype": pt_chunked_runs[0].get("grpo_head_logit_dtype", "bf16"),
                "cold_start_clean_s": pt_cold_clean["cold_start_s"],
                "cold_start_warm_s": summarize_arm(pt_chunked_runs, "cold_start_s"),
                "host_submit_us": summarize_arm(pt_chunked_runs, "host_submit_us"),
                "alloc_gib": round(statistics.median([r["alloc_gib"] for r in pt_chunked_runs]), 3),
                "reserved_gib": round(statistics.median([r["reserved_gib"] for r in pt_chunked_runs]), 3),
                "nvml_peak_gib": (
                    round(statistics.median([r["nvml_peak_gib"] for r in pt_chunked_runs]), 3)
                    if {r.get("nvml_source", "unknown") for r in pt_chunked_runs} == {"nvidia_smi"}
                    else None
                ),
                "nvml_source": (
                    next(iter({r.get("nvml_source", "unknown") for r in pt_chunked_runs}))
                    if len({r.get("nvml_source", "unknown") for r in pt_chunked_runs}) == 1
                    else "mixed"
                ),
                "committed_steps_total": sum(int(r.get("committed_steps", args.steps)) for r in pt_chunked_runs),
                "found_nonfinite_total": sum(int(r.get("found_nonfinite", 0)) for r in pt_chunked_runs),
                "warmup_retries": sum(int(r.get("warmup_retries", 0)) for r in pt_chunked_runs),
            },
            "precision_note": (
                (
                    "Hopper FP8 E4M3/E5M2 dynamic tensorwise on Transformer layer linears (W_qkv, W_o, W_gu, W_down); "
                    "BF16/FP32 embeddings, norms, FA3, SwiGLU, LoRA, LMHead & FP32 master weights/AdamW; "
                    + (
                        "W4 Alien computes direct FP32 GRPO head logits vs PyTorch BF16 widened to FP32; "
                        if wname == "W4_8B_grpo" else ""
                    )
                    + (
                        "Alien LoRA FP8 retains W_base BF16 plus FP8 static tail (+13.22 GiB total FP8 slab: 13.00 GiB W_fp8/W_fp8_t + scales + FP8 work scratch for zero per-step weight cast)"
                        if wname == "W3_8B_lora" else (
                            "Alien GRPO FP8 retains W_base BF16 plus FP8 static tail (+13.44 GiB total FP8 slab: 13.00 GiB W_fp8/W_fp8_t + scales + FP8 work scratch for zero per-step weight cast)"
                            if wname == "W4_8B_grpo" else ""
                        )
                    )
                ).rstrip("; ")
                if args.fp8 else (
                    "W4 Alien computes direct FP32 GRPO head logits; PyTorch autocast computes BF16 head logits then widens to FP32"
                    if wname == "W4_8B_grpo" else "BF16 forward/activations, FP32 master weights & AdamW moments"
                )
            ),
            "pytorch_standard_ce_compiled": pt_std_ce,
            "speedup_vs_pt_chunked": block_speedup_med,
            "speedup_pooled_median": pooled_speedup,
            "speedup_block_ci95": list(bootstrap_block_speedup_ci(block_speedups)),
            "blocks": block_telemetry,
        }
        print(
            f"  {wname}: Alien={a_tps['median']:.1f} tok/s vs PT-chunked={p_tps['median']:.1f} tok/s "
            f"(block-paired {block_speedup_med:.3f}x, pooled {pooled_speedup:.3f}x), VRAM Alien drv={results['workloads'][wname]['alien']['driver_delta_gib']:.2f} GiB "
            f"(slab={results['workloads'][wname]['alien']['slab_gib']:.2f}) vs PT-res={results['workloads'][wname]['pytorch_chunked_compiled']['reserved_gib']:.2f} GiB",
            flush=True,
        )

    os.makedirs(os.path.dirname(os.path.abspath(args.out)), exist_ok=True)
    write_compact_json(args.out, results)
    print(f"Wrote {args.out}")


if __name__ == "__main__":
    main()
