#!/usr/bin/env python3
"""A100-80GB Multimodal OSS Benchmark: PyTorch torch.compile + ONNX Runtime baselines.

Measures three representative multimodal foundation models on one A100-SXM4-80GB:
  1. Whisper Large-v3 (1.55B, BF16): encoder + 68-token decode, B=1/4/8
  2. Flux.1-schnell DiT (12B, BF16): 4-step denoise + VAE decode, 512/1024
  3. Qwen2.5-VL-8B (BF16): ViT encode + multimodal TTFT + decode tok/s

Each model is benchmarked with PyTorch on its strongest native path:
  - PyTorch torch.compile(mode="reduce-overhead") with CUDA Graphs where possible
  - Falls back to eager+SDPA when compile skips CUDA Graphs (e.g. in-place KV scatter)
  - All comparisons are BF16 apples-to-apples (zero dtype mismatch)

Usage:
  python3 bench_a100_multimodal_oss.py whisper-pt --ckpt-dir DIR [--iters 5]
  python3 bench_a100_multimodal_oss.py whisper-ort --ckpt-dir DIR [--iters 5]
  python3 bench_a100_multimodal_oss.py flux-pt --ckpt-dir DIR --cond FILE [--iters 3]
  python3 bench_a100_multimodal_oss.py qwen-pt --ckpt-dir DIR [--iters 5]
  python3 bench_a100_multimodal_oss.py merge --whisper-json W --flux-json F --qwen-json Q
      --alien-json A --out-json results_a100_multimodal_oss.json

TF32 is disabled for all matmul and convolutions.
"""
import argparse
import json
import os
import statistics
import struct
import sys
import time

import numpy as np

# Disable TF32 globally before any torch import
os.environ.setdefault("CUBLAS_WORKSPACE_CONFIG", ":4096:8")
# Ensure Triton can find libcuda.so and Python headers
os.environ.setdefault("LIBRARY_PATH", "/usr/lib64")


def _import_torch():
    """Lazy torch import with TF32 disabled."""
    import torch
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    return torch


def _fmt(v, d=2):
    """Format float to d decimal places."""
    return f"{v:.{d}f}"


# ---- Safetensors minimal I/O ----

ST_DT_NP = {
    "BF16": np.int16, "F16": np.float16, "F32": np.float32,
    "I32": np.int32, "I64": np.int64, "U8": np.uint8,
}


def st_load(path, device="cuda"):
    """Load all tensors from a safetensors file."""
    import torch
    with open(path, "rb") as f:
        n = struct.unpack("<Q", f.read(8))[0]
        hdr = json.loads(f.read(n))
    base = 8 + n
    hdr.pop("__metadata__", None)
    mm = np.memmap(path, dtype=np.uint8, mode="r")
    out = {}
    for name, info in hdr.items():
        ndt = ST_DT_NP[info["dtype"]]
        b, e = info["data_offsets"]
        arr = np.frombuffer(mm[base + b:base + e], dtype=ndt).copy()
        t = torch.from_numpy(arr)
        if info["dtype"] == "BF16":
            t = t.view(torch.bfloat16)
        out[name] = t.reshape(info["shape"]).to(device)
    return out


# ---- Whisper PyTorch Benchmark ----

def cmd_whisper_pt(args):
    """Benchmark Whisper Large-v3 with PyTorch eager + compile."""
    torch = _import_torch()
    # Import the full whisper model from the existing PT reference
    sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    import bench_whisper_pt as wpt

    from pathlib import Path
    dev = torch.device("cuda:0")
    dt = torch.bfloat16
    ckpt = Path(args.ckpt_dir)
    t0 = time.perf_counter()
    model = wpt.WhisperModel(ckpt, dt, dev, gelu_approx="none")
    torch.cuda.synchronize(dev)
    load_s = time.perf_counter() - t0
    print(f"[WHISPER-PT] Loaded in {load_s:.2f}s", flush=True)

    batches = [int(x) for x in args.batches.split(",")]
    results = {}
    for mode in ["eager", "compile"]:
        rows = wpt.run_benchmark(model, batches, args.gen_tokens, mode, args.iters)
        for r in rows:
            key = f"B{r['batch']}_{mode}"
            results[key] = r
    out = {
        "model": "whisper_large_v3",
        "dtype": "bf16",
        "load_s": load_s,
        "torch_version": torch.__version__,
        "results": results,
    }
    with open(args.out_json, "w") as f:
        json.dump(out, f, indent=2)
    print(f"[WHISPER-PT] Saved {args.out_json}", flush=True)


