#!/usr/bin/env python3
"""Independent NumPy reference for tests/ml/m11_kimi_k2_1t_test.aln (Kimi-K2: DeepSeek-V3 MLA + 384-expert sigmoid MoE
stored as blockwise FP8-E4M3).

Builds on tests/ml/m11_deepseek_r1_ref.py (safetensors I/O, YaRN tables, RoPE, noaux_tc routing, trace assemble /
compare). Subcommands (numpy only):
  make DIR [--seed N] [--dense]   tiny Kimi-K2-format checkpoint: config.json (model_type kimi_k2, quant_method fp8,
                                  weight_block_size [128, 128]), model.safetensors (every projection F8_E4M3 with an
                                  F32 weight_scale_inv; BF16 router / norms / embedding / LM head; F32
                                  e_score_correction_bias) and prompt.json. 64 heads (8 per rank at TP = 8), 384 routed
                                  experts (top-8, n_group 1, routed_scaling_factor 2.827), first_k_dense_replace 1,
                                  Kimi's YaRN (factor 64, beta_fast = beta_slow = 1, theta 50000). The fixture's scales
                                  carry at most 4 significant bits, so FP8 x scale is exact in bf16 and the engine's
                                  dense weights equal the checkpoint's values; --dense: 2 dense layers (MLA + SwiGLU).
  check DIR TRACE [--tol T]       teacher-forced float64 forward over the engine trace (naive materialized-K/V MLA): FP8
                                  projections as exact e4m3 x scale, routed experts as the W4 values the engine must
                                  hold (st_quant_w4's rule applied to the f32 product); routing / tolerance rules of
                                  the DeepSeek reference
  fp8-make OUT                    random F8_E4M3 w [300, 520] (every finite code, +-0, subnormals, arbitrary signed F32
                                  block scales) and q [256, 384], for the bit-exact dequantization / W4 checks
  fp8-check IN GOT [--window r0:nr:c0:nc]
                                  GOT's bf16 "deq" / f32 "deqf" (DS_FP8_TO_BF16), "w4" (DS_FP8_TO_W4T of q then
                                  DS_W4_UNPACK_F32) and optional "win" (KIMI_LOAD_WINDOW of the window) vs NumPy:
                                  every value bit-identical (max_abs_err 0.0)
  w4-check CKPT LAYER EXPERT I0 I GOT
                                  KIMI_LOAD_MOE_FP8_W4 + DS_W4_UNPACK_F32 of one expert slice ("gu" [2I, D], "dn" [D, I])
                                  vs NumPy quantization of the checkpoint's FP8 expert: max_abs_err 0.0
  win-check CKPT NAME r0:nr:c0:nc GOT
                                  KIMI_LOAD_WINDOW (bf16 "win") of a checkpoint FP8 tensor window vs NumPy: exact
  router-make OUT / router-check IN GOT NGROUP TOPKG
                                  random 64 x 384 logits + bias and the exact noaux_tc check of KIMI_ROUTE (top-8, 2.827)
  parity A B [--tol T] [--min-route F]
                                  1-GPU vs TP traces of the routed fixture: identical tokens on every step, >= F of the
                                  (position, layer) expert sets identical, logits within T before the first routing flip
  assemble / compare              as in the DeepSeek reference
"""
import json
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import m11_deepseek_r1_ref as dsr  # noqa: E402

dsr.DT["F8_E4M3"] = (np.uint8, 1)
dsr.DT["U8"] = (np.uint8, 1)

# ---------------------------------------------------------------------------
# FP8-E4M3 ("fn": bias 7, subnormals, no infinities, 0x7f / 0xff = NaN) and the W4 rule
# ---------------------------------------------------------------------------


def e4m3_table():
    """float32 value of every code (NaN for 0x7f / 0xff)."""
    v = np.zeros(256, dtype=np.float64)
    for c in range(256):
        s, e, m = c >> 7, (c >> 3) & 15, c & 7
        if e == 15 and m == 7:
            v[c] = np.nan
            continue
        mag = (m / 8.0) * 2.0 ** -6 if e == 0 else (1.0 + m / 8.0) * 2.0 ** (e - 7)
        v[c] = -mag if s else mag
    return v.astype(np.float32)


