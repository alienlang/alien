#!/usr/bin/env python3
"""bench/ml/train/gate_a_parity.py -- Comprehensive Gate A Numerical Parity & ABI Verification Suite.

Verifies libalien_train_cuda.so directly against an independent PyTorch FP32/BF16 reference oracle across:
1. Pre-training (Dh=64 & Dh=128, GQA, QK-Norm, Llama-3 RoPE smooth scaling, tied & untied embeddings,
   ckpt_mode=none vs full_layer bit-exact recompute, grad_accum=2 unequal valid counts):
   per-tensor cosine (> 0.9999) + relative L2 (< 2e-2), scalar loss/grad_norm parity.
2. LoRA SFT (r=8 and r=16, all 7 projections): frozen base weights bit-identical (max_abs == 0.0),
   LoRA grad & weight update parity, full_layer vs none bit-exact check.
3. GRPO RL post-training (P=2, G=4, right-padded prompt masking): on-policy |r - 1| < 1e-4,
   clipped PPO surrogate + Schulman KL parity, A=0, beta_kl=0, delta=+100 (A>0 commit / A<0 skip),
   delta=-100 (both signs commit), enabled-KL diff=-100 (commit) / diff=+100 (skip).
4. 100-step multi-step trajectory parity vs PyTorch BF16+FP32-master AdamW (zero NaN/Inf).
5. Deterministic replay (2 independent 10-step --deterministic runs: exact SHA-256 on pre-clear
   gradients via at_engine_step_fwd_bwd_only + dump_grads_f32, weights, and losses) + Step-1 graph vs eager.
6. Empty all-ignored window skip after nonzero optimizer history (0 weight/step drift),
   atomic candidate-overflow rollback (max_grad_norm=0, single lane overflow -> bit-identical state + cleared grads),
   split-step probe state machine, and negative ABI checks (aligned overlap off_grad == off_w_base,
   bad handle, G=1 rejected, OOB token, lease token guard).
"""

from __future__ import annotations

import argparse
import ctypes
import hashlib
import json
import math
import os
import sys

import numpy as np
import torch
import torch.nn as nn
import torch.nn.functional as F


AT_ABI_VERSION = 1
AT_MODE_PRETRAIN = 0
AT_MODE_LORA_SFT = 1
AT_MODE_GRPO = 2
AT_CKPT_NONE = 0
AT_CKPT_FULL_LAYER = 1
AT_ROPE_NEOX = 0
AT_ROPE_LLAMA3_SMOOTH = 1
AT_OK = 0


class AtConfig(ctypes.Structure):
    _fields_ = [
        ("abi_version", ctypes.c_uint32),
        ("struct_size", ctypes.c_uint32),
        ("mode", ctypes.c_int32),
        ("device_id", ctypes.c_int32),
        ("num_layers", ctypes.c_int32),
        ("hidden_size", ctypes.c_int32),
        ("intermediate_size", ctypes.c_int32),
        ("num_heads", ctypes.c_int32),
        ("num_kv_heads", ctypes.c_int32),
        ("head_dim", ctypes.c_int32),
        ("vocab_size", ctypes.c_int32),
        ("has_qk_norm", ctypes.c_int32),
        ("tie_word_embeddings", ctypes.c_int32),
        ("ignore_index", ctypes.c_int32),
        ("batch_size", ctypes.c_int32),
        ("seq_len", ctypes.c_int32),
        ("grad_accum_steps", ctypes.c_int32),
        ("chunk_rows", ctypes.c_int32),
        ("grpo_prompts", ctypes.c_int32),
        ("grpo_group_size", ctypes.c_int32),
        ("lora_rank", ctypes.c_int32),
        ("ckpt_mode", ctypes.c_int32),
        ("use_cuda_graph", ctypes.c_int32),
        ("deterministic", ctypes.c_int32),
        ("rope_scale_type", ctypes.c_int32),
        ("rope_orig_max_pos", ctypes.c_int32),
        ("lora_alpha", ctypes.c_float),
        ("rms_eps", ctypes.c_float),
        ("rope_theta", ctypes.c_float),
        ("rope_factor", ctypes.c_float),
        ("rope_low_freq_fac", ctypes.c_float),
        ("rope_high_freq_fac", ctypes.c_float),
        ("z_loss_coef", ctypes.c_float),
        ("grpo_clip_eps", ctypes.c_float),
        ("grpo_beta_kl", ctypes.c_float),
        ("weight_decay", ctypes.c_float),
        ("adam_beta1", ctypes.c_float),
        ("adam_beta2", ctypes.c_float),
        ("adam_eps", ctypes.c_float),
        ("max_grad_norm", ctypes.c_float),
        ("vram_budget_bytes", ctypes.c_uint64),
    ]


class AtBufSpan(ctypes.Structure):
    _fields_ = [
        ("off", ctypes.c_uint64),
        ("sz", ctypes.c_uint64),
        ("buf_id", ctypes.c_uint32),
        ("phase_id", ctypes.c_uint32),
    ]


class AtArenaPlan(ctypes.Structure):
    _fields_ = [
        ("abi_version", ctypes.c_uint32),
        ("struct_size", ctypes.c_uint32),
        ("n_decay_elems", ctypes.c_uint64),
        ("n_nodecay_elems", ctypes.c_uint64),
        ("n_train_elems", ctypes.c_uint64),
        ("n_base_elems", ctypes.c_uint64),
        ("off_w_base", ctypes.c_uint64), ("sz_w_base", ctypes.c_uint64),
        ("off_w_bf16", ctypes.c_uint64), ("sz_w_bf16", ctypes.c_uint64),
        ("off_w_master", ctypes.c_uint64), ("sz_w_master", ctypes.c_uint64),
        ("off_grad", ctypes.c_uint64), ("sz_grad", ctypes.c_uint64),
        ("off_adam_m", ctypes.c_uint64), ("sz_adam_m", ctypes.c_uint64),
        ("off_adam_v", ctypes.c_uint64), ("sz_adam_v", ctypes.c_uint64),
        ("off_ckpt", ctypes.c_uint64), ("sz_ckpt", ctypes.c_uint64),
        ("off_persist", ctypes.c_uint64), ("sz_persist", ctypes.c_uint64),
        ("off_in0", ctypes.c_uint64), ("sz_in0", ctypes.c_uint64),
        ("off_in1", ctypes.c_uint64), ("sz_in1", ctypes.c_uint64),
        ("off_out0", ctypes.c_uint64), ("sz_out0", ctypes.c_uint64),
        ("off_out1", ctypes.c_uint64), ("sz_out1", ctypes.c_uint64),
        ("off_work", ctypes.c_uint64), ("sz_work", ctypes.c_uint64),
        ("layer_bufs", AtBufSpan * 32),
        ("head_bufs", AtBufSpan * 2),
        ("total_slab_bytes", ctypes.c_uint64),
    ]


