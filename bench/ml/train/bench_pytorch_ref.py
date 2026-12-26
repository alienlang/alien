#!/usr/bin/env python3
"""bench/ml/train/bench_pytorch_ref.py -- Zero-Sandbag PyTorch 2.x + torch.compile Baseline.

Precision- and work-matched PyTorch baseline for AlienTrain-GPU Gate B ABBA benchmarks:
- FP32 master weights + torch.amp.autocast('cuda', dtype=torch.bfloat16) + AdamW(fused=True)
  (plus optional --pure-bf16 companion ablation)
- Fused QKV and Gate+Up projections + exact 7-projection stacked-A LoRA (r=16)
- F.scaled_dot_product_attention(..., is_causal=True, enable_gqa=True) with SDPBackend.FLASH_ATTENTION
- Supports both primary work-matched chunked CE/GRPO (--chunked 1) and standard unchunked CE (--chunked 0)
- Matched per-step non-blocking async D2H metric transfer (.to('cpu', non_blocking=True))
- Warmup admission check (>= 10 steps, last 3 steps CV < 2%)
- Reports synchronized wall time, CUDA event time, host submit time, allocator & NVML VRAM, and cold start.
"""

from __future__ import annotations

import argparse
import json
import math
import os
import subprocess
import sys
import threading
import time
from contextlib import nullcontext

import torch
import torch.nn as nn
import torch.nn.functional as F
from torch.nn.attention import SDPBackend, sdpa_kernel
from torch.utils.checkpoint import checkpoint


PRESETS = {
    "W1_1B_none": dict(
        mode="pretrain", L=16, H=2048, I=8192, nh=32, nkv=8, Dh=64, V=128256,
        tie=True, B=4, T=2048, r=0, ckpt=False, chunk_rows=1024,
        rope_theta=500000.0, rope_llama3=True, rope_factor=32.0,
    ),
    "W1_1B_full": dict(
        mode="pretrain", L=16, H=2048, I=8192, nh=32, nkv=8, Dh=64, V=128256,
        tie=True, B=4, T=2048, r=0, ckpt=True, chunk_rows=1024,
        rope_theta=500000.0, rope_llama3=True, rope_factor=32.0,
    ),
    "W2_3B_full": dict(
        mode="pretrain", L=28, H=3072, I=8192, nh=24, nkv=8, Dh=128, V=128256,
        tie=True, B=2, T=2048, r=0, ckpt=True, chunk_rows=1024,
        rope_theta=500000.0, rope_llama3=True, rope_factor=32.0,
    ),
    "W3_8B_lora": dict(
        mode="lora", L=32, H=4096, I=14336, nh=32, nkv=8, Dh=128, V=128256,
        tie=False, B=4, T=2048, r=16, ckpt=True, chunk_rows=1024,
        rope_theta=500000.0, rope_llama3=True, rope_factor=8.0,
    ),
    "W4_8B_grpo": dict(
        mode="grpo", L=32, H=4096, I=14336, nh=32, nkv=8, Dh=128, V=128256,
        tie=False, B=32, T=512, P=4, G=8, r=16, ckpt=True, chunk_rows=512,
        rope_theta=500000.0, rope_llama3=True, rope_factor=8.0,
    ),
}


def compute_useful_flops(cfg: dict, beta_kl: float = 0.04) -> float:
    L, H, I, nh, nkv, Dh, V = cfg["L"], cfg["H"], cfg["I"], cfg["nh"], cfg["nkv"], cfg["Dh"], cfg["V"]
    B, T = cfg["B"], cfg["T"]
    M = B * T
    q_dim = nh * Dh
    kv_dim = nkv * Dh
    S = B * T * (T + 1) / 2.0
    p_body_lin = L * (H * (q_dim + 2 * kv_dim) + q_dim * H + 3 * H * I)
    p_lm_lin = V * H
    if cfg["mode"] == "pretrain":
        return 6.0 * (p_body_lin + p_lm_lin) * M + 12.0 * L * q_dim * S
    r = cfg["r"]
    p_lora = L * (r * (5 * H + q_dim + I) + r * (q_dim + 2 * kv_dim + 2 * H + 2 * I))
    lora_flops = 4.0 * (p_body_lin + p_lm_lin) * M + 6.0 * p_lora * M + 12.0 * L * q_dim * S
    if cfg["mode"] == "lora":
        return lora_flops
    ref_flops = (2.0 * (p_body_lin + p_lm_lin) * M + 4.0 * L * q_dim * S) if beta_kl > 0.0 else 0.0
    return ref_flops + lora_flops