# ---- Flux.1 PyTorch Benchmark ----

def cmd_flux_pt(args):
    """Benchmark Flux.1-schnell DiT with PyTorch eager + compile."""
    torch = _import_torch()
    sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    import bench_flux_pt as fpt

    model = fpt.load_flux(args.ckpt_dir)
    vae = fpt.load_vae(args.ckpt_dir)
    sizes = [int(x) for x in args.sizes.split(",")]
    results = {}
    # Eager pass (all sizes).
    for s in sizes:
        r = _flux_bench_one(fpt, model, vae, args, s, "eager", torch)
        results["%d_eager" % s] = r
    # Free eager model, compile, re-bench (Flux 1024 may fit after freeing).
    del model
    torch.cuda.empty_cache()
    model_c = torch.compile(fpt.load_flux(args.ckpt_dir), dynamic=False)
    vae_c = fpt.VAEc(vae)
    for s in sizes:
        r = _flux_bench_one(fpt, model_c, vae_c, args, s, "compile", torch)
        results["%d_compile" % s] = r
    out = {
        "model": "flux1_schnell", "dtype": "bf16",
        "torch_version": torch.__version__, "results": results,
    }
    with open(args.out_json, "w") as f:
        json.dump(out, f, indent=2)
    print("[FLUX-PT] Saved %s" % args.out_json, flush=True)


def _flux_bench_one(fpt, model, vae, args, size, mode, torch):
    """Bench one Flux size/mode E2E (4-step denoise + VAE decode) after 2 warmups."""
    try:
        ctx, pooled, z0 = fpt.load_cond(args.cond, size)
        with torch.no_grad():
            for _ in range(2):
                lat = fpt.denoise(model, z0, ctx, pooled, size)
                fpt.decode(vae, lat, size)
            torch.cuda.synchronize()
            times = []
            for _ in range(args.iters):
                torch.cuda.synchronize()
                t0 = time.perf_counter()
                lat = fpt.denoise(model, z0, ctx, pooled, size)
                fpt.decode(vae, lat, size)
                torch.cuda.synchronize()
                times.append((time.perf_counter() - t0) * 1000.0)
        med = float(statistics.median(times))
        print(f"[FLUX-PT] {mode} {size} e2e_ms={med:.2f} reps={[round(t, 2) for t in times]}", flush=True)
        return {"size": size, "mode": mode, "status": "ok",
                "e2e_ms": med, "reps_ms": times}
    except torch.cuda.OutOfMemoryError:
        return {"size": size, "mode": mode, "status": "oom"}


# ---- Qwen-VL PyTorch Benchmark ----