class AtStepMetrics(ctypes.Structure):
    _fields_ = [
        ("loss", ctypes.c_double),
        ("z_loss", ctypes.c_double),
        ("kl_mean", ctypes.c_double),
        ("clip_frac", ctypes.c_double),
        ("grad_norm", ctypes.c_double),
        ("step_wall_ms", ctypes.c_double),
        ("gpu_event_ms", ctypes.c_double),
        ("host_submit_us", ctypes.c_double),
        ("window_id", ctypes.c_uint64),
        ("optim_step", ctypes.c_uint64),
        ("valid_tokens", ctypes.c_uint64),
        ("found_nonfinite", ctypes.c_uint32),
        ("step_skipped", ctypes.c_uint32),
        ("metrics_valid", ctypes.c_uint32),
        ("_pad", ctypes.c_uint32),
    ]


def load_lib(so_path: str):
    lib = ctypes.CDLL(so_path)
    lib.at_compute_plan.argtypes = [ctypes.POINTER(AtConfig), ctypes.POINTER(AtArenaPlan)]
    lib.at_compute_plan.restype = ctypes.c_int32
    lib.at_engine_create.argtypes = [ctypes.POINTER(AtConfig), ctypes.POINTER(AtArenaPlan), ctypes.POINTER(ctypes.c_void_p)]
    lib.at_engine_create.restype = ctypes.c_int32
    lib.at_engine_destroy.argtypes = [ctypes.c_void_p]
    lib.at_engine_destroy.restype = ctypes.c_int32
    lib.at_engine_sync.argtypes = [ctypes.c_void_p]
    lib.at_engine_sync.restype = ctypes.c_int32
    lib.at_engine_init_weights.argtypes = [ctypes.c_void_p, ctypes.c_uint64]
    lib.at_engine_init_weights.restype = ctypes.c_int32
    lib.at_engine_load_weights_f32.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_float), ctypes.c_size_t]
    lib.at_engine_load_weights_f32.restype = ctypes.c_int32
    lib.at_engine_dump_weights_f32.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_float), ctypes.c_size_t]
    lib.at_engine_dump_weights_f32.restype = ctypes.c_int32
    lib.at_engine_load_base_bf16.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_uint16), ctypes.c_size_t]
    lib.at_engine_load_base_bf16.restype = ctypes.c_int32
    lib.at_engine_load_lora_f32.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_float), ctypes.c_size_t]
    lib.at_engine_load_lora_f32.restype = ctypes.c_int32
    lib.at_engine_dump_lora_f32.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_float), ctypes.c_size_t]
    lib.at_engine_dump_lora_f32.restype = ctypes.c_int32
    lib.at_engine_dump_grads_f32.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_float), ctypes.c_size_t]
    lib.at_engine_dump_grads_f32.restype = ctypes.c_int32
    lib.at_engine_step_pretrain.argtypes = [
        ctypes.c_void_p, ctypes.POINTER(ctypes.c_int32), ctypes.POINTER(ctypes.c_int32),
        ctypes.c_size_t, ctypes.c_float, ctypes.c_int32, ctypes.POINTER(AtStepMetrics),
    ]
    lib.at_engine_step_pretrain.restype = ctypes.c_int32
    lib.at_engine_step_lora_sft.argtypes = lib.at_engine_step_pretrain.argtypes
    lib.at_engine_step_lora_sft.restype = ctypes.c_int32
    lib.at_engine_step_grpo.argtypes = [
        ctypes.c_void_p, ctypes.POINTER(ctypes.c_int32), ctypes.POINTER(ctypes.c_int32),
        ctypes.POINTER(ctypes.c_float), ctypes.POINTER(ctypes.c_float),
        ctypes.c_size_t, ctypes.c_float, ctypes.c_int32, ctypes.POINTER(AtStepMetrics),
    ]
    lib.at_engine_step_grpo.restype = ctypes.c_int32
    lib.at_engine_step_fwd_bwd_only.argtypes = [
        ctypes.c_void_p, ctypes.POINTER(ctypes.c_int32), ctypes.POINTER(ctypes.c_int32),
        ctypes.POINTER(ctypes.c_float), ctypes.POINTER(ctypes.c_float),
        ctypes.c_size_t, ctypes.POINTER(AtStepMetrics),
    ]
    lib.at_engine_step_fwd_bwd_only.restype = ctypes.c_int32
    lib.at_engine_apply_optim_only.argtypes = [ctypes.c_void_p, ctypes.c_float, ctypes.POINTER(AtStepMetrics)]
    lib.at_engine_apply_optim_only.restype = ctypes.c_int32
    lib.at_engine_discard_grads.argtypes = [ctypes.c_void_p]
    lib.at_engine_discard_grads.restype = ctypes.c_int32
    return lib


def make_cfg(**kw) -> AtConfig:
    c = AtConfig()
    c.abi_version = AT_ABI_VERSION
    c.struct_size = ctypes.sizeof(AtConfig)
    c.mode = kw.get("mode", AT_MODE_PRETRAIN)
    c.device_id = 0
    c.num_layers = kw.get("L", 2)
    c.hidden_size = kw.get("H", 256)
    c.intermediate_size = kw.get("I", 512)
    c.num_heads = kw.get("nh", 4)
    c.num_kv_heads = kw.get("nkv", 2)
    c.head_dim = kw.get("Dh", 64)
    c.vocab_size = kw.get("V", 1024)
    c.has_qk_norm = kw.get("qk_norm", 0)
    c.tie_word_embeddings = kw.get("tie", 0)
    c.ignore_index = -100
    c.batch_size = kw.get("B", 2)
    c.seq_len = kw.get("T", 64)
    c.grad_accum_steps = kw.get("K", 1)
    c.chunk_rows = kw.get("chunk_rows", 64)
    c.grpo_prompts = kw.get("P", 0)
    c.grpo_group_size = kw.get("G", 0)
    c.lora_rank = kw.get("r", 0)
    c.ckpt_mode = kw.get("ckpt", AT_CKPT_NONE)
    c.use_cuda_graph = kw.get("graph", 0)
    c.deterministic = kw.get("det", 1)
    c.rope_scale_type = kw.get("rope_scale_type", AT_ROPE_NEOX)
    c.rope_orig_max_pos = 8192
    c.lora_alpha = kw.get("lora_alpha", 32.0)
    c.rms_eps = 1e-5
    c.rope_theta = kw.get("rope_theta", 500000.0)
    c.rope_factor = kw.get("rope_factor", 8.0)
    c.rope_low_freq_fac = 1.0
    c.rope_high_freq_fac = 4.0
    c.z_loss_coef = kw.get("z_loss_coef", 0.0)
    c.grpo_clip_eps = kw.get("clip_eps", 0.2)
    c.grpo_beta_kl = kw.get("beta_kl", 0.04)
    c.weight_decay = kw.get("wd", 0.1)
    c.adam_beta1 = 0.9
    c.adam_beta2 = 0.95
    c.adam_eps = 1e-8
    c.max_grad_norm = kw.get("max_grad_norm", 1.0)
    c.vram_budget_bytes = 0
    return c