def build_rope_tables(T: int, Dh: int, theta: float, llama3: bool, factor: float, device: torch.device):
    inv_freq = 1.0 / (theta ** (torch.arange(0, Dh, 2, dtype=torch.float64) / Dh))
    if llama3:
        low_wl = 8192.0 / 1.0
        high_wl = 8192.0 / 4.0
        new_freqs = []
        for f in inv_freq.tolist():
            wl = 2.0 * math.pi / f
            if wl < high_wl:
                new_freqs.append(f)
            elif wl > low_wl:
                new_freqs.append(f / factor)
            else:
                smooth = (8192.0 / wl - 1.0) / (4.0 - 1.0)
                new_freqs.append((1.0 - smooth) * (f / factor) + smooth * f)
        inv_freq = torch.tensor(new_freqs, dtype=torch.float64)
    pos = torch.arange(T, dtype=torch.float64)
    freqs = torch.outer(pos, inv_freq)
    cos = freqs.cos().to(torch.float32).to(device)[None, :, None, :]
    sin = freqs.sin().to(torch.float32).to(device)[None, :, None, :]
    return cos, sin


def apply_rope(x: torch.Tensor, cos: torch.Tensor, sin: torch.Tensor) -> torch.Tensor:
    xf = x.float()
    half = xf.shape[-1] // 2
    x1, x2 = xf[..., :half], xf[..., half:]
    y1 = x1 * cos - x2 * sin
    y2 = x2 * cos + x1 * sin
    return torch.cat((y1, y2), dim=-1).to(x.dtype)


class RMSNorm(nn.Module):
    def __init__(self, dim: int, eps: float = 1e-5):
        super().__init__()
        self.eps = eps
        self.weight = nn.Parameter(torch.ones(dim))

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        xf = x.float()
        inv = torch.rsqrt(xf.pow(2).mean(dim=-1, keepdim=True) + self.eps)
        return (xf * inv * self.weight.float()).to(x.dtype)