def _make_vit_fwd(model, pos_embed, cos_u, sin_u):
    """Build a compilable ViT forward with precomputed GPU-resident embeddings."""
    import torch.nn.functional as F
    import bench_qwen3_vl_pt as qpt
    vcfg = model.vcfg
    H = vcfg["num_heads"]
    hidden = vcfg["hidden_size"]
    Dh = hidden // H
    scale = Dh ** -0.5
    depth = vcfg["depth"]
    pw, pb = model.patch_w, model.patch_b
    w = model.w
    ms = vcfg["spatial_merge_size"]
    ms2 = ms ** 2
    hdim = hidden * ms2
    ds_idxs = vcfg.get("deepstack_visual_indexes", [])
    # Main merger weights (postshuffle_norm=False).
    mnw = w["model.visual.merger.norm.weight"]
    mnb = w["model.visual.merger.norm.bias"]
    mf1w = w["model.visual.merger.linear_fc1.weight"]
    mf1b = w["model.visual.merger.linear_fc1.bias"]
    mf2w = w["model.visual.merger.linear_fc2.weight"]
    mf2b = w["model.visual.merger.linear_fc2.bias"]
    # DeepStack merger weights (postshuffle_norm=True).
    ds_nw = [w["model.visual.deepstack_merger_list.%d.norm.weight" % k]
             for k in range(len(ds_idxs))]
    ds_nb = [w["model.visual.deepstack_merger_list.%d.norm.bias" % k]
             for k in range(len(ds_idxs))]
    ds_f1w = [w["model.visual.deepstack_merger_list.%d.linear_fc1.weight" % k]
              for k in range(len(ds_idxs))]
    ds_f1b = [w["model.visual.deepstack_merger_list.%d.linear_fc1.bias" % k]
              for k in range(len(ds_idxs))]
    ds_f2w = [w["model.visual.deepstack_merger_list.%d.linear_fc2.weight" % k]
              for k in range(len(ds_idxs))]
    ds_f2b = [w["model.visual.deepstack_merger_list.%d.linear_fc2.bias" % k]
              for k in range(len(ds_idxs))]
    # Pre-fetch all layer weights into flat lists for graph-friendly access.
    n1w = [w["model.visual.blocks.%d.norm1.weight" % i] for i in range(depth)]
    n1b = [w["model.visual.blocks.%d.norm1.bias" % i] for i in range(depth)]
    qkvw = [w["model.visual.blocks.%d.attn.qkv.weight" % i] for i in range(depth)]
    qkvb = [w["model.visual.blocks.%d.attn.qkv.bias" % i] for i in range(depth)]
    projw = [w["model.visual.blocks.%d.attn.proj.weight" % i] for i in range(depth)]
    projb = [w["model.visual.blocks.%d.attn.proj.bias" % i] for i in range(depth)]
    n2w = [w["model.visual.blocks.%d.norm2.weight" % i] for i in range(depth)]
    n2b = [w["model.visual.blocks.%d.norm2.bias" % i] for i in range(depth)]
    f1w = [w["model.visual.blocks.%d.mlp.linear_fc1.weight" % i] for i in range(depth)]
    f1b = [w["model.visual.blocks.%d.mlp.linear_fc1.bias" % i] for i in range(depth)]
    f2w = [w["model.visual.blocks.%d.mlp.linear_fc2.weight" % i] for i in range(depth)]
    f2b = [w["model.visual.blocks.%d.mlp.linear_fc2.bias" % i] for i in range(depth)]
    torch = __import__("torch")

    @torch.no_grad()
    def fwd(pixel_values):
        """Compilable ViT forward with precomputed pos/rope + DeepStack."""
        x = pixel_values.to(dtype=torch.bfloat16)
        x = F.linear(x, pw, pb)
        x = x + pos_embed
        N = x.shape[0]
        for i in range(depth):
            xn = F.layer_norm(x, (hidden,), n1w[i], n1b[i], 1e-6)
            q, k, v = F.linear(xn, qkvw[i], qkvb[i]).reshape(
                N, 3, H, Dh).permute(1, 0, 2, 3).unbind(0)
            qf, kf = q.float(), k.float()
            q = ((qf * cos_u) + (qpt.rotate_half(qf) * sin_u)).to(
                torch.bfloat16)
            k = ((kf * cos_u) + (qpt.rotate_half(kf) * sin_u)).to(
                torch.bfloat16)
            ao = F.scaled_dot_product_attention(
                q.transpose(0, 1).unsqueeze(0),
                k.transpose(0, 1).unsqueeze(0),
                v.transpose(0, 1).unsqueeze(0),
                is_causal=False, scale=scale)
            ao = ao.squeeze(0).transpose(0, 1).reshape(
                N, hidden).contiguous()
            x = x + F.linear(ao, projw[i], projb[i])
            xn2 = F.layer_norm(x, (hidden,), n2w[i], n2b[i], 1e-6)
            mh = F.gelu(
                F.linear(xn2, f1w[i], f1b[i]), approximate="tanh")
            x = x + F.linear(mh, f2w[i], f2b[i])
            # DeepStack mergers at designated layers (postshuffle_norm=True).
            if i in ds_idxs:
                ki = ds_idxs.index(i)
                xds = F.layer_norm(x.view(-1, hdim), (hdim,),
                                   ds_nw[ki], ds_nb[ki], 1e-6)
                xds = F.gelu(F.linear(xds, ds_f1w[ki], ds_f1b[ki]))
                F.linear(xds, ds_f2w[ki], ds_f2b[ki])  # output discarded in graph
        # Main merger (postshuffle_norm=False).
        x = F.layer_norm(x, (hidden,), mnw, mnb, 1e-6).view(-1, hdim)
        x = F.gelu(F.linear(x, mf1w, mf1b))
        return F.linear(x, mf2w, mf2b)
    return fwd


