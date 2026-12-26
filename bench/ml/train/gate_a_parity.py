#!/usr/bin/env python3
"""PyTorch reference worker of gate_a_parity.aln: gate_a_parity.py <work dir>.

The Alien program calls libalien_train_cuda.so and decides every check. This file holds only the independent
reference that the checks compare against: an FP32-master, BF16-compute model in the canonical weight order of
the engine, its forward and backward passes, and its AdamW optimiser. jobs.txt of the work dir lists one "mode name" job per line, and each job runs on
the files of its own subdirectory, so one process computes a whole section. The modes:

  capability       -> capability.txt, the major CUDA capability of device 0
  grads            cfg.txt, weights.bin, ids.bin, tgts.bin -> grads.bin (float32), scalars.bin (the loss)
  trajectory       the same inputs, 100 windows -> losses.bin
  fp8-trajectory   one window, 100 steps -> bf16.bin and torchao.bin (a loss and a gradient norm per step;
                   torchao.bin is empty without torchao), info.txt
  kl               lora.bin, with kl-cfg.txt, kl-base.bin (BF16), kl-ids.bin and kl-tgts.bin shared in the
                   root -> grads.bin, diff.bin, scalars.bin

Scalars and differences are binary64. Token buffers are int32, weights and gradients float32.
"""

import math
import struct
import sys
from pathlib import Path
from types import SimpleNamespace

import numpy as np
import torch
import torch.nn as nn
import torch.nn.functional as F

AT_ROPE_LLAMA3_SMOOTH = 1
ROOT = Path(sys.argv[1])
WORK = ROOT
DEVICE = torch.device("cuda:0")


def build_ref_model(cfg, device):
    """Independent PyTorch FP32-master + BF16-compute reference model matching exact canonical weight order."""
    L, H, I, nh, nkv, Dh, V = (
        cfg.num_layers, cfg.hidden_size, cfg.intermediate_size,
        cfg.num_heads, cfg.num_kv_heads, cfg.head_dim, cfg.vocab_size,
    )
    q_dim, kv_dim = nh * Dh, nkv * Dh
    qkv_dim = q_dim + 2 * kv_dim
    r = cfg.lora_rank
    scale = (cfg.lora_alpha / float(r)) if r > 0 else 0.0

    # Canonical logical unpadded parameter list matching the Pure-Alien engine layout:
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


def load_params(ps, flat):
    with torch.no_grad():
        off = 0
        for p in ps:
            n = p.numel()
            p.copy_(torch.from_numpy(np.ascontiguousarray(flat[off:off + n])).view_as(p).to(DEVICE))
            off += n


def read_cfg(path=None):
    ints, floats = (path or WORK / "cfg.txt").read_text().splitlines()
    keys = "mode L H I nh nkv Dh V qk tie B T K chunk P G r ckpt graph det fp8 rope".split()
    c = SimpleNamespace(**dict(zip(keys, map(int, ints.split()))))
    f = [struct.unpack("<f", struct.pack("<I", int(b)))[0] for b in floats.split()]
    c.lora_alpha, c.rope_theta, c.rope_factor = f[0], f[1], f[2]
    # The names and fixed fields of AtConfig, so that the model below reads what the engine was given.
    c.num_layers, c.hidden_size, c.intermediate_size = c.L, c.H, c.I
    c.num_heads, c.num_kv_heads, c.head_dim, c.vocab_size = c.nh, c.nkv, c.Dh, c.V
    c.has_qk_norm, c.tie_word_embeddings, c.lora_rank = c.qk, c.tie, c.r
    c.rope_scale_type, c.rope_orig_max_pos = c.rope, 8192
    c.rms_eps = struct.unpack("<f", struct.pack("<f", 1e-5))[0]
    c.rope_low_freq_fac, c.rope_high_freq_fac = 1.0, 4.0
    return c


def window(name):
    return np.fromfile(WORK / name, dtype=np.int32)


def save(name, a):
    np.asarray(a).tofile(WORK / name)