E4M3 = e4m3_table()


def fp8_f32(codes, scale_inv):
    """codes uint8 [R, C], scale_inv float32 [ceil(R/128), ceil(C/128)] -> float32 product (IEEE rn), the engine's
    f32 dequantization."""
    r, c = codes.shape
    s = np.repeat(np.repeat(scale_inv.astype(np.float32), 128, axis=0), 128, axis=1)[:r, :c]
    return (E4M3[codes] * s).astype(np.float32)


def w4_quant(w):
    """float32 [N, K] -> (codes int [N, K], scales float32 [N, K/128]) with st_quant_w4's rule: scale = amax / 7 (f32
    IEEE division), q = clamp(rint(w / scale), -8, 7)."""
    n, k = w.shape
    g = w.astype(np.float32).reshape(n, k // 128, 128)
    amax = np.abs(g).max(axis=2).astype(np.float32)
    scale = (amax / np.float32(7.0)).astype(np.float32)
    safe = np.where(scale > 0, scale, np.float32(1.0)).astype(np.float32)
    q = np.where(scale[:, :, None] > 0, np.rint((g / safe[:, :, None]).astype(np.float32)), 0.0)
    q = np.clip(q, -8, 7)
    return q.reshape(n, k), scale


def w4_values(w):
    """The f32 values (q * scale) a W4T matrix of w unpacks to (DS_W4_UNPACK_F32)."""
    q, scale = w4_quant(w)
    n, k = w.shape
    return (q.astype(np.float32) * np.repeat(scale, 128, axis=1)).astype(np.float32)


# ---------------------------------------------------------------------------
# Fixture
# ---------------------------------------------------------------------------

CFG = {
    "architectures": ["DeepseekV3ForCausalLM"], "model_type": "kimi_k2", "hidden_size": 256,
    "num_hidden_layers": 3, "num_attention_heads": 64, "num_key_value_heads": 64, "q_lora_rank": 256,
    "kv_lora_rank": 512, "qk_nope_head_dim": 128, "qk_rope_head_dim": 64, "v_head_dim": 128,
    "intermediate_size": 1024, "moe_intermediate_size": 1024, "n_routed_experts": 384, "n_shared_experts": 1,
    "num_experts_per_tok": 8, "n_group": 1, "topk_group": 1, "norm_topk_prob": True, "routed_scaling_factor": 2.827,
    "first_k_dense_replace": 1, "moe_layer_freq": 1, "scoring_func": "sigmoid", "topk_method": "noaux_tc",
    "vocab_size": 2048, "rope_theta": 50000.0, "rms_norm_eps": 1e-05, "hidden_act": "silu",
    "rope_scaling": {"type": "yarn", "factor": 64.0, "original_max_position_embeddings": 4096, "beta_fast": 1.0,
                     "beta_slow": 1.0, "mscale": 1.0, "mscale_all_dim": 1.0},
    "quantization_config": {"activation_scheme": "dynamic", "fmt": "e4m3", "quant_method": "fp8",
                            "weight_block_size": [128, 128]},
    "tie_word_embeddings": False, "bos_token_id": 0, "eos_token_id": 1,
}


def fp8_codes(rng, shape):
    """Random finite E4M3 codes with exponents 4..9 (magnitudes 2^-3 .. 7.5) and random signs / mantissas."""
    b = rng.integers(0, 256, size=shape, dtype=np.uint8)
    e = (np.uint8(4) + ((b >> 3) & np.uint8(7)) % np.uint8(6)).astype(np.uint8)
    return ((b & np.uint8(0x87)) | (e << np.uint8(3))).astype(np.uint8)


def fp8_scales(rng, shape, target):
    """Block scales ~ target with at most 4 significant bits (2^k (1 + j / 8)): e4m3 x scale is exact in bf16."""
    k = np.floor(np.log2(target)) + rng.integers(-1, 1, size=shape)
    j = rng.integers(0, 8, size=shape)
    return ((2.0 ** k) * (1.0 + j / 8.0)).astype(np.float32)


def make(d, seed, dense=False):
    os.makedirs(d, exist_ok=True)
    c = dict(CFG, num_hidden_layers=2, first_k_dense_replace=2) if dense else CFG
    rng = np.random.default_rng(seed)
    D, H, rq, V = c["hidden_size"], c["num_attention_heads"], c["q_lora_rank"], c["vocab_size"]
    t = []

    def lin(name, n, k, gain=1.0):
        # |code| ~ 2.2 on average: scale ~ gain / (2.2 sqrt(k)) gives unit-variance-like outputs.
        t.append((name, "F8_E4M3", fp8_codes(rng, (n, k))))
        bs = (math.ceil(n / 128), math.ceil(k / 128))
        t.append((name + "_scale_inv", "F32", fp8_scales(rng, bs, gain / (2.2 * math.sqrt(k)))))

    def norm(name, n):
        t.append((name, "BF16", dsr.bf16_bits(1.0 + 0.1 * rng.standard_normal(n))))

    t.append(("model.embed_tokens.weight", "BF16", dsr.bf16_bits(rng.standard_normal((V, D)))))
    for layer in range(c["num_hidden_layers"]):
        p = f"model.layers.{layer}."
        norm(p + "input_layernorm.weight", D)
        norm(p + "post_attention_layernorm.weight", D)
        lin(p + "self_attn.q_a_proj.weight", rq, D)
        norm(p + "self_attn.q_a_layernorm.weight", rq)
        lin(p + "self_attn.q_b_proj.weight", H * 192, rq)
        lin(p + "self_attn.kv_a_proj_with_mqa.weight", 576, D)
        norm(p + "self_attn.kv_a_layernorm.weight", 512)
        lin(p + "self_attn.kv_b_proj.weight", H * 256, 512)
        lin(p + "self_attn.o_proj.weight", D, H * 128)
        if layer < c["first_k_dense_replace"]:
            F = c["intermediate_size"]
            lin(p + "mlp.gate_proj.weight", F, D)
            lin(p + "mlp.up_proj.weight", F, D)
            lin(p + "mlp.down_proj.weight", D, F)
            continue
        E, I = c["n_routed_experts"], c["moe_intermediate_size"]
        t.append((p + "mlp.gate.weight", "BF16", dsr.bf16_bits(rng.standard_normal((E, D)) * 2.0 / math.sqrt(D))))
        t.append((p + "mlp.gate.e_score_correction_bias", "F32", (0.05 * rng.standard_normal(E)).astype(np.float32)))
        S = I * c["n_shared_experts"]
        lin(p + "mlp.shared_experts.gate_proj.weight", S, D)
        lin(p + "mlp.shared_experts.up_proj.weight", S, D)
        lin(p + "mlp.shared_experts.down_proj.weight", D, S)
        for e in range(E):
            for proj, n, k in (("gate_proj", I, D), ("up_proj", I, D), ("down_proj", D, I)):
                lin(p + f"mlp.experts.{e}.{proj}.weight", n, k)
    norm("model.norm.weight", D)
    t.append(("lm_head.weight", "BF16", dsr.bf16_bits(rng.standard_normal((V, D)) / math.sqrt(D))))
    dsr.st_write(os.path.join(d, "model.safetensors"), t)
    json.dump(c, open(os.path.join(d, "config.json"), "w"), indent=1)
    prompt = [int(x) for x in rng.integers(2, V, size=37)]
    json.dump({"prompt_ids": prompt}, open(os.path.join(d, "prompt.json"), "w"))
    print(f"KIMI_REF MADE {d} tensors={len(t)} prompt_len={len(prompt)}")


# ---------------------------------------------------------------------------
# Reference forward
# ---------------------------------------------------------------------------


class Weights:
    """Exact weight values of a Kimi-format checkpoint: FP8 x scale (float64 of the f32 product), BF16, F32; routed
    experts as the W4 values the engine holds (cached per layer and expert)."""

    def __init__(self, ck):
        self.ck = ck
        self.w4 = {}

    def dense(self, name):
        a = self.ck.get(name)
        if a.dtype == np.uint8:
            return fp8_f32(a, self.ck.get(name + "_scale_inv")).astype(np.float64)
        return dsr.bf2f(a) if a.dtype == np.uint16 else a.astype(np.float64)

    def expert(self, p, e):
        if (p, e) not in self.w4:
            f = lambda proj: w4_values(fp8_f32(self.ck.get(p + f"mlp.experts.{e}.{proj}.weight"),
                                               self.ck.get(p + f"mlp.experts.{e}.{proj}.weight_scale_inv")))
            self.w4[(p, e)] = tuple(f(proj).astype(np.float64) for proj in ("gate_proj", "up_proj", "down_proj"))
        return self.w4[(p, e)]


def attention(x, p, w, c, cos, sin, scale, mask):
    D, H, eps = c["hidden_size"], c["num_attention_heads"], c["rms_norm_eps"]
    S = x.shape[0]
    qa = dsr.rmsnorm(x @ w.dense(p + "self_attn.q_a_proj.weight").T, w.dense(p + "self_attn.q_a_layernorm.weight"),
                     eps)
    q = (qa @ w.dense(p + "self_attn.q_b_proj.weight").T).reshape(S, H, 192).transpose(1, 0, 2)
    kva = x @ w.dense(p + "self_attn.kv_a_proj_with_mqa.weight").T
    ckv = dsr.rmsnorm(kva[:, :512], w.dense(p + "self_attn.kv_a_layernorm.weight"), eps)
    kpe = dsr.rope(kva[:, 512:], cos, sin)
    kv = (ckv @ w.dense(p + "self_attn.kv_b_proj.weight").T).reshape(S, H, 256).transpose(1, 0, 2)
    qpe = dsr.rope(q[:, :, 128:], cos[None], sin[None])
    sc = (np.einsum("hsd,htd->hst", q[:, :, :128], kv[:, :, :128]) + np.einsum("hsd,td->hst", qpe, kpe)) * scale
    sc = sc + mask[None]
    pr = np.exp(sc - sc.max(axis=-1, keepdims=True))
    pr /= pr.sum(axis=-1, keepdims=True)
    o = np.einsum("hst,htd->hsd", pr, kv[:, :, 128:]).transpose(1, 0, 2).reshape(S, H * 128)
    return o @ w.dense(p + "self_attn.o_proj.weight").T


def forward(ck, c, ids, routes=None, stats=None):
    """Naive float64 Kimi-K2 forward from the exact checkpoint values (see the module docstring)."""
    eps, S = c["rms_norm_eps"], len(ids)
    w = Weights(ck)
    cos, sin, scale = dsr.yarn_tables(S, c)
    h = w.dense("model.embed_tokens.weight")[ids]
    mask = np.triu(np.full((S, S), -np.inf), 1)
    for layer in range(c["num_hidden_layers"]):
        p = f"model.layers.{layer}."
        h = h + attention(dsr.rmsnorm(h, w.dense(p + "input_layernorm.weight"), eps), p, w, c, cos, sin, scale, mask)
        x = dsr.rmsnorm(h, w.dense(p + "post_attention_layernorm.weight"), eps)
        sw = lambda pre: dsr.mlp(x, w.dense(p + pre + "gate_proj.weight"), w.dense(p + pre + "up_proj.weight"),
                                 w.dense(p + pre + "down_proj.weight"))
        if layer < c["first_k_dense_replace"]:
            y = sw("mlp.")
        else:
            bias = ck.get(p + "mlp.gate.e_score_correction_bias").astype(np.float64)
            fr = None if routes is None else [routes[(pos, layer - c["first_k_dense_replace"])] for pos in range(S)]
            eids, ewts = dsr.route(x, w.dense(p + "mlp.gate.weight"), bias, c, fr, stats)
            y = sw("mlp.shared_experts.")
            for row in range(S):
                for e, wt in zip(eids[row], ewts[row]):
                    y[row] += wt * dsr.mlp(x[row:row + 1], *w.expert(p, int(e)))[0]
        h = h + y
    return dsr.rmsnorm(h, w.dense("model.norm.weight"), eps) @ w.dense("lm_head.weight").T


def check(d, trace, tol):
    c = json.load(open(os.path.join(d, "config.json")))
    prompt = json.load(open(os.path.join(d, "prompt.json")))["prompt_ids"]
    steps = [(t[1], t[2]) for t in dsr.read_trace(trace)]
    toks = [s[0] for s in steps]
    routes = dsr.read_routes(trace) or None
    stats = {"rows": 0, "flips": 0, "worst": 0.0}
    ref = forward(dsr.Ckpt(d), c, prompt + toks[:-1], routes, stats)
    worst, worst_tok = 0.0, 0.0
    for k, (tok, got) in enumerate(steps):
        r = ref[len(prompt) - 1 + k]
        worst = max(worst, float(np.abs(got - r).max()))
        worst_tok = max(worst_tok, float(r.max() - r[tok]))
    ok = worst <= tol and worst_tok <= 2 * tol and stats["worst"] <= dsr.ROUTE_EPS
    route_txt = (f" routing rows={stats['rows']} near_tie_flips={stats['flips']} worst_flip_gap={stats['worst']:.2e}"
                 f" (eps {dsr.ROUTE_EPS})") if routes else ""
    print(f"KIMI_REF {'PASS' if ok else 'FAIL'} steps={len(steps)} mad={worst:.3e} tol={tol} "
          f"argmax_gap={worst_tok:.3e} ref_logit_scale={float(np.abs(ref).max()):.2f}{route_txt}")
    return 0 if ok else 1


# ---------------------------------------------------------------------------
# Bit-exact FP8 checks
# ---------------------------------------------------------------------------


def fp8_make(out):
    rng = np.random.default_rng(5)
    codes = rng.integers(0, 256, size=(300, 520), dtype=np.uint8)
    codes[codes == 0x7F] = 0x7E
    codes[codes == 0xFF] = 0xFE
    codes[0, :256] = np.arange(256, dtype=np.uint8)
    codes[0, 127], codes[0, 255] = 0x00, 0x80
    scales = (np.exp(rng.uniform(-9, 3, size=(3, 5))) * rng.choice([1.0, 1.0, 1.0, -1.0], size=(3, 5)))
    q = rng.integers(0, 256, size=(256, 384), dtype=np.uint8)
    q[(q & 0x7F) == 0x7F] = 0x3C
    qs = np.exp(rng.uniform(-8, 0, size=(2, 3)))
    dsr.st_write(out, [("w.weight", "F8_E4M3", codes), ("w.weight_scale_inv", "F32", scales.astype(np.float32)),
                       ("q.weight", "F8_E4M3", q), ("q.weight_scale_inv", "F32", qs.astype(np.float32)),
                       ("nan.weight", "F8_E4M3", np.full((16, 128), 0x7F, dtype=np.uint8)),
                       ("nan.weight_scale_inv", "F32", np.ones((1, 1), dtype=np.float32))])
    print("KIMI_REF FP8_MADE w[300x520] q[256x384]")


def window_of(spec):
    return [int(v) for v in spec.split(":")]


def fp8_check(inp, got, window):
    a, g = dsr.StFile(inp), dsr.StFile(got)
    codes, sc = a.get("w.weight"), a.get("w.weight_scale_inv")
    ref = fp8_f32(codes, sc)
    errs = {}
    errs["deq_bits"] = int((g.get("deq") != dsr.bf16_bits(ref)).sum())
    errs["deqf_bits"] = int((g.get("deqf").view(np.uint32) != ref.view(np.uint32)).sum())
    if "w4" in g.h:
        qref = w4_values(fp8_f32(a.get("q.weight"), a.get("q.weight_scale_inv")))
        errs["w4_max_abs_err"] = float(np.abs(g.get("w4").astype(np.float64) - qref.astype(np.float64)).max())
    if window:
        r0, nr, c0, nc = window_of(window)
        errs["win_bits"] = int((g.get("win") != dsr.bf16_bits(ref[r0:r0 + nr, c0:c0 + nc])).sum())
    ok = all(v == 0 for v in errs.values())
    print(f"KIMI_REF FP8 {'PASS' if ok else 'FAIL'} codes={codes.size} " +
          " ".join(f"{k}={v}" for k, v in errs.items()) + f" max_abs_err={0.0 if ok else 'nonzero'}")
    return 0 if ok else 1


def w4_check(ck_dir, layer, expert, i0, n, got):
    ck = dsr.Ckpt(ck_dir)
    p = f"model.layers.{layer}.mlp.experts.{expert}."
    deq = {proj: fp8_f32(ck.get(p + proj + ".weight"), ck.get(p + proj + ".weight_scale_inv"))
           for proj in ("gate_proj", "up_proj", "down_proj")}
    gu = np.concatenate([w4_values(deq["gate_proj"][i0:i0 + n]), w4_values(deq["up_proj"][i0:i0 + n])], axis=0)
    dn = w4_values(deq["down_proj"][:, i0:i0 + n])
    g = dsr.StFile(got)
    e1 = float(np.abs(g.get("gu").astype(np.float64) - gu).max())
    e2 = float(np.abs(g.get("dn").astype(np.float64) - dn).max())
    rt = float(np.abs(gu[:n] - deq["gate_proj"][i0:i0 + n]).max() / np.abs(deq["gate_proj"][i0:i0 + n]).max())
    print(f"KIMI_REF W4 layer={layer} expert={expert} rows/cols [{i0},{i0 + n}) gu{list(gu.shape)} dn{list(dn.shape)} "
          f"max_abs_err={max(e1, e2)} w4_roundtrip_rel_err={rt:.3e}")
    return 0 if e1 == 0.0 and e2 == 0.0 else 1


def win_check(ck_dir, name, window, got):
    ck = dsr.Ckpt(ck_dir)
    r0, nr, c0, nc = window_of(window)
    codes, sc = ck.get(name), ck.get(name + "_scale_inv")
    ref = fp8_f32(codes, sc)[r0:r0 + nr, c0:c0 + nc]
    bits = dsr.bf16_bits(ref)
    w = dsr.StFile(got).get("win")
    bad = int((w != bits).sum())
    err = float(np.abs(dsr.bf2f(w) - dsr.bf2f(bits)).max())
    print(f"KIMI_REF WINDOW {name} [{r0}:{r0 + nr}, {c0}:{c0 + nc}] elements={bits.size} mismatched_bits={bad} "
          f"max_abs_err={err}")
    return 0 if bad == 0 else 1


def parity(a, b, tol, min_route):
    """1-GPU vs TP trace parity for a routed model: identical greedy tokens on every step; >= min_route of the
    (position, layer) expert sets identical (bf16 partial-sum rounding legitimately flips near-ties among 384 experts);
    logits within tol on every step decoded before the first routing divergence. The full-trace logit difference is
    reported (a flipped expert changes the logits by design); each trace's consistency with the exact model under its
    own routing is the float64 `check`."""
    ta, tb = dsr.read_trace(a), dsr.read_trace(b)
    ra, rb = dsr.read_routes(a), dsr.read_routes(b)
    same = len(ta) == len(tb) and all(x[1] == y[1] for x, y in zip(ta, tb))
    keys = set(ra) | set(rb)
    diff = [k for k in keys if ra.get(k) is None or rb.get(k) is None or set(ra[k]) != set(rb[k])]
    frac = 1.0 - len(diff) / max(len(keys), 1)
    first = min([k[0] for k in diff] or [1 << 30])
    plen = max((pos for (pos, _) in ra), default=-1) + 1 - len(ta) + 1
    pre = [k for k in range(len(ta)) if plen + k - 1 < first]
    mad_pre = max([float(np.abs(ta[k][2] - tb[k][2]).max()) for k in pre] or [0.0]) if same else float("inf")
    mad_all = max(float(np.abs(x[2] - y[2]).max()) for x, y in zip(ta, tb)) if same else float("inf")
    ok = same and frac >= min_route and mad_pre <= tol
    print(f"KIMI_REF PARITY {'PASS' if ok else 'FAIL'} steps={len(ta)} tokens_equal={same} routing_sets_agree="
          f"{len(keys) - len(diff)}/{len(keys)} ({100.0 * frac:.1f}%, first flip at position "
          f"{'none' if first >= 1 << 30 else first}) logits_mad_before_flip={mad_pre:.3e} ({len(pre)} steps, tol {tol}) "
          f"logits_mad_all={mad_all:.3e}")
    return 0 if ok else 1


ROUTER = {"n_routed_experts": 384, "num_experts_per_tok": 8, "norm_topk_prob": True, "routed_scaling_factor": 2.827}


def router_make(out):
    rng = np.random.default_rng(7)
    dsr.st_write(out, [("logits", "F32", (2.0 * rng.standard_normal((64, 384))).astype(np.float32)),
                       ("bias", "F32", (0.1 * rng.standard_normal(384)).astype(np.float32))])
    print("KIMI_REF ROUTER_MADE 64x384")


def router_check(inp, got, ngroup, topkg):
    a, g = dsr.StFile(inp), dsr.StFile(got)
    lg, bias = a.get("logits").astype(np.float64), a.get("bias").astype(np.float64)
    c = dict(ROUTER, n_group=ngroup, topk_group=topkg)
    ids_ref, w_ref = dsr.route(lg, np.eye(384), bias, c)
    ids, wts = g.get("ids"), g.get("wts").astype(np.float64)
    same = all(set(ids[r].tolist()) == set(ids_ref[r].tolist()) for r in range(64))
    order = all(list(ids[r]) == list(ids_ref[r]) for r in range(64))
    werr = max(float(np.abs(np.sort(wts[r]) - np.sort(w_ref[r])).max()) for r in range(64))
    print(f"KIMI_REF ROUTER rows=64 experts=384 groups={ngroup} topk_group={topkg} top8_agree={same} "
          f"order_agree={order} weight_max_err={werr:.2e}")
    return 0 if same and werr < 1e-5 else 1


def main():
    a = sys.argv[1:]
    if not a:
        print(__doc__)
        return 2
    opt = lambda k, d: a[a.index(k) + 1] if k in a else d
    cmds = {
        "make": lambda: make(a[1], int(opt("--seed", "11")), "--dense" in a) or 0,
        "check": lambda: check(a[1], a[2], float(opt("--tol", "0.06"))),
        "fp8-make": lambda: fp8_make(a[1]) or 0,
        "fp8-check": lambda: fp8_check(a[1], a[2], opt("--window", "")),
        "w4-check": lambda: w4_check(a[1], int(a[2]), int(a[3]), int(a[4]), int(a[5]), a[6]),
        "win-check": lambda: win_check(a[1], a[2], a[3], a[4]),
        "router-make": lambda: router_make(a[1]) or 0,
        "router-check": lambda: router_check(a[1], a[2], int(a[3]), int(a[4])),
        "assemble": lambda: dsr.assemble(a[1], a[2:]),
        "compare": lambda: dsr.compare(a[1], a[2], float(opt("--tol", "0.02"))),
        "parity": lambda: parity(a[1], a[2], float(opt("--tol", "0.05")), float(opt("--min-route", "0.9"))),
    }
    if a[0] not in cmds:
        print(__doc__)
        return 2
    return cmds[a[0]]()


if __name__ == "__main__":
    sys.exit(main())