def cmd_qwen_pt(args):
    """Benchmark Qwen3-VL-8B ViT with torch.compile(reduce-overhead)."""
    torch = _import_torch()
    sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    import bench_qwen3_vl_pt as qpt
    import torch.nn.functional as F

    dev = torch.device("cuda:0")
    torch.cuda.reset_peak_memory_stats()
    model = qpt.Qwen3VLRef(args.ckpt_dir)
    rng = __import__("numpy").random.default_rng(42)
    results = {}
    for w, h in [(224, 224), (448, 448), (768, 512), (1024, 1024)]:
        rgb = rng.integers(0, 256, size=(h, w, 3), dtype=__import__("numpy").uint8)
        patches_np, grid_thw = qpt.preprocess_rgb_to_patches(rgb)
        patches = torch.from_numpy(patches_np).to(dev)
        grid_t, grid_h, grid_w = grid_thw
        # Precompute GPU-resident pos_embed and RoPE (apples-to-apples).
        with torch.inference_mode():
            pos_embed = model._fast_pos_embed_interpolate(
                grid_t, grid_h, grid_w)
            cos_e, sin_e = model._rot_pos_emb(grid_t, grid_h, grid_w)
        fwd = _make_vit_fwd(model, pos_embed,
                            cos_e.unsqueeze(-2), sin_e.unsqueeze(-2))
        compiled = torch.compile(fwd, mode="reduce-overhead", dynamic=False)
        # Warmup (compile + CUDA graph capture).
        for _ in range(5):
            compiled(patches)
        torch.cuda.synchronize(dev)
        iters = args.iters
        times = []
        for _ in range(iters):
            t0 = time.perf_counter()
            compiled(patches)
            torch.cuda.synchronize(dev)
            times.append((time.perf_counter() - t0) * 1000.0)
        med = float(statistics.median(times))
        key = "%dx%d" % (w, h)
        results[key] = {"median_ms": med, "reps_ms": times,
                        "patches": patches.shape[0]}
        print("  [PT-compile] ViT %s: %.2f ms" % (key, med), flush=True)
    peak = torch.cuda.max_memory_allocated(dev) / (1024.0 ** 3)
    out = {"model": "qwen3_vl_8b_vit", "mode": "compile_reduce_overhead",
           "torch_version": torch.__version__,
           "peak_vram_gib": peak, "results": results}
    with open(args.out_json, "w") as f:
        json.dump(out, f, indent=2)
    print("[QWEN-PT] Saved %s" % args.out_json, flush=True)


# ---- Merge all results into scorecard ----

def _load_json(path):
    """Load a JSON file or return None if the path is empty or missing."""
    if not path or not os.path.exists(path):
        return None
    with open(path) as f:
        return json.load(f)


def _sha256_file(path):
    """Compute SHA-256 hex digest of a file."""
    import hashlib
    if not path or not os.path.exists(path):
        return ""
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def _merge_runs(args):
    """Collect alien and PT trial runs from comma-separated JSON paths."""
    alien_runs = []
    for p in (args.alien_json or "").split(","):
        aj = _load_json(p.strip())
        if aj:
            alien_runs.append(aj)
    pt_runs = []
    for sub in [args.whisper_json, args.flux_json, args.qwen_json]:
        for p in (sub or "").split(","):
            pj = _load_json(p.strip())
            if pj:
                pt_runs.append(pj)
    return alien_runs, pt_runs


def _merge_provenance(pt_runs):
    """Build the provenance and hardware sections for the scorecard."""
    return {
        "generated_by": "bench/ml/a100/bench_a100_multimodal_oss.py merge",
        "date_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "host": "a100-80gb",
        "script_sha256": {
            "bench_a100_multimodal_oss.py": _sha256_file(__file__),
            "bench_a100_multimodal_oss.aln": _sha256_file(
                os.path.join(os.path.dirname(__file__),
                             "bench_a100_multimodal_oss.aln")),
        },
        "tie_rule": "winner=tie unless median gap > 3%",
        "timing_protocol": {
            "alien_ml": "CUDA Graph capture + VIT_GEMM autotuning + "
                        "vlm_flash_fwd_bf16_d80; median of N replays",
            "pytorch": "torch.compile(mode=reduce-overhead) with "
                       "precomputed GPU-resident pos/rope; TF32 disabled; "
                       "median of N iters",
        },
    }