def grads(cfg):
    ref = build_ref_model(cfg, DEVICE)
    ps = ref.canonical_base_params()
    load_params(ps, np.fromfile(WORK / "weights.bin", dtype=np.float32))
    ids, tgts = window("ids.bin"), window("tgts.bin")
    B, T, K = cfg.B, cfg.T, cfg.K
    for p in ps:
        p.grad = None
    total_valid = int((tgts != -100).sum())
    loss_sum = 0.0
    for m in range(K):
        sl = slice(m * B * T, (m + 1) * B * T)
        ids_t = torch.from_numpy(ids[sl]).long().view(B, T).to(DEVICE)
        tgts_t = torch.from_numpy(tgts[sl]).long().view(B, T).to(DEVICE)
        h_f = ref.forward_body(ids_t, False)
        w_lm = ref.w_emb if cfg.tie else ref.w_lm
        logits = F.linear(h_f.reshape(-1, cfg.H), w_lm.to(torch.bfloat16))
        lsum = F.cross_entropy(logits.float(), tgts_t.reshape(-1), ignore_index=-100, reduction="sum")
        (lsum / float(total_valid)).backward()
        loss_sum += float(lsum.item())
    save("grads.bin", np.concatenate([p.grad.detach().float().cpu().numpy().ravel() for p in ps]))
    save("scalars.bin", np.array([loss_sum / float(total_valid)], dtype=np.float64))


def adamw(ps):
    return torch.optim.AdamW(
        [{"params": [p for p in ps if p.ndim >= 2], "weight_decay": 0.1},
         {"params": [p for p in ps if p.ndim < 2], "weight_decay": 0.0}],
        lr=1e-3, betas=(0.9, 0.95), eps=1e-8,
    )


def trajectory(cfg):
    ref = build_ref_model(cfg, DEVICE)
    ps = ref.canonical_base_params()
    load_params(ps, np.fromfile(WORK / "weights.bin", dtype=np.float32))
    opt = adamw(ps)
    ids, tgts, n = window("ids.bin"), window("tgts.bin"), cfg.B * cfg.T
    losses = []
    for step in range(100):
        sl = slice(step * n, (step + 1) * n)
        opt.zero_grad()
        h_f = ref.forward_body(torch.from_numpy(ids[sl]).long().view(cfg.B, cfg.T).to(DEVICE), False)
        logits = F.linear(h_f.reshape(-1, cfg.H), ref.w_lm.to(torch.bfloat16))
        loss = F.cross_entropy(logits.float(), torch.from_numpy(tgts[sl]).long().to(DEVICE))
        loss.backward()
        torch.nn.utils.clip_grad_norm_(ps, 1.0)
        opt.step()
        losses.append(float(loss.item()))
    save("losses.bin", np.array(losses, dtype=np.float64))


def fp8_trajectory(cfg):
    ref = build_ref_model(cfg, DEVICE)
    load_params(ref.canonical_base_params(), np.fromfile(WORK / "weights.bin", dtype=np.float32))
    has_torchao, n_ao_conv, opt_ao, pt_ao, ao_cos, ao_sin = False, 0, None, None, None, None
    try:
        from torchao.float8 import Float8LinearConfig, convert_to_float8_training
        from torchao.float8.float8_linear import Float8Linear
        from bench_pytorch_ref import LlamaModel, build_rope_tables
        ao_cfg = dict(
            mode="pretrain", L=2, H=256, I=512, nh=4, nkv=2, Dh=64, V=512,
            tie=True, B=2, T=64, r=0, ckpt=False, chunk_rows=64,
            rope_theta=500000.0, rope_llama3=False, rope_factor=8.0,
        )
        pt_ao = LlamaModel(ao_cfg).to(DEVICE)
        with torch.no_grad():
            pt_ao.emb.weight.copy_(ref.w_emb)
            pt_ao.norm_f.weight.copy_(ref.gf)
            for li in range(2):
                pt_ao.layers[li].w_qkv.weight.copy_(ref.w_qkv[li])
                pt_ao.layers[li].w_o.weight.copy_(ref.w_o[li])
                pt_ao.layers[li].w_gu.weight.copy_(ref.w_gu[li])
                pt_ao.layers[li].w_down.weight.copy_(ref.w_down[li])
                pt_ao.layers[li].norm1.weight.copy_(ref.g1[li])
                pt_ao.layers[li].norm2.weight.copy_(ref.g2[li])
        convert_to_float8_training(
            pt_ao,
            config=Float8LinearConfig.from_recipe_name("tensorwise"),
            module_filter_fn=lambda m, fqn: isinstance(m, nn.Linear) and fqn.startswith("layers."),
        )
        n_ao_conv = sum(1 for m in pt_ao.modules() if isinstance(m, Float8Linear))
        assert n_ao_conv == 8, f"Expected 8 Float8Linear modules in 2-layer ref, got {n_ao_conv}"
        ao_cos, ao_sin = build_rope_tables(64, 64, 500000.0, False, 8.0, DEVICE)
        opt_ao = adamw(list(pt_ao.parameters()))
        has_torchao = True
    except ImportError:
        has_torchao = False
    opt_bf = adamw(list(ref.parameters()))
    ids, tgts = window("ids.bin"), window("tgts.bin")
    bf, ao = [], []
    for _ in range(100):
        t_ids = torch.from_numpy(ids.reshape(2, 64)).long().cuda()
        t_tgts = torch.from_numpy(tgts.reshape(2, 64)).long().cuda()
        opt_bf.zero_grad(set_to_none=True)
        h_bf = ref.forward_body(t_ids, False)
        l_bf = F.cross_entropy(
            F.linear(h_bf.reshape(-1, 256), ref.w_emb.to(torch.bfloat16)).float(),
            t_tgts.reshape(-1), ignore_index=-100,
        )
        l_bf_val = float(l_bf.item())
        l_bf.backward()
        gn_bf = float(torch.nn.utils.clip_grad_norm_(ref.parameters(), 1.0))
        opt_bf.step()
        bf += [l_bf_val, gn_bf]
        if has_torchao:
            opt_ao.zero_grad(set_to_none=True)
            with torch.amp.autocast("cuda", dtype=torch.bfloat16):
                h_ao = pt_ao.forward_body(t_ids, ao_cos, ao_sin, False, False)
                l_ao = F.cross_entropy(
                    F.linear(h_ao.reshape(-1, 256), pt_ao.lm_head.weight).float(),
                    t_tgts.reshape(-1), ignore_index=-100,
                )
            l_ao_val = float(l_ao.item())
            l_ao.backward()
            gn_ao = float(torch.nn.utils.clip_grad_norm_(pt_ao.parameters(), 1.0))
            opt_ao.step()
            ao += [l_ao_val, gn_ao]
    save("bf16.bin", np.array(bf, dtype=np.float64))
    save("torchao.bin", np.array(ao, dtype=np.float64))
    (WORK / "info.txt").write_text(f"{int(has_torchao)} {n_ao_conv}\n")


