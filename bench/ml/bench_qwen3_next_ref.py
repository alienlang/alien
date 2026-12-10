#!/usr/bin/env python3
"""PyTorch reference, parity verifier, real-4-layer benchmark, and BPE tokenizer for Qwen3-Next.

Uses TF32-disabled PyTorch (IEEE FP32 matmuls / BF16 where specified) with zero external
dependencies beyond PyTorch + Python stdlib (reads safetensors & tokenizer.json directly).
"""
import argparse
import json
import math
import os
import struct
import sys
import time

try:
    import regex as _re  # type: ignore
    PAT = _re.compile(
        r"(?i:'s|'t|'re|'ve|'m|'ll|'d)|[^\r\n\p{L}\p{N}]?\p{L}+|\p{N}"
        r"| ?[^\s\p{L}\p{N}]+[\r\n]*|\s*[\r\n]+|\s+(?!\S)|\s+"
    )
except ImportError:
    import re as _re
    PAT = _re.compile(
        r"(?i:'s|'t|'re|'ve|'m|'ll|'d)|[^\r\nA-Za-z0-9]?[A-Za-z]+|[0-9]"
        r"| ?[^\sA-Za-z0-9]+[\r\n]*|\s*[\r\n]+|\s+(?!\S)|\s+"
    )


def bytes_to_unicode():
    bs = (
        list(range(ord("!"), ord("~") + 1))
        + list(range(ord("\xa1"), ord("\xac") + 1))
        + list(range(ord("\xae"), ord("\xff") + 1))
    )
    cs = bs[:]
    n = 0
    for b in range(256):
        if b not in bs:
            bs.append(b)
            cs.append(256 + n)
            n += 1
    return dict(zip(bs, [chr(c) for c in cs]))


class Qwen3Tokenizer:
    def __init__(self, tok_path):
        t = json.load(open(tok_path, encoding="utf-8"))
        self.vocab = t["model"]["vocab"]
        self.ranks = {}
        for i, m in enumerate(t["model"]["merges"]):
            a, b = m.split(" ", 1) if isinstance(m, str) else m
            self.ranks[(a, b)] = i
        self.special = {a["content"]: a["id"] for a in t["added_tokens"]}
        self.special_ids = set(self.special.values())
        self.inv = {v: k for k, v in self.vocab.items()}
        self.inv.update({v: k for k, v in self.special.items()})
        self.b2u = bytes_to_unicode()
        self.u2b = {v: k for k, v in self.b2u.items()}
        self.cache = {}

    def _bpe(self, word):
        if word in self.cache:
            return self.cache[word]
        parts = list(word)
        while len(parts) > 1:
            best = None
            for i in range(len(parts) - 1):
                r = self.ranks.get((parts[i], parts[i + 1]))
                if r is not None and (best is None or r < best[0]):
                    best = (r, i)
            if best is None:
                break
            i = best[1]
            parts = parts[:i] + [parts[i] + parts[i + 1]] + parts[i + 2:]
        ids = [self.vocab[p] for p in parts]
        self.cache[word] = ids
        return ids

    def encode_text(self, text):
        out = []
        for piece in PAT.findall(text):
            out.extend(self._bpe("".join(self.b2u[b] for b in piece.encode("utf-8"))))
        return out

    def encode_chat(self, user_text, system_text=None):
        im_s = self.special["<|im_start|>"]
        im_e = self.special["<|im_end|>"]
        ids = []
        if system_text:
            ids += [im_s] + self.encode_text("system\n" + system_text) + [im_e] + self.encode_text("\n")
        ids += [im_s] + self.encode_text("user\n" + user_text) + [im_e] + self.encode_text("\n")
        ids += [im_s] + self.encode_text("assistant\n")
        return ids

    def decode(self, ids):
        out = bytearray()
        for i in ids:
            s = self.inv.get(i, "")
            if i in self.special_ids:
                out.extend(s.encode("utf-8"))
            else:
                out.extend(bytes(self.u2b[c] for c in s))
        return out.decode("utf-8", errors="replace")


def load_safetensors_single(path):
    import torch

    dt_map = {
        "F32": torch.float32,
        "BF16": torch.bfloat16,
        "F16": torch.float16,
        "I32": torch.int32,
        "I64": torch.int64,
        "U32": torch.uint32,
    }
    tensors = {}
    with open(path, "rb") as f:
        hlen = struct.unpack("<Q", f.read(8))[0]
        hdr = json.loads(f.read(hlen))
        base = 8 + hlen
        for name, info in hdr.items():
            if name == "__metadata__":
                continue
            s, e = info["data_offsets"]
            f.seek(base + s)
            raw = f.read(e - s)
            dt = dt_map[info["dtype"]]
            t = torch.frombuffer(bytearray(raw), dtype=dt).reshape(info["shape"]).clone()
            tensors[name] = t
    return tensors