class TransformerBlock(nn.Module):
    def __init__(self, H: int, I: int, nh: int, nkv: int, Dh: int, r: int, lora_alpha: float):
        super().__init__()
        self.H, self.I, self.nh, self.nkv, self.Dh = H, I, nh, nkv, Dh
        self.q_dim = nh * Dh
        self.kv_dim = nkv * Dh
        self.r = r
        self.scale = (lora_alpha / float(r)) if r > 0 else 0.0

        self.norm1 = RMSNorm(H)
        self.w_qkv = nn.Linear(H, self.q_dim + 2 * self.kv_dim, bias=False)
        self.w_o = nn.Linear(self.q_dim, H, bias=False)
        self.norm2 = RMSNorm(H)
        self.w_gu = nn.Linear(H, 2 * I, bias=False)
        self.w_down = nn.Linear(I, H, bias=False)

        if r > 0:
            self.a_qkv = nn.Parameter(torch.empty(3 * r, H))
            self.b_q = nn.Parameter(torch.zeros(self.q_dim, r))
            self.b_k = nn.Parameter(torch.zeros(self.kv_dim, r))
            self.b_v = nn.Parameter(torch.zeros(self.kv_dim, r))
            self.a_o = nn.Parameter(torch.empty(r, self.q_dim))
            self.b_o = nn.Parameter(torch.zeros(H, r))
            self.a_gu = nn.Parameter(torch.empty(2 * r, H))
            self.b_g = nn.Parameter(torch.zeros(I, r))
            self.b_u = nn.Parameter(torch.zeros(I, r))
            self.a_down = nn.Parameter(torch.empty(r, I))
            self.b_down = nn.Parameter(torch.zeros(H, r))
            for a in (self.a_qkv, self.a_o, self.a_gu, self.a_down):
                nn.init.kaiming_uniform_(a, a=math.sqrt(5))

    def forward(self, x: torch.Tensor, cos: torch.Tensor, sin: torch.Tensor, lora_active: bool) -> torch.Tensor:
        B, T, _ = x.shape
        xn1 = self.norm1(x)
        qkv = self.w_qkv(xn1)
        q, k, v = qkv.split((self.q_dim, self.kv_dim, self.kv_dim), dim=-1)
        if lora_active and self.r > 0:
            u_qkv = F.linear(xn1, self.a_qkv)
            uq, uk, uv = u_qkv.split((self.r, self.r, self.r), dim=-1)
            q = q + self.scale * F.linear(uq, self.b_q)
            k = k + self.scale * F.linear(uk, self.b_k)
            v = v + self.scale * F.linear(uv, self.b_v)
        q = apply_rope(q.view(B, T, self.nh, self.Dh), cos, sin).transpose(1, 2)
        k = apply_rope(k.view(B, T, self.nkv, self.Dh), cos, sin).transpose(1, 2)
        v = v.view(B, T, self.nkv, self.Dh).transpose(1, 2)
        with sdpa_kernel(SDPBackend.FLASH_ATTENTION):
            o = F.scaled_dot_product_attention(q, k, v, is_causal=True, enable_gqa=(self.nh != self.nkv))
        o = o.transpose(1, 2).contiguous().view(B, T, self.q_dim)
        ap = self.w_o(o)
        if lora_active and self.r > 0:
            ap = ap + self.scale * F.linear(F.linear(o, self.a_o), self.b_o)
        x_mid = x + ap

        xn2 = self.norm2(x_mid)
        gu = self.w_gu(xn2)
        g, u = gu.chunk(2, dim=-1)
        if lora_active and self.r > 0:
            u_gu = F.linear(xn2, self.a_gu)
            ug, uu = u_gu.split((self.r, self.r), dim=-1)
            g = g + self.scale * F.linear(ug, self.b_g)
            u = u + self.scale * F.linear(uu, self.b_u)
        act = (F.silu(g.float()) * u.float()).to(x.dtype)
        mp = self.w_down(act)
        if lora_active and self.r > 0:
            mp = mp + self.scale * F.linear(F.linear(act, self.a_down), self.b_down)
        return x_mid + mp


class LlamaModel(nn.Module):
    def __init__(self, cfg: dict, lora_alpha: float = 32.0):
        super().__init__()
        self.cfg = cfg
        self.emb = nn.Embedding(cfg["V"], cfg["H"])
        self.layers = nn.ModuleList([
            TransformerBlock(cfg["H"], cfg["I"], cfg["nh"], cfg["nkv"], cfg["Dh"], cfg["r"], lora_alpha)
            for _ in range(cfg["L"])
        ])
        self.norm_f = RMSNorm(cfg["H"])
        self.lm_head = nn.Linear(cfg["H"], cfg["V"], bias=False)
        if cfg["tie"]:
            self.lm_head.weight = self.emb.weight

    def forward_body(self, input_ids: torch.Tensor, cos: torch.Tensor, sin: torch.Tensor, lora_active: bool, use_ckpt: bool) -> torch.Tensor:
        # Match AlienTrain BF16 residual stream even when master weights are FP32 under autocast
        x = self.emb(input_ids).to(torch.bfloat16)
        for layer in self.layers:
            if use_ckpt and torch.is_grad_enabled():
                x = checkpoint(layer, x, cos, sin, lora_active, use_reentrant=False)
            else:
                x = layer(x, cos, sin, lora_active)
        return self.norm_f(x)