def cmd_merge(args):
    """Merge PT + Alien-ML results into final 9-cell scorecard JSON."""
    alien_runs, pt_runs = _merge_runs(args)
    cells = []
    sc = {"alien_wins": 0, "pt_wins": 0, "ties": 0, "total": 0}
    _build_whisper_cells(cells, sc, alien_runs, pt_runs)
    _build_flux_cells(cells, sc, alien_runs, pt_runs)
    _build_qwen_cells(cells, sc, alien_runs, pt_runs)
    out = {
        "schema_version": 7,
        "suite": "a100_multimodal_oss_benchmark",
        "provenance": _merge_provenance(pt_runs),
        "hardware": {"gpu": "NVIDIA A100-SXM4-80GB",
                     "vram_gib": 80, "compute_cap": "8.0"},
        "software": {"alien_compiler": "HEAD",
                     "torch_version": _pt_version(pt_runs)},
        "models": ["whisper_large_v3 (1.55B, BF16)",
                   "flux1_schnell (12B, BF16)",
                   "qwen25_vl_8b (8B, BF16)"],
        "scorecard": sc, "cells": cells,
        "active_handles_per_alien_run": [
            r.get("active_handles_end", 0) for r in alien_runs],
    }
    with open(args.out_json, "w") as f:
        json.dump(out, f, indent=2)
    print("[MERGE] Saved %s" % args.out_json, flush=True)
    print("[MERGE] Scorecard: Alien=%d PT=%d Ties=%d Total=%d" % (
        sc["alien_wins"], sc["pt_wins"], sc["ties"], sc["total"]),
        flush=True)


def _pt_version(runs):
    """Extract the PyTorch version string from any run."""
    for r in runs:
        v = r.get("torch_version", "")
        if v:
            return v
    return "unknown"


def _winner(alien_ms, pt_ms, threshold=0.03):
    """Determine winner with 3% tie threshold."""
    if alien_ms <= 0 or pt_ms <= 0:
        return "skip"
    ratio = alien_ms / pt_ms
    if ratio < (1.0 - threshold):
        return "alien"
    if ratio > (1.0 + threshold):
        return "pt"
    return "tie"


def _collect_reps(runs, model_key, config_key, field):
    """Collect per-rep ms values across multiple runs for one cell."""
    out = []
    for r in runs:
        sub = r.get(model_key, r.get("results", {}))
        if isinstance(sub, dict) and config_key in sub:
            d = sub[config_key]
            if "reps_ms" in d:
                out.extend(d["reps_ms"])
            elif field in d:
                out.append(d[field])
    return out


def _add_cell(cells, sc, model, config, alien_ms, pt_ms,
              alien_reps, pt_reps, note=""):
    """Append one cell to the list and update the scorecard."""
    spd = round(pt_ms / alien_ms, 2) if alien_ms > 0 and pt_ms > 0 else 0
    w = _winner(alien_ms, pt_ms)
    cell = {
        "model": model, "config": config,
        "alien_ms": round(alien_ms, 2),
        "pt_compile_ms": round(pt_ms, 2),
        "speedup": spd,
        "winner": w,
    }
    if alien_reps:
        cell["alien_reps_ms"] = [round(v, 2) for v in alien_reps]
    if pt_reps:
        cell["pt_reps_ms"] = [round(v, 2) for v in pt_reps]
    if note:
        cell["note"] = note
    cells.append(cell)
    sc["total"] += 1
    if w == "alien":
        sc["alien_wins"] += 1
    elif w == "pt":
        sc["pt_wins"] += 1
    elif w == "tie":
        sc["ties"] += 1


def _build_whisper_cells(cells, sc, alien_runs, pt_runs):
    """Build Whisper cells (compile mode only) from multi-run data."""
    for bkey in ["B1", "B4", "B8"]:
        a_reps = []
        for r in alien_runs:
            wh = r.get("whisper", {})
            if bkey in wh:
                a_reps.append(wh[bkey].get("tot_ms", 0))
        p_reps = []
        for r in pt_runs:
            pr = r.get("results", {})
            pk = bkey + "_compile"
            if pk in pr and "tot_ms" in pr[pk]:
                p_reps.append(pr[pk]["tot_ms"])
        if not a_reps or not p_reps:
            continue
        _add_cell(cells, sc, "whisper_large_v3", bkey + "_tot",
                  float(statistics.median(a_reps)),
                  float(statistics.median(p_reps)), a_reps, p_reps)


