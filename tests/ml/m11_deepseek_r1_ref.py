#!/usr/bin/env python3
"""Independent NumPy reference for tests/ml/m11_deepseek_r1_671b_test.aln (DeepSeek-V3 / R1 MLA + sigmoid-grouped MoE).

Subcommands (numpy only; safetensors are read and written by hand):
  make DIR [--seed N] [--dense] tiny DeepSeek-V3-format checkpoint: config.json, model.safetensors (BF16 attention /
                                dense / shared expert / router, F32 e_score_correction_bias, compressed-tensors
                                pack-quantized INT4 group-128 routed experts) and prompt.json; --dense: 2 dense layers
                                (MLA + SwiGLU only, no routing) for strict tensor-parallel parity
  check DIR TRACE [--kv-fp8] [--route-eps E]
                                teacher-forced reference forward over the engine's trace (prompt + generated tokens):
                                every step's logits within --tol (max abs diff) and every chosen token within 2 * tol
                                of the reference argmax. The reference is the naive (materialized K / V, unabsorbed)
                                MLA in float64 from the exact checkpoint values (no intermediate rounding).
                                --kv-fp8 stores c_kv like the FP8 latent cache (E4M3, power-of-two row scales);
                                --route-eps widens the near-tie routing allowance (default 0.01).
  unpack CKPT LAYER EXPERT I0 I GOT.safetensors
                                compressed-tensors reference dequantization (q - 8) * scale of expert EXPERT's gate|up
                                rows [I0, I0 + I) and down columns [I0, I0 + I) vs the engine's DS_W4_UNPACK_F32 output
                                (tensors "gu" [2I, D] and "dn" [D, I]); requires max_abs_err == 0.0
  assemble OUT SLICE0 .. SLICEn-1
                                joins W vocab-parallel trace slices (STEP k tok logits-slice) into one full trace;
                                requires identical tokens on every rank
  compare A B [--tol T]         two traces: identical tokens and logits within T (single GPU vs TP)
  router-make OUT.safetensors / router-check IN.safetensors GOT.safetensors
                                random 64 x 256 logits + bias (DeepSeek-R1 geometry: 8 groups, top-4 groups, top-8) and
                                the exact noaux_tc selection / weight check of the engine's DS_ROUTE output
"""
import json
import math
import os
import struct
import sys

import numpy as np

# ---------------------------------------------------------------------------
# safetensors I/O
# ---------------------------------------------------------------------------

DT = {"BF16": (np.uint16, 2), "F32": (np.float32, 4), "I32": (np.int32, 4), "I64": (np.int64, 8), "U32": (np.uint32, 4)}


def st_write(path, tensors):
    """tensors: list of (name, dtype_name, ndarray)."""
    header, off, blobs = {}, 0, []
    for name, dt, arr in tensors:
        b = np.ascontiguousarray(arr).tobytes()
        header[name] = {"dtype": dt, "shape": list(arr.shape), "data_offsets": [off, off + len(b)]}
        off += len(b)
        blobs.append(b)
    h = json.dumps(header, separators=(",", ":")).encode()
    h += b" " * ((8 - len(h) % 8) % 8)
    with open(path, "wb") as f:
        f.write(struct.pack("<Q", len(h)))
        f.write(h)
        for b in blobs:
            f.write(b)


class StFile:
    def __init__(self, path):
        self.f = open(path, "rb")
        n = struct.unpack("<Q", self.f.read(8))[0]
        self.h = json.loads(self.f.read(n))
        self.base = 8 + n

    def get(self, name):
        m = self.h[name]
        dt, size = DT[m["dtype"]]
        b, e = m["data_offsets"]
        self.f.seek(self.base + b)
        a = np.frombuffer(self.f.read(e - b), dtype=dt).reshape(m["shape"])
        return a


class Ckpt:
    """A single model.safetensors or an index of shards."""

    def __init__(self, d):
        idx = os.path.join(d, "model.safetensors.index.json")
        self.files = {}
        if os.path.exists(idx):
            self.map = json.load(open(idx))["weight_map"]
            self.dir = d
        else:
            one = StFile(os.path.join(d, "model.safetensors"))
            self.map = {k: "model.safetensors" for k in one.h if k != "__metadata__"}
            self.files["model.safetensors"] = one
            self.dir = d

    def get(self, name):
        fn = self.map[name]
        if fn not in self.files:
            self.files[fn] = StFile(os.path.join(self.dir, fn))
        return self.files[fn].get(name)


