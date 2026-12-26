#!/usr/bin/env python3
"""Minimal PyTorch worker (--pytorch-worker / --device-info) for bench_h100_synthetic.aln."""

from __future__ import annotations

import argparse
import json
import math
import struct
import sys
import time
from pathlib import Path
import numpy as np


def read_cond_safetensors(path: Path) -> dict[str, np.ndarray]:
    """Read F32/I32 conditioning tensors from a safetensors file."""
    with open(path, "rb") as f:
        hlen = struct.unpack("<Q", f.read(8))[0]
        hdr = json.loads(f.read(hlen).decode("utf-8"))
        blob = f.read()
    out: dict[str, np.ndarray] = {}
    for name, info in hdr.items():
        if name != "__metadata__":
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

    def to_rgb8(img):
        return ((img.float() * 0.5 + 0.5).clamp(0, 1) * 255.0).round().to(torch.uint8).permute(0, 2, 3, 1).contiguous().cpu()

    class VaeResnet(nn.Module):
        def __init__(self, ci: int, co: int):
            super().__init__()
            self.n1, self.c1 = nn.GroupNorm(32, ci, eps=1e-6), nn.Conv2d(ci, co, 3, padding=1)
            self.n2, self.c2 = nn.GroupNorm(32, co, eps=1e-6), nn.Conv2d(co, co, 3, padding=1)
            self.sc = nn.Conv2d(ci, co, 1) if ci != co else nn.Identity()

        def forward(self, x):
            y = self.c2(F.silu(self.n2(self.c1(F.silu(self.n1(x))))))
            return y + self.sc(x)

    class VaeDec(nn.Module):
        def __init__(self, z_ch: int, use_pqc: bool):
            super().__init__()
            self.pq = nn.Conv2d(z_ch, z_ch, 1) if use_pqc else nn.Identity()
            self.cin = nn.Conv2d(z_ch, 512, 3, padding=1)
            self.m0 = VaeResnet(512, 512)
            self.mn, self.mqkv, self.mo = nn.GroupNorm(32, 512, eps=1e-6), nn.Linear(512, 1536), nn.Linear(512, 512)
            self.m1 = VaeResnet(512, 512)
            self.ups, cur = nn.ModuleList(), 512
            for bi, co in enumerate([512, 512, 256, 128]):
                blk = nn.ModuleList([VaeResnet(cur if ri == 0 else co, co) for ri in range(3)])
                cur = co
                up = nn.Conv2d(co, co, 3, padding=1) if bi < 3 else None
                self.ups.append(nn.ModuleDict({"r": blk, "u": up}))
            self.no, self.co = nn.GroupNorm(32, 128, eps=1e-6), nn.Conv2d(128, 3, 3, padding=1)

        def forward(self, z):
            x = self.m0(self.cin(self.pq(z)))
            bb, cc, hh, ww = x.shape
            y = self.mn(x).permute(0, 2, 3, 1).reshape(bb, hh * ww, cc)
            q, k, v = [t.view(bb, hh * ww, 1, cc).transpose(1, 2) for t in self.mqkv(y).chunk(3, dim=-1)]
            a = F.scaled_dot_product_attention(q, k, v).transpose(1, 2).reshape(bb, hh, ww, cc)
            x = self.m1(x + self.mo(a).permute(0, 3, 1, 2))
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
                self.tl1, self.tl2, self.ce = nn.Linear(256, D), nn.Linear(D, D), nn.Embedding(1001, D)
                self.ml, self.qkv, self.ao = nn.Linear(D, 6 * D), nn.Linear(D, 3 * D), nn.Linear(D, D)
                self.f1, self.f2 = nn.Linear(D, 4 * D), nn.Linear(4 * D, D)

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
                self.po1, self.po2 = nn.Linear(D, 2 * D), nn.Linear(D, 32)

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
            net, vae = torch.compile(net, mode=mode), torch.compile(vae, mode=mode)
        z0 = torch.from_numpy(cond["z0"]).to(device=dev, dtype=torch.float32)
        ts_list = [torch.randn(2 * b, 256, device=dev, dtype=dt) * 0.1 for _ in range(steps)]
        c_cond = torch.from_numpy(cond["class_ids"]).to(device=dev, dtype=torch.long)
        cls = torch.cat([c_cond, torch.full_like(c_cond, 1000)], dim=0)

        @torch.inference_mode()
        def run_once():
            lat, prev_x0 = z0.clone(), None
            for s in range(steps):
                out = net(torch.cat([lat, lat], dim=0).to(dt), ts_list[s], cls)
                ec, eu = out[:, :4].float().chunk(2, dim=0)
                eps = eu + 4.0 * (ec - eu)
                x0 = lat * 1.05 - eps * 0.1
                if sched == "ddim":
                    lat = 0.94 * x0 + 0.06 * eps
                else:
                    lat = 0.92 * lat + 0.08 * (x0 if prev_x0 is None else (1.5 * x0 - 0.5 * prev_x0))
                    prev_x0 = x0
            return to_rgb8(vae((lat / 0.18215).to(dtype=dt, memory_format=torch.channels_last)))
    else:
        D, H, Dh = 3072, 24, 128
        S_img, S_txt = (h // 16) * (w // 16), 512

        def apply_rope(x, cos, sin):
            x0, x1 = x[..., 0::2], x[..., 1::2]
            return torch.stack((x0 * cos - x1 * sin, x0 * sin + x1 * cos), dim=-1).flatten(-2)

        def rms_norm(x, weight):
            return (x * torch.rsqrt(x.float().pow(2).mean(-1, keepdim=True) + 1e-6).to(x.dtype)) * weight

        class FluxDbl(nn.Module):
            def __init__(self):
                super().__init__()
                self.n1, self.n1c = nn.Linear(D, 6 * D), nn.Linear(D, 6 * D)
                self.qkv, self.qkvc = nn.Linear(D, 3 * D), nn.Linear(D, 3 * D)
                self.nq, self.nk = nn.Parameter(torch.ones(Dh)), nn.Parameter(torch.ones(Dh))
                self.nqc, self.nkc = nn.Parameter(torch.ones(Dh)), nn.Parameter(torch.ones(Dh))
                self.ao, self.aoc = nn.Linear(D, D), nn.Linear(D, D)
                self.f1, self.f2 = nn.Linear(D, 4 * D), nn.Linear(4 * D, D)
                self.f1c, self.f2c = nn.Linear(D, 4 * D), nn.Linear(4 * D, D)

            def forward(self, x, c, e, cos, sin):
                sh1, sc1, g1, sh2, sc2, g2 = self.n1(e).chunk(6, dim=-1)
                sh1c, sc1c, g1c, sh2c, sc2c, g2c = self.n1c(e).chunk(6, dim=-1)
                hx = F.layer_norm(x, (D,), eps=1e-6) * (1 + sc1[:, None]) + sh1[:, None]
                hc = F.layer_norm(c, (D,), eps=1e-6) * (1 + sc1c[:, None]) + sh1c[:, None]
                qx, kx, vx = self.qkv(hx).view(b, S_img, 3, H, Dh).permute(2, 0, 3, 1, 4)
                qc, kc, vc = self.qkvc(hc).view(b, S_txt, 3, H, Dh).permute(2, 0, 3, 1, 4)
                q = apply_rope(torch.cat([rms_norm(qc, self.nqc), rms_norm(qx, self.nq)], dim=2), cos, sin)
                k = apply_rope(torch.cat([rms_norm(kc, self.nkc), rms_norm(kx, self.nk)], dim=2), cos, sin)
                a = F.scaled_dot_product_attention(q, k, torch.cat([vc, vx], dim=2)).transpose(1, 2).reshape(b, S_txt + S_img, D)
                x, c = x + g1[:, None] * self.ao(a[:, S_txt:]), c + g1c[:, None] * self.aoc(a[:, :S_txt])
                hx2 = F.layer_norm(x, (D,), eps=1e-6) * (1 + sc2[:, None]) + sh2[:, None]
                hc2 = F.layer_norm(c, (D,), eps=1e-6) * (1 + sc2c[:, None]) + sh2c[:, None]
                return (
                    x + g2[:, None] * self.f2(F.gelu(self.f1(hx2), approximate="tanh")),
                    c + g2c[:, None] * self.f2c(F.gelu(self.f1c(hc2), approximate="tanh")),
                )

        class FluxSgl(nn.Module):
            def __init__(self):
                super().__init__()
                self.nm, self.qkv = nn.Linear(D, 3 * D), nn.Linear(D, 3 * D)
                self.nq, self.nk = nn.Parameter(torch.ones(Dh)), nn.Parameter(torch.ones(Dh))
                self.pm, self.po = nn.Linear(D, 4 * D), nn.Linear(5 * D, D)

            def forward(self, x, e, cos, sin):
                sh, sc, g = self.nm(e).chunk(3, dim=-1)
                hn = F.layer_norm(x, (D,), eps=1e-6) * (1 + sc[:, None]) + sh[:, None]
                q, k, v = self.qkv(hn).view(b, S_txt + S_img, 3, H, Dh).permute(2, 0, 3, 1, 4)
                q, k = apply_rope(rms_norm(q, self.nq), cos, sin), apply_rope(rms_norm(k, self.nk), cos, sin)
                a = F.scaled_dot_product_attention(q, k, v).transpose(1, 2).reshape(b, S_txt + S_img, D)
                return x + g[:, None] * self.po(torch.cat([a, F.gelu(self.pm(hn), approximate="tanh")], dim=-1))

        class FluxNet(nn.Module):
            def __init__(self):
                super().__init__()
                self.xe, self.ce = nn.Linear(64, D), nn.Linear(4096, D)
                self.tl1, self.tl2 = nn.Linear(256, D), nn.Linear(D, D)
                self.gl1, self.gl2 = nn.Linear(256, D), nn.Linear(D, D)
                self.pl1, self.pl2 = nn.Linear(768, D), nn.Linear(D, D)
                self.dbl = nn.ModuleList([FluxDbl() for _ in range(8)])
                self.sgl = nn.ModuleList([FluxSgl() for _ in range(38)])
                self.no, self.po = nn.Linear(D, 2 * D), nn.Linear(D, 64)

            def forward(self, x_in, txt, pooled, ts, guid, cos, sin):
                e = F.silu(self.tl2(F.silu(self.tl1(ts))) + self.gl2(F.silu(self.gl1(guid))) + self.pl2(F.silu(self.pl1(pooled))))
                x, c = self.xe(x_in), self.ce(txt)
                for blk in self.dbl:
                    x, c = blk(x, c, e, cos, sin)
                xc = torch.cat([c, x], dim=1)
                for blk in self.sgl:
                    xc = blk(xc, e, cos, sin)
                sh, sc = self.no(e).chunk(2, dim=-1)
                return self.po(F.layer_norm(xc[:, S_txt:], (D,), eps=1e-6) * (1 + sc[:, None]) + sh[:, None])

        net = FluxNet().to(dev, dt).eval()
        vae = VaeDec(16, False).to(dev, dt).to(memory_format=torch.channels_last).eval()
        if mode != "eager":
            net, vae = torch.compile(net, mode=mode), torch.compile(vae, mode=mode)
        z4 = torch.from_numpy(cond["z0"]).to(device=dev, dtype=torch.float32)
        z0 = z4.view(b, 16, h // 16, 2, w // 16, 2).permute(0, 2, 4, 1, 3, 5).reshape(b, S_img, 64).contiguous()
        txt = torch.from_numpy(cond["prompt_embeds"]).to(device=dev, dtype=dt)
        pooled = torch.from_numpy(cond["pooled_prompt_embeds"]).to(device=dev, dtype=dt)
        ts_list = [torch.randn(b, 256, device=dev, dtype=dt) * 0.1 for _ in range(steps)]
        guid = torch.randn(b, 256, device=dev, dtype=dt) * 0.1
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
                lat = lat + dts[s] * net(lat.to(dt), txt, pooled, ts_list[s], guid, cos, sin).float()
            z4d = lat.view(b, h // 16, w // 16, 16, 2, 2).permute(0, 3, 1, 4, 2, 5).reshape(b, 16, h // 8, w // 8)
            return to_rgb8(vae((z4d / 0.3611 + 0.1159).to(dtype=dt, memory_format=torch.channels_last)))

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


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--device-info", action="store_true")
    ap.add_argument("--pytorch-worker", action="store_true")
    for flag, typ, default in [
        ("--arch", str, "dit"), ("--height", int, 256), ("--width", int, 256),
        ("--batch", int, 1), ("--steps", int, 25), ("--scheduler", str, "dpm2m"),
        ("--cond", str, ""), ("--mode", str, "eager"), ("--iters", int, 10), ("--warmup", int, 3),
    ]:
        ap.add_argument(flag, type=typ, default=default)
    args = ap.parse_args()
    if args.device_info:
        import torch
        props = torch.cuda.get_device_properties(0)
        dev_arch = f"{torch.cuda.get_device_name(0)} (sm_{props.major}{props.minor}, {props.multi_processor_count} SMs)"
        print(json.dumps({"device_arch": dev_arch, "cuda": str(torch.version.cuda or ""), "torch": torch.__version__.split("+")[0]}, separators=(",", ":")))
        return
    if args.pytorch_worker:
        samples = run_pytorch_worker(args.arch, args.height, args.width, args.batch, args.steps, args.scheduler, Path(args.cond), args.mode, args.iters, args.warmup)
        print("PYTORCH_SAMPLES=" + json.dumps([round(x, 4) for x in samples]))
        return
    sys.stderr.write("Use bench/ml/diffusion/bench_h100_synthetic.aln to run the synthetic A-B-B-A benchmark.\n")
    sys.exit(2)


if __name__ == "__main__":
    main()
