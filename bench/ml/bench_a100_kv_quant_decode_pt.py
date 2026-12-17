#!/usr/bin/env python3
"""bench/ml/bench_a100_kv_quant_decode_pt.py -- PyTorch 2.8 Dense BF16 SDPA (FlashAttention-2 CGraph + Eager)
baseline for Llama-3-8B GQA decode (Hq=32, Hkv=8, D=128) across B={1,4,8}, Tkv={2048,8192,16384,32768}.
Compares dense BF16 KV cache against Alien's INT8 and FP8-E4M3FN quantized KV caches (~2x KV memory compression).
Zero numpy dependency (uses pure torch)."""

import argparse
import json
import math
import os
import time
import torch
import torch.nn.functional as F

SHAPES = [
    ("B1_T2048",  1, 32, 8, 128, 2048),
    ("B1_T8192",  1, 32, 8, 128, 8192),
    ("B1_T16384", 1, 32, 8, 128, 16384),
    ("B1_T32768", 1, 32, 8, 128, 32768),
    ("B4_T2048",  4, 32, 8, 128, 2048),
    ("B4_T8192",  4, 32, 8, 128, 8192),
    ("B4_T16384", 4, 32, 8, 128, 16384),
    ("B8_T2048",  8, 32, 8, 128, 2048),
    ("B8_T8192",  8, 32, 8, 128, 8192),
]


def bench_sdpa(B, Hq, Hkv, D, Tkv, dtype=torch.bfloat16, warmup=20, reps=100, passes=3):
    device = torch.device("cuda")
    torch.manual_seed(42)
    q = torch.randn(B, Hq, 1, D, device=device, dtype=dtype)
    k = torch.randn(B, Hkv, Tkv, D, device=device, dtype=dtype)
    v = torch.randn(B, Hkv, Tkv, D, device=device, dtype=dtype)
    scale = 1.0 / math.sqrt(D)

    # Eager timing (amortized GPU events)
    for _ in range(warmup):
        out = F.scaled_dot_product_attention(q, k, v, is_causal=False, scale=scale, enable_gqa=True)
    torch.cuda.synchronize()
    eager_times = []
    for _ in range(passes):
        s_ev = torch.cuda.Event(enable_timing=True)
        e_ev = torch.cuda.Event(enable_timing=True)
        s_ev.record()
        for _ in range(reps):
            out = F.scaled_dot_product_attention(q, k, v, is_causal=False, scale=scale, enable_gqa=True)
        e_ev.record()
        torch.cuda.synchronize()
        eager_times.append(s_ev.elapsed_time(e_ev) * 1000.0 / reps)
    eager_us = sorted(eager_times)[len(eager_times) // 2]

    # CUDA Graph timing (100x-amortized graph replay)
    g = torch.cuda.CUDAGraph()
    torch.cuda.synchronize()
    with torch.cuda.graph(g):
        for _ in range(reps):
            out = F.scaled_dot_product_attention(q, k, v, is_causal=False, scale=scale, enable_gqa=True)
    torch.cuda.synchronize()
    for _ in range(3):
        g.replay()
    torch.cuda.synchronize()
    cg_times = []
    for _ in range(passes):
        s_ev = torch.cuda.Event(enable_timing=True)
        e_ev = torch.cuda.Event(enable_timing=True)
        s_ev.record()
        g.replay()
        e_ev.record()
        torch.cuda.synchronize()
        cg_times.append(s_ev.elapsed_time(e_ev) * 1000.0 / reps)
    cg_us = sorted(cg_times)[len(cg_times) // 2]

    bf16_kv_bytes = 2 * B * Hkv * Tkv * D * 2
    return {
        "eager_us": round(eager_us, 2),
        "cgraph_us": round(cg_us, 2),
        "bf16_bw_gbs": round(bf16_kv_bytes / (cg_us * 1e3), 1),
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out-json", default="")
    args = ap.parse_args()

    props = torch.cuda.get_device_properties(0)
    print(f"[PT-DENSE-BF16-SDPA] PyTorch {torch.__version__} Dense BF16 SDPA (FlashAttention-2 CGraph + Eager) | GPU={props.name} sm_{props.major}{props.minor}")
    results = []
    for name, B, Hq, Hkv, D, Tkv in SHAPES:
        r = bench_sdpa(B, Hq, Hkv, D, Tkv)
        entry = {"name": name, "B": B, "Hq": Hq, "Hkv": Hkv, "D": D, "Tkv": Tkv, **r}
        results.append(entry)
        print(f"  {name:10s} (B={B}, Tkv={Tkv:5d}): eager={r['eager_us']:7.2f} us  cgraph={r['cgraph_us']:7.2f} us  bf16_bw={r['bf16_bw_gbs']:6.1f} GB/s")

    payload = {
        "framework": "pytorch_2_8_dense_bf16_sdpa_fa2",
        "label": "PyTorch 2.8 Dense BF16 SDPA (FlashAttention-2 CGraph + Eager)",
        "note": "Dense BF16 KV cache (2x larger KV footprint than Alien INT8/FP8-E4M3FN quantized KV cache)",
        "torch_version": torch.__version__,
        "gpu": props.name,
        "shapes": results,
    }
    if args.out_json:
        with open(args.out_json, "w") as f:
            json.dump(payload, f, indent=2)
        print(f"[PT-SDPA] Written {args.out_json}")


if __name__ == "__main__":
    main()
