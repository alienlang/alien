#!/usr/bin/env python3
"""Formal Interleaved ABBA Benchmark Suite for AlienVLM vs PyTorch (SDPA / compile) & vLLM (W1..W6).
Pure-OSS script: all model and binary paths are passed via CLI flags."""
import argparse
import json
import math
import os
import re
import statistics
import subprocess
import sys
import time


def parse_alien_bench(output: str) -> dict:
    res = {}
    for line in output.splitlines():
        s = line.strip()
        m = re.match(
            r"^(W[1-4])\s+(.+?)\s+\|\s+ViT=\s*([0-9.]+)\s+ms\s+\|\s+TTFT=\s*([0-9.]+)\s+ms\s+\|\s+Dec63=\s*([0-9.]+)\s+ms\s+\(\s*([0-9.]+)\s+tok/s\)\s+\|\s+E2E=\s*([0-9.]+)\s+ms",
            s,
        )
        if m:
            res[m.group(1)] = {
                "name": m.group(2).strip(),
                "vit_ms": float(m.group(3)),
                "ttft_ms": float(m.group(4)),
                "dec63_ms": float(m.group(5)),
                "dec_tok_s": float(m.group(6)),
                "e2e_ms": float(m.group(7)),
            }
        m5 = re.match(r"^W5\s+(.+?)\s+\|\s+B=8 ViT=\s*([0-9.]+)\s+ms\s+\(\s*([0-9.]+)\s+img/s\)", s)
        if m5:
            res["W5"] = {"name": m5.group(1).strip(), "lat_ms": float(m5.group(2)), "img_s": float(m5.group(3))}
        m6_1 = re.match(r"^W6\s+SigLIP\s+B=1\s+\|\s+Lat=\s*([0-9.]+)\s+ms\s+\(\s*([0-9.]+)\s+img/s\)", s)
        if m6_1:
            res["W6_B1"] = {"name": "SigLIP B=1", "lat_ms": float(m6_1.group(1)), "img_s": float(m6_1.group(2))}
        m6_16 = re.match(r"^W6\s+SigLIP\s+B=16\s+\|\s+Lat=\s*([0-9.]+)\s+ms\s+\(\s*([0-9.]+)\s+img/s\)", s)
        if m6_16:
            res["W6_B16"] = {"name": "SigLIP B=16", "lat_ms": float(m6_16.group(1)), "img_s": float(m6_16.group(2))}
    if len(res) != 7:
        raise RuntimeError(f"Expected 7 AlienVLM benchmark rows (W1..W4, W5, W6_B1, W6_B16), parsed {sorted(res.keys())}")
    for wk, row in res.items():
        for fld, val in row.items():
            if isinstance(val, (int, float)) and (not math.isfinite(val) or val <= 0.0):
                raise RuntimeError(f"Invalid nonpositive/nonfinite AlienVLM metric {wk}.{fld}={val}")
    return res


def run_alien_once(bench_bin: str, qwen_dir: str, siglip_dir: str) -> dict:
    proc = subprocess.run([bench_bin, qwen_dir, siglip_dir], check=True, capture_output=True, text=True)
    return parse_alien_bench(proc.stdout)


