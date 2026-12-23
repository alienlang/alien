#!/usr/bin/env python3
"""Reproducible synthetic matched-topology A-B-B-A benchmark for AlienDiffusion (H100 / A100).

Generates exact-topology BF16 safetensors checkpoints (DiT-XL/2-256 and FLUX.1-lite-8B)
and runs true isolated-subprocess A-B-B-A benchmarks (`A1 -> B1 -> B2 -> A2`, 10 measured
iterations per half-block = 20 per arm) comparing the compiled Pure-Alien `alien-diffusion`
binary against matched PyTorch eager and full-strength `torch.compile` (probing both
`reduce-overhead` and `max-autotune` and selecting the faster compiled mode), logging both
Alien and PyTorch half-block medians and within-sequence block-stratified bootstrap 95%
conditional confidence intervals (`conditional_ci95`).
"""

from __future__ import annotations

import argparse
import json
import math
import os
import random
import re
import statistics
import struct
import subprocess
import sys
import tempfile
import time
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _bench_common import write_compact_json


def write_safetensors_fast(path: Path, specs: list[tuple[str, tuple[int, ...]]]) -> None:
    """Write a BF16 safetensors file by streaming a deterministic 1 MiB finite tile."""
    header = {}
    off = 0
    for name, shape in specs:
        n = 1
        for d in shape:
            n *= d
        nb = n * 2
        header[name] = {"dtype": "BF16", "shape": list(shape), "data_offsets": [off, off + nb]}
        off += nb
    hb = json.dumps(header, separators=(",", ":")).encode("utf-8")
    rng = np.random.default_rng(42)
    f32_tile = rng.standard_normal(512 * 1024).astype(np.float32) * 0.015
    u32_tile = f32_tile.view(np.uint32)
    bf16_tile = ((u32_tile + 0x7FFF + ((u32_tile >> 16) & 1)) >> 16).astype(np.uint16).tobytes()
    tile_len = len(bf16_tile)
    path.parent.mkdir(parents=True, exist_ok=True)
    with open(path, "wb") as f:
        f.write(struct.pack("<Q", len(hb)))
        f.write(hb)
        rem = off
        while rem > 0:
            chunk = min(rem, tile_len)
            f.write(bf16_tile[:chunk])
            rem -= chunk


def write_cond_dit(path: Path, batch: int, class_id: int = 207) -> None:
    z0 = np.random.default_rng(7).standard_normal((batch, 4, 32, 32)).astype(np.float32) * 0.5
    cids = np.array([class_id] * batch, dtype=np.int32)
    z_b, c_b = z0.tobytes(), cids.tobytes()
    header = {
        "z0": {"dtype": "F32", "shape": list(z0.shape), "data_offsets": [0, len(z_b)]},
        "class_ids": {"dtype": "I32", "shape": [batch], "data_offsets": [len(z_b), len(z_b) + len(c_b)]},
    }
    hb = json.dumps(header, separators=(",", ":")).encode("utf-8")
    with open(path, "wb") as f:
        f.write(struct.pack("<Q", len(hb)))
        f.write(hb)
        f.write(z_b)
        f.write(c_b)


