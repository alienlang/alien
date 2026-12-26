#!/usr/bin/env python3
"""H100 Multimodal OSS Benchmark: PyTorch eager and torch.compile reference harness.

Measures three multimodal foundation models on NVIDIA H100 (or A100):
  1. Whisper Large-v3 (1.55B, FP16): encoder + 68-token decode, B=1/4/8
  2. Flux.1-schnell DiT (12B, BF16): 4-step denoise + VAE decode, 512/1024
  3. Qwen3-VL-8B ViT (27 layers + 3 DeepStack mergers, BF16): 224/448/768x512/1024

Usage:
  python3 bench/ml/multimodal/bench_h100_multimodal_pt.py gen-inputs --out-dir DIR
  python3 bench/ml/multimodal/bench_h100_multimodal_pt.py whisper-pt --ckpt-dir DIR --dtype fp16 --fixtures DIR [--iters 3]
  python3 bench/ml/multimodal/bench_h100_multimodal_pt.py flux-pt --ckpt-dir DIR --cond FILE [--iters 3]
  python3 bench/ml/multimodal/bench_h100_multimodal_pt.py qwen-pt --ckpt-dir DIR --fixtures DIR [--iters 10]
  python3 bench/ml/multimodal/bench_h100_multimodal_pt.py merge --whisper-json W --flux-json F --qwen-json Q
      --alien-json A --out-json results_h100_multimodal_oss.json

TF32 is disabled for all matmul and convolutions.
"""
import argparse
import json
import math
import os
import statistics
import struct
import sys
import tempfile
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


def _ensure_import_paths():
    """Put this script's directory first (for bench_h100_whisper_pt) and its parent second (for bench/ml helpers)."""
    here = os.path.dirname(os.path.abspath(__file__))
    parent = os.path.dirname(here)
    for p in (parent, here):
        if p and p not in sys.path:
            sys.path.insert(0, p)


def _save_st(path, tensors):
    """Write a minimal safetensors file from a dict of CPU tensors."""
    import torch
    dt_map = {torch.float32: "F32", torch.float16: "F16", torch.bfloat16: "BF16"}
    hdr, blobs, off = {}, [], 0
    for k, t in tensors.items():
        t = t.detach().cpu().contiguous()
        raw = t.view(torch.uint8).numpy().tobytes()
        hdr[k] = {"dtype": dt_map[t.dtype], "shape": list(t.shape), "data_offsets": [off, off + len(raw)]}
        blobs.append(raw)
        off += len(raw)
    hb = json.dumps(hdr).encode("utf-8")
    with open(path, "wb") as f:
        f.write(struct.pack("<Q", len(hb)))
        f.write(hb)
        for b in blobs:
            f.write(b)


def _rgb_to_qwen_patches(rgb_u8, patch_size=16, temporal_patch_size=2, merge_size=2):
    """Pure-NumPy Qwen3-VL patchifier matching bench_qwen3_vl_pt.preprocess_rgb_to_patches."""
    h, w, c = rgb_u8.shape
    x = (rgb_u8.astype(np.float32) / 255.0 - 0.5) / 0.5
    x = np.transpose(x, (2, 0, 1))
    patches = np.stack([x, x], axis=0)
    gh, gw = h // patch_size, w // patch_size
    patches = patches.reshape(
        1, temporal_patch_size, c, gh // merge_size, merge_size, patch_size, gw // merge_size, merge_size, patch_size
    ).transpose(0, 3, 6, 4, 7, 2, 1, 5, 8)
    return np.ascontiguousarray(patches.reshape(gh * gw, c * temporal_patch_size * patch_size * patch_size))