def run_pt_rivals(qwen_dir: str, siglip_dir: str) -> dict:
    import torch
    from PIL import Image
    from transformers import AutoImageProcessor, AutoModel, AutoProcessor, Qwen2_5_VLForConditionalGeneration

    torch.backends.cuda.enable_cudnn_sdp(False)
    dev = torch.device("cuda:0")
    out = {"pt_sdpa": {}, "pt_compile": {}, "gpu_name": torch.cuda.get_device_name(0), "torch_version": torch.__version__}

    # --- SigLIP W6 B=1 & B=16 (SDPA + torch.compile) ---
    s_proc = AutoImageProcessor.from_pretrained(siglip_dir)
    s_mod = AutoModel.from_pretrained(siglip_dir, torch_dtype=torch.bfloat16).vision_model.to(dev).eval()
    s_comp = torch.compile(s_mod, mode="reduce-overhead")
    img384 = Image.new("RGB", (384, 384), (110, 120, 130))
    for tag, mod in [("pt_sdpa", s_mod), ("pt_compile", s_comp)]:
        for B, key in [(1, "W6_B1"), (16, "W6_B16")]:
            pv = s_proc(images=[img384] * B, return_tensors="pt")["pixel_values"].to(dev, torch.bfloat16)
            ts = []
            for it in range(-5, 15):
                torch.cuda.synchronize()
                t0 = time.perf_counter()
                with torch.no_grad():
                    _ = mod(pixel_values=pv).pooler_output
                torch.cuda.synchronize()
                t1 = time.perf_counter()
                if it >= 0:
                    dt = (t1 - t0) * 1000.0
                    if not math.isfinite(dt) or dt <= 0.0:
                        raise RuntimeError(f"PyTorch {tag} {key} invalid wall-clock sample: {dt}")
                    ts.append(dt)
            m = statistics.median(ts)
            out[tag][key] = {"lat_ms": round(m, 3), "img_s": round(B * 1000.0 / m, 2)}
    del s_mod, s_comp
    torch.cuda.empty_cache()

    # --- Qwen2.5-VL-7B W1..W5 (PT-SDPA) ---
    q_proc = AutoProcessor.from_pretrained(qwen_dir)
    q_mod = Qwen2_5_VLForConditionalGeneration.from_pretrained(
        qwen_dir, torch_dtype=torch.bfloat16, attn_implementation="sdpa"
    ).to(dev).eval()

    # W5: Qwen ViT B=8 @ 448x448
    img448 = Image.new("RGB", (448, 448), (110, 120, 130))
    msgs8 = [{"role": "user", "content": [{"type": "image", "image": img448}] * 8 + [{"type": "text", "text": "hi"}]}]
    txt8 = q_proc.apply_chat_template(msgs8, tokenize=False, add_generation_prompt=True)
    inp8 = q_proc(text=[txt8], images=[img448] * 8, return_tensors="pt").to(dev)
    pv8 = inp8["pixel_values"].to(torch.bfloat16)
    g8 = inp8["image_grid_thw"]
    vis_mod = getattr(q_mod, "visual", None) or q_mod.model.visual
    ev0, ev1 = torch.cuda.Event(enable_timing=True), torch.cuda.Event(enable_timing=True)
    ts = []
    for it in range(-3, 10):
        ev0.record()
        with torch.no_grad():
            _ = vis_mod(pv8, grid_thw=g8)
        ev1.record()
        torch.cuda.synchronize()
        if it >= 0:
            dt5 = float(ev0.elapsed_time(ev1))
            if not math.isfinite(dt5) or dt5 <= 0.0:
                raise RuntimeError(f"PyTorch W5 invalid CUDA event time: {dt5}")
            ts.append(dt5)
    m5 = statistics.median(ts)
    out["pt_sdpa"]["W5"] = {"lat_ms": round(m5, 3), "img_s": round(8000.0 / m5, 2)}

    # W1..W4 E2E (TTFT + 63-step decode, timed with CUDA events)
    workloads = [
        ("W1", [Image.new("RGB", (448, 448), (100, 110, 120))]),
        ("W2", [Image.new("RGB", (1024, 1024), (100, 110, 120))]),
        ("W3", [Image.new("RGB", (1536, 1024), (100, 110, 120))]),
        ("W4", [Image.new("RGB", (448, 448), (100, 110, 120)) for _ in range(4)]),
    ]
    ev2 = torch.cuda.Event(enable_timing=True)
    for key, imgs in workloads:
        content = [{"type": "image", "image": im} for im in imgs] + [{"type": "text", "text": "Describe the image in detail."}]
        txt = q_proc.apply_chat_template([{"role": "user", "content": content}], tokenize=False, add_generation_prompt=True)
        inp = q_proc(text=[txt], images=imgs, return_tensors="pt").to(dev)
        in_len = int(inp["input_ids"].shape[1])
        ttfts, e2es = [], []
        for it in range(-2, 5):
            ev0.record()
            with torch.no_grad():
                g1 = q_mod.generate(**inp, max_new_tokens=1, do_sample=False, repetition_penalty=1.0, temperature=None, top_p=None, top_k=None)
            ev1.record()
            with torch.no_grad():
                g64 = q_mod.generate(**inp, max_new_tokens=64, min_new_tokens=64, do_sample=False, repetition_penalty=1.0, temperature=None, top_p=None, top_k=None)
            ev2.record()
            torch.cuda.synchronize()
            n1 = int(g1.shape[1]) - in_len
            n64 = int(g64.shape[1]) - in_len
            if n1 != 1 or n64 != 64:
                raise RuntimeError(f"PyTorch {key} unexpected generated lengths: n1={n1} n64={n64}")
            if it >= 0:
                t1 = float(ev0.elapsed_time(ev1))
                t2 = float(ev1.elapsed_time(ev2))
                if not math.isfinite(t1) or t1 <= 0.0 or not math.isfinite(t2) or t2 <= 0.0:
                    raise RuntimeError(f"PyTorch {key} invalid CUDA event times: ttft={t1} e2e={t2}")
                ttfts.append(t1)
                e2es.append(t2)
        ttft = statistics.median(ttfts)
        e2e = statistics.median(e2es)
        dec = e2e - ttft
        if not math.isfinite(dec) or dec <= 0.0:
            raise RuntimeError(f"PyTorch {key} invalid derived decode duration: e2e={e2e} ttft={ttft}")
        out["pt_sdpa"][key] = {
            "ttft_ms": round(ttft, 2),
            "dec63_ms": round(dec, 2),
            "dec_tok_s": round(63000.0 / dec, 2),
            "e2e_ms": round(e2e, 2),
        }
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--bench-bin", required=True)
    ap.add_argument("--qwen-dir", required=True)
    ap.add_argument("--siglip-dir", required=True)
    ap.add_argument("--out-json", required=True)
    args = ap.parse_args()

    print("[ABBA] Cut A1: AlienVLM...", flush=True)
    a1 = run_alien_once(args.bench_bin, args.qwen_dir, args.siglip_dir)
    print("[ABBA] Cut B1: PyTorch SDPA + torch.compile...", flush=True)
    b1 = run_pt_rivals(args.qwen_dir, args.siglip_dir)
    print("[ABBA] Cut B2: PyTorch SDPA + torch.compile...", flush=True)
    b2 = run_pt_rivals(args.qwen_dir, args.siglip_dir)
    print("[ABBA] Cut A2: AlienVLM...", flush=True)
    a2 = run_alien_once(args.bench_bin, args.qwen_dir, args.siglip_dir)

    def med_pair(d1, d2):
        out = {}
        for k in d1:
            out[k] = {}
            for fld, val in d1[k].items():
                out[k][fld] = round(statistics.median([d1[k][fld], d2[k][fld]]), 3) if isinstance(val, (int, float)) else val
        return out

    result = {
        "gpu": b1["gpu_name"],
        "torch_version": b1["torch_version"],
        "protocol": "ABBA_interleaved_A1_B1_B2_A2_median",
        "alien_vlm": med_pair(a1, a2),
        "alien_a1": a1,
        "alien_a2": a2,
        "pt_sdpa": med_pair(b1["pt_sdpa"], b2["pt_sdpa"]),
        "pt_compile": med_pair(b1["pt_compile"], b2["pt_compile"]),
    }
    with open(args.out_json, "w") as f:
        json.dump(result, f, indent=2)
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
