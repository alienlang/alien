#!/usr/bin/env python3
"""PyTorch reference oracles for Llama-3 8B and scaled TP=4 serving parity tests.

Modes:
  1. 8B W4A16 parity (--model M --w4 W4 --engine E --config L,D,H,KV,HD,F,V,THETA,EPS --cases N):
     Re-implements the W4A16 Llama-3 forward pass of exp.ml.llama3_serve from the same checkpoint and
     quantized weights, teacher-forces the engine's token stream, checks GPU quantizer bit-identity,
     and prints one line: PARITY_JSON {...}.
  2. Scaled TP=1 fixture oracle (--reference OUT.tsv):
     Runs the deterministic 4-layer scaled Llama-3 W4A16 fixture (dim=1024, 16/4 heads, dh=64,
     ffn=2816, vocab=1024, theta=500000, eps=1e-5) for 10 autoregressive steps from token 1 and
     writes step, sampled token, and all 1024 BF16-rounded logits per line.
  3. Trace comparator (--compare REF.tsv CAND.tsv [--tol 5e-3]):
     Verifies identical tokens and max |logit diff| < tol across all steps, printing
     LLAMA3_TP4_PYTORCH_PARITY PASS on success.

All matmuls run in f32 (TF32 disabled).
"""
import argparse
import json
import math
import struct
import sys

import numpy as np

torch = None
F = None


def init_torch():
    """Import PyTorch with TF32 and reduced-precision BF16 reductions disabled."""
    global torch, F
    if torch is None:
        import torch as _torch
        import torch.nn.functional as _F
        _torch.backends.cuda.matmul.allow_tf32 = False
        _torch.backends.cudnn.allow_tf32 = False
        _torch.backends.cuda.matmul.allow_bf16_reduced_precision_reduction = False
        torch = _torch
        F = _F


DT = {"F32": (np.float32, 4), "I32": (np.int32, 4), "U32": (np.uint32, 4), "BF16": (np.uint16, 2),
      "F16": (np.float16, 2), "U8": (np.uint8, 1), "I64": (np.int64, 8)}


def read_safetensors(path, dev):
    """Minimal strict-enough safetensors reader returning {name: torch tensor} (bf16 kept as bf16)."""
    with open(path, "rb") as f:
        raw = f.read()
    (hlen,) = struct.unpack("<Q", raw[:8])
    header = json.loads(raw[8:8 + hlen])
    data = memoryview(raw)[8 + hlen:]
    out = {}
    for name, info in header.items():
        if name == "__metadata__":
            continue
        npdt, es = DT[info["dtype"]]
        b, e = info["data_offsets"]
        arr = np.frombuffer(data[b:e], dtype=npdt).reshape(info["shape"])
        t = torch.from_numpy(arr.copy())
        if info["dtype"] == "BF16":
            t = t.view(torch.bfloat16)
        elif info["dtype"] == "U32":
            t = t.view(torch.int32)
        out[name] = t.to(dev)
    return out


def unpack_codes(words, k):
    """u32 [N, K/8] (low nibble first) -> int64 codes [N, K]."""
    w = words.to(torch.int64) & 0xFFFFFFFF
    shifts = torch.arange(8, device=w.device, dtype=torch.int64) * 4
    nib = (w.unsqueeze(-1) >> shifts) & 15
    return nib.reshape(w.shape[0], -1)[:, :k]