KL_SHARED = None


def kl(cfg):
    # All three cases share the config, BF16 base and window, so the model and the reference forward
    # pass are built once and only the adapter changes between jobs.
    global KL_SHARED
    if KL_SHARED is None:
        ref = build_ref_model(cfg, DEVICE)
        w_base = torch.from_numpy(np.fromfile(ROOT / "kl-base.bin", dtype=np.uint16)).view(torch.bfloat16)
        with torch.no_grad():
            off = 0
            for p in ref.canonical_base_params():
                p.copy_(w_base[off:off + p.numel()].float().view_as(p).to(DEVICE))
                off += p.numel()
        ids_t = torch.from_numpy(np.fromfile(ROOT / "kl-ids.bin", dtype=np.int32)).long().view(4, 64).to(DEVICE)
        tgts_t = torch.from_numpy(np.fromfile(ROOT / "kl-tgts.bin", dtype=np.int32)).long().view(4, 64).to(DEVICE)
        with torch.no_grad():
            lg_ref = F.linear(ref.forward_body(ids_t, False).reshape(-1, 128).float(),
                              ref.w_emb.to(torch.bfloat16).float()).double()
            lp_ref = F.log_softmax(lg_ref, dim=-1).gather(1, tgts_t.reshape(-1, 1)).squeeze(1)
        KL_SHARED = (ref, ref.canonical_lora_params(), ids_t, tgts_t, lp_ref)
    ref, lora_ps, ids_t, tgts_t, lp_ref = KL_SHARED
    load_params(lora_ps, np.fromfile(WORK / "lora.bin", dtype=np.float32))
    for p in lora_ps:
        p.grad = None
    lg_pol = F.linear(ref.forward_body(ids_t, True).reshape(-1, 128).float(),
                      ref.w_emb.to(torch.bfloat16).float()).double()
    diff = lp_ref - F.log_softmax(lg_pol, dim=-1).gather(1, tgts_t.reshape(-1, 1)).squeeze(1)
    kl_64 = (torch.expm1(diff) - diff).mean()
    (0.25 * kl_64).backward()
    save("grads.bin", np.concatenate([p.grad.detach().float().cpu().numpy().ravel() for p in lora_ps]))
    save("diff.bin", diff.detach().cpu().numpy())
    save("scalars.bin", np.array([float(kl_64.item())], dtype=np.float64))

for line in (ROOT / "jobs.txt").read_text().splitlines():
    mode, name = line.split()
    WORK = ROOT / name
    if mode == "capability":
        (WORK / "capability.txt").write_text(f"{torch.cuda.get_device_capability(0)[0]}\n")
    else:
        {"grads": grads, "trajectory": trajectory, "fp8-trajectory": fp8_trajectory, "kl": kl}[mode](read_cfg(ROOT / "kl-cfg.txt" if mode == "kl" else None))