def cmd_gen_inputs(args):
    """Generate shared nonzero Whisper FP16 mel and Qwen3-VL BF16 patch safetensors fixtures."""
    torch = _import_torch()
    os.makedirs(args.out_dir, exist_ok=True)
    for B in (1, 4, 8):
        g = torch.Generator(device="cpu").manual_seed(42 + B)
        mel = (torch.randn(B, 128, 3000, generator=g, dtype=torch.float32) * 0.25).to(dtype=torch.float16)
        _save_st(os.path.join(args.out_dir, f"whisper_mel_b{B}.safetensors"), {"mel": mel})
    for idx, (w, h) in enumerate([(224, 224), (448, 448), (768, 512), (1024, 1024)]):
        rng = np.random.default_rng(42 + idx)
        rgb = rng.integers(0, 256, size=(h, w, 3), dtype=np.uint8)
        patches_np = _rgb_to_qwen_patches(rgb)
        _save_st(os.path.join(args.out_dir, f"qwen_patches_{w}x{h}.safetensors"),
                 {"patches": torch.from_numpy(patches_np).to(dtype=torch.bfloat16)})
    print(f"[GEN-INPUTS] Wrote Whisper mel (B=1,4,8) and Qwen patches (4 res) to {args.out_dir}", flush=True)


# ---- Whisper PyTorch Benchmark ----