def bf16_bits(x):
    """float64/float32 array -> bf16 bit patterns (round to nearest even from float32)."""
    f = np.asarray(x, dtype=np.float32)
    u = f.view(np.uint32).astype(np.uint64)
    r = (u + 0x7FFF + ((u >> 16) & 1)) >> 16
    return r.astype(np.uint16)


def bf2f(bits):
    return (bits.astype(np.uint32) << 16).view(np.float32).astype(np.float64)


def bf(x):
    return bf2f(bf16_bits(x))


# ---------------------------------------------------------------------------
# Compressed-tensors pack-quantized INT4 (symmetric, group 128, zero point 8)
# ---------------------------------------------------------------------------

def ct_quantize(w):
    """w [N, K] float -> (packed int32 [N, K/8], scale bf16 bits [N, K/128]) like llm-compressor's minmax observer."""
    n, k = w.shape
    g = w.reshape(n, k // 128, 128)
    amax = np.abs(g).max(axis=2)
    scale_bits = bf16_bits(np.maximum(amax / 7.5, 1e-8))
    scale = bf2f(scale_bits)
    q = np.clip(np.rint(g / scale[:, :, None]), -8, 7).astype(np.int64).reshape(n, k)
    u = (q + 8).astype(np.uint32).reshape(n, k // 8, 8)
    packed = np.zeros((n, k // 8), dtype=np.uint32)
    for i in range(8):
        packed |= u[:, :, i] << np.uint32(4 * i)
    return packed.view(np.int32), scale_bits


def ct_dequant(packed, scale_bits):
    """Reference unpack of compressed-tensors pack_to_int32: column 8w + i lives in nibble i of word w."""
    p = packed.view(np.uint32)
    n, kw = p.shape
    nib = np.stack([(p >> np.uint32(4 * i)) & np.uint32(15) for i in range(8)], axis=2).reshape(n, kw * 8)
    q = nib.astype(np.float64) - 8.0
    scale = bf2f(scale_bits.view(np.uint16)) if scale_bits.dtype != np.float64 else scale_bits
    return q * np.repeat(scale, 128, axis=1)


# ---------------------------------------------------------------------------
# Synthetic checkpoint
# ---------------------------------------------------------------------------

CFG = {
    "architectures": ["DeepseekV3ForCausalLM"], "model_type": "deepseek_v3", "hidden_size": 512,
    "num_hidden_layers": 3, "num_attention_heads": 16, "num_key_value_heads": 16, "q_lora_rank": 256,
    "kv_lora_rank": 512, "qk_nope_head_dim": 128, "qk_rope_head_dim": 64, "v_head_dim": 128,
    "intermediate_size": 1024, "moe_intermediate_size": 1024, "n_routed_experts": 64, "n_shared_experts": 1,
    "num_experts_per_tok": 8, "n_group": 8, "topk_group": 4, "norm_topk_prob": True, "routed_scaling_factor": 2.5,
    "first_k_dense_replace": 1, "moe_layer_freq": 1, "scoring_func": "sigmoid", "topk_method": "noaux_tc",
    "vocab_size": 2048, "rope_theta": 10000, "rms_norm_eps": 1e-06, "hidden_act": "silu",
    "rope_scaling": {"type": "yarn", "factor": 40, "original_max_position_embeddings": 4096, "beta_fast": 32,
                     "beta_slow": 1, "mscale": 1.0, "mscale_all_dim": 1.0},
    "tie_word_embeddings": False, "bos_token_id": 0, "eos_token_id": 1,
}


def make(d, seed, dense=False):
    os.makedirs(d, exist_ok=True)
    c = dict(CFG, num_hidden_layers=2, first_k_dense_replace=2) if dense else CFG
    rng = np.random.default_rng(seed)
    D, H, rq, V = c["hidden_size"], c["num_attention_heads"], c["q_lora_rank"], c["vocab_size"]
    t = []

    def lin(name, n, k, gain=1.0):
        t.append((name, "BF16", bf16_bits(rng.standard_normal((n, k)) * gain / math.sqrt(k))))

    def norm(name, n):
        t.append((name, "BF16", bf16_bits(1.0 + 0.1 * rng.standard_normal(n))))

    t.append(("model.embed_tokens.weight", "BF16", bf16_bits(rng.standard_normal((V, D)))))
    for l in range(c["num_hidden_layers"]):
        p = f"model.layers.{l}."
        norm(p + "input_layernorm.weight", D)
        norm(p + "post_attention_layernorm.weight", D)
        lin(p + "self_attn.q_a_proj.weight", rq, D)
        norm(p + "self_attn.q_a_layernorm.weight", rq)
        lin(p + "self_attn.q_b_proj.weight", H * 192, rq)
        lin(p + "self_attn.kv_a_proj_with_mqa.weight", 576, D)
        norm(p + "self_attn.kv_a_layernorm.weight", 512)
        lin(p + "self_attn.kv_b_proj.weight", H * 256, 512)
        lin(p + "self_attn.o_proj.weight", D, H * 128)
        if l < c["first_k_dense_replace"]:
            F = c["intermediate_size"]
            lin(p + "mlp.gate_proj.weight", F, D)
            lin(p + "mlp.up_proj.weight", F, D)
            lin(p + "mlp.down_proj.weight", D, F)
            continue
        E, I = c["n_routed_experts"], c["moe_intermediate_size"]
        lin(p + "mlp.gate.weight", E, D, 2.0)
        t.append((p + "mlp.gate.e_score_correction_bias", "F32", (0.05 * rng.standard_normal(E)).astype(np.float32)))
        S = I * c["n_shared_experts"]
        lin(p + "mlp.shared_experts.gate_proj.weight", S, D)
        lin(p + "mlp.shared_experts.up_proj.weight", S, D)
        lin(p + "mlp.shared_experts.down_proj.weight", D, S)
        for e in range(E):
            for proj, n, k in (("gate_proj", I, D), ("up_proj", I, D), ("down_proj", D, I)):
                pk, sc = ct_quantize(rng.standard_normal((n, k)) / math.sqrt(k))
                q = p + f"mlp.experts.{e}.{proj}."
                t.append((q + "weight_packed", "I32", pk))
                t.append((q + "weight_scale", "BF16", sc))
                t.append((q + "weight_shape", "I64", np.array([n, k], dtype=np.int64)))
    norm("model.norm.weight", D)
    lin("lm_head.weight", V, D)
    st_write(os.path.join(d, "model.safetensors"), t)
    cfg = dict(c)
    cfg["quantization_config"] = {"format": "pack-quantized", "quant_method": "compressed-tensors",
                                  "config_groups": {"group_0": {"weights": {"num_bits": 4, "group_size": 128,
                                                                            "symmetric": True, "strategy": "group"}}}}
    json.dump(cfg, open(os.path.join(d, "config.json"), "w"), indent=1)
    prompt = [int(x) for x in rng.integers(2, V, size=37)]
    json.dump({"prompt_ids": prompt}, open(os.path.join(d, "prompt.json"), "w"))
    print(f"DS_REF MADE {d} tensors={len(t)} prompt_len={len(prompt)}")


# ---------------------------------------------------------------------------
# Reference forward
# ---------------------------------------------------------------------------

def yarn_tables(P, c):
    """Mirror of rt_ds_yarn_table: f32 inv_freq, f32 angle, f64 cos/sin, mscale ratio, rounded to f32."""
    rs = c.get("rope_scaling") or {}
    half, theta = 32, float(c["rope_theta"])
    factor, orig = float(rs.get("factor", 1.0)), int(rs.get("original_max_position_embeddings", 4096))
    bfast, bslow = float(rs.get("beta_fast", 32)), float(rs.get("beta_slow", 1))
    msc, msa = float(rs.get("mscale", 1.0)), float(rs.get("mscale_all_dim", 0.0))
    dim = 2.0 * half
    lo = max(math.floor(dim * math.log(orig / (bfast * 2 * math.pi)) / (2 * math.log(theta))), 0.0)
    hi = min(math.ceil(dim * math.log(orig / (bslow * 2 * math.pi)) / (2 * math.log(theta))), dim - 1)
    if hi == lo:
        hi += 0.001
    gm = lambda m: 1.0 if factor <= 1 else 0.1 * m * math.log(factor) + 1.0
    cs = gm(msc) / gm(msa)
    j = np.arange(half, dtype=np.float64)
    extra = theta ** (-(2 * j) / dim)
    ramp = np.clip((j - lo) / (hi - lo), 0.0, 1.0)
    inv = (extra / factor * ramp + extra * (1 - ramp)).astype(np.float32)
    ang = (np.arange(P, dtype=np.float32)[:, None] * inv[None, :]).astype(np.float32).astype(np.float64)
    cos = (np.cos(ang) * cs).astype(np.float32).astype(np.float64)
    sin = (np.sin(ang) * cs).astype(np.float32).astype(np.float64)
    m_all = 1.0 if (factor <= 1 or msa == 0) else gm(msa)
    scale = (1.0 / math.sqrt(192)) * m_all * m_all
    return cos, sin, scale


def rmsnorm(x, w, eps):
    return w * (x / np.sqrt((x * x).mean(axis=-1, keepdims=True) + eps))


def rope(x, cos, sin):
    """x [..., S, 64] interleaved pairs; returns the halves layout [even', odd'] (dot products unchanged)."""
    x0, x1 = x[..., 0::2], x[..., 1::2]
    return np.concatenate([x0 * cos - x1 * sin, x1 * cos + x0 * sin], axis=-1)


ROUTE_EPS = 0.01


def route(xr, wr, bias, c, forced=None, stats=None):
    """noaux_tc routing in float64. forced: per-row engine choices; each must equal the reference top-k or differ only
    at a near-tie (every swapped-in expert and its group within ROUTE_EPS of the reference cut), which is recorded in
    stats; the weights are then the reference formula over the forced set."""
    logits = xr @ wr.T
    s = 1.0 / (1.0 + np.exp(-logits))
    E, G, TG, K = c["n_routed_experts"], c["n_group"], c["topk_group"], c["num_experts_per_tok"]
    ids, wts = [], []
    for row in range(s.shape[0]):
        ch = s[row] + bias
        g = ch.reshape(G, E // G)
        gs = np.sort(g, axis=1)[:, -2:].sum(axis=1)
        gsel = sorted(range(G), key=lambda i: (-gs[i], i))[:TG]
        mask = np.full(E, -np.inf)
        for gi in gsel:
            mask[gi * (E // G):(gi + 1) * (E // G)] = 0.0
        cand = ch + mask
        top = sorted(range(E), key=lambda i: (-cand[i], i))[:K]
        if forced is not None and forced[row] is not None:
            f = list(forced[row])
            if set(f) != set(top):
                cut = min(cand[i] for i in top)
                gcut = sorted(gs, reverse=True)[TG - 1]
                gap = max(max(cut - ch[e], gcut - gs[e // (E // G)]) for e in set(f) - set(top))
                stats["flips"] += 1
                stats["worst"] = max(stats["worst"], gap)
            stats["rows"] += 1
            top = f
        w = s[row, top]
        if c["norm_topk_prob"]:
            w = w / (w.sum() + 1e-20)
        ids.append(top)
        wts.append(w * c["routed_scaling_factor"])
    return np.array(ids), np.array(wts)


def silu(g):
    return g / (1.0 + np.exp(-g))


def mlp(x, wg, wu, wd):
    return (silu(x @ wg.T) * (x @ wu.T)) @ wd.T


def experts(x, p, ck, c, bias, forced=None, stats=None):
    """Routed experts from the exact (q - 8) * scale weights; returns the weighted sum."""
    eids, ewts = route(x, bf2f(ck.get(p + "mlp.gate.weight")), bias, c, forced, stats)
    y = np.zeros_like(x)
    cache = {}
    for row in range(x.shape[0]):
        for e, w in zip(eids[row], ewts[row]):
            if e not in cache:
                f = lambda proj: ct_dequant(ck.get(p + f"mlp.experts.{e}.{proj}.weight_packed"),
                                            ck.get(p + f"mlp.experts.{e}.{proj}.weight_scale"))
                cache[e] = (f("gate_proj"), f("up_proj"), f("down_proj"))
            y[row] += w * mlp(x[row:row + 1], *cache[e])[0]
    return y


def kv_fp8(ckv):
    """The FP8 latent cache's values (rt_cuda_mla_fp8.h): each bf16-rounded c_kv row quantized to E4M3 (round to nearest
    even, saturating at 448) with the power-of-two scale 2^e, e the smallest exponent with amax / 2^e <= 448 (clamped to
    [-100, 7])."""
    vals = np.array([(m / 8) * 2.0 ** -6 if e == 0 else (1 + m / 8) * 2.0 ** (e - 7) for e in range(16) for m in range(8)])
    vals = vals[:127]
    r = bf(ckv)
    out = np.zeros_like(r)
    for i, row in enumerate(r):
        am = float(np.abs(row).max())
        if am < 2.0 ** -126:
            e = -100
        else:
            m, ex = np.frexp(np.float32(am))
            e = max(-100, min(7, int(ex) - 1 - 8 + (1 if float(m) * 2 > 1.75 else 0)))
        a = np.abs(row) / 2.0 ** e
        idx = np.clip(np.searchsorted(vals, a), 1, 126)
        lo, hi = vals[idx - 1], vals[idx]
        code = np.where((a - lo > hi - a) | ((a - lo == hi - a) & (idx % 2 == 0)), idx, idx - 1)
        code = np.where(a >= 448.0, 126, code)
        out[i] = np.sign(row) * vals[code] * 2.0 ** e
    return out


KV_FP8 = False
ROUTE_EPS_CHECK = ROUTE_EPS


def forward(ck, c, ids, routes=None, stats=None):
    """Naive (materialized K / V, unabsorbed) DeepSeek-V3 forward in float64 from the exact checkpoint values: bf16
    weights, (q - 8) * scale experts, interleaved YaRN RoPE, noaux_tc routing. Nothing is rounded, so the check
    measures the engine's whole bf16-storage error (on the fixture the HF-style reference that rounds every op to bf16
    sits about 3x further from this float64 forward than the engine does)."""
    D, H, eps = c["hidden_size"], c["num_attention_heads"], c["rms_norm_eps"]
    S = len(ids)
    W = lambda n: bf2f(ck.get(n))
    cos, sin, scale = yarn_tables(S, c)
    h = W("model.embed_tokens.weight")[ids]
    mask = np.triu(np.full((S, S), -np.inf), 1)
    for l in range(c["num_hidden_layers"]):
        p = f"model.layers.{l}."
        x = rmsnorm(h, W(p + "input_layernorm.weight"), eps)
        qa = rmsnorm(x @ W(p + "self_attn.q_a_proj.weight").T, W(p + "self_attn.q_a_layernorm.weight"), eps)
        q = (qa @ W(p + "self_attn.q_b_proj.weight").T).reshape(S, H, 192).transpose(1, 0, 2)
        kva = x @ W(p + "self_attn.kv_a_proj_with_mqa.weight").T
        ckv = rmsnorm(kva[:, :512], W(p + "self_attn.kv_a_layernorm.weight"), eps)
        ckv = kv_fp8(ckv) if KV_FP8 else ckv
        kpe = rope(kva[:, 512:], cos, sin)
        kv = (ckv @ W(p + "self_attn.kv_b_proj.weight").T).reshape(S, H, 256).transpose(1, 0, 2)
        qpe = rope(q[:, :, 128:], cos[None], sin[None])
        sc = (np.einsum("hsd,htd->hst", q[:, :, :128], kv[:, :, :128]) + np.einsum("hsd,td->hst", qpe, kpe)) * scale
        sc = sc + mask[None]
        pr = np.exp(sc - sc.max(axis=-1, keepdims=True))
        pr /= pr.sum(axis=-1, keepdims=True)
        o = np.einsum("hst,htd->hsd", pr, kv[:, :, 128:]).transpose(1, 0, 2).reshape(S, H * 128)
        h = h + o @ W(p + "self_attn.o_proj.weight").T
        x = rmsnorm(h, W(p + "post_attention_layernorm.weight"), eps)
        if l < c["first_k_dense_replace"]:
            y = mlp(x, W(p + "mlp.gate_proj.weight"), W(p + "mlp.up_proj.weight"), W(p + "mlp.down_proj.weight"))
        else:
            bias = ck.get(p + "mlp.gate.e_score_correction_bias").astype(np.float64)
            fr = None if routes is None else [routes.get((pos, l - c["first_k_dense_replace"])) for pos in range(S)]
            y = experts(x, p, ck, c, bias, fr, stats) + mlp(x, W(p + "mlp.shared_experts.gate_proj.weight"),
                                                 W(p + "mlp.shared_experts.up_proj.weight"),
                                                 W(p + "mlp.shared_experts.down_proj.weight"))
        h = h + y
    x = rmsnorm(h, W("model.norm.weight"), eps)
    return x @ W("lm_head.weight").T


def read_routes(path):
    """ROUTE pos moe_layer e0 .. e(k-1) lines of a trace -> {(pos, layer): [ids]}."""
    r = {}
    for line in open(path):
        f = line.split()
        if f and f[0] == "ROUTE":
            r[(int(f[1]), int(f[2]))] = [int(v) for v in f[3:]]
    return r


def check(d, trace, tol):
    c = json.load(open(os.path.join(d, "config.json")))
    prompt = json.load(open(os.path.join(d, "prompt.json")))["prompt_ids"]
    steps = [(t[1], t[2]) for t in read_trace(trace)]
    toks = [s[0] for s in steps]
    routes = read_routes(trace) or None
    stats = {"rows": 0, "flips": 0, "worst": 0.0}
    ref = forward(Ckpt(d), c, prompt + toks[:-1], routes, stats)
    worst, worst_tok = 0.0, 0.0
    for k, (tok, got) in enumerate(steps):
        r = ref[len(prompt) - 1 + k]
        worst = max(worst, float(np.abs(got - r).max()))
        worst_tok = max(worst_tok, float(r.max() - r[tok]))
    ok = worst <= tol and worst_tok <= 2 * tol and stats["worst"] <= ROUTE_EPS_CHECK
    route_txt = (f" routing rows={stats['rows']} near_tie_flips={stats['flips']} worst_flip_gap={stats['worst']:.2e}"
                 f" (eps {ROUTE_EPS_CHECK})") if routes else ""
    print(f"DS_REF {'PASS' if ok else 'FAIL'} steps={len(steps)} mad={worst:.3e} tol={tol} "
          f"argmax_gap={worst_tok:.3e} ref_logit_scale={float(np.abs(ref).max()):.2f}{route_txt}")
    return 0 if ok else 1


def read_trace(path):
    out = []
    for line in open(path):
        f = line.split()
        if f and f[0] == "STEP":
            out.append((int(f[1]), int(f[2]), np.array([float(v) for v in f[3:]])))
    return out


def assemble(out, slices):
    parts = [read_trace(p) for p in slices]
    routes = [read_routes(p) for p in slices]
    if any(r != routes[0] for r in routes):
        print("DS_REF ASSEMBLE FAIL: ranks recorded different routing")
        return 1
    with open(out, "w") as f:
        for (pos, layer), ids in sorted(routes[0].items()):
            f.write(f"ROUTE {pos} {layer} " + " ".join(str(v) for v in ids) + "\n")
        for k in range(len(parts[0])):
            toks = {p[k][1] for p in parts}
            if len(toks) != 1:
                print(f"DS_REF ASSEMBLE FAIL step {k}: ranks disagree on the token {sorted(toks)}")
                return 1
            row = np.concatenate([p[k][2] for p in parts])
            f.write(f"STEP {k} {parts[0][k][1]} " + " ".join(repr(float(v)) for v in row) + "\n")
    print(f"DS_REF ASSEMBLED {len(slices)} slices x {len(parts[0])} steps")
    return 0


def compare(a, b, tol):
    """Two traces: identical tokens and routing, and logits within tol on every step (a routing divergence fails: use
    `check` against the forced-routing reference for runs that may legitimately split a near-tie)."""
    ta, tb = read_trace(a), read_trace(b)
    ra, rb = read_routes(a), read_routes(b)
    same = len(ta) == len(tb) and all(x[1] == y[1] for x, y in zip(ta, tb))
    first_div = min([pos for pos in set(ra) | set(rb) if ra.get(pos) != rb.get(pos)] or [(1 << 30, 0)])[0]
    n0 = min((pos for (pos, _) in ra), default=0)
    plen = max((pos for (pos, _) in ra), default=-1) + 1 - len(ta) + 1
    cmp = [k for k in range(len(ta)) if plen + k - 1 < first_div]
    mad = max([float(np.abs(ta[k][2] - tb[k][2]).max()) for k in cmp] or [0.0]) if same else float("inf")
    ok = same and mad <= tol and len(cmp) == len(ta)
    print(f"DS_REF COMPARE {'PASS' if ok else 'FAIL'} steps={len(ta)} tokens_equal={same} compared={len(cmp)} "
          f"routing_identical_until_pos={'all' if first_div >= 1 << 30 else first_div} mad={mad:.3e} tol={tol}")
    return 0 if ok else 1


def unpack(ck_dir, layer, expert, i0, n, got):
    ck = Ckpt(ck_dir)
    p = f"model.layers.{layer}.mlp.experts.{expert}."
    deq = {proj: ct_dequant(ck.get(p + proj + ".weight_packed"), ck.get(p + proj + ".weight_scale"))
           for proj in ("gate_proj", "up_proj", "down_proj")}
    gu = np.concatenate([deq["gate_proj"][i0:i0 + n], deq["up_proj"][i0:i0 + n]], axis=0)
    dn = deq["down_proj"][:, i0:i0 + n]
    g = StFile(got)
    e1 = float(np.abs(g.get("gu").astype(np.float64) - gu).max())
    e2 = float(np.abs(g.get("dn").astype(np.float64) - dn).max())
    nib = ck.get(p + "gate_proj.weight_packed").view(np.uint32)
    codes = np.stack([(nib >> np.uint32(4 * i)) & np.uint32(15) for i in range(8)], axis=2)
    print(f"DS_REF UNPACK layer={layer} expert={expert} rows/cols [{i0},{i0 + n}) gu{list(gu.shape)} "
          f"dn{list(dn.shape)} max_abs_err={max(e1, e2)} code_min={int(codes.min())} code_max={int(codes.max())}")
    return 0 if e1 == 0.0 and e2 == 0.0 else 1


ROUTER = {"n_routed_experts": 256, "n_group": 8, "topk_group": 4, "num_experts_per_tok": 8, "norm_topk_prob": True,
          "routed_scaling_factor": 2.5}


def router_make(out):
    rng = np.random.default_rng(7)
    st_write(out, [("logits", "F32", (2.0 * rng.standard_normal((64, 256))).astype(np.float32)),
                   ("bias", "F32", (0.1 * rng.standard_normal(256)).astype(np.float32))])
    print("DS_REF ROUTER_MADE 64x256")


def router_check(inp, got):
    a, g = StFile(inp), StFile(got)
    lg, bias = a.get("logits").astype(np.float64), a.get("bias").astype(np.float64)
    s = 1.0 / (1.0 + np.exp(-lg))
    ids_ref, w_ref = route_from_scores(s, bias)
    ids, wts = g.get("ids"), g.get("wts").astype(np.float64)
    same = all(set(ids[r].tolist()) == set(ids_ref[r]) for r in range(64))
    werr = max(float(np.abs(np.sort(wts[r]) - np.sort(w_ref[r])).max()) for r in range(64))
    print(f"DS_REF ROUTER rows=64 experts=256 groups=8 topk_group=4 top8_agree={same} weight_max_err={werr:.2e}")
    return 0 if same and werr < 1e-5 else 1


def route_from_scores(s, bias):
    ids, wts = [], []
    for row in range(s.shape[0]):
        ch = s[row] + bias
        g = ch.reshape(8, 32)
        gs = np.sort(g, axis=1)[:, -2:].sum(axis=1)
        gsel = sorted(range(8), key=lambda i: (-gs[i], i))[:4]
        allowed = [e for gi in gsel for e in range(gi * 32, gi * 32 + 32)]
        top = sorted(allowed, key=lambda i: (-ch[i], i))[:8]
        w = s[row, top] / (s[row, top].sum() + 1e-20) * 2.5
        ids.append(top)
        wts.append(w)
    return ids, np.array(wts)


def main():
    a = sys.argv[1:]
    if not a:
        print(__doc__)
        return 2
    if a[0] == "make":
        seed = int(a[a.index("--seed") + 1]) if "--seed" in a else 11
        return make(a[1], seed, "--dense" in a) or 0
    if a[0] == "check":
        global KV_FP8, ROUTE_EPS_CHECK
        KV_FP8 = "--kv-fp8" in a
        ROUTE_EPS_CHECK = float(a[a.index("--route-eps") + 1]) if "--route-eps" in a else ROUTE_EPS
        tol = float(a[a.index("--tol") + 1]) if "--tol" in a else 2e-2
        return check(a[1], a[2], tol)
    if a[0] == "unpack":
        return unpack(a[1], int(a[2]), int(a[3]), int(a[4]), int(a[5]), a[6])
    if a[0] == "assemble":
        return assemble(a[1], a[2:])
    if a[0] == "compare":
        tol = float(a[a.index("--tol") + 1]) if "--tol" in a else 2e-2
        return compare(a[1], a[2], tol)
    if a[0] == "router-make":
        return router_make(a[1]) or 0
    if a[0] == "router-check":
        return router_check(a[1], a[2])
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main())