def quantize_ref(w_bf16, group=128):
    """GPU quantizer semantics in torch: per-group f32 scale = amax / 7, codes = clamp(rint(w/s), -8, 7) + 8."""
    w = w_bf16.float()
    n, k = w.shape
    g = w.reshape(n, k // group, group)
    amax = g.abs().amax(-1)
    scale = amax / torch.tensor(7.0, device=w.device)
    q = torch.where(scale.unsqueeze(-1) > 0, torch.round(g / scale.unsqueeze(-1)), torch.zeros_like(g))
    q = q.clamp(-8, 7) + 8
    return q.reshape(n, k).to(torch.int64), scale


def rope_tables(p, half, theta, dev):
    """Build f32 cos/sin RoPE tables [p, half] from f64 inverse frequencies."""
    j = torch.arange(half, dtype=torch.float64)
    inv = theta ** (-(2.0 * j) / (2.0 * half))
    ang = torch.arange(p, dtype=torch.float64).unsqueeze(1) * inv.unsqueeze(0)
    return torch.cos(ang).float().to(dev), torch.sin(ang).float().to(dev)


def rmsnorm_f32(t, w, eps):
    """t: f32 [.., D] (unrounded), w: bf16 [D] -> bf16."""
    inv = torch.rsqrt(t.pow(2).mean(-1, keepdim=True) + eps)
    return (t * inv * w.float()).bfloat16()


def rope(x, cos, sin):
    """x bf16 [T, H, hd], cos/sin f32 [T, half] -> bf16 (NeoX / rotate_half)."""
    half = x.shape[-1] // 2
    xf = x.float()
    x1, x2 = xf[..., :half], xf[..., half:]
    c, s = cos.unsqueeze(1), sin.unsqueeze(1)
    return torch.cat([x1 * c - x2 * s, x1 * s + x2 * c], -1).bfloat16()


def attention_fa2(q, k, v):
    """Causal prefill attention with FlashAttention-2 forward numerics (32-key blocks): per block
    P = exp(S - running max) in f32, rounded to bf16 for the P.V tensor-core product, row sums of the unrounded
    f32 P, O rescaled by exp(m_old - m_new), final O / l rounded to bf16."""
    hq, hkv = q.shape[1], k.shape[1]
    rep = hq // hkv
    kf = k.float().repeat_interleave(rep, dim=1)
    vf = v.float().repeat_interleave(rep, dim=1)
    tq, tk = q.shape[0], k.shape[0]
    s = torch.einsum("qhd,khd->hqk", q.float(), kf) * (1.0 / math.sqrt(q.shape[-1]))
    qi = torch.arange(tq, device=q.device).unsqueeze(1)
    m = torch.full((hq, tq, 1), float("-inf"), device=q.device)
    l = torch.zeros((hq, tq, 1), device=q.device)
    o = torch.zeros((hq, tq, q.shape[-1]), device=q.device)
    for b0 in range(0, tk, 32):
        b1 = min(tk, b0 + 32)
        sb = s[:, :, b0:b1]
        kj = torch.arange(b0, b1, device=q.device).unsqueeze(0)
        sb = sb.masked_fill(~(kj <= qi).unsqueeze(0), float("-inf"))
        m_new = torch.maximum(m, sb.amax(-1, keepdim=True))
        shift = torch.where(torch.isinf(m_new), torch.zeros_like(m_new), m_new)
        alpha = torch.exp(m - shift)
        p = torch.exp(sb - shift)
        o = o * alpha + torch.einsum("hqk,khd->hqd", p.bfloat16().float(), vf[b0:b1])
        l = l * alpha + p.sum(-1, keepdim=True)
        m = m_new
    inv = torch.where(l == 0, torch.zeros_like(l), 1.0 / l)
    return (o * inv).permute(1, 0, 2).bfloat16()


def attention(q, k, v, causal_offset):
    """q bf16 [Tq, Hq, hd], k/v bf16 [Tk, Hkv, hd]; query i sees keys j <= i + causal_offset."""
    hq, hkv = q.shape[1], k.shape[1]
    rep = hq // hkv
    kf = k.float().repeat_interleave(rep, dim=1)
    vf = v.float().repeat_interleave(rep, dim=1)
    s = torch.einsum("qhd,khd->hqk", q.float(), kf) / math.sqrt(q.shape[-1])
    tq, tk = q.shape[0], k.shape[0]
    mask = torch.arange(tk, device=q.device).unsqueeze(0) <= (torch.arange(tq, device=q.device).unsqueeze(1) + causal_offset)
    s = s.masked_fill(~mask.unsqueeze(0), float("-inf"))
    p = torch.softmax(s, -1)
    return torch.einsum("hqk,khd->qhd", p, vf).bfloat16()


class Ref:
    """Reference W4A16 Llama-3 forward engine matching exp.ml.llama3_serve numerics."""

    def __init__(self, model, w4, cfg, dev):
        """Unpack quantized layer weights and build RoPE tables on device."""
        (self.L, self.D, self.H, self.KV, self.HD, self.F, self.V, self.theta, self.eps) = cfg
        self.m = model
        self.dev = dev
        self.w_dec = {}   # f32 exact (q-8)*s
        self.w_pre = {}   # bf16 rounded
        for l in range(self.L):
            for p, k in (("qkv", self.D), ("o", self.H * self.HD), ("gu", self.D), ("down", self.F)):
                codes = unpack_codes(w4["l%d.%s.codes" % (l, p)], k)
                sc = w4["l%d.%s.scales" % (l, p)].float()
                wf = (codes - 8).float() * sc.repeat_interleave(128, dim=1)
                self.w_dec[(l, p)] = wf
                self.w_pre[(l, p)] = wf.bfloat16()
        self.cos, self.sin = rope_tables(8192, self.HD // 2, self.theta, dev)

    def lname(self, l, s):
        """Look up a layer tensor from the loaded safetensors dictionary."""
        return self.m["model.layers.%d.%s" % (l, s)]

    def forward(self, ids, kv, start, prefill):
        """ids: list of tokens at positions start..; kv: per-layer [k, v] bf16 lists (extended in place)."""
        t = len(ids)
        W = self.w_pre if prefill else self.w_dec
        h = self.m["model.embed_tokens.weight"][torch.tensor(ids, device=self.dev)]  # bf16 [T, D]
        hf = h.float()
        xn = rmsnorm_f32(hf, self.lname(0, "input_layernorm.weight"), self.eps)
        pos = torch.arange(start, start + t, device=self.dev)
        cos, sin = self.cos[pos], self.sin[pos]
        qd, kvd = self.H * self.HD, self.KV * self.HD
        for l in range(self.L):
            qkv = (xn.float() @ W[(l, "qkv")].float().t()).bfloat16()
            q = rope(qkv[:, :qd].reshape(t, self.H, self.HD), cos, sin)
            k = rope(qkv[:, qd:qd + kvd].reshape(t, self.KV, self.HD), cos, sin)
            v = qkv[:, qd + kvd:].reshape(t, self.KV, self.HD)
            kv[l][0] = k if kv[l][0] is None else torch.cat([kv[l][0], k], 0)
            kv[l][1] = v if kv[l][1] is None else torch.cat([kv[l][1], v], 0)
            if prefill and start == 0:
                a = attention_fa2(q, k, v).reshape(t, qd)
            else:
                a = attention(q, kv[l][0], kv[l][1], start).reshape(t, qd)
            if prefill:
                proj = (a.float() @ W[(l, "o")].float().t()).bfloat16()
                s1 = proj.float() + h.float()
            else:
                s1 = (a.float() @ W[(l, "o")].t()) + h.float()
            h2 = s1.bfloat16()
            xn = rmsnorm_f32(s1 if prefill else h2.float(), self.lname(l, "post_attention_layernorm.weight"), self.eps)
            gu = (xn.float() @ W[(l, "gu")].float().t()).bfloat16()
            act = F.silu(gu[:, :self.F]) * gu[:, self.F:]
            if prefill:
                dn = (act.float() @ W[(l, "down")].float().t()).bfloat16()
                s2 = dn.float() + h2.float()
            else:
                s2 = (act.float() @ W[(l, "down")].t()) + h2.float()
            h = s2.bfloat16()
            nw = self.lname(l + 1, "input_layernorm.weight") if l + 1 < self.L else self.m["model.norm.weight"]
            xn = rmsnorm_f32(s2 if prefill else h.float(), nw, self.eps)
        return xn.float() @ self.m["lm_head.weight"].float().t()   # f32 [T, V]


def tp4_fixture_codes(rows, cols, seed):
    """Compute signed INT4 codes [-8, 7] for one deterministic scaled TP=4 fixture matrix.

    Matches alien_llama3_fill_words in ext/ml/rt_cuda_llama3_tp4_kernels.h: each u32 word
    holds 8 low-nibble-first unsigned INT4 codes centered at 8.
    """
    nwords = cols // 8
    r = np.arange(rows, dtype=np.uint32)[:, None]
    w = np.arange(nwords, dtype=np.uint32)[None, :]
    with np.errstate(over="ignore"):
        a = r * np.uint32(0x9E3779B9)
        b = w * np.uint32(0x85EBCA6B)
        h = np.uint32(seed) ^ a ^ b
        h = (h ^ (h >> np.uint32(16))) * np.uint32(0x7FEB352D)
        h = (h ^ (h >> np.uint32(15))) * np.uint32(0x846CA68B)
        h = h ^ (h >> np.uint32(16))
    shifts = (np.arange(8, dtype=np.uint32) * np.uint32(4))[None, None, :]
    return ((h[:, :, None] >> shifts) & np.uint32(0xF)).reshape(rows, cols).astype(np.int32) - 8


def tp4_fixture_matrix(rows, cols, seed, scale, dev):
    """Materialize one deterministic scaled TP=4 fixture matrix [rows, cols] in f32."""
    codes = tp4_fixture_codes(rows, cols, seed)
    mat = torch.from_numpy(codes.astype(np.float32) * float(scale))
    return mat.to(dev)


def run_tp4_reference(out_path, steps=10, start_token=1):
    """Generate the independent TP=1 PyTorch oracle trace for the scaled Llama-3 fixture."""
    init_torch()
    layers, dim, heads, kv_heads, ffn, vocab, dh = 4, 1024, 16, 4, 2816, 1024, 64
    theta, eps = 500000.0, 1e-5
    dev = "cuda" if torch.cuda.is_available() else "cpu"
    ones = torch.ones((dim,), dtype=torch.bfloat16, device=dev)
    embed = tp4_fixture_matrix(vocab, dim, 101, 1.0 / 64.0, dev).bfloat16()
    head = tp4_fixture_matrix(vocab, dim, 102, 1.0 / 1024.0, dev)
    w_scale = 1.0 / 512.0
    layer_w = []
    for i in range(layers):
        base = 1000 + 7 * i
        layer_w.append((
            tp4_fixture_matrix(heads * dh, dim, base + 0, w_scale, dev),
            tp4_fixture_matrix(kv_heads * dh, dim, base + 1, w_scale, dev),
            tp4_fixture_matrix(kv_heads * dh, dim, base + 2, w_scale, dev),
            tp4_fixture_matrix(dim, heads * dh, base + 3, w_scale, dev),
            tp4_fixture_matrix(ffn, dim, base + 4, w_scale, dev),
            tp4_fixture_matrix(ffn, dim, base + 5, w_scale, dev),
            tp4_fixture_matrix(dim, ffn, base + 6, w_scale, dev),
        ))
    cos, sin = rope_tables(steps + 4, dh // 2, theta, dev)
    kv = [[None, None] for _ in range(layers)]
    tok = int(start_token)
    rows = []
    with torch.no_grad():
        for step in range(steps):
            x = embed[tok:tok + 1]  # bf16 [1, dim]
            resid = None
            down = None
            c_row = cos[step:step + 1]
            s_row = sin[step:step + 1]
            for i in range(layers):
                wq, wk, wv, wo, wg, wu, wd = layer_w[i]
                if i == 0:
                    xn = rmsnorm_f32(x.float(), ones, eps)
                else:
                    s_in = resid.float() + down.float()
                    x = s_in.bfloat16()
                    xn = rmsnorm_f32(s_in, ones, eps)
                q = rope((xn.float() @ wq.t()).bfloat16().reshape(1, heads, dh), c_row, s_row)
                k = rope((xn.float() @ wk.t()).bfloat16().reshape(1, kv_heads, dh), c_row, s_row)
                v = (xn.float() @ wv.t()).bfloat16().reshape(1, kv_heads, dh)
                kv[i][0] = k if kv[i][0] is None else torch.cat([kv[i][0], k], 0)
                kv[i][1] = v if kv[i][1] is None else torch.cat([kv[i][1], v], 0)
                att = attention(q, kv[i][0], kv[i][1], step).reshape(1, heads * dh)
                attn_out = (att.float() @ wo.t()).bfloat16()
                s_mid = x.float() + attn_out.float()
                resid = s_mid.bfloat16()
                xn = rmsnorm_f32(s_mid, ones, eps)
                gate = (xn.float() @ wg.t()).bfloat16()
                up = (xn.float() @ wu.t()).bfloat16()
                act = (F.silu(gate.float()) * up.float()).bfloat16()
                down = (act.float() @ wd.t()).bfloat16()
            xn = rmsnorm_f32(resid.float() + down.float(), ones, eps)
            logits = (xn.float() @ head.t()).bfloat16().float().reshape(-1)
            tok = int(logits.argmax())
            cols = [str(step), str(tok)] + [repr(float(v)) for v in logits.tolist()]
            rows.append("\t".join(cols))
    with open(out_path, "w", encoding="utf-8") as f:
        f.write("\n".join(rows) + "\n")
    print(f"LLAMA3_TP4_REFERENCE_OK steps={steps} dev={dev} out={out_path}")
    return 0


def parse_trace_tsv(path):
    """Parse a step/token/logits TSV trace into a list of (step, token, logits_array)."""
    out = []
    with open(path, "r", encoding="utf-8") as f:
        for lineno, raw in enumerate(f, 1):
            line = raw.strip()
            if not line:
                continue
            parts = line.split("\t")
            if len(parts) < 3:
                raise ValueError(f"{path}:{lineno}: expected step, token, and logits")
            step = int(parts[0])
            tok = int(parts[1])
            vals = np.array([float(x) for x in parts[2:]], dtype=np.float64)
            if not np.all(np.isfinite(vals)):
                raise ValueError(f"{path}:{lineno}: non-finite logit value")
            out.append((step, tok, vals))
    return out


def run_tp4_compare(ref_path, cand_path, tol):
    """Compare two TP4 TSV traces for identical tokens and max |logit diff| < tol."""
    ref = parse_trace_tsv(ref_path)
    cand = parse_trace_tsv(cand_path)
    if len(ref) == 0 or len(ref) != len(cand):
        print(f"LLAMA3_TP4_PYTORCH_PARITY FAIL: row count mismatch ref={len(ref)} cand={len(cand)}", file=sys.stderr)
        return 1
    worst = 0.0
    worst_loc = (0, 0)
    for (rs, rt, rl), (cs, ct, cl) in zip(ref, cand):
        if rs != cs or rl.shape != cl.shape:
            print(f"LLAMA3_TP4_PYTORCH_PARITY FAIL: schema mismatch step {rs}/{cs} len {rl.shape}/{cl.shape}",
                  file=sys.stderr)
            return 1
        if rt != ct:
            print(f"LLAMA3_TP4_PYTORCH_PARITY FAIL: step {rs} token mismatch ref={rt} cand={ct}", file=sys.stderr)
            return 1
        diff = np.abs(rl - cl)
        idx = int(np.argmax(diff))
        mad = float(diff[idx])
        if mad > worst:
            worst = mad
            worst_loc = (rs, idx)
    if worst >= tol:
        print(
            f"LLAMA3_TP4_PYTORCH_PARITY FAIL: max_abs_diff={worst:.6g} >= tol={tol:.6g} "
            f"at step={worst_loc[0]} vocab={worst_loc[1]}",
            file=sys.stderr,
        )
        return 1
    print(
        f"LLAMA3_TP4_PYTORCH_PARITY PASS steps={len(ref)} max_abs_diff={worst:.6g} "
        f"tol={tol:.6g} worst_step={worst_loc[0]} worst_vocab={worst_loc[1]}"
    )
    return 0


def run_8b_parity(a):
    """Verify 8B W4A16 engine quantizer codes, teacher-forced logits, and sampled tokens."""
    init_torch()
    dev = "cuda"
    c = a.config.split(",")
    cfg = tuple(int(x) for x in c[:7]) + (float(c[7]), float(c[8]))
    model = read_safetensors(a.model, dev)
    w4 = read_safetensors(a.w4, dev)
    eng = read_safetensors(a.engine, dev)
    # Independent check of the GPU quantizer.
    qmis, smis, qtot = 0, 0, 0
    L, D, H, KV, HD, FF = cfg[:6]
    for l in range(L):
        mats = {
            "qkv": torch.cat([model["model.layers.%d.self_attn.%s_proj.weight" % (l, n)] for n in "qkv"], 0),
            "o": model["model.layers.%d.self_attn.o_proj.weight" % l],
            "gu": torch.cat([model["model.layers.%d.mlp.%s_proj.weight" % (l, n)] for n in ("gate", "up")], 0),
            "down": model["model.layers.%d.mlp.down_proj.weight" % l],
        }
        for p, w in mats.items():
            q, s = quantize_ref(w)
            qe = unpack_codes(w4["l%d.%s.codes" % (l, p)], w.shape[1])
            se = w4["l%d.%s.scales" % (l, p)].float()
            qmis += int((q != qe).sum())
            smis += int((s.view(torch.int32) != se.view(torch.int32)).sum())
            qtot += q.numel()
    ref = Ref(model, w4, cfg, dev)
    report = {"quant_code_mismatch": qmis, "quant_scale_mismatch": smis, "quant_codes": qtot, "cases": []}
    worst = 0.0
    rls, tks = [], []
    for ci in range(a.cases):
        prompt = eng["c%d.prompt" % ci].tolist()
        toks = eng["c%d.tokens" % ci].tolist()
        elog = eng["c%d.logits" % ci].float()
        mode = eng["c%d.mode" % ci].float().tolist()  # [temperature, top_k, top_p]
        kv = [[None, None] for _ in range(cfg[0])]
        with torch.no_grad():
            rlog = [ref.forward(prompt, kv, 0, True)[-1]]
            for i in range(len(toks) - 1):
                rlog.append(ref.forward([toks[i]], kv, len(prompt) + i, False)[-1])
        rl = torch.stack(rlog)
        rls.append(rl)
        tks.append(toks)
        diff = (rl - elog).abs()
        mad = float(diff.max())
        worst = max(worst, mad)
        tok_t = torch.tensor(toks, device=dev)
        exact = rl.argmax(-1) == tok_t
        tied = rl.gather(1, tok_t[:, None])[:, 0] >= rl.max(-1).values - a.tie_tol
        greedy = int((exact | tied).sum())
        ties = int((tied & ~exact).sum())
        in_nuc = 0
        temp, topk, topp = mode
        for i, tk in enumerate(toks):
            if temp <= 0:
                in_nuc += int(int(rl[i].argmax()) == tk)
                continue
            lg = rl[i] / temp
            kk = int(topk) if 0 < topk < lg.numel() else lg.numel()
            vals, idx = torch.topk(lg, kk)
            pr = torch.softmax(vals, -1)
            cum = torch.cumsum(pr, -1)
            keep = int((cum - pr < topp).sum()) if topp < 1 else kk
            # Admissible: the token's reference logit lies within the parity tolerance of the nucleus boundary
            # (ranks of near-equal tail logits may legitimately swap under bf16 rounding differences).
            thr = float(rl[i][idx[max(keep, 1) - 1]])
            in_nuc += int(float(rl[i][tk]) >= thr - a.tol)
        report["cases"].append({"n": len(toks), "max_abs_diff": mad, "argmax_match": greedy, "argmax_ties": ties,
                                "in_nucleus": in_nuc, "temperature": temp,
                                "logit_absmax": float(rl.abs().max())})
    report["max_abs_diff"] = worst
    # Greedy cases 0-2 (L3 GEMM engine) and 3-5 (W4T GEMV engine) decode the same prompts: per pair, 0 = identical
    # streams, 1 = first divergence at an exact reference tie (both tokens within tie_tol of the reference maximum
    # given the shared prefix), -1 = any other divergence.
    cross = []
    for i in range(min(3, len(tks) - 3)):
        u, w = tks[i], tks[i + 3]
        p = next((j for j in range(min(len(u), len(w))) if u[j] != w[j]), None)
        if p is None:
            cross.append(0 if len(u) == len(w) else -1)
            continue
        top = float(rls[i][p].max())
        cross.append(1 if min(float(rls[i][p][u[p]]), float(rls[i][p][w[p]])) >= top - a.tie_tol else -1)
    report["cross_path_pairs"] = len(cross)
    report["cross_path_ties"] = sum(1 for c in cross if c == 1)
    report["cross_path_bad"] = sum(1 for c in cross if c < 0)
    print("PARITY_JSON " + json.dumps(report))
    return 0


def main():
    """Dispatch CLI arguments to TP4 reference, TP4 compare, or 8B parity mode."""
    ap = argparse.ArgumentParser()
    ap.add_argument("--reference", default=None, help="Write scaled TP=1 fixture oracle TSV")
    ap.add_argument("--compare", nargs=2, metavar=("REF", "CAND"), default=None,
                    help="Compare two TP4 TSV traces (identical tokens, max |diff| < tol)")
    ap.add_argument("--steps", type=int, default=10)
    ap.add_argument("--start-token", type=int, default=1)
    ap.add_argument("--model", default=None)
    ap.add_argument("--w4", default=None)
    ap.add_argument("--engine", default=None)
    ap.add_argument("--config", default=None)
    ap.add_argument("--cases", type=int, default=None)
    ap.add_argument("--tol", type=float, default=None)
    # Greedy ties: a token whose reference logit is within tie_tol of the reference maximum is an exact tie at
    # the engine's precision (logits are bf16-resolution, ulp 2^-7 near 1.0), so either choice is correct.
    ap.add_argument("--tie-tol", type=float, default=2e-3)
    a = ap.parse_args()
    if a.reference is not None:
        return run_tp4_reference(a.reference, steps=a.steps, start_token=a.start_token)
    if a.compare is not None:
        tol = 5e-3 if a.tol is None else a.tol
        return run_tp4_compare(a.compare[0], a.compare[1], tol)
    if not all([a.model, a.w4, a.engine, a.config]) or a.cases is None:
        ap.error("specify --reference, --compare, or (--model --w4 --engine --config --cases)")
    if a.tol is None:
        a.tol = 2e-2
    return run_8b_parity(a)


if __name__ == "__main__":
    sys.exit(main())