def cmd_whisper_pt(args):
    """Benchmark Whisper Large-v3 with PyTorch eager + compile."""
    torch = _import_torch()
    _ensure_import_paths()
    try:
        import bench_h100_whisper_pt as wpt
    except ImportError:
        import bench_whisper_pt as wpt

    from pathlib import Path
    dev = torch.device("cuda:0")
    dt = torch.float16 if getattr(args, "dtype", "bf16") == "fp16" else torch.bfloat16
    ckpt = Path(args.ckpt_dir)
    t0 = time.perf_counter()
    model = wpt.WhisperModel(ckpt, dt, dev, gelu_approx="none")
    torch.cuda.synchronize(dev)
    load_s = time.perf_counter() - t0
    print(f"[WHISPER-PT] Loaded ({getattr(args, 'dtype', 'bf16')}) in {load_s:.2f}s", flush=True)

    batches = [int(x) for x in args.batches.split(",")]
    results = {}
    for mode in ["eager", "compile"]:
        rows = wpt.run_benchmark(model, batches, args.gen_tokens, mode, args.iters, fixtures_dir=getattr(args, "fixtures", ""))
        for r in rows:
            key = f"B{r['batch']}_{mode}"
            results[key] = r
    out = {
        "model": "whisper_large_v3",
        "dtype": getattr(args, "dtype", "bf16"),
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
    _ensure_import_paths()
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
        ds_outs = []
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
            # DeepStack mergers at designated layers (postshuffle_norm=True); keep all 3 outputs observable.
            if i in ds_idxs:
                ki = ds_idxs.index(i)
                xds = F.layer_norm(x.view(-1, hdim), (hdim,),
                                   ds_nw[ki], ds_nb[ki], 1e-6)
                xds = F.gelu(F.linear(xds, ds_f1w[ki], ds_f1b[ki]))
                ds_outs.append(F.linear(xds, ds_f2w[ki], ds_f2b[ki]))
        # Main merger (postshuffle_norm=False).
        x = F.layer_norm(x, (hidden,), mnw, mnb, 1e-6).view(-1, hdim)
        x = F.gelu(F.linear(x, mf1w, mf1b))
        return F.linear(x, mf2w, mf2b), ds_outs[0], ds_outs[1], ds_outs[2]
    return fwd


def cmd_qwen_pt(args):
    """Benchmark Qwen3-VL-8B ViT with torch.compile(reduce-overhead) returning (vis, ds0, ds1, ds2)."""
    torch = _import_torch()
    _ensure_import_paths()
    import bench_qwen3_vl_pt as qpt
    import _bench_common as bc
    import torch.nn.functional as F

    dev = torch.device("cuda:0")
    torch.cuda.reset_peak_memory_stats()
    model = qpt.Qwen3VLRef(args.ckpt_dir)
    rng = __import__("numpy").random.default_rng(42)
    results = {}
    for w, h in [(224, 224), (448, 448), (768, 512), (1024, 1024)]:
        if getattr(args, "fixtures", ""):
            st = bc.st_load(os.path.join(args.fixtures, f"qwen_patches_{w}x{h}.safetensors"), device=dev)
            patches = st["patches"].to(dtype=torch.bfloat16)
            grid_t, grid_h, grid_w = 1, h // 16, w // 16
        else:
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
    """Build the H100 provenance and methodology sections for the scorecard."""
    here = os.path.dirname(os.path.abspath(__file__))
    return {
        "generated_by": "bench/ml/multimodal/bench_h100_multimodal_pt.py merge",
        "date_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "host": "h100-sm90a",
        "script_sha256": {
            "bench/ml/multimodal/bench_h100_multimodal_pt.py": _sha256_file(__file__),
            "bench/ml/multimodal/bench_h100_multimodal_oss_pure_aln.aln": _sha256_file(
                os.path.join(here, "bench_h100_multimodal_oss_pure_aln.aln")),
        },
        "tie_rule": "+/-3% (alien if pt_ms/alien_ms > 1.03, pt if < 1/1.03, else tie)",
        "timing_protocol": {
            "alien_ml": "Hopper sm_90a 2-WG WGMMA FA3 + CUDA Graphs + SET_TF32 0; "
                        "median of 3 trials on identical saved safetensors fixtures",
            "pytorch": "TF32 disabled; Whisper FP16 scored vs faster of eager and "
                       "torch.compile(mode=reduce-overhead); Flux BF16 torch.compile(dynamic=False); "
                       "Qwen3-VL BF16 torch.compile(mode=reduce-overhead) returning (vis, ds0, ds1, ds2)",
        },
    }


def cmd_merge(args):
    """Merge PT + Alien-ML results into final 9-cell H100 scorecard JSON (fail-closed if incomplete)."""
    alien_runs, pt_runs = _merge_runs(args)
    if not alien_runs or not pt_runs:
        raise SystemExit(
            f"[MERGE] ERROR: need both Alien and PyTorch JSON inputs (got alien={len(alien_runs)}, pt={len(pt_runs)})"
        )
    cells = []
    sc = {"alien_wins": 0, "pt_wins": 0, "ties": 0, "total": 0}
    _build_whisper_cells(cells, sc, alien_runs, pt_runs)
    _build_flux_cells(cells, sc, alien_runs, pt_runs)
    _build_qwen_cells(cells, sc, alien_runs, pt_runs)
    expected = [
        ("whisper_large_v3", "B1_tot"), ("whisper_large_v3", "B4_tot"), ("whisper_large_v3", "B8_tot"),
        ("flux1_schnell", "512_e2e"), ("flux1_schnell", "1024_e2e"),
        ("qwen3_vl_8b_vit", "224x224"), ("qwen3_vl_8b_vit", "448x448"),
        ("qwen3_vl_8b_vit", "768x512"), ("qwen3_vl_8b_vit", "1024x1024"),
    ]
    got = {(c["model"], c["config"]) for c in cells}
    missing = [f"{m}:{cfg}" for (m, cfg) in expected if (m, cfg) not in got]
    if missing:
        raise SystemExit(
            f"[MERGE] ERROR: incomplete 9-cell replay; missing {len(missing)} cell(s): {', '.join(missing)}"
        )
    handles = []
    for idx, r in enumerate(alien_runs):
        if "active_handles_end" not in r:
            raise SystemExit(f"[MERGE] ERROR: missing required active_handles_end in alien_runs[{idx}]")
        h = r["active_handles_end"]
        if isinstance(h, bool) or not isinstance(h, int) or h < 0:
            raise SystemExit(f"[MERGE] ERROR: invalid active_handles_end in alien_runs[{idx}]: {h!r}")
        handles.append(h)
    out = {
        "schema_version": 8,
        "suite": "multimodal_oss_h100_pure_aln",
        "provenance": _merge_provenance(pt_runs),
        "hardware": {"gpu": "NVIDIA H100", "compute_cap": "9.0"},
        "software": {"alien_compiler": "HEAD",
                     "torch_version": _pt_version(pt_runs)},
        "models": ["whisper_large_v3 (1.55B, FP16)",
                   "flux1_schnell (12B, BF16)",
                   "qwen3_vl_8b_vit (BF16)"],
        "scorecard": sc, "cells": cells,
        "active_handles_per_alien_run": handles,
    }
    payload = json.dumps(out, indent=2, allow_nan=False) + "\n"
    out_abs = os.path.abspath(args.out_json)
    out_dir = os.path.dirname(out_abs)
    fd, tmp_path = tempfile.mkstemp(prefix=f".{os.path.basename(out_abs)}.", suffix=".tmp", dir=out_dir)
    try:
        with os.fdopen(fd, "w") as f:
            f.write(payload)
        os.replace(tmp_path, out_abs)
    except BaseException:
        try:
            os.unlink(tmp_path)
        except OSError:
            pass
        raise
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
    """Determine winner with +/-3% tie band (alien if pt_ms/alien_ms > 1.03, pt if < 1/1.03)."""
    if alien_ms <= 0 or pt_ms <= 0:
        return "skip"
    spd = pt_ms / alien_ms
    if spd > (1.0 + threshold):
        return "alien"
    if spd < 1.0 / (1.0 + threshold):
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


def _require_pos_finite(vals, label):
    """Validate a non-empty list of finite, strictly positive numeric samples; fail closed otherwise."""
    if not isinstance(vals, list) or not vals:
        raise SystemExit(f"[MERGE] ERROR: missing required samples for {label}")
    out = []
    for idx, v in enumerate(vals):
        if isinstance(v, bool) or not isinstance(v, (int, float)) or not math.isfinite(v) or v <= 0:
            raise SystemExit(f"[MERGE] ERROR: non-positive or non-finite sample for {label}[{idx}]: {v!r}")
        out.append(float(v))
    return out


def _add_cell(cells, sc, model, config, alien_ms, pt_ms,
              alien_reps, pt_reps, pt_mode="", extra=None):
    """Append one cell to the list and update the scorecard (fail-closed on invalid numbers or ratio overflow)."""
    if (isinstance(alien_ms, bool) or isinstance(pt_ms, bool)
            or not isinstance(alien_ms, (int, float)) or not isinstance(pt_ms, (int, float))
            or not math.isfinite(alien_ms) or not math.isfinite(pt_ms)
            or alien_ms <= 0 or pt_ms <= 0):
        raise SystemExit(f"[MERGE] ERROR: invalid median for {model}:{config}: alien={alien_ms!r} pt={pt_ms!r}")
    spd_raw = pt_ms / alien_ms
    if not math.isfinite(spd_raw) or spd_raw <= 0:
        raise SystemExit(f"[MERGE] ERROR: non-finite speedup for {model}:{config}: pt={pt_ms!r}/alien={alien_ms!r}")
    spd = round(spd_raw, 4)
    w = _winner(alien_ms, pt_ms)
    cell = {
        "model": model, "config": config,
        "alien_ms": round(alien_ms, 4),
        "pt_ms": round(pt_ms, 4),
        "pt_mode": pt_mode,
        "speedup": spd,
        "winner": w,
    }
    if extra:
        cell.update(extra)
    if alien_reps:
        cell["alien_reps_ms"] = [round(v, 4) for v in alien_reps]
    if pt_reps:
        cell["pt_reps_ms"] = [round(v, 4) for v in pt_reps]
    cells.append(cell)
    sc["total"] += 1
    if w == "alien":
        sc["alien_wins"] += 1
    elif w == "pt":
        sc["pt_wins"] += 1
    elif w == "tie":
        sc["ties"] += 1


def _build_whisper_cells(cells, sc, alien_runs, pt_runs):
    """Build Whisper cells requiring both PyTorch eager and compile baselines, scored against the faster mode."""
    for bkey in ["B1", "B4", "B8"]:
        a_reps = []
        for r in alien_runs:
            wh = r.get("whisper", {})
            if bkey in wh:
                rec = wh[bkey]
                if "reps_ms" in rec:
                    _require_pos_finite(rec["reps_ms"], f"whisper_large_v3:{bkey}_alien_reps")
                a_reps.append(rec.get("tot_ms"))
        pe_reps, pc_reps = [], []
        for r in pt_runs:
            pr = r.get("results", {})
            ke, kc = bkey + "_eager", bkey + "_compile"
            if ke in pr:
                rec = pr[ke]
                vals = rec["tot_reps_ms"] if "tot_reps_ms" in rec else [rec.get("tot_ms")]
                pe_reps.extend(_require_pos_finite(vals, f"whisper_large_v3:{bkey}_eager"))
            if kc in pr:
                rec = pr[kc]
                vals = rec["tot_reps_ms"] if "tot_reps_ms" in rec else [rec.get("tot_ms")]
                pc_reps.extend(_require_pos_finite(vals, f"whisper_large_v3:{bkey}_compile"))
        a_reps = _require_pos_finite(a_reps, f"whisper_large_v3:{bkey}_alien")
        pe_reps = _require_pos_finite(pe_reps, f"whisper_large_v3:{bkey}_eager")
        pc_reps = _require_pos_finite(pc_reps, f"whisper_large_v3:{bkey}_compile")
        pe_m = float(statistics.median(pe_reps))
        pc_m = float(statistics.median(pc_reps))
        if pe_m <= pc_m:
            best_m, best_reps, best_mode = pe_m, pe_reps, "eager"
        else:
            best_m, best_reps, best_mode = pc_m, pc_reps, "compile"
        extra = {
            "pt_eager_ms": round(pe_m, 4),
            "pt_eager_reps_ms": [round(v, 4) for v in pe_reps],
            "pt_compile_ms": round(pc_m, 4),
            "pt_compile_reps_ms": [round(v, 4) for v in pc_reps],
        }
        _add_cell(cells, sc, "whisper_large_v3", bkey + "_tot",
                  float(statistics.median(a_reps)), best_m, a_reps, best_reps,
                  pt_mode=best_mode, extra=extra)


def _build_flux_cells(cells, sc, alien_runs, pt_runs):
    """Build Flux cells requiring the torch.compile(dynamic=False) baseline (validating optional eager records)."""
    for skey in ["512", "1024"]:
        a_reps = []
        for r in alien_runs:
            fx = r.get("flux", {})
            if skey in fx:
                rec = fx[skey]
                if "reps_ms" in rec:
                    _require_pos_finite(rec["reps_ms"], f"flux1_schnell:{skey}_alien_reps")
                a_reps.append(rec.get("e2e_ms"))
        pc_reps, pe_reps = [], []
        saw_eager = False
        for r in pt_runs:
            pr = r.get("results", {})
            pkc = skey + "_compile"
            if pkc in pr:
                rec = pr[pkc]
                if rec.get("status") != "ok" or "e2e_ms" not in rec:
                    raise SystemExit(f"[MERGE] ERROR: malformed flux1_schnell:{skey}_compile record: {rec!r}")
                _require_pos_finite([rec["e2e_ms"]], f"flux1_schnell:{skey}_compile_e2e")
                vals = rec["reps_ms"] if "reps_ms" in rec else [rec["e2e_ms"]]
                pc_reps.extend(_require_pos_finite(vals, f"flux1_schnell:{skey}_compile"))
            pke = skey + "_eager"
            if pke in pr:
                saw_eager = True
                rec = pr[pke]
                if rec.get("status") != "ok" or "e2e_ms" not in rec:
                    raise SystemExit(f"[MERGE] ERROR: malformed flux1_schnell:{skey}_eager record: {rec!r}")
                _require_pos_finite([rec["e2e_ms"]], f"flux1_schnell:{skey}_eager_e2e")
                vals = rec["reps_ms"] if "reps_ms" in rec else [rec["e2e_ms"]]
                pe_reps.extend(_require_pos_finite(vals, f"flux1_schnell:{skey}_eager"))
        a_reps = _require_pos_finite(a_reps, f"flux1_schnell:{skey}_alien")
        pc_reps = _require_pos_finite(pc_reps, f"flux1_schnell:{skey}_compile")
        pc_med = float(statistics.median(pc_reps))
        extra = {"pt_compile_ms": round(pc_med, 4)}
        if saw_eager:
            pe_reps = _require_pos_finite(pe_reps, f"flux1_schnell:{skey}_eager")
            extra["pt_eager_ms"] = round(float(statistics.median(pe_reps)), 4)
            extra["pt_eager_reps_ms"] = [round(v, 4) for v in pe_reps]
        _add_cell(cells, sc, "flux1_schnell", skey + "_e2e",
                  float(statistics.median(a_reps)), pc_med,
                  a_reps, pc_reps, pt_mode="torch.compile(dynamic=False)", extra=extra)


def _build_qwen_cells(cells, sc, alien_runs, pt_runs):
    """Build Qwen-VL ViT cells requiring positive finite samples for all four resolutions."""
    for res in ["224x224", "448x448", "768x512", "1024x1024"]:
        a_reps = []
        for r in alien_runs:
            vit = r.get("qwen_vl", {}).get("vit", {})
            if res in vit:
                rec = vit[res]
                if "reps_ms" in rec:
                    _require_pos_finite(rec["reps_ms"], f"qwen3_vl_8b_vit:{res}_alien_reps")
                a_reps.append(rec.get("median_ms"))
        p_reps = []
        for r in pt_runs:
            pr = r.get("results", {})
            if res in pr:
                rec = pr[res]
                if "reps_ms" in rec:
                    p_reps.extend(_require_pos_finite(rec["reps_ms"], f"qwen3_vl_8b_vit:{res}_compile"))
                elif "median_ms" in rec:
                    p_reps.extend(_require_pos_finite([rec["median_ms"]], f"qwen3_vl_8b_vit:{res}_compile"))
                else:
                    raise SystemExit(f"[MERGE] ERROR: malformed qwen3_vl_8b_vit:{res}_compile record: {rec!r}")
        a_reps = _require_pos_finite(a_reps, f"qwen3_vl_8b_vit:{res}_alien")
        p_reps = _require_pos_finite(p_reps, f"qwen3_vl_8b_vit:{res}_compile")
        p_med = float(statistics.median(p_reps))
        _add_cell(cells, sc, "qwen3_vl_8b_vit", res,
                  float(statistics.median(a_reps)), p_med, a_reps, p_reps,
                  pt_mode="torch.compile(mode=reduce-overhead)",
                  extra={"pt_compile_ms": round(p_med, 4)})


def main():
    """Parse CLI and dispatch to the requested subcommand."""
    ap = argparse.ArgumentParser(
        description=__doc__,
        formatter_class=argparse.RawDescriptionHelpFormatter,
    )
    sub = ap.add_subparsers(dest="cmd", required=True)

    # Gen shared inputs
    p = sub.add_parser("gen-inputs")
    p.add_argument("--out-dir", required=True)

    # Whisper PT
    p = sub.add_parser("whisper-pt")
    p.add_argument("--ckpt-dir", required=True)
    p.add_argument("--batches", default="1,4,8")
    p.add_argument("--gen-tokens", type=int, default=64)
    p.add_argument("--dtype", default="fp16", choices=["fp16", "bf16"])
    p.add_argument("--fixtures", default="")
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
    p.add_argument("--fixtures", default="")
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
        "gen-inputs": cmd_gen_inputs,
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