def write_cond_flux(path: Path, h: int, w: int) -> None:
    z0 = np.random.default_rng(7).standard_normal((1, 16, h // 8, w // 8)).astype(np.float32) * 0.1
    pe = np.random.default_rng(8).standard_normal((1, 512, 4096)).astype(np.float32) * 0.05
    po = np.random.default_rng(9).standard_normal((1, 768)).astype(np.float32) * 0.05
    header = {}
    off = 0
    blobs = []
    for name, arr in [("z0", z0), ("prompt_embeds", pe), ("pooled_prompt_embeds", po)]:
        b = arr.tobytes()
        header[name] = {"dtype": "F32", "shape": list(arr.shape), "data_offsets": [off, off + len(b)]}
        off += len(b)
        blobs.append(b)
    hb = json.dumps(header, separators=(",", ":")).encode("utf-8")
    with open(path, "wb") as f:
        f.write(struct.pack("<Q", len(hb)))
        f.write(hb)
        for b in blobs:
            f.write(b)


def _vae_specs(z_ch: int, use_pqc: bool) -> list[tuple[str, tuple[int, ...]]]:
    vae: list[tuple[str, tuple[int, ...]]] = []
    if use_pqc:
        vae += [("post_quant_conv.weight", (z_ch, z_ch, 1, 1)), ("post_quant_conv.bias", (z_ch,))]
    vae += [("decoder.conv_in.weight", (512, z_ch, 3, 3)), ("decoder.conv_in.bias", (512,))]

    def add_res(pfx: str, cin: int, cout: int) -> None:
        vae.extend([
            (pfx + ".norm1.weight", (cin,)), (pfx + ".norm1.bias", (cin,)),
            (pfx + ".conv1.weight", (cout, cin, 3, 3)), (pfx + ".conv1.bias", (cout,)),
            (pfx + ".norm2.weight", (cout,)), (pfx + ".norm2.bias", (cout,)),
            (pfx + ".conv2.weight", (cout, cout, 3, 3)), (pfx + ".conv2.bias", (cout,)),
        ])
        if cin != cout:
            vae.extend([
                (pfx + ".conv_shortcut.weight", (cout, cin, 1, 1)),
                (pfx + ".conv_shortcut.bias", (cout,)),
            ])

    for i in range(2):
        add_res(f"decoder.mid_block.resnets.{i}", 512, 512)
    ap = "decoder.mid_block.attentions.0."
    vae += [
        (ap + "group_norm.weight", (512,)), (ap + "group_norm.bias", (512,)),
        (ap + "to_q.weight", (512, 512)), (ap + "to_q.bias", (512,)),
        (ap + "to_k.weight", (512, 512)), (ap + "to_k.bias", (512,)),
        (ap + "to_v.weight", (512, 512)), (ap + "to_v.bias", (512,)),
        (ap + "to_out.0.weight", (512, 512)), (ap + "to_out.0.bias", (512,)),
    ]
    prev = 512
    for u, ch in enumerate([512, 512, 256, 128]):
        for r in range(3):
            add_res(f"decoder.up_blocks.{u}.resnets.{r}", prev if r == 0 else ch, ch)
        prev = ch
        if u < 3:
            vae += [
                (f"decoder.up_blocks.{u}.upsamplers.0.conv.weight", (ch, ch, 3, 3)),
                (f"decoder.up_blocks.{u}.upsamplers.0.conv.bias", (ch,)),
            ]
    vae += [
        ("decoder.conv_norm_out.weight", (128,)), ("decoder.conv_norm_out.bias", (128,)),
        ("decoder.conv_out.weight", (3, 128, 3, 3)), ("decoder.conv_out.bias", (3,)),
    ]
    return vae


def build_synthetic_dit(root: Path) -> None:
    (root / "transformer").mkdir(parents=True, exist_ok=True)
    (root / "vae").mkdir(parents=True, exist_ok=True)
    (root / "scheduler").mkdir(parents=True, exist_ok=True)
    (root / "transformer" / "config.json").write_text(json.dumps({
        "in_channels": 4, "out_channels": 8, "patch_size": 2, "sample_size": 32,
        "num_attention_heads": 16, "attention_head_dim": 72, "num_layers": 28,
        "num_embeds_ada_norm": 1000, "norm_eps": 1e-5,
    }))
    (root / "vae" / "config.json").write_text(json.dumps({
        "in_channels": 3, "out_channels": 3, "latent_channels": 4,
        "block_out_channels": [128, 256, 512, 512], "layers_per_block": 2,
        "norm_num_groups": 32, "use_post_quant_conv": True,
        "scaling_factor": 0.18215, "shift_factor": 0.0,
    }))
    (root / "scheduler" / "scheduler_config.json").write_text(json.dumps({
        "num_train_timesteps": 1000,
    }))
    D = 1152
    xf: list[tuple[str, tuple[int, ...]]] = [
        ("pos_embed.proj.weight", (D, 4, 2, 2)), ("pos_embed.proj.bias", (D,)),
    ]
    for l in range(28):
        p = f"transformer_blocks.{l}."
        xf += [
            (p + "norm1.emb.timestep_embedder.linear_1.weight", (D, 256)),
            (p + "norm1.emb.timestep_embedder.linear_1.bias", (D,)),
            (p + "norm1.emb.timestep_embedder.linear_2.weight", (D, D)),
            (p + "norm1.emb.timestep_embedder.linear_2.bias", (D,)),
            (p + "norm1.emb.class_embedder.embedding_table.weight", (1001, D)),
            (p + "norm1.linear.weight", (6 * D, D)), (p + "norm1.linear.bias", (6 * D,)),
        ]
        for k in ("to_q", "to_k", "to_v", "to_out.0"):
            xf += [(p + f"attn1.{k}.weight", (D, D)), (p + f"attn1.{k}.bias", (D,))]
        xf += [
            (p + "ff.net.0.proj.weight", (4 * D, D)), (p + "ff.net.0.proj.bias", (4 * D,)),
            (p + "ff.net.2.weight", (D, 4 * D)), (p + "ff.net.2.bias", (D,)),
        ]
    xf += [
        ("proj_out_1.weight", (2 * D, D)), ("proj_out_1.bias", (2 * D,)),
        ("proj_out_2.weight", (32, D)), ("proj_out_2.bias", (32,)),
    ]
    write_safetensors_fast(root / "transformer" / "diffusion_pytorch_model.safetensors", xf)
    write_safetensors_fast(root / "vae" / "diffusion_pytorch_model.safetensors", _vae_specs(4, True))


def build_synthetic_flux(root: Path) -> None:
    (root / "transformer").mkdir(parents=True, exist_ok=True)
    (root / "vae").mkdir(parents=True, exist_ok=True)
    (root / "scheduler").mkdir(parents=True, exist_ok=True)
    (root / "transformer" / "config.json").write_text(json.dumps({
        "num_layers": 8, "num_single_layers": 38,
        "num_attention_heads": 24, "attention_head_dim": 128,
        "in_channels": 64, "joint_attention_dim": 4096,
        "pooled_projection_dim": 768, "patch_size": 1,
        "guidance_embeds": True, "axes_dims_rope": [16, 56, 56],
    }))
    (root / "vae" / "config.json").write_text(json.dumps({
        "latent_channels": 16, "layers_per_block": 2, "norm_num_groups": 32,
        "block_out_channels": [128, 256, 512, 512], "use_post_quant_conv": False,
        "scaling_factor": 0.3611, "shift_factor": 0.1159,
    }))
    (root / "scheduler" / "scheduler_config.json").write_text(json.dumps({
        "use_dynamic_shifting": True, "base_image_seq_len": 256,
        "max_image_seq_len": 4096, "num_train_timesteps": 1000,
        "base_shift": 0.5, "max_shift": 1.15, "shift": 1.0,
    }))
    xf: list[tuple[str, tuple[int, ...]]] = []

    def add_lin(pfx: str, o: int, i: int) -> None:
        xf.append((pfx + ".weight", (o, i)))
        xf.append((pfx + ".bias", (o,)))

    add_lin("time_text_embed.timestep_embedder.linear_1", 3072, 256)
    add_lin("time_text_embed.timestep_embedder.linear_2", 3072, 3072)
    add_lin("time_text_embed.guidance_embedder.linear_1", 3072, 256)
    add_lin("time_text_embed.guidance_embedder.linear_2", 3072, 3072)
    add_lin("time_text_embed.text_embedder.linear_1", 3072, 768)
    add_lin("time_text_embed.text_embedder.linear_2", 3072, 3072)
    add_lin("x_embedder", 3072, 64)
    add_lin("context_embedder", 3072, 4096)
    for i in range(8):
        p = f"transformer_blocks.{i}."
        add_lin(p + "norm1.linear", 18432, 3072)
        add_lin(p + "norm1_context.linear", 18432, 3072)
        for qkv in ("to_q", "to_k", "to_v", "add_q_proj", "add_k_proj", "add_v_proj"):
            add_lin(p + "attn." + qkv, 3072, 3072)
        for nm in ("norm_q", "norm_k", "norm_added_q", "norm_added_k"):
            xf.append((p + "attn." + nm + ".weight", (128,)))
        add_lin(p + "attn.to_out.0", 3072, 3072)
        add_lin(p + "attn.to_add_out", 3072, 3072)
        add_lin(p + "ff.net.0.proj", 12288, 3072)
        add_lin(p + "ff.net.2", 3072, 12288)
        add_lin(p + "ff_context.net.0.proj", 12288, 3072)
        add_lin(p + "ff_context.net.2", 3072, 12288)
    for i in range(38):
        p = f"single_transformer_blocks.{i}."
        add_lin(p + "norm.linear", 9216, 3072)
        for qkv in ("to_q", "to_k", "to_v"):
            add_lin(p + "attn." + qkv, 3072, 3072)
        add_lin(p + "proj_mlp", 12288, 3072)
        xf.append((p + "attn.norm_q.weight", (128,)))
        xf.append((p + "attn.norm_k.weight", (128,)))
        add_lin(p + "proj_out", 3072, 15360)
    add_lin("norm_out.linear", 6144, 3072)
    add_lin("proj_out", 64, 3072)
    write_safetensors_fast(root / "transformer" / "diffusion_pytorch_model.safetensors", xf)
    write_safetensors_fast(root / "vae" / "diffusion_pytorch_model.safetensors", _vae_specs(16, False))


def bootstrap_ci95_ratio(
    a1: list[float], a2: list[float], b1: list[float], b2: list[float], n_boot: int = 4000, seed: int = 42
) -> list[float]:
    rng = random.Random(seed)
    n1, n2, m1, m2 = len(a1), len(a2), len(b1), len(b2)
    ratios = []
    for _ in range(n_boot):
        sa = [a1[rng.randrange(n1)] for _ in range(n1)] + [a2[rng.randrange(n2)] for _ in range(n2)]
        sb = [b1[rng.randrange(m1)] for _ in range(m1)] + [b2[rng.randrange(m2)] for _ in range(m2)]
        ratios.append(statistics.median(sb) / statistics.median(sa))
    ratios.sort()
    return [round(ratios[int(0.025 * n_boot)], 4), round(ratios[int(0.975 * n_boot)], 4)]


def read_cond_safetensors(path: Path) -> dict[str, np.ndarray]:
    """Read F32/I32 conditioning tensors from a safetensors file."""
    with open(path, "rb") as f:
        hlen = struct.unpack("<Q", f.read(8))[0]
        hdr = json.loads(f.read(hlen).decode("utf-8"))
        blob = f.read()
    out: dict[str, np.ndarray] = {}
    for name, info in hdr.items():
        if name == "__metadata__":
            continue
        dt = np.float32 if info["dtype"] == "F32" else np.int32
        s0, s1 = info["data_offsets"]
        out[name] = np.frombuffer(blob[s0:s1], dtype=dt).reshape(info["shape"]).copy()
    return out


def validate_samples(samples: list[float], expected_n: int, label: str) -> list[float]:
    if len(samples) != expected_n:
        raise RuntimeError(f"{label}: expected {expected_n} samples, got {len(samples)}")
    for x in samples:
        if not math.isfinite(x) or x <= 0.0:
            raise RuntimeError(f"{label}: non-finite or non-positive sample {x}")
    return samples


def run_alien_block(
    alien_bin: Path, model_dir: Path, cond_path: Path, arch: str,
    h: int, w: int, b: int, steps: int, sched: str, iters: int, warmup: int,
) -> tuple[list[float], int, float]:
    cmd = [
        str(alien_bin), "--model", str(model_dir), "--arch", arch,
        "--height", str(h), "--width", str(w), "--batch", str(b),
        "--steps", str(steps), "--scheduler", sched,
        "--cond", str(cond_path), "--autotune", "--bench", "--bench-include-rgb8",
        "--warmup", str(warmup), "--iters", str(iters),
    ]
    if arch == "dit":
        cmd += ["--class-id", "207", "--cfg", "4.0"]
    else:
        cmd += ["--no-text-encoders", "--txt-len", "512"]
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode != 0:
        raise RuntimeError(f"alien-diffusion failed (rc={r.returncode}):\n{r.stdout}\n{r.stderr}")
    out = r.stdout + "\n" + r.stderr
    m_all = re.search(r"iters_ms=([0-9.,]+)", out)
    samples = [float(x) for x in m_all.group(1).split(",") if x] if m_all else []
    validate_samples(samples, iters, "alien-diffusion")
    m_nodes = re.search(r"graph_nodes=(\d+)", out)
    if not m_nodes:
        raise RuntimeError(f"Could not parse graph_nodes from alien-diffusion output:\n{out}")
    nodes = int(m_nodes.group(1))
    m_vram = re.search(r"peak_gib=([0-9.]+)", out)
    if not m_vram:
        raise RuntimeError(f"Could not parse peak_gib from alien-diffusion output:\n{out}")
    vram = float(m_vram.group(1))
    if not math.isfinite(vram) or vram <= 0.0:
        raise RuntimeError(f"Invalid peak_gib={vram} in alien-diffusion output")
    return samples, nodes, vram


def run_pytorch_worker(
    arch: str, h: int, w: int, b: int, steps: int, sched: str, cond_path: Path, mode: str, iters: int, warmup: int
) -> list[float]:
    import torch
    import torch.nn as nn
    import torch.nn.functional as F

    torch.manual_seed(42)
    torch.backends.cuda.matmul.allow_tf32 = True
    torch.backends.cudnn.allow_tf32 = True
    dev, dt = "cuda", torch.bfloat16
    cond = read_cond_safetensors(cond_path)

    class VaeResnet(nn.Module):
        def __init__(self, ci: int, co: int):
            super().__init__()
            self.n1 = nn.GroupNorm(32, ci, eps=1e-6)
            self.c1 = nn.Conv2d(ci, co, 3, padding=1)
            self.n2 = nn.GroupNorm(32, co, eps=1e-6)
            self.c2 = nn.Conv2d(co, co, 3, padding=1)
            self.sc = nn.Conv2d(ci, co, 1) if ci != co else nn.Identity()

        def forward(self, x):
            y = self.c1(F.silu(self.n1(x)))
            y = self.c2(F.silu(self.n2(y)))
            return y + self.sc(x)

    class VaeDec(nn.Module):
        def __init__(self, z_ch: int, use_pqc: bool):
            super().__init__()
            self.pq = nn.Conv2d(z_ch, z_ch, 1) if use_pqc else nn.Identity()
            self.cin = nn.Conv2d(z_ch, 512, 3, padding=1)
            self.m0 = VaeResnet(512, 512)
            self.mn = nn.GroupNorm(32, 512, eps=1e-6)
            self.mqkv = nn.Linear(512, 1536)
            self.mo = nn.Linear(512, 512)
            self.m1 = VaeResnet(512, 512)
            self.ups = nn.ModuleList()
            cur = 512
            for bi, co in enumerate([512, 512, 256, 128]):
                blk = nn.ModuleList([VaeResnet(cur if ri == 0 else co, co) for ri in range(3)])
                cur = co
                up = nn.Conv2d(co, co, 3, padding=1) if bi < 3 else None
                self.ups.append(nn.ModuleDict({"r": blk, "u": up}))
            self.no = nn.GroupNorm(32, 128, eps=1e-6)
            self.co = nn.Conv2d(128, 3, 3, padding=1)

        def forward(self, z):
            x = self.cin(self.pq(z))
            x = self.m0(x)
            bb, cc, hh, ww = x.shape
            y = self.mn(x).permute(0, 2, 3, 1).reshape(bb, hh * ww, cc)
            q, k, v = self.mqkv(y).chunk(3, dim=-1)
            q = q.view(bb, hh * ww, 1, cc).transpose(1, 2)
            k = k.view(bb, hh * ww, 1, cc).transpose(1, 2)
            v = v.view(bb, hh * ww, 1, cc).transpose(1, 2)
            a = F.scaled_dot_product_attention(q, k, v).transpose(1, 2).reshape(bb, hh, ww, cc)
            x = x + self.mo(a).permute(0, 3, 1, 2)
            x = self.m1(x)
            for u in self.ups:
                for r in u["r"]:
                    x = r(x)
                if u["u"] is not None:
                    x = u["u"](F.interpolate(x, scale_factor=2.0, mode="nearest"))
            return self.co(F.silu(self.no(x)))

    if arch == "dit":
        D, H, Dh = 1152, 16, 72

        class DiTBlk(nn.Module):
            def __init__(self):
                super().__init__()
                self.tl1 = nn.Linear(256, D)
                self.tl2 = nn.Linear(D, D)
                self.ce = nn.Embedding(1001, D)
                self.ml = nn.Linear(D, 6 * D)
                self.qkv = nn.Linear(D, 3 * D)
                self.ao = nn.Linear(D, D)
                self.f1 = nn.Linear(D, 4 * D)
                self.f2 = nn.Linear(4 * D, D)

            def forward(self, x, ts, cls):
                e = F.silu(self.tl2(F.silu(self.tl1(ts))) + self.ce(cls))
                sh1, sc1, g1, sh2, sc2, g2 = self.ml(e).chunk(6, dim=-1)
                h = F.layer_norm(x, (D,), eps=1e-6) * (1 + sc1[:, None]) + sh1[:, None]
                bb, ss, _ = h.shape
                q, k, v = self.qkv(h).view(bb, ss, 3, H, Dh).permute(2, 0, 3, 1, 4)
                a = F.scaled_dot_product_attention(q, k, v).transpose(1, 2).reshape(bb, ss, D)
                x = x + g1[:, None] * self.ao(a)
                h = F.layer_norm(x, (D,), eps=1e-5) * (1 + sc2[:, None]) + sh2[:, None]
                return x + g2[:, None] * self.f2(F.gelu(self.f1(h), approximate="tanh")), e

        class DiTNet(nn.Module):
            def __init__(self):
                super().__init__()
                self.pe = nn.Conv2d(4, D, 2, stride=2)
                self.register_buffer("pos", torch.zeros(1, 256, D, dtype=dt))
                self.blks = nn.ModuleList([DiTBlk() for _ in range(28)])
                self.po1 = nn.Linear(D, 2 * D)
                self.po2 = nn.Linear(D, 32)

            def forward(self, z, ts, cls):
                x = self.pe(z).flatten(2).transpose(1, 2) + self.pos
                emb0 = None
                for i, blk in enumerate(self.blks):
                    x, e = blk(x, ts, cls)
                    if i == 0:
                        emb0 = e
                sh, sc = self.po1(emb0).chunk(2, dim=-1)
                x = F.layer_norm(x, (D,), eps=1e-6) * (1 + sc[:, None]) + sh[:, None]
                y = self.po2(x)
                return y.view(x.shape[0], 16, 16, 2, 2, 8).permute(0, 5, 1, 3, 2, 4).reshape(x.shape[0], 8, 32, 32)

        net = DiTNet().to(dev, dt).eval()
        vae = VaeDec(4, True).to(dev, dt).to(memory_format=torch.channels_last).eval()
        if mode != "eager":
            net = torch.compile(net, mode=mode)
            vae = torch.compile(vae, mode=mode)
        z0 = torch.from_numpy(cond["z0"]).to(device=dev, dtype=torch.float32)
        ts_list = [torch.randn(2 * b, 256, device=dev, dtype=dt) * 0.1 for _ in range(steps)]
        c_cond = torch.from_numpy(cond["class_ids"]).to(device=dev, dtype=torch.long)
        cls = torch.cat([c_cond, torch.full_like(c_cond, 1000)], dim=0)

        @torch.inference_mode()
        def run_once():
            lat = z0.clone()
            prev_x0 = None
            for s in range(steps):
                zin = torch.cat([lat, lat], dim=0).to(dt)
                out = net(zin, ts_list[s], cls)
                ec, eu = out[:, :4].float().chunk(2, dim=0)
                eps = eu + 4.0 * (ec - eu)
                x0 = lat * 1.05 - eps * 0.1
                if sched == "ddim":
                    lat = 0.94 * x0 + 0.06 * eps
                else:
                    lat = 0.92 * lat + 0.08 * (x0 if prev_x0 is None else (1.5 * x0 - 0.5 * prev_x0))
                    prev_x0 = x0
            img = vae((lat / 0.18215).to(dtype=dt, memory_format=torch.channels_last))
            return ((img.float() * 0.5 + 0.5).clamp(0, 1) * 255.0).round().to(torch.uint8).permute(0, 2, 3, 1).contiguous().cpu()
    else:
        D, H, Dh = 3072, 24, 128
        S_img = (h // 16) * (w // 16)
        S_txt = 512

        def apply_rope(x, cos, sin):
            x0, x1 = x[..., 0::2], x[..., 1::2]
            return torch.stack((x0 * cos - x1 * sin, x0 * sin + x1 * cos), dim=-1).flatten(-2)

        def rms_norm(x, w):
            return (x * torch.rsqrt(x.float().pow(2).mean(-1, keepdim=True) + 1e-6).to(x.dtype)) * w

        class FluxDbl(nn.Module):
            def __init__(self):
                super().__init__()
                self.n1 = nn.Linear(D, 6 * D)
                self.n1c = nn.Linear(D, 6 * D)
                self.qkv = nn.Linear(D, 3 * D)
                self.qkvc = nn.Linear(D, 3 * D)
                self.nq = nn.Parameter(torch.ones(Dh))
                self.nk = nn.Parameter(torch.ones(Dh))
                self.nqc = nn.Parameter(torch.ones(Dh))
                self.nkc = nn.Parameter(torch.ones(Dh))
                self.ao = nn.Linear(D, D)
                self.aoc = nn.Linear(D, D)
                self.f1 = nn.Linear(D, 4 * D)
                self.f2 = nn.Linear(4 * D, D)
                self.f1c = nn.Linear(D, 4 * D)
                self.f2c = nn.Linear(4 * D, D)

            def forward(self, x, c, e, cos, sin):
                sh1, sc1, g1, sh2, sc2, g2 = self.n1(e).chunk(6, dim=-1)
                sh1c, sc1c, g1c, sh2c, sc2c, g2c = self.n1c(e).chunk(6, dim=-1)
                hx = F.layer_norm(x, (D,), eps=1e-6) * (1 + sc1[:, None]) + sh1[:, None]
                hc = F.layer_norm(c, (D,), eps=1e-6) * (1 + sc1c[:, None]) + sh1c[:, None]
                qx, kx, vx = self.qkv(hx).view(b, S_img, 3, H, Dh).permute(2, 0, 3, 1, 4)
                qc, kc, vc = self.qkvc(hc).view(b, S_txt, 3, H, Dh).permute(2, 0, 3, 1, 4)
                q = apply_rope(torch.cat([rms_norm(qc, self.nqc), rms_norm(qx, self.nq)], dim=2), cos, sin)
                k = apply_rope(torch.cat([rms_norm(kc, self.nkc), rms_norm(kx, self.nk)], dim=2), cos, sin)
                v = torch.cat([vc, vx], dim=2)
                a = F.scaled_dot_product_attention(q, k, v).transpose(1, 2).reshape(b, S_txt + S_img, D)
                ac, ax = a[:, :S_txt], a[:, S_txt:]
                x = x + g1[:, None] * self.ao(ax)
                c = c + g1c[:, None] * self.aoc(ac)
                hx2 = F.layer_norm(x, (D,), eps=1e-6) * (1 + sc2[:, None]) + sh2[:, None]
                hc2 = F.layer_norm(c, (D,), eps=1e-6) * (1 + sc2c[:, None]) + sh2c[:, None]
                x = x + g2[:, None] * self.f2(F.gelu(self.f1(hx2), approximate="tanh"))
                c = c + g2c[:, None] * self.f2c(F.gelu(self.f1c(hc2), approximate="tanh"))
                return x, c

        class FluxSgl(nn.Module):
            def __init__(self):
                super().__init__()
                self.nm = nn.Linear(D, 3 * D)
                self.qkv = nn.Linear(D, 3 * D)
                self.nq = nn.Parameter(torch.ones(Dh))
                self.nk = nn.Parameter(torch.ones(Dh))
                self.pm = nn.Linear(D, 4 * D)
                self.po = nn.Linear(5 * D, D)

            def forward(self, x, e, cos, sin):
                sh, sc, g = self.nm(e).chunk(3, dim=-1)
                h = F.layer_norm(x, (D,), eps=1e-6) * (1 + sc[:, None]) + sh[:, None]
                q, k, v = self.qkv(h).view(b, S_txt + S_img, 3, H, Dh).permute(2, 0, 3, 1, 4)
                q = apply_rope(rms_norm(q, self.nq), cos, sin)
                k = apply_rope(rms_norm(k, self.nk), cos, sin)
                a = F.scaled_dot_product_attention(q, k, v).transpose(1, 2).reshape(b, S_txt + S_img, D)
                m = F.gelu(self.pm(h), approximate="tanh")
                return x + g[:, None] * self.po(torch.cat([a, m], dim=-1))

        class FluxNet(nn.Module):
            def __init__(self):
                super().__init__()
                self.xe = nn.Linear(64, D)
                self.ce = nn.Linear(4096, D)
                self.tl1 = nn.Linear(256, D)
                self.tl2 = nn.Linear(D, D)
                self.gl1 = nn.Linear(256, D)
                self.gl2 = nn.Linear(D, D)
                self.pl1 = nn.Linear(768, D)
                self.pl2 = nn.Linear(D, D)
                self.dbl = nn.ModuleList([FluxDbl() for _ in range(8)])
                self.sgl = nn.ModuleList([FluxSgl() for _ in range(38)])
                self.no = nn.Linear(D, 2 * D)
                self.po = nn.Linear(D, 64)

            def forward(self, x_in, txt, pooled, ts, guid, cos, sin):
                e = F.silu(
                    self.tl2(F.silu(self.tl1(ts)))
                    + self.gl2(F.silu(self.gl1(guid)))
                    + self.pl2(F.silu(self.pl1(pooled)))
                )
                x = self.xe(x_in)
                c = self.ce(txt)
                for blk in self.dbl:
                    x, c = blk(x, c, e, cos, sin)
                xc = torch.cat([c, x], dim=1)
                for blk in self.sgl:
                    xc = blk(xc, e, cos, sin)
                x = xc[:, S_txt:]
                sh, sc = self.no(e).chunk(2, dim=-1)
                x = F.layer_norm(x, (D,), eps=1e-6) * (1 + sc[:, None]) + sh[:, None]
                return self.po(x)

        net = FluxNet().to(dev, dt).eval()
        vae = VaeDec(16, False).to(dev, dt).to(memory_format=torch.channels_last).eval()
        if mode != "eager":
            net = torch.compile(net, mode=mode)
            vae = torch.compile(vae, mode=mode)
        z4 = torch.from_numpy(cond["z0"]).to(device=dev, dtype=torch.float32)
        z0 = z4.view(b, 16, h // 16, 2, w // 16, 2).permute(0, 2, 4, 1, 3, 5).reshape(b, S_img, 64).contiguous()
        txt = torch.from_numpy(cond["prompt_embeds"]).to(device=dev, dtype=dt)
        pooled = torch.from_numpy(cond["pooled_prompt_embeds"]).to(device=dev, dtype=dt)
        ts_list = [torch.randn(b, 256, device=dev, dtype=dt) * 0.1 for _ in range(steps)]
        guid = torch.randn(b, 256, device=dev, dtype=dt) * 0.1
        # Non-identity deterministic rotary frequencies (same tensor shape & compute as 3-axis FLUX RoPE)
        pos = torch.arange(S_txt + S_img, device=dev, dtype=torch.float32)[:, None]
        inv = 1.0 / (10000.0 ** (torch.arange(0, Dh // 2, device=dev, dtype=torch.float32)[None, :] / (Dh // 2)))
        ang = pos * inv
        cos = torch.cos(ang).to(dt)[None, None, :, :].contiguous()
        sin = torch.sin(ang).to(dt)[None, None, :, :].contiguous()
        dts = [-(1.0 / float(steps)) for _ in range(steps)]

        @torch.inference_mode()
        def run_once():
            lat = z0.clone()
            for s in range(steps):
                v = net(lat.to(dt), txt, pooled, ts_list[s], guid, cos, sin)
                lat = lat + dts[s] * v.float()
            z4d = lat.view(b, h // 16, w // 16, 16, 2, 2).permute(0, 3, 1, 4, 2, 5).reshape(b, 16, h // 8, w // 8)
            img = vae((z4d / 0.3611 + 0.1159).to(dtype=dt, memory_format=torch.channels_last))
            return ((img.float() * 0.5 + 0.5).clamp(0, 1) * 255.0).round().to(torch.uint8).permute(0, 2, 3, 1).contiguous().cpu()

    for _ in range(warmup):
        _ = run_once()
    torch.cuda.synchronize()
    times = []
    for _ in range(iters):
        t0 = time.perf_counter()
        _ = run_once()
        torch.cuda.synchronize()
        times.append((time.perf_counter() - t0) * 1000.0)
    return validate_samples(times, iters, f"pytorch-{mode}")


def run_pytorch_block_subprocess(
    arch: str, h: int, w: int, b: int, steps: int, sched: str, cond_path: Path, mode: str, iters: int, warmup: int,
    cache_dir: Path | None = None,
) -> list[float]:
    cmd = [
        sys.executable, str(Path(__file__).resolve()), "--pytorch-worker",
        "--arch", arch, "--height", str(h), "--width", str(w),
        "--batch", str(b), "--steps", str(steps), "--scheduler", sched,
        "--cond", str(cond_path),
        "--mode", mode, "--iters", str(iters), "--warmup", str(warmup),
    ]
    env = os.environ.copy()
    if cache_dir is not None:
        env["TORCHINDUCTOR_CACHE_DIR"] = str(cache_dir / "inductor")
        env["TRITON_CACHE_DIR"] = str(cache_dir / "triton")
        env["TORCHINDUCTOR_FX_GRAPH_CACHE"] = "1"
    r = subprocess.run(cmd, capture_output=True, text=True, env=env)
    if r.returncode != 0:
        raise RuntimeError(f"PyTorch worker failed (rc={r.returncode}):\n{r.stdout}\n{r.stderr}")
    for ln in reversed(r.stdout.splitlines()):
        if ln.startswith("PYTORCH_SAMPLES="):
            return validate_samples(json.loads(ln.split("=", 1)[1]), iters, f"pytorch-{mode}")
    raise RuntimeError(f"Missing PYTORCH_SAMPLES in worker output:\n{r.stdout}\n{r.stderr}")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--pytorch-worker", action="store_true")
    ap.add_argument("--arch", default="dit")
    ap.add_argument("--height", type=int, default=256)
    ap.add_argument("--width", type=int, default=256)
    ap.add_argument("--batch", type=int, default=1)
    ap.add_argument("--steps", type=int, default=25)
    ap.add_argument("--scheduler", default="dpm2m")
    ap.add_argument("--cond", default="")
    ap.add_argument("--mode", default="eager")
    ap.add_argument("--iters", type=int, default=10)
    ap.add_argument("--warmup", type=int, default=3)
    ap.add_argument("--alien-bin", default="ext/ml/diffusion/build/alien-diffusion")
    ap.add_argument("--out-json", default="bench/ml/diffusion/results_h100.json")
    ap.add_argument("--workloads", default="all", help="Comma-separated workload ids or 'all'")
    args = ap.parse_args()

    if args.pytorch_worker:
        samples = run_pytorch_worker(
            args.arch, args.height, args.width, args.batch, args.steps,
            args.scheduler, Path(args.cond), args.mode, args.iters, args.warmup,
        )
        print("PYTORCH_SAMPLES=" + json.dumps([round(x, 4) for x in samples]))
        return

    import torch

    dev_name = torch.cuda.get_device_name(0)
    props = torch.cuda.get_device_properties(0)
    arch_str = f"{dev_name} (sm_{props.major}{props.minor}, {props.multi_processor_count} SMs)"
    alien_bin = Path(args.alien_bin).resolve()

    all_wl = [
        ("dit_256_b1_dpm25",  "dit",  256,  256, 1, 25, "dpm2m", 10, 3),
        ("dit_256_b4_dpm25",  "dit",  256,  256, 4, 25, "dpm2m", 10, 3),
        ("dit_256_b1_ddim50", "dit",  256,  256, 1, 50, "ddim",  10, 3),
        ("flux_512_b1_8",     "flux", 512,  512, 1,  8, "euler", 10, 2),
        ("flux_1024_b1_8",    "flux", 1024, 1024, 1, 8, "euler", 10, 2),
        ("flux_1024_b1_28",   "flux", 1024, 1024, 1, 28, "euler", 10, 2),
    ]
    sel = set(args.workloads.split(",")) if args.workloads != "all" else {w[0] for w in all_wl}
    workloads = [w for w in all_wl if w[0] in sel]

    results = []
    with tempfile.TemporaryDirectory(prefix="ad_synth_bench_") as tmp:
        tmp_p = Path(tmp)
        dit_dir, flux_dir = tmp_p / "dit", tmp_p / "flux"
        if any(w[1] == "dit" for w in workloads):
            build_synthetic_dit(dit_dir)
        if any(w[1] == "flux" for w in workloads):
            build_synthetic_flux(flux_dir)

        for wid, arch, h, w, b, steps, sched, iters, warmup in workloads:
            mdir = dit_dir if arch == "dit" else flux_dir
            cond_p = tmp_p / f"cond_{wid}.safetensors"
            if arch == "dit":
                write_cond_dit(cond_p, b, 207)
            else:
                write_cond_flux(cond_p, h, w)

            # Probe both torch.compile modes and select the faster compiled baseline
            icache = tmp_p / f"inductor_{wid}"
            ro_probe = run_pytorch_block_subprocess(arch, h, w, b, steps, sched, cond_p, "reduce-overhead", 5, warmup, icache)
            ma_probe = run_pytorch_block_subprocess(arch, h, w, b, steps, sched, cond_p, "max-autotune", 5, warmup, icache)
            ro_med, ma_med = statistics.median(ro_probe), statistics.median(ma_probe)
            best_mode = "max-autotune" if ma_med < ro_med else "reduce-overhead"

            # True A-B-B-A vs Eager
            ea_a1, nodes, vram = run_alien_block(alien_bin, mdir, cond_p, arch, h, w, b, steps, sched, iters, warmup)
            ea_b1 = run_pytorch_block_subprocess(arch, h, w, b, steps, sched, cond_p, "eager", iters, warmup)
            ea_b2 = run_pytorch_block_subprocess(arch, h, w, b, steps, sched, cond_p, "eager", iters, warmup)
            ea_a2, _, _ = run_alien_block(alien_bin, mdir, cond_p, arch, h, w, b, steps, sched, iters, warmup)
            ea_a_m1, ea_a_m2 = statistics.median(ea_a1), statistics.median(ea_a2)
            ea_b_m1, ea_b_m2 = statistics.median(ea_b1), statistics.median(ea_b2)
            eager_alien_med = statistics.median(ea_a1 + ea_a2)
            eager_med = statistics.median(ea_b1 + ea_b2)
            eager_ci = bootstrap_ci95_ratio(ea_a1, ea_a2, ea_b1, ea_b2)

            # True A-B-B-A vs faster torch.compile mode
            c_a1, nodes, vram = run_alien_block(alien_bin, mdir, cond_p, arch, h, w, b, steps, sched, iters, warmup)
            c_b1 = run_pytorch_block_subprocess(arch, h, w, b, steps, sched, cond_p, best_mode, iters, warmup, icache)
            c_b2 = run_pytorch_block_subprocess(arch, h, w, b, steps, sched, cond_p, best_mode, iters, warmup, icache)
            c_a2, _, _ = run_alien_block(alien_bin, mdir, cond_p, arch, h, w, b, steps, sched, iters, warmup)

            a_m1, a_m2 = statistics.median(c_a1), statistics.median(c_a2)
            b_m1, b_m2 = statistics.median(c_b1), statistics.median(c_b2)
            alien_med = statistics.median(c_a1 + c_a2)
            comp_med = statistics.median(c_b1 + c_b2)
            comp_ci = bootstrap_ci95_ratio(c_a1, c_a2, c_b1, c_b2)
            both_blocks = (a_m1 < b_m1) and (a_m2 < b_m2) and (comp_ci[0] > 1.0)
            eager_both = (ea_a_m1 < ea_b_m1) and (ea_a_m2 < ea_b_m2) and (eager_ci[0] > 1.0)

            row = {
                "id": wid, "arch": arch, "resolution": f"{h}x{w}", "batch": b,
                "steps": steps, "scheduler": sched, "iters_per_block": iters,
                "compile_mode_selected": best_mode,
                "compile_probe": {
                    "reduce_overhead_ms": round(ro_med, 2),
                    "max_autotune_ms": round(ma_med, 2),
                },
                "alien_ms": round(alien_med, 2),
                "alien_block_medians_ms": [round(a_m1, 2), round(a_m2, 2)],
                "alien_eager_ms": round(eager_alien_med, 2),
                "alien_eager_block_medians_ms": [round(ea_a_m1, 2), round(ea_a_m2, 2)],
                "alien_graph_nodes": nodes,
                "alien_slab_peak_gib": round(vram, 2),
                "pytorch_eager_ms": round(eager_med, 2),
                "pytorch_eager_block_medians_ms": [round(ea_b_m1, 2), round(ea_b_m2, 2)],
                "pytorch_compile_ms": round(comp_med, 2),
                "pytorch_compile_block_medians_ms": [round(b_m1, 2), round(b_m2, 2)],
                "speedup_vs_eager": round(eager_med / eager_alien_med, 4),
                "speedup_vs_eager_conditional_ci95": eager_ci,
                "speedup_vs_compile": round(comp_med / alien_med, 4),
                "speedup_vs_compile_conditional_ci95": comp_ci,
                "compile_margin_ms": round(round(comp_med, 2) - round(alien_med, 2), 2),
                "observed_faster_eager": eager_both,
                "observed_faster_compile_both_blocks": both_blocks,
                "verdict_compile": "observed_faster_both_blocks" if both_blocks else "unresolved",
            }
            results.append(row)
            print(f"[RESULT] {wid}: alien={row['alien_ms']}ms blocks={row['alien_block_medians_ms']} "
                  f"slab={row['alien_slab_peak_gib']}GiB nodes={nodes} "
                  f"vs compile[{best_mode}]={row['pytorch_compile_ms']}ms blocks={row['pytorch_compile_block_medians_ms']} "
                  f"({row['speedup_vs_compile']}x ci95={comp_ci} verdict={row['verdict_compile']})", flush=True)

    payload = {
        "device_arch": arch_str,
        "cuda": torch.version.cuda,
        "torch": torch.__version__.split("+")[0],
        "protocol": (
            "Synthetic-topology isolated-subprocess true A-B-B-A benchmark (bench/ml/diffusion/bench_h100_synthetic.py, "
            "10 validated finite positive iterations per half-block = 20 per arm) comparing AlienDiffusion (loading "
            "generated exact-topology synthetic BF16 safetensors checkpoints) against an equivalent-topology synthetic "
            "pure-PyTorch nn.Module harness (independently initialized BF16 weights, identical cond.safetensors inputs "
            "z0 / class_ids / prompt_embeds / pooled_prompt_embeds, matched host RGB8 uint8 copy --bench-include-rgb8, "
            "non-identity rotary frequencies, and per-scheduler step structure, probing both reduce-overhead and "
            "max-autotune and selecting the faster compiled mode; distinct from real-checkpoint Gate A/B in results.json). "
            "Both Alien and PyTorch half-block medians for both eager and compile A-B-B-A sequences and within-sequence "
            "block-stratified bootstrap 95% conditional intervals (conditional_ci95) are recorded; alien_slab_peak_gib "
            "reports the CLI's planned weight+working VRAM slab footprint (peak_gib)."
        ),
        "workloads": results,
        "summary": {
            "wins_vs_eager": sum(1 for r in results if r["observed_faster_eager"]),
            "wins_vs_compile_both_blocks": sum(1 for r in results if r["observed_faster_compile_both_blocks"]),
            "total_workloads": len(results),
        },
    }
    out_p = Path(args.out_json)
    out_p.parent.mkdir(parents=True, exist_ok=True)
    write_compact_json(out_p, payload)
    print(f"[OK] Wrote {out_p} ({payload['summary']})")


if __name__ == "__main__":
    main()