def load_safetensors_subset(ckpt_dir, names):
    import torch

    dt_map = {"F32": torch.float32, "BF16": torch.bfloat16, "F16": torch.float16, "I32": torch.int32}
    idx_path = os.path.join(ckpt_dir, "model.safetensors.index.json")
    one_path = os.path.join(ckpt_dir, "model.safetensors")
    if os.path.isfile(idx_path):
        wmap = json.load(open(idx_path))["weight_map"]
        by_shard = {}
        for nm in names:
            sh = wmap[nm]
            by_shard.setdefault(sh, []).append(nm)
    else:
        by_shard = {"model.safetensors": list(names)}
    out = {}
    for sh, nlist in by_shard.items():
        path = os.path.join(ckpt_dir, sh) if os.path.isfile(idx_path) else one_path
        with open(path, "rb") as f:
            hlen = struct.unpack("<Q", f.read(8))[0]
            hdr = json.loads(f.read(hlen))
            base = 8 + hlen
            for nm in nlist:
                info = hdr[nm]
                s, e = info["data_offsets"]
                f.seek(base + s)
                raw = f.read(e - s)
                out[nm] = torch.frombuffer(bytearray(raw), dtype=dt_map[info["dtype"]]).reshape(info["shape"]).clone()
    return out


def disable_tf32():
    import torch

    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False


def zc_rmsnorm(x, w, eps=1e-6):
    import torch

    xf = x.float()
    inv = torch.rsqrt(xf.pow(2).mean(dim=-1, keepdim=True) + eps)
    return (xf * inv * (1.0 + w.float())).to(x.dtype)


def gated_rmsnorm(o, z, w, eps=1e-6):
    import torch
    import torch.nn.functional as F

    of = o.float()
    inv = torch.rsqrt(of.pow(2).mean(dim=-1, keepdim=True) + eps)
    return ((of * inv * w.float()) * F.silu(z.float())).to(torch.bfloat16)


def quant_dequant_w4(w_bf16, group_size=128):
    """Exact group-128 symmetric int4 quantize-then-dequantize matching Alien-ML W4T."""
    import torch

    wf = w_bf16.float()
    orig = wf.shape
    g = wf.reshape(-1, group_size)
    amax = g.abs().amax(dim=-1, keepdim=True)
    scale = torch.where(amax > 0, amax / 7.0, torch.ones_like(amax))
    q = torch.clamp(torch.round(g / scale), -8.0, 7.0)
    return (q * scale).reshape(orig).to(torch.bfloat16)


def deltanet_ref(qkvz, ba, conv_w, a_log, dt_bias, norm_w, Hk, Hv, Dk, Dv, eps=1e-6, init_conv=None, init_state=None):
    """Exact PyTorch reference for Qwen3-Next Gated DeltaNet (conv1d + SiLU + L2 Q/K + recurrence + gated RMSNorm)."""
    import torch
    import torch.nn.functional as F

    B, S, _ = qkvz.shape
    ratio = Hv // Hk
    group_sz = 2 * Dk + 2 * ratio * Dv
    qv = qkvz.view(B, S, Hk, group_sz)
    q_raw, k_raw, v_raw, z_raw = torch.split(qv, [Dk, Dk, ratio * Dv, ratio * Dv], dim=-1)
    q_flat = q_raw.reshape(B, S, Hk * Dk)
    k_flat = k_raw.reshape(B, S, Hk * Dk)
    v_flat = v_raw.reshape(B, S, Hv * Dv)
    z = z_raw.reshape(B, S, Hv, Dv)
    mixed_qkv = torch.cat([q_flat, k_flat, v_flat], dim=-1)  # [B, S, conv_dim]

    ba_v = ba.view(B, S, Hk, 2 * ratio)
    b_raw, a_raw = torch.split(ba_v, [ratio, ratio], dim=-1)
    b_val = b_raw.reshape(B, S, Hv).float()
    a_val = a_raw.reshape(B, S, Hv).float()

    K_conv = conv_w.shape[-1]
    cw = conv_w.reshape(-1, K_conv).float()  # [conv_dim, K_conv]
    conv_dim = mixed_qkv.shape[-1]
    if init_conv is None:
        cst = torch.zeros(B, conv_dim, K_conv, dtype=torch.bfloat16, device=qkvz.device)
    else:
        cst = init_conv.clone()

    conv_out = torch.empty_like(mixed_qkv)
    for t in range(S):
        cst = torch.cat([cst[:, :, 1:], mixed_qkv[:, t : t + 1, :].transpose(1, 2)], dim=-1)
        y = (cst.float() * cw.unsqueeze(0)).sum(dim=-1)
        conv_out[:, t, :] = F.silu(y).to(torch.bfloat16)

    key_dim = Hk * Dk
    q_c = conv_out[:, :, :key_dim].view(B, S, Hk, Dk).float()
    k_c = conv_out[:, :, key_dim : 2 * key_dim].view(B, S, Hk, Dk).float()
    v_c = conv_out[:, :, 2 * key_dim :].view(B, S, Hv, Dv).float()

    state = (
        torch.zeros(B, Hv, Dv, Dk, dtype=torch.float32, device=qkvz.device)
        if init_state is None
        else init_state.float().clone()
    )
    o_f32 = torch.empty(B, S, Hv, Dv, dtype=torch.float32, device=qkvz.device)
    a_exp = torch.exp(a_log.float())
    dt_b = dt_bias.float()
    scale = 1.0 / math.sqrt(Dk)

    for t in range(S):
        qt = q_c[:, t]  # [B, Hk, Dk]
        kt = k_c[:, t]
        vt = v_c[:, t]  # [B, Hv, Dv]
        qt = qt * torch.rsqrt((qt * qt).sum(dim=-1, keepdim=True) + 1e-6) * scale
        kt = kt * torch.rsqrt((kt * kt).sum(dim=-1, keepdim=True) + 1e-6)
        qt = qt.repeat_interleave(ratio, dim=1)  # [B, Hv, Dk]
        kt = kt.repeat_interleave(ratio, dim=1)
        g = -a_exp.unsqueeze(0) * F.softplus(a_val[:, t] + dt_b.unsqueeze(0))
        alpha = torch.exp(g).unsqueeze(-1).unsqueeze(-1)
        beta = torch.sigmoid(b_val[:, t]).unsqueeze(-1)
        state = state * alpha
        kv_mem = (state * kt.unsqueeze(2)).sum(dim=-1)  # [B, Hv, Dv]
        delta = (vt - kv_mem) * beta
        state = state + delta.unsqueeze(-1) * kt.unsqueeze(2)
        ot = (state * qt.unsqueeze(2)).sum(dim=-1)  # [B, Hv, Dv]
        o_f32[:, t] = ot

    gn_out = gated_rmsnorm(o_f32, z, norm_w, eps=eps).reshape(B, S, Hv * Dv)
    return conv_out, o_f32, state, cst, gn_out