def chunked_ce_loss(h: torch.Tensor, lm_w: torch.Tensor, targets: torch.Tensor, chunk_rows: int) -> torch.Tensor:
    h_flat = h.reshape(-1, h.shape[-1])
    t_flat = targets.reshape(-1)
    n_valid = (t_flat != -100).sum().clamp(min=1)
    total = h_flat.new_zeros((), dtype=torch.float32)
    M = h_flat.shape[0]
    for off in range(0, M, chunk_rows):
        hc = h_flat[off:off + chunk_rows]
        tc = t_flat[off:off + chunk_rows]
        logits = F.linear(hc, lm_w)
        total = total + F.cross_entropy(logits.float(), tc, ignore_index=-100, reduction="sum")
    return total / n_valid


def chunked_grpo_logp_only(h: torch.Tensor, lm_w: torch.Tensor, targets: torch.Tensor, chunk_rows: int) -> torch.Tensor:
    h_flat = h.reshape(-1, h.shape[-1])
    t_flat = targets.reshape(-1)
    M = h_flat.shape[0]
    out = torch.zeros(M, device=h.device, dtype=torch.float32)
    for off in range(0, M, chunk_rows):
        hc = h_flat[off:off + chunk_rows]
        tc = t_flat[off:off + chunk_rows]
        logits = F.linear(hc, lm_w).float()
        safe_t = tc.clamp(min=0)
        lp = F.log_softmax(logits, dim=-1).gather(-1, safe_t.unsqueeze(-1)).squeeze(-1)
        out[off:off + chunk_rows] = torch.where(tc != -100, lp, torch.zeros_like(lp))
    return out


def chunked_grpo_loss(
    h: torch.Tensor, lm_w: torch.Tensor, targets: torch.Tensor,
    lp_old: torch.Tensor, lp_ref: torch.Tensor, adv: torch.Tensor,
    chunk_rows: int, clip_eps: float = 0.2, beta_kl: float = 0.04,
) -> torch.Tensor:
    h_flat = h.reshape(-1, h.shape[-1])
    t_flat = targets.reshape(-1)
    n_valid = (t_flat != -100).sum().clamp(min=1)
    total = h_flat.new_zeros((), dtype=torch.float32)
    M = h_flat.shape[0]
    for off in range(0, M, chunk_rows):
        hc = h_flat[off:off + chunk_rows]
        tc = t_flat[off:off + chunk_rows]
        lpo = lp_old[off:off + chunk_rows]
        lpr = lp_ref[off:off + chunk_rows]
        ac = adv[off:off + chunk_rows]
        logits = F.linear(hc, lm_w).float()
        safe_t = tc.clamp(min=0)
        lpt = F.log_softmax(logits, dim=-1).gather(-1, safe_t.unsqueeze(-1)).squeeze(-1)
        ratio = torch.exp(lpt - lpo)
        r_clip = torch.clamp(ratio, 1.0 - clip_eps, 1.0 + clip_eps)
        l_pg = -torch.minimum(ratio * ac, r_clip * ac)
        diff = lpr - lpt
        kl = torch.expm1(diff) - diff
        l_tok = l_pg + beta_kl * kl
        mask = (tc != -100).float()
        total = total + (l_tok * mask).sum()
    return total / n_valid


