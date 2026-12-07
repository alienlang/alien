#!/usr/bin/env python3
"""Independent references for tests/ml/m11_llama4_maverick_test.aln (Llama-4 iRoPE attention + sigmoid top-1 MoE).

Subcommands (numpy; the `hf*` subcommands and the HF halves of `ops-check` also need torch + transformers >= 4.51 and
skip with "L4_HF SKIP" without them; safetensors are read and written by hand):
  make DIR [--seed N] [--dense] [--qknorm]
        tiny Llama4ForConditionalGeneration-format checkpoint (language_model.* tensors): config.json,
        model.safetensors (BF16 attention / router / norms / embedding / head, compressed-tensors pack-quantized INT4
        group-128 routed experts, shared expert and dense FFN) and prompt.json. 4 layers: [dense RoPE, MoE RoPE,
        dense RoPE, MoE NoPE] (no_rope_layers default: NoPE every 4th layer), 40 query / 8 KV heads of 128,
        attention_chunk_size 32 and floor_scale 32 (a 70-token prompt crosses two chunk boundaries and reaches
        temperature levels 1 and 2), 16 experts. --dense: no MoE layers (strict tensor-parallel parity); --qknorm:
        use_qk_norm (Llama-4-Scout's L2 QK-norm on the RoPE layers). Group scales are powers of two, so every
        dequantized weight is exact in bf16 and the HF model holds exactly the engine's weights.
  check DIR TRACE [--tol T]
        teacher-forced float64 reference forward (exact checkpoint values, no intermediate rounding) over the engine's
        trace (prompt + generated tokens), routed with the engine's recorded experts: every recorded expert must be
        the reference's top-1 or within ROUTE_EPS of it; every step's logits within T (max abs) and every chosen
        token within 2 T of the reference argmax.
  hf DIR TRACE [--tol T]
        the same with transformers' own Llama4ForCausalLM (eager attention, float32, the checkpoint's weights; its
        router forward is pinned to the engine's recorded experts, each checked against HF's own top-1 / near-tie).
  compare A B [--tol T] / assemble OUT SLICE0 .. SLICEn-1   (trace utilities, as in m11_deepseek_r1_ref.py)
  unpack CKPT BASE I0 N GOT.safetensors
        compressed-tensors dequantization (q - 8) * scale of MLP BASE's gate|up rows [I0, I0 + N) and down columns
        vs the engine's DS_W4_UNPACK_F32 of its L4_LOAD_W4 repack ("gu" [2N, D], "dn" [D, N]): max_abs_err == 0.0
  ops-make OUT.safetensors / ops-check IN.safetensors GOT.safetensors
        kernel-level operands at Maverick's geometry (5 query + 1 KV head per rank, chunk 8192, floor_scale 8192,
        theta 5e5, 128 experts, D 5120) and the engine's L4_QKV_PREP / L4_ROUTE / L4_ATTN / chunked decode outputs vs
        transformers' Llama4TextRotaryEmbedding + apply_rotary_emb, Llama4TextL2Norm, the NoPE temperature expression,
        Llama4Router + Llama4TextMoe's input scaling, and a float64 chunked-causal attention (rows straddling the
        8192 chunk boundary).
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
        dt, _ = DT[m["dtype"]]
        b, e = m["data_offsets"]
        self.f.seek(self.base + b)
        return np.frombuffer(self.f.read(e - b), dtype=dt).reshape(m["shape"])


class Ckpt:
    """A single model.safetensors or an index of shards."""

    def __init__(self, d):
        idx = os.path.join(d, "model.safetensors.index.json")
        self.files, self.dir = {}, d
        if os.path.exists(idx):
            self.map = json.load(open(idx))["weight_map"]
        else:
            one = StFile(os.path.join(d, "model.safetensors"))
            self.map = {k: "model.safetensors" for k in one.h if k != "__metadata__"}
            self.files["model.safetensors"] = one

    def get(self, name):
        fn = self.map[name]
        if fn not in self.files:
            self.files[fn] = StFile(os.path.join(self.dir, fn))
        return self.files[fn].get(name)


def bf16_bits(x):
    """float array -> bf16 bit patterns (round to nearest even from float32)."""
    f = np.asarray(x, dtype=np.float32)
    u = f.view(np.uint32).astype(np.uint64)
    return ((u + 0x7FFF + ((u >> 16) & 1)) >> 16).astype(np.uint16)


def bf2f(bits):
    return (np.asarray(bits).astype(np.uint32) << 16).view(np.float32).astype(np.float64)


def bf(x):
    return bf2f(bf16_bits(x))


# ---------------------------------------------------------------------------
# Compressed-tensors pack-quantized INT4 (symmetric, group 128, zero point 8)
# ---------------------------------------------------------------------------

def ct_quantize_pow2(w):
    """w [N, K] -> (packed int32 [N, K/8], scale bf16 bits [N, K/128]); power-of-two group scales (exact dequant)."""
    n, k = w.shape
    g = w.reshape(n, k // 128, 128)
    amax = np.maximum(np.abs(g).max(axis=2), 1e-8)
    scale = np.exp2(np.ceil(np.log2(amax / 7.0)))
    q = np.clip(np.rint(g / scale[:, :, None]), -8, 7).astype(np.int64).reshape(n, k)
    u = (q + 8).astype(np.uint32).reshape(n, k // 8, 8)
    packed = np.zeros((n, k // 8), dtype=np.uint32)
    for i in range(8):
        packed |= u[:, :, i] << np.uint32(4 * i)
    return packed.view(np.int32), bf16_bits(scale)


def ct_dequant(packed, scale_bits):
    """Reference unpack of compressed-tensors pack_to_int32: column 8w + i lives in nibble i of word w."""
    p = packed.view(np.uint32)
    n, kw = p.shape
    nib = np.stack([(p >> np.uint32(4 * i)) & np.uint32(15) for i in range(8)], axis=2).reshape(n, kw * 8)
    return (nib.astype(np.float64) - 8.0) * np.repeat(bf2f(scale_bits.view(np.uint16)), 128, axis=1)


# ---------------------------------------------------------------------------
# Fixture
# ---------------------------------------------------------------------------

PRE = "language_model."


def text_config(dense, qknorm):
    return {"model_type": "llama4_text", "hidden_size": 512, "num_hidden_layers": 4, "num_attention_heads": 40,
            "num_key_value_heads": 8, "head_dim": 128, "intermediate_size": 1024, "intermediate_size_mlp": 2048,
            "num_local_experts": 16, "num_experts_per_tok": 1, "interleave_moe_layer_step": 2,
            "moe_layers": [] if dense else [1, 3], "no_rope_layers": [1, 1, 1, 0], "vocab_size": 1024,
            "rope_theta": 10000.0, "rope_scaling": None, "rms_norm_eps": 1e-5, "attention_chunk_size": 32,
            "attn_temperature_tuning": True, "floor_scale": 32, "attn_scale": 0.1, "use_qk_norm": qknorm,
            "hidden_act": "silu", "max_position_embeddings": 4096, "tie_word_embeddings": False,
            "bos_token_id": 1, "eos_token_id": 2, "pad_token_id": 0, "attention_bias": False}


def make(d, seed, dense, qknorm):
    os.makedirs(d, exist_ok=True)
    tc = text_config(dense, qknorm)
    rng = np.random.default_rng(seed)
    D, H, KV, HD, I, IM, E, V = 512, 40, 8, 128, 1024, 2048, 16, 1024
    bfw = lambda shape, std: bf16_bits(std * rng.standard_normal(shape))
    tens = [(PRE + "model.embed_tokens.weight", "BF16", bfw((V, D), 1.0)),
            (PRE + "model.norm.weight", "BF16", bf16_bits(1.0 + 0.1 * rng.standard_normal(D))),
            (PRE + "lm_head.weight", "BF16", bfw((V, D), 0.06))]

    def mlp(prefix, inter):
        for proj, shape in (("gate_proj", (inter, D)), ("up_proj", (inter, D)), ("down_proj", (D, inter))):
            p, s = ct_quantize_pow2(rng.standard_normal(shape) / math.sqrt(shape[1]))
            tens.extend([(prefix + proj + ".weight_packed", "I32", p), (prefix + proj + ".weight_scale", "BF16", s),
                         (prefix + proj + ".weight_shape", "I64", np.array(shape, dtype=np.int64))])

    for l in range(4):
        p = PRE + f"model.layers.{l}."
        tens += [(p + "input_layernorm.weight", "BF16", bf16_bits(1.0 + 0.1 * rng.standard_normal(D))),
                 (p + "post_attention_layernorm.weight", "BF16", bf16_bits(1.0 + 0.1 * rng.standard_normal(D))),
                 (p + "self_attn.q_proj.weight", "BF16", bfw((H * HD, D), 1.0 / math.sqrt(D))),
                 (p + "self_attn.k_proj.weight", "BF16", bfw((KV * HD, D), 1.0 / math.sqrt(D))),
                 (p + "self_attn.v_proj.weight", "BF16", bfw((KV * HD, D), 1.0 / math.sqrt(D))),
                 (p + "self_attn.o_proj.weight", "BF16", bfw((D, H * HD), 0.5 / math.sqrt(H * HD)))]
        if l in tc["moe_layers"]:
            tens.append((p + "feed_forward.router.weight", "BF16", bfw((E, D), 2.0 / math.sqrt(D))))
            for e in range(E):
                mlp(p + f"feed_forward.experts.{e}.", I)
            mlp(p + "feed_forward.shared_expert.", I)
        else:
            mlp(p + "feed_forward.", IM)
    st_write(os.path.join(d, "model.safetensors"), tens)
    cfg = {"architectures": ["Llama4ForConditionalGeneration"], "model_type": "llama4", "text_config": tc,
           "quantization_config": {"format": "pack-quantized", "quant_method": "compressed-tensors",
                                   "config_groups": {"group_0": {"targets": ["Linear"], "weights": {
                                       "num_bits": 4, "group_size": 128, "symmetric": True, "strategy": "group",
                                       "type": "int"}}}}}
    json.dump(cfg, open(os.path.join(d, "config.json"), "w"), indent=1)
    prompt = [int(x) for x in rng.integers(3, V, size=70)]
    json.dump({"prompt_ids": prompt}, open(os.path.join(d, "prompt.json"), "w"))
    print(f"L4_REF MADE {d} layers=4 moe={tc['moe_layers']} rope={tc['no_rope_layers']} qk_norm={qknorm} "
          f"prompt={len(prompt)} tensors={len(tens)}")


class Weights:
    def __init__(self, d):
        self.cfg = json.load(open(os.path.join(d, "config.json")))["text_config"]
        self.ck = Ckpt(d)

    def f(self, name):
        return bf2f(self.ck.get(PRE + name))

    def w4(self, prefix):
        return {proj: ct_dequant(self.ck.get(PRE + prefix + proj + ".weight_packed"),
                                 self.ck.get(PRE + prefix + proj + ".weight_scale"))
                for proj in ("gate_proj", "up_proj", "down_proj")}


# ---------------------------------------------------------------------------
# Float64 reference forward
# ---------------------------------------------------------------------------

ROUTE_EPS = 0.03


def rms(x, w, eps):
    return x / np.sqrt((x * x).mean(-1, keepdims=True) + eps) * w


def silu(x):
    return x / (1.0 + np.exp(-x))


def swiglu(x, m):
    return (silu(x @ m["gate_proj"].T) * (x @ m["up_proj"].T)) @ m["down_proj"].T


def rope64(x, pos, theta):
    """Interleaved complex RoPE in float64: pairs (2i, 2i + 1) rotated by pos * theta^(-2i / d)."""
    hd = x.shape[-1]
    inv = theta ** (-np.arange(0, hd, 2) / hd)
    ang = pos[:, None] * inv[None, :]
    c, s = np.cos(ang)[:, None, :], np.sin(ang)[:, None, :]
    a, b = x[..., 0::2], x[..., 1::2]
    out = np.empty_like(x)
    out[..., 0::2] = a * c - b * s
    out[..., 1::2] = a * s + b * c
    return out


def attention64(q, k, v, rope, chunk):
    S, H, _ = q.shape
    G = H // k.shape[1]
    i = np.arange(S)
    mask = i[None, :] <= i[:, None]
    if rope and chunk:
        mask &= (i[None, :] // chunk) == (i[:, None] // chunk)
    out = np.zeros_like(q)
    for h in range(H):
        sc = (q[:, h] @ k[:, h // G].T) / math.sqrt(q.shape[-1])
        sc = np.where(mask, sc, -np.inf)
        sc -= sc.max(-1, keepdims=True)
        p = np.exp(sc)
        out[:, h] = (p / p.sum(-1, keepdims=True)) @ v[:, h // G]
    return out


def forward64(W, tokens, forced):
    """Logits [S, V] and routing [(pos, ordinal, chosen, own_top1, gap)] of the float64 reference; forced[(pos, ord)]
    pins the expert (the engine's record)."""
    c = W.cfg
    S, eps, theta = len(tokens), c["rms_norm_eps"], c["rope_theta"]
    pos = np.arange(S, dtype=np.float64)
    h = W.f("model.embed_tokens.weight")[tokens]
    routes = []
    for l in range(c["num_hidden_layers"]):
        p = f"model.layers.{l}."
        rope = c["no_rope_layers"][l] != 0
        x = rms(h, W.f(p + "input_layernorm.weight"), eps)
        q = (x @ W.f(p + "self_attn.q_proj.weight").T).reshape(S, -1, 128)
        k = (x @ W.f(p + "self_attn.k_proj.weight").T).reshape(S, -1, 128)
        v = (x @ W.f(p + "self_attn.v_proj.weight").T).reshape(S, -1, 128)
        if rope:
            q, k = rope64(q, pos, theta), rope64(k, pos, theta)
            if c["use_qk_norm"]:
                q = q / np.sqrt((q * q).mean(-1, keepdims=True) + eps)
                k = k / np.sqrt((k * k).mean(-1, keepdims=True) + eps)
        elif c["attn_temperature_tuning"]:
            q = q * (np.log1p(np.floor((pos + 1.0) / c["floor_scale"])) * c["attn_scale"] + 1.0)[:, None, None]
        o = attention64(q, k, v, rope, c["attention_chunk_size"]).reshape(S, -1)
        h = h + o @ W.f(p + "self_attn.o_proj.weight").T
        x = rms(h, W.f(p + "post_attention_layernorm.weight"), eps)
        if l in c["moe_layers"]:
            ordn = c["moe_layers"].index(l)
            lg = x @ W.f(p + "feed_forward.router.weight").T
            out = swiglu(x, W.w4(p + "feed_forward.shared_expert."))
            for t in range(S):
                top = int(np.argmax(lg[t]))
                e = forced.get((t, ordn), top)
                routes.append((t, ordn, e, top, float(lg[t, top] - lg[t, e])))
                s = 1.0 / (1.0 + math.exp(-lg[t, e]))
                out[t] += swiglu((x[t] * s)[None, :], W.w4(p + f"feed_forward.experts.{e}."))[0]
        else:
            out = swiglu(x, W.w4(p + "feed_forward."))
        h = h + out
    h = rms(h, W.f("model.norm.weight"), eps)
    return h @ W.f("lm_head.weight").T, routes


# ---------------------------------------------------------------------------
# Traces
# ---------------------------------------------------------------------------

def read_trace(path):
    out = []
    for line in open(path):
        f = line.split()
        if f and f[0] == "STEP":
            out.append((int(f[1]), int(f[2]), np.array([float(v) for v in f[3:]])))
    return out


def read_routes(path):
    out = {}
    for line in open(path):
        f = line.split()
        if f and f[0] == "ROUTE":
            out[(int(f[1]), int(f[2]))] = int(f[3])
    return out


def trace_inputs(d, trace):
    prompt = json.load(open(os.path.join(d, "prompt.json")))["prompt_ids"]
    steps = read_trace(trace)
    toks = [s[1] for s in steps]
    return prompt, steps, prompt + toks[:-1]


def score(name, steps, ref, plen, routes, tol, extra=""):
    worst, worst_tok = 0.0, 0.0
    for k, tok, got in steps:
        r = ref[plen - 1 + k]
        worst = max(worst, float(np.abs(got - r).max()))
        worst_tok = max(worst_tok, float(r.max() - r[tok]))
    flips = [rt for rt in routes if rt[2] != rt[3]]
    worst_flip = max([rt[4] for rt in flips] or [0.0])
    ok = worst <= tol and worst_tok <= 2 * tol and worst_flip <= ROUTE_EPS
    rtxt = f" routing decisions={len(routes)} near_tie_flips={len(flips)} worst_flip_gap={worst_flip:.2e}" if routes else ""
    print(f"{name} {'PASS' if ok else 'FAIL'} steps={len(steps)} mad={worst:.3e} tol={tol} argmax_gap={worst_tok:.3e} "
          f"logit_scale={float(np.abs(ref).max()):.2f}{rtxt}{extra}")
    return 0 if ok else 1


def check(d, trace, tol):
    W = Weights(d)
    prompt, steps, seq = trace_inputs(d, trace)
    ref, routes = forward64(W, seq, read_routes(trace))
    return score("L4_REF", steps, ref, len(prompt), routes, tol)


# ---------------------------------------------------------------------------
# transformers oracle
# ---------------------------------------------------------------------------

def hf_modules():
    try:
        import torch
        from transformers import Llama4TextConfig
        from transformers.models.llama4 import modeling_llama4 as ml
        return torch, Llama4TextConfig, ml
    except Exception as exc:  # noqa: BLE001 - optional dependency
        print(f"L4_HF SKIP (torch / transformers Llama-4 unavailable: {exc.__class__.__name__})")
        return None


def hf_model(W, torch, Cfg, ml):
    c = dict(W.cfg)
    cfg = Cfg(**{k: v for k, v in c.items() if k != "model_type"})
    cfg._attn_implementation = "eager"
    model = ml.Llama4ForCausalLM(cfg).float().eval()
    T = lambda a: torch.tensor(np.asarray(a, dtype=np.float32))
    sd = {"model.embed_tokens.weight": T(W.f("model.embed_tokens.weight")), "model.norm.weight": T(W.f("model.norm.weight")),
          "lm_head.weight": T(W.f("lm_head.weight"))}
    for l in range(c["num_hidden_layers"]):
        p = f"model.layers.{l}."
        for n in ("input_layernorm.weight", "post_attention_layernorm.weight", "self_attn.q_proj.weight",
                  "self_attn.k_proj.weight", "self_attn.v_proj.weight", "self_attn.o_proj.weight"):
            sd[p + n] = T(W.f(p + n))
        if l in c["moe_layers"]:
            sd[p + "feed_forward.router.weight"] = T(W.f(p + "feed_forward.router.weight"))
            ex = [W.w4(p + f"feed_forward.experts.{e}.") for e in range(c["num_local_experts"])]
            sd[p + "feed_forward.experts.gate_up_proj"] = T(np.stack([np.concatenate([m["gate_proj"].T, m["up_proj"].T], 1)
                                                                      for m in ex]))
            sd[p + "feed_forward.experts.down_proj"] = T(np.stack([m["down_proj"].T for m in ex]))
            for proj, a in W.w4(p + "feed_forward.shared_expert.").items():
                sd[p + f"feed_forward.shared_expert.{proj}.weight"] = T(a)
        else:
            for proj, a in W.w4(p + "feed_forward.").items():
                sd[p + f"feed_forward.{proj}.weight"] = T(a)
    missing, unexpected = model.load_state_dict(sd, strict=False)
    if [m for m in missing if "rotary" not in m] or unexpected:
        raise RuntimeError(f"HF state dict mismatch: missing={missing} unexpected={unexpected}")
    return model


def pin_routers(model, W, forced, torch, routes):
    """Pins every MoE layer's Llama4Router to the engine's experts; logs HF's own top-1 and the gap."""
    c = W.cfg
    for ordn, l in enumerate(c["moe_layers"]):
        router = model.model.layers[l].feed_forward.router

        def fwd(hidden, router=router, ordn=ordn):
            logits = torch.nn.functional.linear(hidden, router.weight)
            top = torch.argmax(logits, dim=1)
            idx = torch.tensor([forced.get((t, ordn), int(top[t])) for t in range(logits.shape[0])])[:, None]
            for t in range(logits.shape[0]):
                e = int(idx[t, 0])
                routes.append((t, ordn, e, int(top[t]), float(logits[t, top[t]] - logits[t, e])))
            val = torch.gather(logits, 1, idx)
            scores = torch.full_like(logits, float("-inf")).scatter_(1, idx, val)
            return torch.sigmoid(scores.float()).to(scores.dtype), logits

        router.forward = fwd


def hf(d, trace, tol):
    mods = hf_modules()
    if mods is None:
        return 0
    torch, Cfg, ml = mods
    import transformers
    W = Weights(d)
    prompt, steps, seq = trace_inputs(d, trace)
    model = hf_model(W, torch, Cfg, ml)
    routes = []
    pin_routers(model, W, read_routes(trace), torch, routes)
    with torch.no_grad():
        ref = model(input_ids=torch.tensor([seq]), use_cache=False).logits[0].double().numpy()
        model.bfloat16()
        hb = model(input_ids=torch.tensor([seq]), use_cache=False).logits[0].double().numpy()
    plen = len(prompt)
    floor = max(float(np.abs(hb[plen - 1 + k] - ref[plen - 1 + k]).max()) for k, _, _ in steps)
    return score("L4_HF", steps, ref, plen, routes[:len(routes) // 2], tol,
                 f" (transformers {transformers.__version__} Llama4ForCausalLM, eager, float32; the same model run in "
                 f"bfloat16 deviates {floor:.3e} from it)")


# ---------------------------------------------------------------------------
# Trace utilities
# ---------------------------------------------------------------------------

def assemble(out, slices):
    parts = [read_trace(p) for p in slices]
    routes = [read_routes(p) for p in slices]
    if any(r != routes[0] for r in routes):
        print("L4_REF ASSEMBLE FAIL: ranks recorded different routing")
        return 1
    with open(out, "w") as f:
        for (pos, ordn), e in sorted(routes[0].items()):
            f.write(f"ROUTE {pos} {ordn} {e}\n")
        for k in range(len(parts[0])):
            toks = {p[k][1] for p in parts}
            if len(toks) != 1:
                print(f"L4_REF ASSEMBLE FAIL step {k}: ranks disagree on the token {sorted(toks)}")
                return 1
            row = np.concatenate([p[k][2] for p in parts])
            f.write(f"STEP {k} {parts[0][k][1]} " + " ".join(repr(float(v)) for v in row) + "\n")
    print(f"L4_REF ASSEMBLED {len(slices)} slices x {len(parts[0])} steps")
    return 0


def compare(a, b, tol):
    """Two traces: identical tokens and routing, logits within tol on every step."""
    ta, tb = read_trace(a), read_trace(b)
    same = len(ta) == len(tb) and all(x[1] == y[1] for x, y in zip(ta, tb))
    rsame = read_routes(a) == read_routes(b)
    mad = max(float(np.abs(x[2] - y[2]).max()) for x, y in zip(ta, tb)) if same else float("inf")
    ok = same and rsame and mad <= tol
    print(f"L4_REF COMPARE {'PASS' if ok else 'FAIL'} steps={len(ta)} tokens_equal={same} routing_equal={rsame} "
          f"mad={mad:.3e} tol={tol}")
    return 0 if ok else 1


def unpack(ck_dir, base, i0, n, got):
    ck = Ckpt(ck_dir)
    deq = {proj: ct_dequant(ck.get(f"{base}.{proj}.weight_packed"), ck.get(f"{base}.{proj}.weight_scale"))
           for proj in ("gate_proj", "up_proj", "down_proj")}
    gu = np.concatenate([deq["gate_proj"][i0:i0 + n], deq["up_proj"][i0:i0 + n]], axis=0)
    dn = deq["down_proj"][:, i0:i0 + n]
    g = StFile(got)
    e1 = float(np.abs(g.get("gu").astype(np.float64) - gu).max())
    e2 = float(np.abs(g.get("dn").astype(np.float64) - dn).max())
    nib = ck.get(f"{base}.gate_proj.weight_packed").view(np.uint32)
    codes = np.stack([(nib >> np.uint32(4 * i)) & np.uint32(15) for i in range(8)], axis=2)
    print(f"L4_REF UNPACK {base.split('model.')[-1]} rows/cols [{i0},{i0 + n}) gu{list(gu.shape)} dn{list(dn.shape)} "
          f"max_abs_err={max(e1, e2)} code_min={int(codes.min())} code_max={int(codes.max())}")
    return 0 if e1 == 0.0 and e2 == 0.0 else 1


# ---------------------------------------------------------------------------
# Kernel-level operands (Maverick geometry) vs transformers' Llama-4 functions
# ---------------------------------------------------------------------------

OPS_POS = [0, 1, 7, 100, 4095, 8190, 8191, 8192, 8193, 8200, 12000, 16382, 16383, 16384, 16385, 20000]
OPS_ATTN_LEN = 8230          # cached positions of the attention sequence (pools padded to 8240 rows)
OPS_ATTN_ROWS = list(range(8176, 8208)) + [8229]


def ops_make(out):
    rng = np.random.default_rng(5)
    T, E, D = len(OPS_POS), 128, 5120
    x = bf16_bits(rng.standard_normal((24, D)))
    wr = bf16_bits(rng.standard_normal((E, D)) * 0.02)
    tens = [("qkv", "BF16", bf16_bits(rng.standard_normal((T, 7 * 128)))),
            ("pos", "I32", np.array(OPS_POS, dtype=np.int32)),
            ("x", "BF16", x), ("router", "BF16", wr),
            ("akv_k", "BF16", bf16_bits(rng.standard_normal((OPS_ATTN_LEN + 10, 128)))),
            ("akv_v", "BF16", bf16_bits(rng.standard_normal((OPS_ATTN_LEN + 10, 128)))),
            ("aq", "BF16", bf16_bits(rng.standard_normal((len(OPS_ATTN_ROWS), 5 * 128)) * 2.0)),
            ("arows", "I32", np.array(OPS_ATTN_ROWS, dtype=np.int32))]
    st_write(out, tens)
    print(f"L4_REF OPS_MADE qkv[{T}x896] router[{E}x{D}] x[24x{D}] attention keys={OPS_ATTN_LEN} rows={len(OPS_ATTN_ROWS)}")


def attn_ref(q, k, v, rows, chunk):
    out = np.zeros((len(rows), q.shape[1] // 128 * 128))
    for i, p in enumerate(rows):
        k0 = (p // chunk) * chunk if chunk else 0
        kk, vv = k[k0:p + 1], v[k0:p + 1]
        for h in range(q.shape[1] // 128):
            sc = kk @ q[i, h * 128:(h + 1) * 128] / math.sqrt(128.0)
            w = np.exp(sc - sc.max())
            out[i, h * 128:(h + 1) * 128] = (w / w.sum()) @ vv
    return out


def ops_check(inp, got):
    a, g = StFile(inp), StFile(got)
    fails, lines = 0, []
    k, v = bf2f(a.get("akv_k")), bf2f(a.get("akv_v"))
    q, rows = bf2f(a.get("aq")), a.get("arows").tolist()
    for name, chunk in (("attn_prefill_chunked", 8192), ("attn_prefill_global", 0), ("attn_decode_chunked", 8192),
                        ("attn_decode_global", 0)):
        err = float(np.abs(bf2f(g.get(name)) - attn_ref(q, k, v, rows, chunk)).max())
        fails += err > 2e-2
        lines.append(f"{name} max_abs_err={err:.2e} (bf16 output, <= 2e-2)")
    mods = hf_modules()
    if mods is not None:
        fails += ops_check_hf(a, g, mods, lines)
    for line in lines:
        print("L4_OPS " + line)
    print(f"L4_OPS {'PASS' if fails == 0 else 'FAIL'} checks={len(lines)}")
    return 0 if fails == 0 else 1


def ops_check_hf(a, g, mods, lines):
    torch, Cfg, ml = mods
    pos = torch.tensor(OPS_POS)
    cfg = Cfg(hidden_size=5120, num_attention_heads=40, num_key_value_heads=8, head_dim=128, rope_theta=500000.0,
              rope_scaling=None, num_local_experts=128, num_experts_per_tok=1, max_position_embeddings=1048576)
    rot = ml.Llama4TextRotaryEmbedding(cfg)
    T = len(OPS_POS)
    qkv = torch.from_numpy(a.get("qkv").astype(np.int32) << 16).view(torch.float32).bfloat16()
    qh, kh = qkv[:, :640].view(1, T, 5, 128), qkv[:, 640:768].view(1, T, 1, 128)
    fc = rot(qh, pos[None])
    # transformers' freqs_cis comes from torch.polar, whose f32 cos / sin are within 1 ulp (not correctly rounded); the
    # engine's tables are correctly rounded. Exact parity is checked against HF's apply_rotary_emb fed with correctly
    # rounded cos / sin of HF's own f32 angles (pos * inv_freq), and the stock path must agree within 1 bf16 ulp.
    ang = (pos.float()[:, None] * rot.inv_freq.float()[None, :]).double()
    fx = torch.complex(torch.cos(ang).float(), torch.sin(ang).float())[None]
    l2 = ml.Llama4TextL2Norm(1e-5)
    scale = (torch.log1p(torch.floor((pos.float() + 1.0) / 8192.0)) * 0.1 + 1.0).view(1, T, 1, 1)
    want = {}
    for tag, f in (("", fx), ("_stock", fc)):
        qr, kr = ml.apply_rotary_emb(qh, kh, f)
        want.update({"q_rope" + tag: qr, "k_rope" + tag: kr, "q_rope_l2" + tag: l2(qr), "k_rope_l2" + tag: l2(kr)})
    want.update({"q_nope_temp": (qh * scale).to(qh.dtype), "k_nope": kh})
    fails = 0
    for name, w in want.items():
        base = name.replace("_stock", "")
        gbits = torch.from_numpy(g.get(base).astype(np.int32)).view(w.shape)
        wbits = (w.float().view(torch.int32) >> 16) & 0xFFFF
        gotv = (gbits << 16).view(torch.float32)
        mism = int((gbits != wbits).sum())
        order = lambda b: torch.where(b >= 0x8000, 0x8000 - (b & 0x7FFF), 0x8000 + b)
        ulp = int((order(gbits.to(torch.int64) & 0xFFFF) - order(wbits.to(torch.int64))).abs().max())
        bad = mism > 0 if not name.endswith("_stock") else ulp > 1
        fails += bad
        lines.append(f"{name} vs transformers{' (stock torch.polar freqs)' if name.endswith('_stock') else ''}: "
                     f"mismatched_bf16={mism}/{w.numel()} max_bf16_ulp={ulp} "
                     f"max_abs_diff={float((gotv - w.float()).abs().max()):.2e}")
    router = ml.Llama4Router(cfg).bfloat16()
    router.weight.data = torch.from_numpy(a.get("router").astype(np.int32) << 16).view(torch.float32).bfloat16()
    x = torch.from_numpy(a.get("x").astype(np.int32) << 16).view(torch.float32).bfloat16()
    with torch.no_grad():
        scores, logits = router(x)
    ids = torch.argmax(scores.float(), dim=1)
    routed_in = (x * scores.gather(1, ids[:, None])).bfloat16()
    gid = torch.from_numpy(g.get("route_ids").astype(np.int64))
    gxs = torch.from_numpy(g.get("route_xs").astype(np.int32) << 16).view(torch.float32)
    same_ids = int((gid == ids).sum())
    lgf = logits.float()
    gaps = [float(lgf[t, ids[t]] - lgf[t, gid[t]]) for t in range(x.shape[0]) if gid[t] != ids[t]]
    xs_err = max(float((gxs[t] - routed_in[t].float()).abs().max()) for t in range(x.shape[0]) if gid[t] == ids[t])
    ok = (same_ids == x.shape[0] or max(gaps) <= 0.0) and xs_err == 0.0
    fails += not ok
    lines.append(f"router top-1 + sigmoid input scaling vs transformers Llama4Router / Llama4TextMoe: ids_equal="
                 f"{same_ids}/{x.shape[0]} (bf16 tie flips: {len(gaps)}) routed_in max_abs_diff={xs_err}")
    return fails


def main():
    a = sys.argv[1:]
    if not a:
        print(__doc__)
        return 2
    tol = float(a[a.index("--tol") + 1]) if "--tol" in a else 6e-2
    if a[0] == "make":
        seed = int(a[a.index("--seed") + 1]) if "--seed" in a else 11
        return make(a[1], seed, "--dense" in a, "--qknorm" in a) or 0
    if a[0] == "check":
        return check(a[1], a[2], tol)
    if a[0] == "hf":
        return hf(a[1], a[2], tol)
    if a[0] == "unpack":
        return unpack(a[1], a[2], int(a[3]), int(a[4]), a[5])
    if a[0] == "assemble":
        return assemble(a[1], a[2:])
    if a[0] == "compare":
        return compare(a[1], a[2], tol)
    if a[0] == "ops-make":
        return ops_make(a[1]) or 0
    if a[0] == "ops-check":
        return ops_check(a[1], a[2])
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main())