def apply_partial_rope(x, positions, rot_dim, theta):
    import torch

    half = rot_dim // 2
    inv_freq = 1.0 / (theta ** (torch.arange(0, half, dtype=torch.float64, device=x.device) / half))
    angles = positions.double().unsqueeze(-1) * inv_freq.unsqueeze(0)
    cos = torch.cos(angles).float().unsqueeze(1)  # [S, 1, half]
    sin = torch.sin(angles).float().unsqueeze(1)
    xf = x.float()
    x_rot = xf[..., :rot_dim]
    x_pass = xf[..., rot_dim:]
    a, b = x_rot[..., :half], x_rot[..., half:]
    y0 = a * cos - b * sin
    y1 = b * cos + a * sin
    return torch.cat([y0, y1, x_pass], dim=-1).to(x.dtype)


def full_gated_attn_ref(qkv, qnw, knw, Hq, Hkv, D, rot_dim, theta, eps=1e-6):
    """Exact PyTorch reference for Qwen3-Next Full Gated Attention (zero-centered QK-Norm + partial RoPE + sigmoid gate)."""
    import torch
    import torch.nn.functional as F

    B, S, _ = qkv.shape
    q_gate = qkv[:, :, : 2 * Hq * D].view(B, S, Hq, 2 * D)
    q, gate = torch.chunk(q_gate, 2, dim=-1)
    k = qkv[:, :, 2 * Hq * D : (2 * Hq + Hkv) * D].view(B, S, Hkv, D)
    v = qkv[:, :, (2 * Hq + Hkv) * D :].view(B, S, Hkv, D)

    q = zc_rmsnorm(q, qnw, eps)
    k = zc_rmsnorm(k, knw, eps)
    pos = torch.arange(S, device=qkv.device)
    q_rot = torch.stack([apply_partial_rope(q[b], pos, rot_dim, theta) for b in range(B)], dim=0)
    k_rot = torch.stack([apply_partial_rope(k[b], pos, rot_dim, theta) for b in range(B)], dim=0)

    q_t = q_rot.transpose(1, 2).float()  # [B, Hq, S, D]
    k_t = k_rot.repeat_interleave(Hq // Hkv, dim=2).transpose(1, 2).float()
    v_t = v.repeat_interleave(Hq // Hkv, dim=2).transpose(1, 2).float()
    scores = torch.matmul(q_t, k_t.transpose(-2, -1)) / math.sqrt(D)
    mask = torch.triu(torch.ones(S, S, device=qkv.device, dtype=torch.bool), diagonal=1)
    scores = scores.masked_fill(mask, float("-inf"))
    probs = F.softmax(scores, dim=-1)
    out = torch.matmul(probs, v_t).transpose(1, 2)  # [B, S, Hq, D]
    out = (out * torch.sigmoid(gate.float())).to(torch.bfloat16).reshape(B, S, Hq * D)
    return out


def verify_deltanet(args):
    import torch

    disable_tf32()
    dev = "cuda" if torch.cuda.is_available() else "cpu"
    ts = {k: v.to(dev) for k, v in load_safetensors_single(args.dump).items()}
    meta = ts["meta"].cpu().tolist()
    B, S, Hk, Hv, Dk, Dv = meta[0], meta[1], meta[2], meta[3], meta[4], meta[5]
    qkvz = ts["qkvz"].view(B, S, -1)
    ba = ts["ba"].view(B, S, -1)
    conv_w = ts["conv_w"]
    a_log = ts["a_log"]
    dt_bias = ts["dt_bias"]
    norm_w = ts["norm_w"]

    conv_ref, o_f32_ref, st_ref, cst_ref, gn_ref = deltanet_ref(qkvz, ba, conv_w, a_log, dt_bias, norm_w, Hk, Hv, Dk, Dv)

    o_f32_alien = ts["o_f32"].view(B, S, Hv, Dv).float()
    st_alien = ts["state_f32"].view(B, Hv, Dv, Dk).float()
    gn_alien = ts["gn_bf16"].view(B, S, Hv * Dv).float()
    conv_alien = ts["conv_qkv"].view(B, S, -1).float()

    d_conv = (conv_alien - conv_ref.float()).abs().max().item()
    d_o_f32 = (o_f32_alien - o_f32_ref.float()).abs().max().item()
    d_st_f32 = (st_alien - st_ref.float()).abs().max().item()
    d_gn = (gn_alien - gn_ref.float()).abs().max().item()

    # Also check step-by-step decode outputs
    step_o = torch.stack([ts[f"step_o_{t}"] for t in range(S)], dim=0).view(B, S, Hv, Dv).float()
    d_step_o = (step_o - o_f32_ref.float()).abs().max().item()
    d_step_st = (ts["step_state_f32"].view(B, Hv, Dv, Dk).float() - st_ref.float()).abs().max().item()
    d_pre_vs_step = (o_f32_alien - step_o).abs().max().item()

    print(
        f"DELTANET_PARITY conv_max={d_conv:.6g} o_f32_max={d_o_f32:.6g} state_f32_max={d_st_f32:.6g} "
        f"gn_bf16_max={d_gn:.6g} step_o_f32_max={d_step_o:.6g} step_st_max={d_step_st:.6g} "
        f"prefill_vs_step_max={d_pre_vs_step:.6g}"
    )
    ok = (d_conv <= 1e-2) and (d_o_f32 <= 1e-4) and (d_st_f32 <= 1e-4) and (d_gn <= 1e-2) and (d_step_o <= 1e-4) and (d_pre_vs_step <= 1e-6)
    return 0 if ok else 1


def verify_full_attn(args):
    import torch

    disable_tf32()
    dev = "cuda" if torch.cuda.is_available() else "cpu"
    ts = {k: v.to(dev) for k, v in load_safetensors_single(args.dump).items()}
    meta = ts["meta"].cpu().tolist()
    B, S, Hq, Hkv, D, rot_dim = meta[0], meta[1], meta[2], meta[3], meta[4], meta[5]
    qkv = ts["qkv"].view(B, S, -1)
    out_ref = full_gated_attn_ref(qkv, ts["qnw"], ts["knw"], Hq, Hkv, D, rot_dim, 10000000.0)
    out_pre = ts["out_pre"].view(B, S, Hq * D).float()
    out_dec = ts["out_dec"].view(B, Hq * D).float()
    d_pre = (out_pre - out_ref.float()).abs().max().item()
    d_dec = (out_dec - out_ref[:, -1, :].float()).abs().max().item()
    print(f"FULL_ATTN_PARITY prefill_bf16_max={d_pre:.6g} decode_last_bf16_max={d_dec:.6g}")
    return 0 if (d_pre <= 1e-2 and d_dec <= 1e-2) else 1


def forward_qwen3_next_layers(weights, cfg, input_ids, use_w4=False, n_layers=None):
    """Exact PyTorch 2.17 forward pass for N layers of Qwen3-Next (hybrid DeltaNet + Full Gated Attn + 512E MoE + Shared)."""
    import torch
    import torch.nn.functional as F

    nl = cfg["num_hidden_layers"] if n_layers is None else n_layers
    fi = cfg["full_attention_interval"]
    hq = cfg["num_attention_heads"]
    hkv = cfg["num_key_value_heads"]
    hd = cfg["head_dim"]
    rdim = int(round(hd * cfg["partial_rotary_factor"]))
    hk = cfg["linear_num_key_heads"]
    hv = cfg["linear_num_value_heads"]
    dk = cfg["linear_key_head_dim"]
    dv = cfg["linear_value_head_dim"]
    ne = cfg["num_experts"]
    tk = cfg["num_experts_per_tok"]
    ntk = cfg.get("norm_topk_prob", True)
    theta = float(cfg["rope_theta"])
    eps = float(cfg["rms_norm_eps"])

    def lin(x, w):
        ww = quant_dequant_w4(w) if use_w4 else w
        return F.linear(x, ww)

    h = F.embedding(input_ids, weights["model.embed_tokens.weight"])  # [B, S, D]
    B, S, D = h.shape
    for l in range(nl):
        pfx = f"model.layers.{l}."
        xn = zc_rmsnorm(h, weights[pfx + "input_layernorm.weight"], eps)
        if (l + 1) % fi == 0:
            q_w = weights[pfx + "self_attn.q_proj.weight"]
            k_w = weights[pfx + "self_attn.k_proj.weight"]
            v_w = weights[pfx + "self_attn.v_proj.weight"]
            qkv = torch.cat([lin(xn, q_w), lin(xn, k_w), lin(xn, v_w)], dim=-1)
            attn = full_gated_attn_ref(
                qkv,
                weights[pfx + "self_attn.q_norm.weight"],
                weights[pfx + "self_attn.k_norm.weight"],
                hq,
                hkv,
                hd,
                rdim,
                theta,
                eps,
            )
            a_out = lin(attn, weights[pfx + "self_attn.o_proj.weight"])
        else:
            qkvz = lin(xn, weights[pfx + "linear_attn.in_proj_qkvz.weight"])
            ba = F.linear(xn, weights[pfx + "linear_attn.in_proj_ba.weight"])
            _, _, _, _, gn = deltanet_ref(
                qkvz,
                ba,
                weights[pfx + "linear_attn.conv1d.weight"],
                weights[pfx + "linear_attn.A_log"],
                weights[pfx + "linear_attn.dt_bias"],
                weights[pfx + "linear_attn.norm.weight"],
                hk,
                hv,
                dk,
                dv,
                eps,
            )
            a_out = lin(gn, weights[pfx + "linear_attn.out_proj.weight"])

        h = (h.float() + a_out.float()).to(torch.bfloat16)
        xn2 = zc_rmsnorm(h, weights[pfx + "post_attention_layernorm.weight"], eps)

        # 512-expert top-K MoE
        xf = xn2.reshape(-1, D)
        rlog = F.linear(xf.float(), weights[pfx + "mlp.gate.weight"].float())
        probs = F.softmax(rlog, dim=-1)
        topw, topi = torch.topk(probs, tk, dim=-1)
        if ntk:
            topw = topw / topw.sum(dim=-1, keepdim=True)
        moe_out = torch.zeros_like(xf, dtype=torch.float32)
        for ti in range(xf.shape[0]):
            xi = xf[ti : ti + 1]
            acc = torch.zeros(1, D, dtype=torch.float32, device=xf.device)
            for k in range(tk):
                ei = int(topi[ti, k].item())
                gw = weights[f"{pfx}mlp.experts.{ei}.gate_proj.weight"]
                uw = weights[f"{pfx}mlp.experts.{ei}.up_proj.weight"]
                dw = weights[f"{pfx}mlp.experts.{ei}.down_proj.weight"]
                inter = (F.silu(lin(xi, gw).float()) * lin(xi, uw).float()).to(torch.bfloat16)
                acc = acc + topw[ti, k] * lin(inter, dw).float()
            moe_out[ti] = acc[0]
        moe_out = moe_out.to(torch.bfloat16).reshape(B, S, D)

        # Gated shared expert
        s_inter = (
            F.silu(lin(xn2, weights[pfx + "mlp.shared_expert.gate_proj.weight"]).float())
            * lin(xn2, weights[pfx + "mlp.shared_expert.up_proj.weight"]).float()
        ).to(torch.bfloat16)
        s_out = lin(s_inter, weights[pfx + "mlp.shared_expert.down_proj.weight"])
        s_gate = torch.sigmoid(F.linear(xn2.float(), weights[pfx + "mlp.shared_expert_gate.weight"].float()))
        ffn_out = (moe_out.float() + s_gate * s_out.float()).to(torch.bfloat16)
        h = (h.float() + ffn_out.float()).to(torch.bfloat16)

    xn_final = zc_rmsnorm(h, weights["model.norm.weight"], eps)
    logits = F.linear(xn_final.float(), weights["lm_head.weight"].float())
    return h, xn_final, logits


def verify_e2e(args):
    import torch
    import torch.nn.functional as F

    disable_tf32()
    dev = "cuda" if torch.cuda.is_available() else "cpu"
    cfg = json.loads(args.config_json)
    ws = {k: v.to(dev) for k, v in load_safetensors_single(args.ckpt).items()}
    al_lg = {k: v.to(dev) for k, v in load_safetensors_single(args.logits).items()}
    prompt = [int(x) for x in args.prompt.split(",") if x]
    targets = [int(x) for x in args.targets.split(",") if x]
    seq = torch.tensor([prompt + targets[:-1]], dtype=torch.long, device=dev)
    _, _, pt_logits = forward_qwen3_next_layers(ws, cfg, seq, use_w4=args.w4)
    p0_idx = len(prompt) - 1
    min_cos = 1.0
    max_diff = 0.0
    agree = 0
    for i in range(len(targets)):
        a = al_lg[f"p{i}"].float()
        b = pt_logits[0, p0_idx + i].float()
        cos = F.cosine_similarity(a.unsqueeze(0), b.unsqueeze(0)).item()
        md = (a - b).abs().max().item()
        min_cos = min(min_cos, cos)
        max_diff = max(max_diff, md)
        if int(a.argmax().item()) == int(b.argmax().item()):
            agree += 1
    print(f"E2E_PARITY w4={args.w4} steps={len(targets)} min_cos={min_cos:.6f} max_diff={max_diff:.6f} top1_agree={agree}/{len(targets)}")
    return 0 if min_cos >= 0.995 else 1


def real4_parity_and_bench(args):
    """Loads the REAL first 4 layers (3 DeltaNet + 1 Full-Attn + 4x512 experts) from Qwen3-Next-80B-A3B
    in live PyTorch 2.17 BF16 (TF32 off), checks real-weight hidden-state cosine >= 0.985 vs Alien-ML,
    and benchmarks PyTorch 2.17 BF16 4-layer decode speed."""
    import torch
    import torch.nn.functional as F

    disable_tf32()
    dev = "cuda"
    cfg = json.load(open(os.path.join(args.ckpt_dir, "config.json")))
    nl = 4
    fi = cfg["full_attention_interval"]
    ne = cfg["num_experts"]

    names = ["model.embed_tokens.weight", "model.norm.weight", "lm_head.weight"]
    for l in range(nl):
        pfx = f"model.layers.{l}."
        names += [
            pfx + "input_layernorm.weight",
            pfx + "post_attention_layernorm.weight",
            pfx + "mlp.gate.weight",
            pfx + "mlp.shared_expert_gate.weight",
            pfx + "mlp.shared_expert.gate_proj.weight",
            pfx + "mlp.shared_expert.up_proj.weight",
            pfx + "mlp.shared_expert.down_proj.weight",
        ]
        if (l + 1) % fi == 0:
            names += [
                pfx + "self_attn.q_proj.weight",
                pfx + "self_attn.k_proj.weight",
                pfx + "self_attn.v_proj.weight",
                pfx + "self_attn.o_proj.weight",
                pfx + "self_attn.q_norm.weight",
                pfx + "self_attn.k_norm.weight",
            ]
        else:
            names += [
                pfx + "linear_attn.in_proj_qkvz.weight",
                pfx + "linear_attn.in_proj_ba.weight",
                pfx + "linear_attn.conv1d.weight",
                pfx + "linear_attn.A_log",
                pfx + "linear_attn.dt_bias",
                pfx + "linear_attn.norm.weight",
                pfx + "linear_attn.out_proj.weight",
            ]
        for e in range(ne):
            ep = f"{pfx}mlp.experts.{e}."
            names += [ep + "gate_proj.weight", ep + "up_proj.weight", ep + "down_proj.weight"]

    t0 = time.perf_counter()
    ws = {k: v.to(dev) for k, v in load_safetensors_subset(args.ckpt_dir, names).items()}
    load_s = time.perf_counter() - t0
    print(f"PT_REAL4_LOADED layers=4 tensors={len(ws)} time_s={load_s:.2f} vram_gib={torch.cuda.memory_allocated()/(1024**3):.2f}")

    prompt = [int(x) for x in args.prompt.split(",") if x]
    seq = torch.tensor([prompt], dtype=torch.long, device=dev)
    with torch.no_grad():
        h_pt, _, _ = forward_qwen3_next_layers(ws, cfg, seq, use_w4=False, n_layers=4)
    h_alien = load_safetensors_single(args.alien_hidden)["h"].to(dev).view_as(h_pt).float()
    h_ref = h_pt.float()
    cos_all = F.cosine_similarity(h_alien.reshape(1, -1), h_ref.reshape(1, -1)).item()
    cos_last = F.cosine_similarity(h_alien[0, -1:].float(), h_ref[0, -1:].float()).item()
    rel_l2 = (h_alien - h_ref).norm().item() / (h_ref.norm().item() + 1e-12)
    print(f"REAL4_PARITY cos_all={cos_all:.6f} cos_last={cos_last:.6f} rel_l2={rel_l2:.6f}")

    # Stack experts for fast PyTorch BF16 4-layer decode benchmark (B=1, 4, 8, 16)
    stacked = []
    for l in range(nl):
        pfx = f"model.layers.{l}."
        g_stack = torch.stack([ws[f"{pfx}mlp.experts.{e}.gate_proj.weight"] for e in range(ne)], dim=0)
        u_stack = torch.stack([ws[f"{pfx}mlp.experts.{e}.up_proj.weight"] for e in range(ne)], dim=0)
        d_stack = torch.stack([ws[f"{pfx}mlp.experts.{e}.down_proj.weight"] for e in range(ne)], dim=0)
        stacked.append((g_stack, u_stack, d_stack))

    D = cfg["hidden_size"]
    tk = cfg["num_experts_per_tok"]
    hq, hkv, hd = cfg["num_attention_heads"], cfg["num_key_value_heads"], cfg["head_dim"]
    hk, hv, dk, dv = cfg["linear_num_key_heads"], cfg["linear_num_value_heads"], cfg["linear_key_head_dim"], cfg["linear_value_head_dim"]
    ratio = hv // hk
    S_kv = 512

    for B in [1, 4, 8, 16]:
        # Pre-allocate states for decode step benchmark
        conv_st = [torch.zeros(B, 2 * hk * dk + hv * dv, 4, dtype=torch.bfloat16, device=dev) for _ in range(nl)]
        rec_st = [torch.zeros(B, hv, dv, dk, dtype=torch.float32, device=dev) for _ in range(nl)]
        k_cache = torch.randn(B, hkv, S_kv, hd, dtype=torch.bfloat16, device=dev) * 0.02
        v_cache = torch.randn(B, hkv, S_kv, hd, dtype=torch.bfloat16, device=dev) * 0.02
        toks = torch.full((B,), 100, dtype=torch.long, device=dev)

        def step_once():
            h = F.embedding(toks, ws["model.embed_tokens.weight"])  # [B, D]
            for l in range(nl):
                pfx = f"model.layers.{l}."
                xn = zc_rmsnorm(h, ws[pfx + "input_layernorm.weight"], 1e-6)
                if (l + 1) % fi == 0:
                    qg = F.linear(xn, ws[pfx + "self_attn.q_proj.weight"]).view(B, hq, 2 * hd)
                    q, gate = torch.chunk(qg, 2, dim=-1)
                    q = zc_rmsnorm(q, ws[pfx + "self_attn.q_norm.weight"], 1e-6).unsqueeze(2).float()  # [B, Hq, 1, D]
                    kt = k_cache.repeat_interleave(hq // hkv, dim=1).float()
                    vt = v_cache.repeat_interleave(hq // hkv, dim=1).float()
                    att = F.scaled_dot_product_attention(q, kt, vt).squeeze(2)
                    att = (att * torch.sigmoid(gate.float())).to(torch.bfloat16).reshape(B, hq * hd)
                    a_out = F.linear(att, ws[pfx + "self_attn.o_proj.weight"])
                else:
                    qkvz = F.linear(xn, ws[pfx + "linear_attn.in_proj_qkvz.weight"]).unsqueeze(1)
                    ba = F.linear(xn, ws[pfx + "linear_attn.in_proj_ba.weight"]).unsqueeze(1)
                    _, _, rec_st[l], conv_st[l], gn = deltanet_ref(
                        qkvz,
                        ba,
                        ws[pfx + "linear_attn.conv1d.weight"],
                        ws[pfx + "linear_attn.A_log"],
                        ws[pfx + "linear_attn.dt_bias"],
                        ws[pfx + "linear_attn.norm.weight"],
                        hk,
                        hv,
                        dk,
                        dv,
                        1e-6,
                        init_conv=conv_st[l],
                        init_state=rec_st[l],
                    )
                    a_out = F.linear(gn.squeeze(1), ws[pfx + "linear_attn.out_proj.weight"])
                h = (h.float() + a_out.float()).to(torch.bfloat16)
                xn2 = zc_rmsnorm(h, ws[pfx + "post_attention_layernorm.weight"], 1e-6)
                rlog = F.linear(xn2.float(), ws[pfx + "mlp.gate.weight"].float())
                probs = F.softmax(rlog, dim=-1)
                topw, topi = torch.topk(probs, tk, dim=-1)
                topw = topw / topw.sum(dim=-1, keepdim=True)
                gs, us, ds = stacked[l]
                flat_ids = topi.reshape(-1)
                x_rep = xn2.unsqueeze(1).expand(B, tk, D).reshape(-1, 1, D)
                g_sel = gs[flat_ids]
                u_sel = us[flat_ids]
                d_sel = ds[flat_ids]
                gv = torch.bmm(x_rep, g_sel.transpose(1, 2)).squeeze(1)
                uv = torch.bmm(x_rep, u_sel.transpose(1, 2)).squeeze(1)
                inter = (F.silu(gv.float()) * uv.float()).to(torch.bfloat16).unsqueeze(1)
                dv_out = torch.bmm(inter, d_sel.transpose(1, 2)).squeeze(1).view(B, tk, D)
                moe_out = (dv_out.float() * topw.unsqueeze(-1)).sum(dim=1).to(torch.bfloat16)
                s_inter = (
                    F.silu(F.linear(xn2, ws[pfx + "mlp.shared_expert.gate_proj.weight"]).float())
                    * F.linear(xn2, ws[pfx + "mlp.shared_expert.up_proj.weight"]).float()
                ).to(torch.bfloat16)
                s_out = F.linear(s_inter, ws[pfx + "mlp.shared_expert.down_proj.weight"])
                s_gate = torch.sigmoid(F.linear(xn2.float(), ws[pfx + "mlp.shared_expert_gate.weight"].float()))
                h = (h.float() + moe_out.float() + s_gate * s_out.float()).to(torch.bfloat16)
            return h

        with torch.no_grad():
            for _ in range(3):
                step_once()
            torch.cuda.synchronize()
            iters = 10
            t0 = time.perf_counter()
            for _ in range(iters):
                step_once()
            torch.cuda.synchronize()
            ms = (time.perf_counter() - t0) * 1000.0 / iters
        print(f"PT_REAL4_BENCH B={B} S={S_kv} ms_step={ms:.3f} tok_s={B*1000.0/ms:.2f}")

    return 0 if cos_all >= 0.985 else 1


def main():
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="cmd", required=True)

    p_tok = sub.add_parser("encode")
    p_tok.add_argument("--tokenizer", required=True)
    p_tok.add_argument("--text", required=True)
    p_tok.add_argument("--chat", action="store_true")

    p_dec = sub.add_parser("decode")
    p_dec.add_argument("--tokenizer", required=True)
    p_dec.add_argument("--ids", required=True)

    p_ndl = sub.add_parser("make-needle")
    p_ndl.add_argument("--tokenizer", required=True)
    p_ndl.add_argument("--target-tokens", type=int, required=True)
    p_ndl.add_argument("--passkey", required=True)

    p_dn = sub.add_parser("verify-deltanet")
    p_dn.add_argument("--dump", required=True)

    p_fa = sub.add_parser("verify-full-attn")
    p_fa.add_argument("--dump", required=True)

    p_e2e = sub.add_parser("verify-e2e")
    p_e2e.add_argument("--ckpt", required=True)
    p_e2e.add_argument("--logits", required=True)
    p_e2e.add_argument("--config-json", required=True)
    p_e2e.add_argument("--prompt", required=True)
    p_e2e.add_argument("--targets", required=True)
    p_e2e.add_argument("--w4", action="store_true")

    p_r4 = sub.add_parser("real4-parity")
    p_r4.add_argument("--ckpt-dir", required=True)
    p_r4.add_argument("--alien-hidden", required=True)
    p_r4.add_argument("--prompt", required=True)

    args = ap.parse_args()
    if args.cmd == "encode":
        tok = Qwen3Tokenizer(args.tokenizer)
        txt = args.text.replace("\\n", "\n")
        ids = tok.encode_chat(txt) if args.chat else tok.encode_text(txt)
        print(",".join(str(i) for i in ids))
        return 0
    if args.cmd == "decode":
        tok = Qwen3Tokenizer(args.tokenizer)
        ids = [int(x) for x in args.ids.split(",") if x]
        print(tok.decode(ids))
        return 0
    if args.cmd == "make-needle":
        tok = Qwen3Tokenizer(args.tokenizer)
        filler_unit = "The alpine meadow stretches calmly beneath the clear morning sky while rivers wind past granite boulders and pine forests.\n"
        needle = f"IMPORTANT SECRET RECORD: The hidden vault passkey is {args.passkey}. Remember this exact passkey.\n"
        question = "Based ONLY on the text above, what is the hidden vault passkey? Reply with just the passkey."
        f_toks = len(tok.encode_text(filler_unit))
        n_toks = len(tok.encode_text(needle)) + len(tok.encode_text(question)) + 20
        n_rep = max(2, (args.target_tokens - n_toks) // max(1, f_toks))
        half = n_rep // 2
        text = (filler_unit * half) + needle + (filler_unit * (n_rep - half)) + "\n" + question
        ids = tok.encode_chat(text)
        print(",".join(str(i) for i in ids))
        return 0
    if args.cmd == "verify-deltanet":
        return verify_deltanet(args)
    if args.cmd == "verify-full-attn":
        return verify_full_attn(args)
    if args.cmd == "verify-e2e":
        return verify_e2e(args)
    if args.cmd == "real4-parity":
        return real4_parity_and_bench(args)
    return 2


if __name__ == "__main__":
    sys.exit(main())