class NvmlPeakPoller:
    def __init__(self, pid: int, interval_s: float = 0.05):
        self.pid = pid
        self.interval_s = interval_s
        self.peak_mib = 0.0
        self._stop = threading.Event()
        self._th = threading.Thread(target=self._run, daemon=True)

    def start(self):
        self._th.start()

    def stop(self) -> float:
        self._stop.set()
        self._th.join(timeout=2.0)
        return self.peak_mib

    def _run(self):
        while not self._stop.is_set():
            try:
                out = subprocess.check_output(
                    ["nvidia-smi", "--query-compute-apps=pid,used_gpu_memory", "--format=csv,noheader,nounits"],
                    text=True, stderr=subprocess.DEVNULL, timeout=1.0,
                )
                for line in out.strip().splitlines():
                    parts = [p.strip() for p in line.split(",")]
                    if len(parts) == 2 and int(parts[0]) == self.pid:
                        self.peak_mib = max(self.peak_mib, float(parts[1]))
            except Exception:
                pass
            self._stop.wait(self.interval_s)


def main():
    t_proc_start = time.perf_counter()
    ap = argparse.ArgumentParser()
    ap.add_argument("--workload", required=True, choices=list(PRESETS.keys()))
    ap.add_argument("--compile-mode", default="default", choices=["eager", "default", "reduce-overhead", "max-autotune-no-cudagraphs"])
    ap.add_argument("--chunked", type=int, default=1)
    ap.add_argument("--pure-bf16", type=int, default=0)
    ap.add_argument("--fp8", type=int, default=0, choices=(0, 1), help="1 to enable Hopper torchao Float8LinearConfig(TENSORWISE) on layer linears")
    ap.add_argument("--warmup", type=int, default=10)
    ap.add_argument("--steps", type=int, default=30)
    ap.add_argument("--t0-monotonic", type=float, default=0.0)
    ap.add_argument("--peak-tflops", type=float, default=None, help="Optional BF16 dense peak TFLOPS override")
    args = ap.parse_args()

    cfg = PRESETS[args.workload]
    device = torch.device("cuda:0")
    torch.manual_seed(1337)
    torch.cuda.manual_seed(1337)

    poller = NvmlPeakPoller(os.getpid(), interval_s=0.05)
    poller.start()

    model = LlamaModel(cfg).to(device)
    if cfg["mode"] in ("lora", "grpo"):
        # Freeze base weights in BF16; keep trainable LoRA weights FP32 (unless --pure-bf16)
        for name, p in model.named_parameters():
            if any(k in name for k in (".a_", ".b_")):
                p.requires_grad_(True)
                p.data = p.data.to(torch.bfloat16 if args.pure_bf16 else torch.float32)
            else:
                p.requires_grad_(False)
                p.data = p.data.to(torch.bfloat16)
    else:
        if args.pure_bf16:
            model = model.to(torch.bfloat16)

    fp8_recipe = None
    torchao_ver = None
    if args.fp8:
        import torchao
        from torchao.float8 import Float8LinearConfig, convert_to_float8_training
        from torchao.float8.float8_linear import Float8Linear
        torchao_ver = getattr(torchao, "__version__", "unknown")
        fp8_cfg = Float8LinearConfig.from_recipe_name("tensorwise")
        def _fp8_filter(mod: nn.Module, fqn: str) -> bool:
            return isinstance(mod, nn.Linear) and fqn.startswith("layers.")
        convert_to_float8_training(model, config=fp8_cfg, module_filter_fn=_fp8_filter)
        n_conv = sum(1 for m in model.modules() if isinstance(m, Float8Linear))
        if n_conv != 4 * cfg["L"]:
            raise RuntimeError(f"Expected {4 * cfg['L']} Float8Linear modules, got {n_conv}")
        fp8_recipe = {
            "recipe": "tensorwise",
            "scaling_type": str(fp8_cfg.cast_config_input.scaling_type.name),
            "scaling_granularity": str(fp8_cfg.cast_config_input.scaling_granularity.name),
            "input_dtype": str(fp8_cfg.cast_config_input.target_dtype),
            "weight_dtype": str(fp8_cfg.cast_config_weight.target_dtype),
            "grad_output_dtype": str(fp8_cfg.cast_config_grad_output.target_dtype),
            "fwd_fast_accum": bool(fp8_cfg.gemm_config_output.use_fast_accum),
            "dgrad_fast_accum": bool(fp8_cfg.gemm_config_grad_input.use_fast_accum),
            "wgrad_fast_accum": bool(fp8_cfg.gemm_config_grad_weight.use_fast_accum),
            "converted_linears": n_conv,
        }

    trainable = [p for p in model.parameters() if p.requires_grad]
    decay = [p for p in trainable if p.ndim >= 2]
    nodecay = [p for p in trainable if p.ndim < 2]
    opt = torch.optim.AdamW(
        [{"params": decay, "weight_decay": 0.1}, {"params": nodecay, "weight_decay": 0.0}],
        lr=1e-4, betas=(0.9, 0.95), eps=1e-8, fused=True,
    )

    cos, sin = build_rope_tables(cfg["T"], cfg["Dh"], cfg["rope_theta"], cfg["rope_llama3"], cfg["rope_factor"], device)
    B, T, V = cfg["B"], cfg["T"], cfg["V"]
    M = B * T

    # Pinned host staging buffers matched identically to AlienTrain synthetic inputs (SOL-R2-02)
    h_ids = torch.randint(0, V, (B, T), dtype=torch.long, pin_memory=True)
    h_tgts = torch.randint(0, V, (B, T), dtype=torch.long, pin_memory=True)
    h_lpo = torch.full((M,), -11.7, dtype=torch.float32, pin_memory=True)
    h_adv = torch.tensor([0.5 if (i & 1) == 0 else -0.5 for i in range(M)], dtype=torch.float32, pin_memory=True)
    h_loss_pin = torch.zeros((args.steps,), dtype=torch.float32, pin_memory=True)
    h_gnorm_pin = torch.zeros((args.steps,), dtype=torch.float32, pin_memory=True)

    autocast_ctx = nullcontext() if args.pure_bf16 else torch.amp.autocast("cuda", dtype=torch.bfloat16)

    def fwd_loss_fn(ids, tgts, lpo, adv):
        with autocast_ctx:
            if cfg["mode"] == "grpo":
                with torch.no_grad():
                    h_ref = model.forward_body(ids, cos, sin, False, False)
                    lp_ref = chunked_grpo_logp_only(h_ref, model.lm_head.weight, tgts, cfg["chunk_rows"])
                h_pol = model.forward_body(ids, cos, sin, True, cfg["ckpt"])
                if args.chunked:
                    return chunked_grpo_loss(h_pol, model.lm_head.weight, tgts, lpo, lp_ref, adv, cfg["chunk_rows"])
                logits = F.linear(h_pol.reshape(-1, cfg["H"]), model.lm_head.weight).float()
                safe_t = tgts.reshape(-1).clamp(min=0)
                lpt = F.log_softmax(logits, dim=-1).gather(-1, safe_t.unsqueeze(-1)).squeeze(-1)
                ratio = torch.exp(lpt - lpo)
                r_clip = torch.clamp(ratio, 0.8, 1.2)
                l_pg = -torch.minimum(ratio * adv, r_clip * adv)
                diff = lp_ref - lpt
                kl = torch.expm1(diff) - diff
                mask = (tgts.reshape(-1) != -100).float()
                return ((l_pg + 0.04 * kl) * mask).sum() / mask.sum().clamp(min=1)
            else:
                h_out = model.forward_body(ids, cos, sin, cfg["mode"] == "lora", cfg["ckpt"])
                if args.chunked:
                    return chunked_ce_loss(h_out, model.lm_head.weight, tgts, cfg["chunk_rows"])
                logits = F.linear(h_out.reshape(-1, cfg["H"]), model.lm_head.weight)
                return F.cross_entropy(logits.float(), tgts.reshape(-1), ignore_index=-100)

    compile_scope = "eager"
    if args.compile_mode != "eager":
        if cfg["mode"] in ("lora", "grpo") and cfg["L"] >= 32:
            # Standard TorchTitan/Megatron practice for 32-layer 8B LoRA/GRPO:
            # per-layer compile avoids >300s Dynamo unroll timeout while fusing each TransformerBlock.
            for idx in range(len(model.layers)):
                model.layers[idx].compile(mode=args.compile_mode)
            step_fn = fwd_loss_fn
            compile_scope = "per_layer"
        else:
            step_fn = torch.compile(fwd_loss_fn, mode=args.compile_mode)
            compile_scope = "whole_model"
    else:
        step_fn = fwd_loss_fn

    def run_one_step(slot_idx: int = 0):
        t_sub0 = time.perf_counter()
        ids = h_ids.to(device, non_blocking=True)
        tgts = h_tgts.to(device, non_blocking=True)
        lpo = h_lpo.to(device, non_blocking=True) if cfg["mode"] == "grpo" else None
        adv = h_adv.to(device, non_blocking=True) if cfg["mode"] == "grpo" else None
        opt.zero_grad(set_to_none=True)
        loss = step_fn(ids, tgts, lpo, adv)
        loss.backward()
        gnorm = torch.nn.utils.clip_grad_norm_(trainable, 1.0)
        opt.step()
        h_loss_pin[slot_idx].copy_(loss.detach().float(), non_blocking=True)
        h_gnorm_pin[slot_idx].copy_(gnorm.detach().float(), non_blocking=True)
        return (time.perf_counter() - t_sub0) * 1e6

    # Step 0: Cold start measurement
    run_one_step()
    torch.cuda.synchronize()
    t_cold_s = (time.perf_counter() - (args.t0_monotonic if args.t0_monotonic > 0 else t_proc_start))

    # Resolve required peaks before warmup, outside the cold-start and step timers.
    from gpu_specs import detect_gpu_spec
    gpu_spec = detect_gpu_spec(peak_override=args.peak_tflops)
    if gpu_spec["peak_bf16_tflops"] is None:
        raise RuntimeError("Unknown GPU BF16 peak TFLOPS; pass --peak-tflops explicitly")
    peak_bf16_flops = float(gpu_spec["peak_bf16_tflops"]) * 1e12
    peak_fp8_tflops = gpu_spec.get("peak_fp8_tflops")
    if args.fp8 and peak_fp8_tflops is None:
        raise RuntimeError("Unknown GPU FP8 dense peak TFLOPS for --fp8 1 run")

    # Warmup admission check (>= args.warmup steps, last 3 steps CV < 2%)
    recent = []
    warm_ok = False
    for w in range(1, max(args.warmup + 1, 26)):
        ev0 = torch.cuda.Event(enable_timing=True)
        ev1 = torch.cuda.Event(enable_timing=True)
        ev0.record()
        run_one_step()
        ev1.record()
        torch.cuda.synchronize()
        dt = ev0.elapsed_time(ev1)
        recent.append(dt)
        if w >= args.warmup and len(recent) >= 3:
            last3 = recent[-3:]
            mu = sum(last3) / 3.0
            sd = math.sqrt(sum((x - mu) ** 2 for x in last3) / 3.0)
            if mu > 0 and (sd / mu) < 0.02:
                warm_ok = True
                break

    if not warm_ok:
        print(json.dumps({"error": "warmup failed CV < 2% admission", "workload": args.workload}), file=sys.stderr)
        sys.exit(2)

    torch.cuda.reset_peak_memory_stats()
    torch.cuda.synchronize()

    ev_start = torch.cuda.Event(enable_timing=True)
    ev_end = torch.cuda.Event(enable_timing=True)
    sub_us_list = []
    t0 = time.perf_counter()
    ev_start.record()
    for si in range(args.steps):
        sub_us_list.append(run_one_step(si))
    ev_end.record()
    torch.cuda.synchronize()
    wall_s = time.perf_counter() - t0
    gpu_ms_tot = ev_start.elapsed_time(ev_end)
    all_losses = [float(x) for x in h_loss_pin.tolist()]
    all_gnorms = [float(x) for x in h_gnorm_pin.tolist()]
    nonfinite_cnt = sum(1 for lv, gv in zip(all_losses, all_gnorms) if not (math.isfinite(lv) and math.isfinite(gv)))
    if nonfinite_cnt != 0:
        raise RuntimeError(f"Non-finite PyTorch timed steps: count={nonfinite_cnt}/{args.steps}")
    last_loss = all_losses[-1]
    last_gnorm = all_gnorms[-1]

    nvml_peak_mib = poller.stop()
    alloc_gib = torch.cuda.max_memory_allocated() / (1024 ** 3)
    res_gib = torch.cuda.max_memory_reserved() / (1024 ** 3)
    nvml_peak_gib = (nvml_peak_mib / 1024.0) if nvml_peak_mib > 0.0 else res_gib
    nvml_source = "nvidia_smi" if nvml_peak_mib > 0.0 else "torch_reserved_fallback"
    step_ms = (wall_s * 1000.0) / args.steps
    gpu_step_ms = gpu_ms_tot / args.steps
    tok_per_s = (M * args.steps) / wall_s
    useful_flops = compute_useful_flops(cfg)
    mfu_bf16_equiv_pct = 100.0 * (useful_flops / (step_ms * 1e-3)) / peak_bf16_flops
    if args.fp8:
        mfu_fp8_peak_pct = 100.0 * (useful_flops / (step_ms * 1e-3)) / (float(peak_fp8_tflops) * 1e12)
        mfu_pct = mfu_fp8_peak_pct
        mfu_peak_basis = "fp8_dense"
    else:
        mfu_fp8_peak_pct = None
        mfu_pct = mfu_bf16_equiv_pct
        mfu_peak_basis = "bf16_dense"

    param_dtypes = sorted({str(p.dtype) for p in trainable})
    grad_dtypes = sorted({str(p.grad.dtype) for p in trainable if p.grad is not None})

    out = {
        "engine": "pytorch",
        "workload": args.workload,
        "compile_mode": args.compile_mode,
        "compile_scope": compile_scope,
        "chunked": bool(args.chunked),
        "pure_bf16": bool(args.pure_bf16),
        "fp8": bool(args.fp8),
        "fp8_recipe": fp8_recipe,
        "torchao_version": torchao_ver,
        "grpo_head_logit_dtype": "bf16_output_cast_to_fp32" if (cfg["mode"] == "grpo" and not args.pure_bf16) else "bf16",
        "warmup_admitted": warm_ok,
        "committed_steps": int(args.steps),
        "found_nonfinite": 0,
        "cold_start_s": round(t_cold_s, 4),
        "step_ms": round(step_ms, 4),
        "gpu_step_ms": round(gpu_step_ms, 4),
        "tok_per_s": round(tok_per_s, 1),
        "mfu_pct": round(mfu_pct, 2),
        "mfu_bf16_equiv_pct": round(mfu_bf16_equiv_pct, 2),
        "mfu_fp8_peak_pct": round(mfu_fp8_peak_pct, 2) if mfu_fp8_peak_pct is not None else None,
        "mfu_peak_basis": mfu_peak_basis,
        "host_submit_us": round(sum(sub_us_list) / len(sub_us_list), 2),
        "alloc_gib": round(alloc_gib, 3),
        "reserved_gib": round(res_gib, 3),
        "nvml_peak_gib": round(nvml_peak_gib, 3),
        "nvml_source": nvml_source,
        "loss": round(last_loss, 5),
        "grad_norm": round(last_gnorm, 5),
        "param_dtypes": param_dtypes,
        "grad_dtypes": grad_dtypes,
        "torch_version": torch.__version__,
        "cuda_version": torch.version.cuda,
        "sm_arch": gpu_spec["sm_arch"],
        "peak_bf16_tflops": gpu_spec["peak_bf16_tflops"],
        "peak_fp8_tflops": peak_fp8_tflops,
    }
    print(json.dumps(out))


if __name__ == "__main__":
    main()