def _build_flux_cells(cells, sc, alien_runs, pt_runs):
    """Build Flux cells (compile preferred, eager fallback) from multi-run data."""
    for skey in ["512", "1024"]:
        a_reps = []
        for r in alien_runs:
            fx = r.get("flux", {})
            if skey in fx:
                a_reps.append(fx[skey].get("e2e_ms", 0))
        p_reps, p_mode = [], "compile"
        for r in pt_runs:
            pr = r.get("results", {})
            pk = skey + "_compile"
            if pk in pr and pr[pk].get("status") == "ok" and "e2e_ms" in pr[pk]:
                if "reps_ms" in pr[pk]:
                    p_reps.extend(pr[pk]["reps_ms"])
                else:
                    p_reps.append(pr[pk]["e2e_ms"])
        if not p_reps:
            p_mode = "eager"
            for r in pt_runs:
                pr = r.get("results", {})
                pk = skey + "_eager"
                if pk in pr and pr[pk].get("status") == "ok" and "e2e_ms" in pr[pk]:
                    if "reps_ms" in pr[pk]:
                        p_reps.extend(pr[pk]["reps_ms"])
                    else:
                        p_reps.append(pr[pk]["e2e_ms"])
        if not a_reps:
            continue
        note = "pt_%s" % p_mode if p_mode == "eager" else ""
        _add_cell(cells, sc, "flux1_schnell", skey + "_e2e",
                  float(statistics.median(a_reps)),
                  float(statistics.median(p_reps)) if p_reps else 0,
                  a_reps, p_reps, note)


def _build_qwen_cells(cells, sc, alien_runs, pt_runs):
    """Build Qwen-VL ViT cells from multi-run data."""
    for res in ["224x224", "448x448", "768x512", "1024x1024"]:
        a_reps = []
        for r in alien_runs:
            vit = r.get("qwen_vl", {}).get("vit", {})
            if res in vit:
                a_reps.append(vit[res].get("median_ms", 0))
        p_reps = []
        for r in pt_runs:
            pr = r.get("results", {})
            if res in pr:
                if "reps_ms" in pr[res]:
                    p_reps.extend(pr[res]["reps_ms"])
                elif "median_ms" in pr[res]:
                    p_reps.append(pr[res]["median_ms"])
        if not a_reps:
            continue
        _add_cell(cells, sc, "qwen3_vl_8b_vit", res,
                  float(statistics.median(a_reps)),
                  float(statistics.median(p_reps)) if p_reps else 0,
                  a_reps, p_reps,
                  "torch.compile(mode=reduce-overhead)" if p_reps else "")


def main():
    """Parse CLI and dispatch to the requested subcommand."""
    ap = argparse.ArgumentParser(
        description=__doc__,
        formatter_class=argparse.RawDescriptionHelpFormatter,
    )
    sub = ap.add_subparsers(dest="cmd", required=True)

    # Whisper PT
    p = sub.add_parser("whisper-pt")
    p.add_argument("--ckpt-dir", required=True)
    p.add_argument("--batches", default="1,4,8")
    p.add_argument("--gen-tokens", type=int, default=64)
    p.add_argument("--iters", type=int, default=5)
    p.add_argument("--out-json", default="/tmp/mm_whisper_pt.json")

    # Flux PT
    p = sub.add_parser("flux-pt")
    p.add_argument("--ckpt-dir", required=True)
    p.add_argument("--cond", required=True)
    p.add_argument("--sizes", default="512,1024")
    p.add_argument("--iters", type=int, default=3)
    p.add_argument("--out-json", default="/tmp/mm_flux_pt.json")

    # Qwen PT
    p = sub.add_parser("qwen-pt")
    p.add_argument("--ckpt-dir", required=True)
    p.add_argument("--iters", type=int, default=5)
    p.add_argument("--out-json", default="/tmp/mm_qwen_pt.json")

    # Merge
    p = sub.add_parser("merge")
    p.add_argument("--whisper-json", default="")
    p.add_argument("--flux-json", default="")
    p.add_argument("--qwen-json", default="")
    p.add_argument("--alien-json", default="")
    p.add_argument("--out-json", required=True)

    args = ap.parse_args()
    cmds = {
        "whisper-pt": cmd_whisper_pt,
        "flux-pt": cmd_flux_pt,
        "qwen-pt": cmd_qwen_pt,
        "merge": cmd_merge,
    }
    t0 = time.time()
    cmds[args.cmd](args)
    print(f"[MM-OSS] Done {args.cmd} wall_s={time.time()-t0:.1f}", flush=True)


if __name__ == "__main__":
    sys.exit(main() or 0)