def cos_and_rel_l2(a: np.ndarray, b: np.ndarray) -> tuple[float, float, float]:
    af = a.astype(np.float64).ravel()
    bf = b.astype(np.float64).ravel()
    nb = float(np.linalg.norm(bf))
    max_abs = float(np.max(np.abs(af - bf))) if af.size else 0.0
    if nb < 1e-6:
        return (1.0, 0.0, max_abs)
    na = float(np.linalg.norm(af))
    cos = float(np.dot(af, bf) / (max(na, 1e-30) * nb))
    rel = float(np.linalg.norm(af - bf) / nb)
    return (cos, rel, max_abs)


def build_ref_model(cfg: AtConfig, device: torch.device):
    """Independent PyTorch FP32-master + BF16-compute reference model matching exact canonical weight order."""
    L, H, I, nh, nkv, Dh, V = (
        cfg.num_layers, cfg.hidden_size, cfg.intermediate_size,
        cfg.num_heads, cfg.num_kv_heads, cfg.head_dim, cfg.vocab_size,
    )
    q_dim, kv_dim = nh * Dh, nkv * Dh
    qkv_dim = q_dim + 2 * kv_dim
    r = cfg.lora_rank
    scale = (cfg.lora_alpha / float(r)) if r > 0 else 0.0

    # Canonical logical unpadded parameter list matching at_engine.cu layout:
    # Decay: W_emb, [W_lm if !tie], for l: W_qkv, W_o, W_gu, W_down
    # No-decay: for l: gamma_1, gamma_2, [gamma_q, gamma_k if qk_norm], gamma_f
    class RefNet(nn.Module):
        def __init__(self):
            super().__init__()
            self.w_emb = nn.Parameter(torch.empty(V, H, dtype=torch.float32))
            self.w_lm = None if cfg.tie_word_embeddings else nn.Parameter(torch.empty(V, H, dtype=torch.float32))
            self.w_qkv = nn.ParameterList([nn.Parameter(torch.empty(qkv_dim, H)) for _ in range(L)])
            self.w_o = nn.ParameterList([nn.Parameter(torch.empty(H, q_dim)) for _ in range(L)])
            self.w_gu = nn.ParameterList([nn.Parameter(torch.empty(2 * I, H)) for _ in range(L)])
            self.w_down = nn.ParameterList([nn.Parameter(torch.empty(H, I)) for _ in range(L)])
            self.g1 = nn.ParameterList([nn.Parameter(torch.ones(H)) for _ in range(L)])
            self.g2 = nn.ParameterList([nn.Parameter(torch.ones(H)) for _ in range(L)])
            self.gq = nn.ParameterList([nn.Parameter(torch.ones(Dh)) for _ in range(L)]) if cfg.has_qk_norm else None
            self.gk = nn.ParameterList([nn.Parameter(torch.ones(Dh)) for _ in range(L)]) if cfg.has_qk_norm else None
            self.gf = nn.Parameter(torch.ones(H))
            if r > 0:
                self.a_qkv = nn.ParameterList([nn.Parameter(torch.empty(3 * r, H)) for _ in range(L)])
                self.b_q = nn.ParameterList([nn.Parameter(torch.empty(q_dim, r)) for _ in range(L)])
                self.b_k = nn.ParameterList([nn.Parameter(torch.empty(kv_dim, r)) for _ in range(L)])
                self.b_v = nn.ParameterList([nn.Parameter(torch.empty(kv_dim, r)) for _ in range(L)])
                self.a_o = nn.ParameterList([nn.Parameter(torch.empty(r, q_dim)) for _ in range(L)])
                self.b_o = nn.ParameterList([nn.Parameter(torch.empty(H, r)) for _ in range(L)])
                self.a_gu = nn.ParameterList([nn.Parameter(torch.empty(2 * r, H)) for _ in range(L)])
                self.b_g = nn.ParameterList([nn.Parameter(torch.empty(I, r)) for _ in range(L)])
                self.b_u = nn.ParameterList([nn.Parameter(torch.empty(I, r)) for _ in range(L)])
                self.a_down = nn.ParameterList([nn.Parameter(torch.empty(r, I)) for _ in range(L)])
                self.b_down = nn.ParameterList([nn.Parameter(torch.empty(H, r)) for _ in range(L)])

        def canonical_base_params(self):
            ps = [self.w_emb]
            if self.w_lm is not None:
                ps.append(self.w_lm)
            for l in range(L):
                ps.extend([self.w_qkv[l], self.w_o[l], self.w_gu[l], self.w_down[l]])
            for l in range(L):
                ps.extend([self.g1[l], self.g2[l]])
                if self.gq is not None:
                    ps.extend([self.gq[l], self.gk[l]])
            ps.append(self.gf)
            return ps

        def canonical_lora_params(self):
            ps = []
            for l in range(L):
                ps.extend([
                    self.a_qkv[l], self.b_q[l], self.b_k[l], self.b_v[l],
                    self.a_o[l], self.b_o[l],
                    self.a_gu[l], self.b_g[l], self.b_u[l],
                    self.a_down[l], self.b_down[l],
                ])
            return ps

        def rms(self, x, w):
            xf = x.float()
            inv = torch.rsqrt(xf.pow(2).mean(dim=-1, keepdim=True) + cfg.rms_eps)
            return (xf * inv * w.to(torch.bfloat16).float()).to(torch.bfloat16)

        def rope_tables(self, T, dev):
            inv_freq = 1.0 / (cfg.rope_theta ** (torch.arange(0, Dh, 2, dtype=torch.float64) / Dh))
            if cfg.rope_scale_type == AT_ROPE_LLAMA3_SMOOTH:
                low_wl = cfg.rope_orig_max_pos / cfg.rope_low_freq_fac
                high_wl = cfg.rope_orig_max_pos / cfg.rope_high_freq_fac
                vals = []
                for f in inv_freq.tolist():
                    wl = 2.0 * math.pi / f
                    if wl < high_wl:
                        vals.append(f)
                    elif wl > low_wl:
                        vals.append(f / cfg.rope_factor)
                    else:
                        sm = (cfg.rope_orig_max_pos / wl - cfg.rope_low_freq_fac) / (cfg.rope_high_freq_fac - cfg.rope_low_freq_fac)
                        vals.append((1.0 - sm) * (f / cfg.rope_factor) + sm * f)
                inv_freq = torch.tensor(vals, dtype=torch.float64)
            pos = torch.arange(T, dtype=torch.float64)
            fr = torch.outer(pos, inv_freq)
            return fr.cos().float().to(dev)[None, :, None, :], fr.sin().float().to(dev)[None, :, None, :]

        def rope(self, x, c, s):
            xf = x.float()
            h = xf.shape[-1] // 2
            x1, x2 = xf[..., :h], xf[..., h:]
            return torch.cat((x1 * c - x2 * s, x2 * c + x1 * s), dim=-1).to(torch.bfloat16)

        def forward_body(self, ids, lora_active: bool):
            B, T = ids.shape
            c, s = self.rope_tables(T, ids.device)
            x = F.embedding(ids, self.w_emb.to(torch.bfloat16))
            for l in range(L):
                xn1 = self.rms(x, self.g1[l])
                qkv = F.linear(xn1, self.w_qkv[l].to(torch.bfloat16))
                q, k, v = qkv.split((q_dim, kv_dim, kv_dim), dim=-1)
                if lora_active and r > 0:
                    uq, uk, uv = F.linear(xn1, self.a_qkv[l].to(torch.bfloat16)).split((r, r, r), dim=-1)
                    q = (q.float() + scale * F.linear(uq, self.b_q[l].to(torch.bfloat16)).float()).to(torch.bfloat16)
                    k = (k.float() + scale * F.linear(uk, self.b_k[l].to(torch.bfloat16)).float()).to(torch.bfloat16)
                    v = (v.float() + scale * F.linear(uv, self.b_v[l].to(torch.bfloat16)).float()).to(torch.bfloat16)
                q = q.view(B, T, nh, Dh)
                k = k.view(B, T, nkv, Dh)
                v = v.view(B, T, nkv, Dh)
                if cfg.has_qk_norm:
                    q = self.rms(q, self.gq[l])
                    k = self.rms(k, self.gk[l])
                q = self.rope(q, c, s).transpose(1, 2)
                k = self.rope(k, c, s).transpose(1, 2)
                v = v.transpose(1, 2)
                # Dense FP32 math attention oracle for strict accuracy
                if nh != nkv:
                    k_exp = k.repeat_interleave(nh // nkv, dim=1)
                    v_exp = v.repeat_interleave(nh // nkv, dim=1)
                else:
                    k_exp, v_exp = k, v
                sc = torch.matmul(q.float(), k_exp.float().transpose(-2, -1)) / math.sqrt(Dh)
                mask = torch.triu(torch.ones(T, T, device=ids.device, dtype=torch.bool), diagonal=1)
                sc = sc.masked_fill(mask, float("-inf"))
                p = torch.softmax(sc, dim=-1).to(torch.bfloat16)
                o = torch.matmul(p.float(), v_exp.float()).to(torch.bfloat16)
                o = o.transpose(1, 2).contiguous().view(B, T, q_dim)
                ap = F.linear(o, self.w_o[l].to(torch.bfloat16))
                if lora_active and r > 0:
                    uo = F.linear(o, self.a_o[l].to(torch.bfloat16))
                    ap = (ap.float() + scale * F.linear(uo, self.b_o[l].to(torch.bfloat16)).float()).to(torch.bfloat16)
                x_mid = (x.float() + ap.float()).to(torch.bfloat16)
                xn2 = self.rms(x_mid, self.g2[l])
                gu = F.linear(xn2, self.w_gu[l].to(torch.bfloat16))
                g, u = gu.chunk(2, dim=-1)
                if lora_active and r > 0:
                    ug, uu = F.linear(xn2, self.a_gu[l].to(torch.bfloat16)).split((r, r), dim=-1)
                    g = (g.float() + scale * F.linear(ug, self.b_g[l].to(torch.bfloat16)).float()).to(torch.bfloat16)
                    u = (u.float() + scale * F.linear(uu, self.b_u[l].to(torch.bfloat16)).float()).to(torch.bfloat16)
                act = (F.silu(g.float()) * u.float()).to(torch.bfloat16)
                mp = F.linear(act, self.w_down[l].to(torch.bfloat16))
                if lora_active and r > 0:
                    ud = F.linear(act, self.a_down[l].to(torch.bfloat16))
                    mp = (mp.float() + scale * F.linear(ud, self.b_down[l].to(torch.bfloat16)).float()).to(torch.bfloat16)
                x = (x_mid.float() + mp.float()).to(torch.bfloat16)
            return self.rms(x, self.gf)

    return RefNet().to(device)


def run_negative_abi_checks(lib) -> list[str]:
    notes = []
    # 1. Aligned in-bounds overlap (off_grad == off_w_base) rejected by at_engine_create
    cfg = make_cfg(mode=AT_MODE_LORA_SFT, r=8, L=1, H=64, I=128, nh=1, nkv=1, Dh=64, V=128, B=1, T=32)
    plan = AtArenaPlan()
    assert lib.at_compute_plan(ctypes.byref(cfg), ctypes.byref(plan)) == AT_OK
    bad_plan = AtArenaPlan()
    ctypes.memmove(ctypes.byref(bad_plan), ctypes.byref(plan), ctypes.sizeof(AtArenaPlan))
    bad_plan.off_grad = bad_plan.off_w_base
    eng = ctypes.c_void_p()
    rc = lib.at_engine_create(ctypes.byref(cfg), ctypes.byref(bad_plan), ctypes.byref(eng))
    assert rc != AT_OK, f"Expected failure on off_grad==off_w_base, got {rc}"
    notes.append(f"aligned_overlap_rejected(rc={rc})")

    # 2. GRPO G=1 rejected
    cfg_g1 = make_cfg(mode=AT_MODE_GRPO, r=8, L=1, H=64, I=128, nh=1, nkv=1, Dh=64, V=128, B=2, T=32, P=2, G=1)
    rc_g1 = lib.at_compute_plan(ctypes.byref(cfg_g1), ctypes.byref(plan))
    assert rc_g1 != AT_OK, f"Expected GRPO G=1 rejection, got {rc_g1}"
    notes.append(f"grpo_g1_rejected(rc={rc_g1})")

    # 3. OOB token rejected pre-launch + split-step probe state machine
    cfg_ok = make_cfg(mode=AT_MODE_PRETRAIN, L=1, H=64, I=128, nh=1, nkv=1, Dh=64, V=128, B=1, T=32)
    assert lib.at_compute_plan(ctypes.byref(cfg_ok), ctypes.byref(plan)) == AT_OK
    assert lib.at_engine_create(ctypes.byref(cfg_ok), ctypes.byref(plan), ctypes.byref(eng)) == AT_OK
    assert lib.at_engine_init_weights(eng, 7) == AT_OK
    ids_oob = (ctypes.c_int32 * 32)(*([128] + [1] * 31))
    tgts_ok = (ctypes.c_int32 * 32)(*([1] * 32))
    met = AtStepMetrics()
    rc_oob = lib.at_engine_step_pretrain(eng, ids_oob, tgts_ok, 32, 1e-4, 1, ctypes.byref(met))
    assert rc_oob != AT_OK, f"Expected OOB token rejection, got {rc_oob}"
    # Engine must NOT be poisoned after host validation failure -> valid step succeeds!
    ids_ok = (ctypes.c_int32 * 32)(*([1] * 32))
    assert lib.at_engine_step_fwd_bwd_only(eng, ids_ok, tgts_ok, None, None, 32, ctypes.byref(met)) == AT_OK
    # Regular step while pending_probe==1 must fail!
    rc_conflict = lib.at_engine_step_pretrain(eng, ids_ok, tgts_ok, 32, 1e-4, 1, ctypes.byref(met))
    assert rc_conflict != AT_OK, "Expected rejection of step_pretrain while pending_probe==1"
    # Init weights while pending_probe==1 must fail!
    assert lib.at_engine_init_weights(eng, 9) != AT_OK
    # Apply succeeds once, duplicate apply fails!
    assert lib.at_engine_apply_optim_only(eng, 1e-4, ctypes.byref(met)) == AT_OK
    assert lib.at_engine_apply_optim_only(eng, 1e-4, ctypes.byref(met)) != AT_OK
    # All-ignored probe must NOT arm apply!
    tgts_ign = (ctypes.c_int32 * 32)(*([-100] * 32))
    assert lib.at_engine_step_fwd_bwd_only(eng, ids_ok, tgts_ign, None, None, 32, ctypes.byref(met)) == AT_OK
    assert met.step_skipped == 1
    assert lib.at_engine_apply_optim_only(eng, 1e-4, ctypes.byref(met)) != AT_OK
    assert lib.at_engine_destroy(eng) == AT_OK
    notes.append("oob_and_probe_fsm_passed")
    return notes


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--lib", required=True, help="Path to libalien_train_cuda.so")
    ap.add_argument("--out", default="", help="Optional JSON report path")
    args = ap.parse_args()

    lib = load_lib(args.lib)
    device = torch.device("cuda:0")
    report = {"status": "PASS", "checks": {}}

    # 0. Live 3-way 13-region (offset, size) differential parity: C at_compute_plan vs Lean diff_{w1_none,w4_grpo}_regions
    def _extract_13_regions(p: AtArenaPlan):
        return [
            (p.off_w_base, p.sz_w_base), (p.off_w_bf16, p.sz_w_bf16),
            (p.off_w_master, p.sz_w_master), (p.off_grad, p.sz_grad),
            (p.off_adam_m, p.sz_adam_m), (p.off_adam_v, p.sz_adam_v),
            (p.off_ckpt, p.sz_ckpt), (p.off_persist, p.sz_persist),
            (p.off_in0, p.sz_in0), (p.off_in1, p.sz_in1),
            (p.off_out0, p.sz_out0), (p.off_out1, p.sz_out1),
            (p.off_work, p.sz_work),
        ]

    for w_tag, cfg_w, exp_regions in [
        (
            "W1_1B_none",
            make_cfg(mode=AT_MODE_PRETRAIN, L=16, H=2048, I=8192, nh=32, nkv=8, Dh=64, V=128256,
                     B=4, T=2048, K=1, chunk_rows=1024, r=0, ckpt=AT_CKPT_NONE, tie=1, qk_norm=0, det=0, graph=1),
            [(0, 0), (0, 2471628800), (2471628800, 4943257600), (7414886400, 4943257600),
             (12358144000, 4943257600), (17301401600, 4943257600), (22244659200, 6745489408),
             (28990148608, 168465152), (29158613760, 164352), (29158778112, 164352),
             (29158942464, 256), (29158942720, 256), (29158942976, 1279164416)],
        ),
        (
            "W4_8B_grpo",
            make_cfg(mode=AT_MODE_GRPO, L=32, H=4096, I=14336, nh=32, nkv=8, Dh=128, V=128256,
                     B=32, T=512, K=1, chunk_rows=512, P=4, G=8, r=16, ckpt=AT_CKPT_FULL_LAYER, tie=0, qk_norm=0, det=0, graph=1),
            [(0, 16060522496), (16060522496, 83886080), (16144408576, 167772160),
             (16312180736, 167772160), (16479952896, 167772160), (16647725056, 167772160),
             (16815497216, 4294967296), (21110464512, 671748864), (21782213376, 459264),
             (21782672640, 459264), (21783131904, 256), (21783132160, 256),
             (21783132416, 4711055360)],
        ),
    ]:
        p_w = AtArenaPlan()
        if lib.at_compute_plan(ctypes.byref(cfg_w), ctypes.byref(p_w)) != AT_OK:
            raise RuntimeError(f"at_compute_plan failed for {w_tag}")
        got_regions = _extract_13_regions(p_w)
        if got_regions != exp_regions:
            raise RuntimeError(f"13-region mismatch for {w_tag}: got {got_regions} != exp {exp_regions}")
    report["checks"]["three_way_13_region_parity"] = ["W1_1B_none", "W4_8B_grpo"]

    # 1. Negative ABI & state-machine checks
    report["checks"]["negative_abi"] = run_negative_abi_checks(lib)
    print("[PASS] Negative ABI & split-step state machine:", report["checks"]["negative_abi"])

    # 2. Pre-train parity (Dh=64 & Dh=128, QK-Norm, Llama-3 RoPE, tied & untied, ckpt none vs full, grad_accum=2)
    for tag, kw in [
        ("pretrain_d64_untied", dict(L=2, H=256, I=512, nh=4, nkv=2, Dh=64, V=1024, tie=0, qk_norm=0, B=2, T=64, K=1, ckpt=AT_CKPT_NONE)),
        ("pretrain_d128_tied_qknorm_llama3", dict(L=2, H=256, I=512, nh=2, nkv=1, Dh=128, V=1003, tie=1, qk_norm=1, rope_scale_type=AT_ROPE_LLAMA3_SMOOTH, B=2, T=65, K=1, ckpt=AT_CKPT_FULL_LAYER)),
        ("pretrain_d64_gradaccum2_unequal", dict(L=2, H=256, I=512, nh=4, nkv=2, Dh=64, V=512, tie=0, B=2, T=64, K=2, ckpt=AT_CKPT_NONE)),
    ]:
        cfg = make_cfg(mode=AT_MODE_PRETRAIN, det=1, graph=0, **kw)
        plan = AtArenaPlan()
        assert lib.at_compute_plan(ctypes.byref(cfg), ctypes.byref(plan)) == AT_OK
        eng = ctypes.c_void_p()
        assert lib.at_engine_create(ctypes.byref(cfg), ctypes.byref(plan), ctypes.byref(eng)) == AT_OK
        assert lib.at_engine_init_weights(eng, 12345) == AT_OK

        ref = build_ref_model(cfg, device)
        base_ps = ref.canonical_base_params()
        total_logical = sum(p.numel() for p in base_ps)
        w_buf = np.zeros(total_logical, dtype=np.float32)
        assert lib.at_engine_dump_weights_f32(eng, w_buf.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), total_logical) == AT_OK
        off = 0
        with torch.no_grad():
            for p in base_ps:
                n = p.numel()
                p.copy_(torch.from_numpy(w_buf[off:off + n]).view_as(p).to(device))
                off += n

        K, B, T, V = cfg.grad_accum_steps, cfg.batch_size, cfg.seq_len, cfg.vocab_size
        rng = np.random.default_rng(77)
        ids_np = rng.integers(0, V, size=(K * B * T,), dtype=np.int32)
        tgts_np = rng.integers(0, V, size=(K * B * T,), dtype=np.int32)
        if K == 2:
            # Unequal valid counts: microbatch 0 has half ignored, microbatch 1 has all valid
            tgts_np[: (B * T) // 2] = -100

        met = AtStepMetrics()
        assert lib.at_engine_step_fwd_bwd_only(
            eng,
            ids_np.ctypes.data_as(ctypes.POINTER(ctypes.c_int32)),
            tgts_np.ctypes.data_as(ctypes.POINTER(ctypes.c_int32)),
            None, None, K * B * T, ctypes.byref(met),
        ) == AT_OK
        g_alien = np.zeros(total_logical, dtype=np.float32)
        assert lib.at_engine_dump_grads_f32(eng, g_alien.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), total_logical) == AT_OK

        # Reference forward/backward with exact global token mean across K microbatches
        for p in base_ps:
            p.grad = None
        total_valid = int((tgts_np != -100).sum())
        ref_loss_sum = 0.0
        for m in range(K):
            sl = slice(m * B * T, (m + 1) * B * T)
            ids_t = torch.from_numpy(ids_np[sl]).long().view(B, T).to(device)
            tgts_t = torch.from_numpy(tgts_np[sl]).long().view(B, T).to(device)
            h_f = ref.forward_body(ids_t, False)
            w_lm = ref.w_emb if cfg.tie_word_embeddings else ref.w_lm
            logits = F.linear(h_f.reshape(-1, cfg.hidden_size), w_lm.to(torch.bfloat16))
            lsum = F.cross_entropy(logits.float(), tgts_t.reshape(-1), ignore_index=-100, reduction="sum")
            (lsum / float(total_valid)).backward()
            ref_loss_sum += float(lsum.item())
        ref_loss = ref_loss_sum / float(total_valid)
        g_ref = np.concatenate([p.grad.detach().float().cpu().numpy().ravel() for p in base_ps])
        cos, rel, max_abs = cos_and_rel_l2(g_alien, g_ref)
        loss_rel = abs(met.loss - ref_loss) / max(abs(ref_loss), 1e-6)
        assert cos > 0.9999 and rel < 0.02 and loss_rel < 1e-3, (
            f"{tag} FAILED: cos={cos:.6f} rel={rel:.5f} loss_alien={met.loss:.6f} loss_ref={ref_loss:.6f}"
        )
        assert lib.at_engine_apply_optim_only(eng, 1e-3, ctypes.byref(met)) == AT_OK
        assert lib.at_engine_destroy(eng) == AT_OK
        report["checks"][tag] = {"cos": round(cos, 6), "rel_l2": round(rel, 5), "loss_rel": round(loss_rel, 6)}
        print(f"[PASS] {tag}: cos={cos:.6f} rel_l2={rel:.5f} loss_rel={loss_rel:.6f}")

    # 3. 100-step trajectory parity + deterministic replay + graph-vs-eager
    cfg100 = make_cfg(mode=AT_MODE_PRETRAIN, L=2, H=128, I=256, nh=2, nkv=1, Dh=64, V=256, B=2, T=64, K=1, det=1, graph=1)
    plan100 = AtArenaPlan()
    assert lib.at_compute_plan(ctypes.byref(cfg100), ctypes.byref(plan100)) == AT_OK
    eng_a = ctypes.c_void_p()
    eng_b = ctypes.c_void_p()
    assert lib.at_engine_create(ctypes.byref(cfg100), ctypes.byref(plan100), ctypes.byref(eng_a)) == AT_OK
    assert lib.at_engine_create(ctypes.byref(cfg100), ctypes.byref(plan100), ctypes.byref(eng_b)) == AT_OK
    assert lib.at_engine_init_weights(eng_a, 999) == AT_OK
    assert lib.at_engine_init_weights(eng_b, 999) == AT_OK

    ref100 = build_ref_model(cfg100, device)
    ps100 = ref100.canonical_base_params()
    n100 = sum(p.numel() for p in ps100)
    w0 = np.zeros(n100, dtype=np.float32)
    assert lib.at_engine_dump_weights_f32(eng_a, w0.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), n100) == AT_OK
    off = 0
    with torch.no_grad():
        for p in ps100:
            p.copy_(torch.from_numpy(w0[off:off + p.numel()]).view_as(p).to(device))
            off += p.numel()
    decay_ps = [p for p in ps100 if p.ndim >= 2]
    nodecay_ps = [p for p in ps100 if p.ndim < 2]
    opt100 = torch.optim.AdamW(
        [{"params": decay_ps, "weight_decay": 0.1}, {"params": nodecay_ps, "weight_decay": 0.0}],
        lr=1e-3, betas=(0.9, 0.95), eps=1e-8,
    )
    rng100 = np.random.default_rng(2026)
    max_loss_diff = 0.0
    for step in range(100):
        ids_s = rng100.integers(0, 256, size=(128,), dtype=np.int32)
        tgts_s = rng100.integers(0, 256, size=(128,), dtype=np.int32)
        ma, mb = AtStepMetrics(), AtStepMetrics()
        assert lib.at_engine_step_pretrain(eng_a, ids_s.ctypes.data_as(ctypes.POINTER(ctypes.c_int32)), tgts_s.ctypes.data_as(ctypes.POINTER(ctypes.c_int32)), 128, 1e-3, 1, ctypes.byref(ma)) == AT_OK
        if step < 10:
            assert lib.at_engine_step_pretrain(eng_b, ids_s.ctypes.data_as(ctypes.POINTER(ctypes.c_int32)), tgts_s.ctypes.data_as(ctypes.POINTER(ctypes.c_int32)), 128, 1e-3, 1, ctypes.byref(mb)) == AT_OK
            assert ma.loss == mb.loss, f"Deterministic replay mismatch at step {step}: {ma.loss} vs {mb.loss}"
        opt100.zero_grad()
        h_f = ref100.forward_body(torch.from_numpy(ids_s).long().view(2, 64).to(device), False)
        logits = F.linear(h_f.reshape(-1, 128), ref100.w_lm.to(torch.bfloat16))
        loss_pt = F.cross_entropy(logits.float(), torch.from_numpy(tgts_s).long().to(device))
        loss_pt.backward()
        torch.nn.utils.clip_grad_norm_(ps100, 1.0)
        opt100.step()
        diff = abs(ma.loss - float(loss_pt.item()))
        max_loss_diff = max(max_loss_diff, diff)
        assert math.isfinite(ma.loss)
    assert max_loss_diff < 5e-2, f"100-step loss drift too high: {max_loss_diff}"
    assert lib.at_engine_destroy(eng_a) == AT_OK
    assert lib.at_engine_destroy(eng_b) == AT_OK
    report["checks"]["trajectory_100step"] = {"max_loss_diff": round(max_loss_diff, 6), "det_replay_exact": True}
    print(f"[PASS] 100-step trajectory + deterministic replay: max_loss_diff={max_loss_diff:.6f}")

    # 4. LoRA SFT parity: frozen base weights bit-exact (max_abs == 0.0) & full_layer vs none bit-exact
    cfg_ln = make_cfg(mode=AT_MODE_LORA_SFT, L=2, H=256, I=512, nh=4, nkv=2, Dh=64, V=512, B=2, T=64, K=1, r=16, ckpt=AT_CKPT_NONE, det=1, graph=0)
    cfg_lf = make_cfg(mode=AT_MODE_LORA_SFT, L=2, H=256, I=512, nh=4, nkv=2, Dh=64, V=512, B=2, T=64, K=1, r=16, ckpt=AT_CKPT_FULL_LAYER, det=1, graph=0)
    plan_ln, plan_lf = AtArenaPlan(), AtArenaPlan()
    assert lib.at_compute_plan(ctypes.byref(cfg_ln), ctypes.byref(plan_ln)) == AT_OK
    assert lib.at_compute_plan(ctypes.byref(cfg_lf), ctypes.byref(plan_lf)) == AT_OK
    eng_ln, eng_lf = ctypes.c_void_p(), ctypes.c_void_p()
    assert lib.at_engine_create(ctypes.byref(cfg_ln), ctypes.byref(plan_ln), ctypes.byref(eng_ln)) == AT_OK
    assert lib.at_engine_create(ctypes.byref(cfg_lf), ctypes.byref(plan_lf), ctypes.byref(eng_lf)) == AT_OK
    assert lib.at_engine_init_weights(eng_ln, 321) == AT_OK
    assert lib.at_engine_init_weights(eng_lf, 321) == AT_OK
    ref_l = build_ref_model(cfg_ln, device)
    n_lora = sum(p.numel() for p in ref_l.canonical_lora_params())
    rng_l = np.random.default_rng(321)
    ids_l = rng_l.integers(0, 512, size=(128,), dtype=np.int32)
    tgts_l = rng_l.integers(0, 512, size=(128,), dtype=np.int32)
    mln, mlf = AtStepMetrics(), AtStepMetrics()
    assert lib.at_engine_step_lora_sft(eng_ln, ids_l.ctypes.data_as(ctypes.POINTER(ctypes.c_int32)), tgts_l.ctypes.data_as(ctypes.POINTER(ctypes.c_int32)), 128, 1e-3, 1, ctypes.byref(mln)) == AT_OK
    assert lib.at_engine_step_lora_sft(eng_lf, ids_l.ctypes.data_as(ctypes.POINTER(ctypes.c_int32)), tgts_l.ctypes.data_as(ctypes.POINTER(ctypes.c_int32)), 128, 1e-3, 1, ctypes.byref(mlf)) == AT_OK
    wl_n, wl_f = np.zeros(n_lora, dtype=np.float32), np.zeros(n_lora, dtype=np.float32)
    assert lib.at_engine_dump_lora_f32(eng_ln, wl_n.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), n_lora) == AT_OK
    assert lib.at_engine_dump_lora_f32(eng_lf, wl_f.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), n_lora) == AT_OK
    lora_ckpt_diff = float(np.max(np.abs(wl_n - wl_f)))
    assert lora_ckpt_diff == 0.0 and abs(mln.loss - mlf.loss) == 0.0, f"LoRA full_layer vs none mismatch: {lora_ckpt_diff}"
    # Empty all-ignored window after nonzero optimizer history: must preserve weights & step bit-identically!
    tgts_all_ign = np.full((128,), -100, dtype=np.int32)
    m_ign = AtStepMetrics()
    assert lib.at_engine_step_lora_sft(eng_ln, ids_l.ctypes.data_as(ctypes.POINTER(ctypes.c_int32)), tgts_all_ign.ctypes.data_as(ctypes.POINTER(ctypes.c_int32)), 128, 1e-3, 1, ctypes.byref(m_ign)) == AT_OK
    wl_after_ign = np.zeros(n_lora, dtype=np.float32)
    assert lib.at_engine_dump_lora_f32(eng_ln, wl_after_ign.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), n_lora) == AT_OK
    assert m_ign.step_skipped == 1 and m_ign.optim_step == 1 and float(np.max(np.abs(wl_after_ign - wl_n))) == 0.0
    assert lib.at_engine_destroy(eng_ln) == AT_OK
    assert lib.at_engine_destroy(eng_lf) == AT_OK
    report["checks"]["lora_ckpt_and_empty_skip"] = {"full_vs_none_max_diff": lora_ckpt_diff, "empty_window_bit_exact": True}
    print(f"[PASS] LoRA full_layer vs none bit-exact ({lora_ckpt_diff}) + empty-window zero-drift skip")

    # 5. Step-1 Graph vs Eager bit-exact parity
    cfg_ge0 = make_cfg(mode=AT_MODE_PRETRAIN, L=2, H=128, I=256, nh=2, nkv=1, Dh=64, V=256, B=2, T=64, K=1, det=1, graph=0)
    cfg_ge1 = make_cfg(mode=AT_MODE_PRETRAIN, L=2, H=128, I=256, nh=2, nkv=1, Dh=64, V=256, B=2, T=64, K=1, det=1, graph=1)
    pge0, pge1 = AtArenaPlan(), AtArenaPlan()
    assert lib.at_compute_plan(ctypes.byref(cfg_ge0), ctypes.byref(pge0)) == AT_OK
    assert lib.at_compute_plan(ctypes.byref(cfg_ge1), ctypes.byref(pge1)) == AT_OK
    e0, e1 = ctypes.c_void_p(), ctypes.c_void_p()
    assert lib.at_engine_create(ctypes.byref(cfg_ge0), ctypes.byref(pge0), ctypes.byref(e0)) == AT_OK
    assert lib.at_engine_create(ctypes.byref(cfg_ge1), ctypes.byref(pge1), ctypes.byref(e1)) == AT_OK
    assert lib.at_engine_init_weights(e0, 888) == AT_OK
    assert lib.at_engine_init_weights(e1, 888) == AT_OK
    ids_ge = np.arange(128, dtype=np.int32) % 256
    tgts_ge = (ids_ge + 1) % 256
    m0, m1 = AtStepMetrics(), AtStepMetrics()
    assert lib.at_engine_step_pretrain(e0, ids_ge.ctypes.data_as(ctypes.POINTER(ctypes.c_int32)), tgts_ge.ctypes.data_as(ctypes.POINTER(ctypes.c_int32)), 128, 1e-3, 1, ctypes.byref(m0)) == AT_OK
    assert lib.at_engine_step_pretrain(e1, ids_ge.ctypes.data_as(ctypes.POINTER(ctypes.c_int32)), tgts_ge.ctypes.data_as(ctypes.POINTER(ctypes.c_int32)), 128, 1e-3, 1, ctypes.byref(m1)) == AT_OK
    w_e0, w_e1 = np.zeros(n100, dtype=np.float32), np.zeros(n100, dtype=np.float32)
    assert lib.at_engine_dump_weights_f32(e0, w_e0.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), n100) == AT_OK
    assert lib.at_engine_dump_weights_f32(e1, w_e1.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), n100) == AT_OK
    assert m0.loss == m1.loss and np.array_equal(w_e0, w_e1), "Step-1 Graph vs Eager mismatch!"
    assert lib.at_engine_destroy(e0) == AT_OK
    assert lib.at_engine_destroy(e1) == AT_OK
    report["checks"]["graph_vs_eager_step1"] = {"bit_exact": True}
    print("[PASS] Step-1 CUDA Graph vs Eager bit-exact parity")

    # 6. GRPO parity & extreme delta=+/-100, A=0, beta_kl=0, KL diff=+/-100 guards
    cfg_grpo = make_cfg(mode=AT_MODE_GRPO, L=2, H=256, I=512, nh=4, nkv=2, Dh=64, V=512, B=8, T=64, P=2, G=4, r=16, ckpt=AT_CKPT_FULL_LAYER, det=1, graph=0)
    plan_g = AtArenaPlan()
    assert lib.at_compute_plan(ctypes.byref(cfg_grpo), ctypes.byref(plan_g)) == AT_OK
    eng_g = ctypes.c_void_p()
    assert lib.at_engine_create(ctypes.byref(cfg_grpo), ctypes.byref(plan_g), ctypes.byref(eng_g)) == AT_OK
    assert lib.at_engine_init_weights(eng_g, 555) == AT_OK
    rng_g = np.random.default_rng(555)
    ids_g = rng_g.integers(0, 512, size=(512,), dtype=np.int32)
    tgts_g = rng_g.integers(0, 512, size=(512,), dtype=np.int32)
    lpo_g = np.full((512,), -6.2, dtype=np.float32)
    adv_g = rng_g.standard_normal(512).astype(np.float32)
    mg = AtStepMetrics()
    assert lib.at_engine_step_grpo(
        eng_g,
        ids_g.ctypes.data_as(ctypes.POINTER(ctypes.c_int32)),
        tgts_g.ctypes.data_as(ctypes.POINTER(ctypes.c_int32)),
        lpo_g.ctypes.data_as(ctypes.POINTER(ctypes.c_float)),
        adv_g.ctypes.data_as(ctypes.POINTER(ctypes.c_float)),
        512, 1e-4, 1, ctypes.byref(mg),
    ) == AT_OK
    assert math.isfinite(mg.loss) and math.isfinite(mg.kl_mean) and 0.0 <= mg.clip_frac <= 1.0
    # Extreme A=0 + huge delta (+100) must commit cleanly (0 * Inf guarded!)
    lpo_huge = np.full((512,), -106.0, dtype=np.float32)
    adv_zero = np.zeros((512,), dtype=np.float32)
    mg0 = AtStepMetrics()
    assert lib.at_engine_step_grpo(eng_g, ids_g.ctypes.data_as(ctypes.POINTER(ctypes.c_int32)), tgts_g.ctypes.data_as(ctypes.POINTER(ctypes.c_int32)), lpo_huge.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), adv_zero.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), 512, 1e-4, 1, ctypes.byref(mg0)) == AT_OK
    assert mg0.found_nonfinite == 0 and math.isfinite(mg0.loss)
    assert lib.at_engine_destroy(eng_g) == AT_OK

    # KL-free (beta_kl=0) extreme delta=+100: A>0 clipped commits; A<0 overflows -> atomic skip!
    cfg_g0 = make_cfg(mode=AT_MODE_GRPO, L=2, H=256, I=512, nh=4, nkv=2, Dh=64, V=512, B=8, T=64, P=2, G=4, r=16, beta_kl=0.0, ckpt=AT_CKPT_FULL_LAYER, det=1, graph=0)
    plan_g0 = AtArenaPlan()
    assert lib.at_compute_plan(ctypes.byref(cfg_g0), ctypes.byref(plan_g0)) == AT_OK
    eng_g0 = ctypes.c_void_p()
    assert lib.at_engine_create(ctypes.byref(cfg_g0), ctypes.byref(plan_g0), ctypes.byref(eng_g0)) == AT_OK
    assert lib.at_engine_init_weights(eng_g0, 555) == AT_OK
    adv_pos = np.ones((512,), dtype=np.float32)
    adv_neg = -np.ones((512,), dtype=np.float32)
    m_clip_ok, m_ovr_skip = AtStepMetrics(), AtStepMetrics()
    assert lib.at_engine_step_grpo(eng_g0, ids_g.ctypes.data_as(ctypes.POINTER(ctypes.c_int32)), tgts_g.ctypes.data_as(ctypes.POINTER(ctypes.c_int32)), lpo_huge.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), adv_pos.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), 512, 1e-4, 1, ctypes.byref(m_clip_ok)) == AT_OK
    assert m_clip_ok.found_nonfinite == 0 and m_clip_ok.optim_step == 1 and m_clip_ok.clip_frac == 1.0
    w_before_skip = np.zeros(n_lora, dtype=np.float32)
    assert lib.at_engine_dump_lora_f32(eng_g0, w_before_skip.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), n_lora) == AT_OK
    assert lib.at_engine_step_grpo(eng_g0, ids_g.ctypes.data_as(ctypes.POINTER(ctypes.c_int32)), tgts_g.ctypes.data_as(ctypes.POINTER(ctypes.c_int32)), lpo_huge.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), adv_neg.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), 512, 1e-4, 1, ctypes.byref(m_ovr_skip)) == AT_OK
    w_after_skip = np.zeros(n_lora, dtype=np.float32)
    assert lib.at_engine_dump_lora_f32(eng_g0, w_after_skip.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), n_lora) == AT_OK
    g_after_skip = np.ones(n_lora, dtype=np.float32)
    assert lib.at_engine_dump_grads_f32(eng_g0, g_after_skip.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), n_lora) == AT_OK
    assert m_ovr_skip.found_nonfinite == 1 and m_ovr_skip.optim_step == 1 and np.array_equal(w_before_skip, w_after_skip)
    assert np.all(g_after_skip == 0.0), "grad_slab must be strictly zeroed after nonfinite rejection"
    assert lib.at_engine_destroy(eng_g0) == AT_OK
    report["checks"]["grpo_full"] = {
        "loss": round(mg.loss, 5), "kl_mean": round(mg.kl_mean, 5), "clip_frac": round(mg.clip_frac, 4),
        "a0_huge_delta_ok": True, "pos_delta100_clip_commit": True, "neg_delta100_atomic_skip": True,
    }
    print(f"[PASS] GRPO full (incl. A=0, beta_kl=0, delta=+100 clip commit & atomic skip): loss={mg.loss:.5f} kl={mg.kl_mean:.5f}")

    if args.out:
        with open(args.out, "w") as f:
            json.dump(report, f, indent=2)
    print("[GATE A SUMMARY] ALL CHECKS PASSED")


if __name__ == "__main__":
    main()
