#!/usr/bin/env python3
"""bench/ml/llm/bench_a100_kv_quant_decode_pt.py -- PyTorch 2.8 Dense BF16 SDPA (FlashAttention-2 CGraph + Eager)
baseline for Llama-3-8B GQA decode (Hq=32, Hkv=8, D=128) across B={1,4,8}, Tkv={2048,8192,16384,32768}.
Compares dense BF16 KV cache against Alien's INT8 and FP8-E4M3FN quantized KV caches (~2x KV memory compression).
Zero numpy dependency (uses pure torch)."""

import argparse
import math
import sys
from pathlib import Path
import torch
import torch.nn.functional as F

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _bench_common import write_compact_json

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


def detect_sdpa_backend(q, k, v, scale):
    from torch.nn.attention import SDPBackend, sdpa_kernel
    for name, be in [
        ("flash_attention_2", SDPBackend.FLASH_ATTENTION),
        ("efficient_attention", SDPBackend.EFFICIENT_ATTENTION),
        ("math", SDPBackend.MATH),
    ]:
        try:
            with sdpa_kernel([be]):
                _ = F.scaled_dot_product_attention(q, k, v, is_causal=False, scale=scale, enable_gqa=True)
            torch.cuda.synchronize()
            return name, be
        except Exception:
            continue
    return "auto", None


def bench_sdpa(B, Hq, Hkv, D, Tkv, dtype=torch.bfloat16, warmup=20, reps=100, passes=3):
    from torch.nn.attention import sdpa_kernel
    device = torch.device("cuda")
    torch.manual_seed(42)
    q = torch.randn(B, Hq, 1, D, device=device, dtype=dtype)
    k = torch.randn(B, Hkv, Tkv, D, device=device, dtype=dtype)
    v = torch.randn(B, Hkv, Tkv, D, device=device, dtype=dtype)
    scale = 1.0 / math.sqrt(D)
    backend_name, backend_enum = detect_sdpa_backend(q, k, v, scale)

    def _run():
        if backend_enum is not None:
            with sdpa_kernel([backend_enum]):
                return F.scaled_dot_product_attention(q, k, v, is_causal=False, scale=scale, enable_gqa=True)
        return F.scaled_dot_product_attention(q, k, v, is_causal=False, scale=scale, enable_gqa=True)

    # Eager timing (amortized GPU events)
    for _ in range(warmup):
        out = _run()
    torch.cuda.synchronize()
    eager_times = []
    for _ in range(passes):
        s_ev = torch.cuda.Event(enable_timing=True)
        e_ev = torch.cuda.Event(enable_timing=True)
        s_ev.record()
        for _ in range(reps):
            out = _run()
        e_ev.record()
        torch.cuda.synchronize()
        eager_times.append(s_ev.elapsed_time(e_ev) * 1000.0 / reps)
    eager_us = sorted(eager_times)[len(eager_times) // 2]

    # CUDA Graph timing (100x-amortized graph replay)
    g = torch.cuda.CUDAGraph()
    torch.cuda.synchronize()
    with torch.cuda.graph(g):
        for _ in range(reps):
            out = _run()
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
        "backend": backend_name,
        "eager_us": round(eager_us, 2),
        "cgraph_us": round(cg_us, 2),
        "bf16_bw_gbs": round(bf16_kv_bytes / (cg_us * 1e3), 1),
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out-json", default="")
    args = ap.parse_args()

    props = torch.cuda.get_device_properties(0)
    results = []
    backends = set()
    for name, B, Hq, Hkv, D, Tkv in SHAPES:
        r = bench_sdpa(B, Hq, Hkv, D, Tkv)
        backends.add(r["backend"])
        entry = {"name": name, "B": B, "Hq": Hq, "Hkv": Hkv, "D": D, "Tkv": Tkv, **r}
        results.append(entry)
    be_str = ",".join(sorted(backends))
    print(f"[PT-DENSE-BF16-SDPA] PyTorch {torch.__version__} Dense BF16 SDPA (backend={be_str}, CGraph + Eager) | GPU={props.name} sm_{props.major}{props.minor}")
    for entry in results:
        print(f"  {entry['name']:10s} (B={entry['B']}, Tkv={entry['Tkv']:5d}, {entry['backend']}): eager={entry['eager_us']:7.2f} us  cgraph={entry['cgraph_us']:7.2f} us  bf16_bw={entry['bf16_bw_gbs']:6.1f} GB/s")

    payload = {
        "framework": f"pytorch_dense_bf16_sdpa_{be_str}",
        "backend": be_str,
        "label": f"PyTorch {torch.__version__} Dense BF16 SDPA ({be_str}, CGraph + Eager)",
        "note": "Dense BF16 KV cache (2x larger KV footprint than Alien INT8/FP8-E4M3FN quantized KV cache)",
        "torch_version": torch.__version__,
        "gpu": props.name,
        "shapes": results,
    }
    if args.out_json:
        write_compact_json(args.out_json, payload)
        print(f"[PT-SDPA] Written {args.out_json}")


if __name__ == "__main__":
    main()
