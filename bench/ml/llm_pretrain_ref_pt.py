#!/usr/bin/env python3
"""
LLM pretraining reference models (PyTorch) for the Alien-ML 4-GPU pretraining benchmark.

Contents
  * Model definitions for two families driven by a config dict:
      - "gpt"   : nanoGPT GPT-2 (bias=False), learned wpe, weight-only LayerNorm (eps 1e-5),
                  GELU(tanh) MLP, lm_head tied to wte.
      - "llama" : RMSNorm (f32, eps 1e-5), NeoX/HF rotate-half RoPE (theta 1e4), GQA,
                  SwiGLU MLP, untied lm_head.
  * CONFIGS: gpt12l, llama350m, llama1b (+ --cfg-json overrides for tiny test configs).
  * Flat weight layout (emb | layer_0 .. layer_{L-1} | head; 128-element sub-tensor alignment,
    512-element buffer padding, little-endian f32) with load/save helpers.
  * CLI:
      parity : single-GPU strict-f32 reference training run (math attention, AdamW, clip 1.0)
      gen    : write a random flat params file and int64 x/y token files (for smoke tests)
      layout : print the flat layout of a config

Parity CLI
  python llm_pretrain_ref_pt.py parity --cfg-json '{...}' --params P.f32 --x X.i64 --y Y.i64 \
      --steps N --B B --S S --lr LR --out DIR
  writes DIR/pt_losses.f32 (N f32 losses; loss k computed BEFORE update k) and
  DIR/pt_params_final.f32 (flat layout after N steps), prints PT_PARITY_DONE.

Numerics notes (for matching an independent implementation)
  * clip_grad_norm_(1.0): total = sqrt(sum_i ||g_i||^2); coef = min(1, 1.0 / (total + 1e-6));
    every grad is multiplied by coef (torch semantics; the 1e-6 is torch's).
  * AdamW (torch, decoupled): p *= (1 - lr*wd); m = b1*m + (1-b1)*g; v = b2*v + (1-b2)*g^2;
    p -= (lr / (1-b1^t)) * m / (sqrt(v)/sqrt(1-b2^t) + eps), with t starting at 1.
  * Attention scale 1/sqrt(Dh); causal mask; GQA q head h uses kv head h // (H/KV).
"""

import argparse
import json
import math
import os

import numpy as np
import torch
import torch.nn as nn
import torch.nn.functional as F

# ---------------------------------------------------------------------------
# Configs
# ---------------------------------------------------------------------------

CONFIGS = {
    "gpt12l": dict(family="gpt", V=50304, D=768, L=12, H=12, KV=12, FF=3072, Smax=1024),
    "llama350m": dict(family="llama", V=32000, D=1024, L=24, H=16, KV=4, FF=3072, Smax=4096),
    "llama1b": dict(family="llama", V=32000, D=2048, L=22, H=32, KV=4, FF=5632, Smax=4096),
}

NORM_EPS = 1e-5
ROPE_THETA = 10000.0


def make_cfg(name=None, cfg_json=None):
    """Build a normalized config. `cfg_json` (str or dict) overrides fields of `name`
    (or fully specifies the config if name is None). Dh is always D // H; gpt forces KV = H."""
    cfg = dict(CONFIGS[name]) if name else {}
    if cfg_json:
        over = json.loads(cfg_json) if isinstance(cfg_json, str) else dict(cfg_json)
        cfg.update(over)
    for k in ("family", "V", "D", "L", "H", "FF"):
        if k not in cfg:
            raise ValueError(f"config missing key {k!r}: {cfg}")
    if cfg["family"] not in ("gpt", "llama"):
        raise ValueError("family must be 'gpt' or 'llama'")
    if cfg["family"] == "gpt":
        cfg["KV"] = cfg["H"]
        cfg.setdefault("Smax", 1024)
    else:
        cfg.setdefault("KV", cfg["H"])
        cfg.setdefault("Smax", 4096)
    if cfg["D"] % cfg["H"] != 0:
        raise ValueError("D must be divisible by H")
    if cfg["H"] % cfg["KV"] != 0:
        raise ValueError("H must be divisible by KV")
    cfg["Dh"] = cfg["D"] // cfg["H"]
    return cfg


# ---------------------------------------------------------------------------
# Model
# ---------------------------------------------------------------------------


def rms_norm(x, w, eps=NORM_EPS):
    """y = x * rsqrt(mean(x^2) + eps) * w, computed in f32 (returns f32)."""
    xf = x.float()
    return xf * torch.rsqrt(xf.pow(2).mean(-1, keepdim=True) + eps) * w.float()


def layer_norm_noBias(x, w, eps=NORM_EPS):
    return F.layer_norm(x, (x.shape[-1],), w, None, eps)


def rope_cos_sin(S, Dh, device, theta=ROPE_THETA):
    """f32 cos/sin tables [S, Dh/2]: inv_freq = 1/theta^(arange(half)/half), freqs = outer(pos, inv_freq)."""
    half = Dh // 2
    inv_freq = 1.0 / (theta ** (torch.arange(half, dtype=torch.float32, device=device) / half))
    pos = torch.arange(S, dtype=torch.float32, device=device)
    freqs = torch.outer(pos, inv_freq)
    return freqs.cos(), freqs.sin()


def apply_rope(x, cos, sin):
    """NeoX / HF rotate-half RoPE on x [B, h, S, Dh] (computed in f32, cast back to x.dtype)."""
    half = x.shape[-1] // 2
    xf = x.float()
    x1, x2 = xf[..., :half], xf[..., half:]
    out = torch.cat([x1 * cos - x2 * sin, x1 * sin + x2 * cos], dim=-1)
    return out.to(x.dtype)


def attention(q, k, v, impl):
    """q [B,H,S,Dh], k/v [B,KV,S,Dh] -> [B,H,S,Dh]; causal softmax(q k^T / sqrt(Dh)) v."""
    H, KV, Dh = q.shape[1], k.shape[1], q.shape[-1]
    if impl == "math":
        if KV != H:
            k = k.repeat_interleave(H // KV, dim=1)
            v = v.repeat_interleave(H // KV, dim=1)
        S = q.shape[2]
        att = torch.matmul(q, k.transpose(-2, -1)) * (1.0 / math.sqrt(Dh))
        mask = torch.ones(S, S, dtype=torch.bool, device=q.device).triu(1)
        att = att.masked_fill(mask, float("-inf"))
        att = torch.softmax(att, dim=-1)
        return torch.matmul(att, v)
    if impl == "sdpa_gqa":
        return F.scaled_dot_product_attention(q, k, v, is_causal=True, enable_gqa=(KV != H))
    if impl == "sdpa":
        if KV != H:
            k = k.repeat_interleave(H // KV, dim=1)
            v = v.repeat_interleave(H // KV, dim=1)
        return F.scaled_dot_product_attention(q, k, v, is_causal=True)
    raise ValueError(f"unknown attention impl {impl}")


class Embed(nn.Module):
    def __init__(self, cfg):
        super().__init__()
        self.family = cfg["family"]
        V, D = cfg["V"], cfg["D"]
        if self.family == "gpt":
            self.wte = nn.Parameter(torch.empty(V, D))
            self.wpe = nn.Parameter(torch.empty(cfg["Smax"], D))
        else:
            self.tok_emb = nn.Parameter(torch.empty(V, D))

    def forward(self, ids):
        if self.family == "gpt":
            S = ids.shape[1]
            return F.embedding(ids, self.wte) + self.wpe[:S]
        return F.embedding(ids, self.tok_emb)


class Block(nn.Module):
    def __init__(self, cfg, attn_impl="sdpa"):
        super().__init__()
        self.family = cfg["family"]
        self.attn_impl = attn_impl
        D, H, KV, FF, Dh = cfg["D"], cfg["H"], cfg["KV"], cfg["FF"], cfg["Dh"]
        self.H, self.KV, self.Dh = H, KV, Dh
        self.norm1 = nn.Parameter(torch.ones(D))
        self.norm2 = nn.Parameter(torch.ones(D))
        self.w_qkv = nn.Parameter(torch.empty((H + 2 * KV) * Dh, D))
        self.w_o = nn.Parameter(torch.empty(D, H * Dh))
        if self.family == "gpt":
            self.w_fc = nn.Parameter(torch.empty(FF, D))
            self.w_proj = nn.Parameter(torch.empty(D, FF))
        else:
            self.w_gu = nn.Parameter(torch.empty(2 * FF, D))
            self.w_down = nn.Parameter(torch.empty(D, FF))

    def _norm(self, x, w):
        if self.family == "gpt":
            return layer_norm_noBias(x, w)
        return rms_norm(x, w)

    def forward(self, x, cos=None, sin=None):
        B, S, _ = x.shape
        H, KV, Dh = self.H, self.KV, self.Dh
        h = self._norm(x, self.norm1)
        qkv = F.linear(h, self.w_qkv)
        q, k, v = qkv.split([H * Dh, KV * Dh, KV * Dh], dim=-1)
        q = q.view(B, S, H, Dh).transpose(1, 2)
        k = k.view(B, S, KV, Dh).transpose(1, 2)
        v = v.view(B, S, KV, Dh).transpose(1, 2)
        if self.family == "llama":
            q = apply_rope(q, cos, sin)
            k = apply_rope(k, cos, sin)
        y = attention(q, k, v, self.attn_impl)
        y = y.transpose(1, 2).reshape(B, S, H * Dh)
        x = x + F.linear(y, self.w_o)
        h = self._norm(x, self.norm2)
        if self.family == "gpt":
            m = F.linear(F.gelu(F.linear(h, self.w_fc), approximate="tanh"), self.w_proj)
        else:
            gate, up = F.linear(h, self.w_gu).chunk(2, dim=-1)
            m = F.linear(F.silu(gate) * up, self.w_down)
        return x + m


class Head(nn.Module):
    """Final norm + lm_head + mean cross-entropy. gpt: lm_head is the tied wte (passed in)."""

    def __init__(self, cfg):
        super().__init__()
        self.family = cfg["family"]
        V, D = cfg["V"], cfg["D"]
        self.norm_f = nn.Parameter(torch.ones(D))
        if self.family == "llama":
            self.lm_head = nn.Parameter(torch.empty(V, D))

    def logits(self, x, tied_wte=None):
        if self.family == "gpt":
            return F.linear(layer_norm_noBias(x, self.norm_f), tied_wte)
        return F.linear(rms_norm(x, self.norm_f), self.lm_head)

    def forward(self, x, targets, tied_wte=None):
        logits = self.logits(x, tied_wte)
        return F.cross_entropy(logits.float().reshape(-1, logits.shape[-1]), targets.reshape(-1))


class LM(nn.Module):
    def __init__(self, cfg, attn_impl="sdpa"):
        super().__init__()
        self.cfg = cfg
        self.family = cfg["family"]
        self.emb = Embed(cfg)
        self.blocks = nn.ModuleList([Block(cfg, attn_impl) for _ in range(cfg["L"])])
        self.head = Head(cfg)
        self._rope_cache = {}

    def set_attn_impl(self, impl):
        for b in self.blocks:
            b.attn_impl = impl

    def tied_wte(self):
        return self.emb.wte if self.family == "gpt" else None

    def rope(self, S, device):
        if self.family != "llama":
            return None, None
        key = (S, str(device))
        if key not in self._rope_cache:
            self._rope_cache[key] = rope_cos_sin(S, self.cfg["Dh"], device)
        return self._rope_cache[key]

    def forward(self, ids, targets):
        x = self.emb(ids)
        cos, sin = self.rope(ids.shape[1], ids.device)
        for b in self.blocks:
            x = b(x, cos, sin)
        return self.head(x, targets, self.tied_wte())


@torch.no_grad()
def init_weights(model, std=0.02, seed=0):
    """All matrices (incl. embeddings / wpe) ~ N(0, std); all norm weights = 1."""
    g = torch.Generator(device="cpu")
    g.manual_seed(seed)
    for i, (name, p) in enumerate(model.named_parameters()):
        if p.dim() == 1:
            p.fill_(1.0)
        elif p.device.type == "cpu":
            p.normal_(0.0, std, generator=g)
        else:
            gd = torch.Generator(device=p.device)
            gd.manual_seed(seed * 1000003 + i)
            p.normal_(0.0, std, generator=gd)


def param_counts(cfg):
    """Returns (n_params_total, n_matmul_params). N_matmul counts every Linear incl. lm_head
    (gpt: the tied wte counted once as lm_head); excludes input embeddings (untied), wpe, norms."""
    V, D, L, H, KV, FF, Dh = (cfg[k] for k in ("V", "D", "L", "H", "KV", "FF", "Dh"))
    attn = (H + 2 * KV) * Dh * D + D * H * Dh
    mlp = (2 if cfg["family"] == "gpt" else 3) * FF * D
    per_layer_mm = attn + mlp
    n_matmul = L * per_layer_mm + V * D
    norms = L * 2 * D + D
    if cfg["family"] == "gpt":
        n_total = V * D + cfg["Smax"] * D + L * per_layer_mm + norms
    else:
        n_total = 2 * V * D + L * per_layer_mm + norms
    return n_total, n_matmul


def flops_per_token(cfg, S):
    _, n_mm = param_counts(cfg)
    return 6 * n_mm + 12 * cfg["L"] * cfg["D"] * S


# ---------------------------------------------------------------------------
# Flat weight layout
# ---------------------------------------------------------------------------


def pad_to(n, a):
    return (n + a - 1) // a * a


def _numel(shape):
    n = 1
    for s in shape:
        n *= s
    return n


def buffer_layouts(cfg):
    """Ordered list of (buffer_name, padded_len, [(param_name, offset, shape), ...]).
    param_name is the nn.Module parameter path in LM."""
    V, D, L, H, KV, FF, Dh = (cfg[k] for k in ("V", "D", "L", "H", "KV", "FF", "Dh"))
    out = []

    def pack(entries):
        # entries: list of (name, shape, explicit_offset_or_None)
        res, cur = [], 0
        for name, shape, off in entries:
            if off is None:
                off = pad_to(cur, 128)
            res.append((name, off, tuple(shape)))
            cur = off + _numel(shape)
        return res, pad_to(cur, 512)

    if cfg["family"] == "gpt":
        ents, n = pack([("emb.wte", (V, D), 0), ("emb.wpe", (cfg["Smax"], D), None)])
    else:
        ents, n = pack([("emb.tok_emb", (V, D), 0)])
    out.append(("emb", n, ents))

    for l in range(L):
        pre = f"blocks.{l}."
        lst = [
            (pre + "norm1", (D,), 0),
            (pre + "norm2", (D,), D),
            (pre + "w_qkv", ((H + 2 * KV) * Dh, D), pad_to(2 * D, 128)),
            (pre + "w_o", (D, H * Dh), None),
        ]
        if cfg["family"] == "gpt":
            lst += [(pre + "w_fc", (FF, D), None), (pre + "w_proj", (D, FF), None)]
        else:
            lst += [(pre + "w_gu", (2 * FF, D), None), (pre + "w_down", (D, FF), None)]
        ents, n = pack(lst)
        out.append((f"layer_{l}", n, ents))

    lst = [("head.norm_f", (D,), 0)]
    if cfg["family"] == "llama":
        lst.append(("head.lm_head", (V, D), pad_to(D, 128)))
    ents, n = pack(lst)
    out.append(("head", n, ents))
    return out


def layout(cfg):
    """List of (name, buffer, offset_within_buffer, shape)."""
    res = []
    for buf, _, ents in buffer_layouts(cfg):
        for name, off, shape in ents:
            res.append((name, buf, off, shape))
    return res


def buffer_file_offsets(cfg):
    """{buffer_name: (file_offset_elems, padded_len)} and total length of a flat params file."""
    offs, cur = {}, 0
    for buf, n, _ in buffer_layouts(cfg):
        offs[buf] = (cur, n)
        cur += n
    return offs, cur


def load_flat_params(model, path, cfg):
    data = np.fromfile(path, dtype="<f4")
    offs, total = buffer_file_offsets(cfg)
    if data.size != total:
        raise ValueError(f"{path}: {data.size} elements, expected {total}")
    params = dict(model.named_parameters())
    with torch.no_grad():
        for name, buf, off, shape in layout(cfg):
            base = offs[buf][0] + off
            n = _numel(shape)
            t = torch.from_numpy(data[base:base + n].copy()).view(shape)
            params[name].copy_(t)


def flat_params_array(model, cfg):
    offs, total = buffer_file_offsets(cfg)
    out = np.zeros(total, dtype="<f4")
    params = dict(model.named_parameters())
    for name, buf, off, shape in layout(cfg):
        base = offs[buf][0] + off
        t = params[name].detach().float().cpu().contiguous().view(-1).numpy()
        out[base:base + t.size] = t
    return out


def save_flat_params(model, path, cfg):
    flat_params_array(model, cfg).astype("<f4").tofile(path)


# ---------------------------------------------------------------------------
# CLI
# ---------------------------------------------------------------------------


def _cfg_from_args(args):
    return make_cfg(getattr(args, "config", None), getattr(args, "cfg_json", None))


def cmd_layout(args):
    cfg = _cfg_from_args(args)
    offs, total = buffer_file_offsets(cfg)
    n_total, n_mm = param_counts(cfg)
    print(json.dumps(cfg))
    print(f"n_params={n_total} n_matmul={n_mm} flat_total_elems={total}")
    for buf, n, ents in buffer_layouts(cfg):
        if buf.startswith("layer_") and buf not in ("layer_0",) and not args.all_layers:
            continue
        print(f"[{buf}] file_off={offs[buf][0]} len={n}")
        for name, off, shape in ents:
            print(f"   {name:24s} off={off:<12d} shape={list(shape)}")


def cmd_gen(args):
    cfg = _cfg_from_args(args)
    os.makedirs(args.out, exist_ok=True)
    torch.manual_seed(args.seed)
    model = LM(cfg)
    init_weights(model, std=0.02, seed=args.seed)
    save_flat_params(model, os.path.join(args.out, "params.f32"), cfg)
    rng = np.random.default_rng(args.seed + 1)
    N, B, S, V = args.N, args.B, args.S, cfg["V"]
    if args.data == "random":
        seq = rng.integers(0, V, size=(N, B, S + 1), dtype=np.int64)
    elif args.data == "repeat":
        one = rng.integers(0, V, size=(1, B, S + 1), dtype=np.int64)
        seq = np.repeat(one, N, axis=0)
    else:  # "arith": tok[t] = (a + b*t) mod V, b in {1,2,3}, learnable next-token structure
        a = rng.integers(0, V, size=(N, B, 1), dtype=np.int64)
        b = rng.integers(1, 4, size=(N, B, 1), dtype=np.int64)
        t = np.arange(S + 1, dtype=np.int64)[None, None, :]
        seq = (a + b * t) % V
    x = np.ascontiguousarray(seq[:, :, :S]).astype("<i8")
    y = np.ascontiguousarray(seq[:, :, 1:]).astype("<i8")
    x.tofile(os.path.join(args.out, "x.i64"))
    y.tofile(os.path.join(args.out, "y.i64"))
    with open(os.path.join(args.out, "cfg.json"), "w") as f:
        json.dump(cfg, f)
    print(f"wrote {args.out}/params.f32 ({buffer_file_offsets(cfg)[1]} f32), x.i64/y.i64 [{N},{B},{S}]")


def cmd_parity(args):
    cfg = _cfg_from_args(args)
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    torch.set_float32_matmul_precision("highest")
    dev = torch.device(args.device)
    torch.cuda.set_device(dev)

    model = LM(cfg, attn_impl=args.attn)
    load_flat_params(model, args.params, cfg)
    model.to(dev)

    N, B, S = args.steps, args.B, args.S
    xs = np.fromfile(args.x, dtype="<i8")
    ys = np.fromfile(args.y, dtype="<i8")
    if xs.size < N * B * S or ys.size < N * B * S:
        raise ValueError(f"token files too small: need {N}*{B}*{S}")
    nfile = xs.size // (B * S)
    xs = torch.from_numpy(xs[: nfile * B * S].reshape(nfile, B, S)).to(dev)
    ys = torch.from_numpy(ys[: nfile * B * S].reshape(nfile, B, S)).to(dev)

    params = [p for _, p in model.named_parameters()]
    opt = torch.optim.AdamW(params, lr=args.lr, betas=(0.9, 0.95), eps=1e-8, weight_decay=0.1)
    losses = []
    for k in range(N):
        opt.zero_grad(set_to_none=True)
        loss = model(xs[k], ys[k])
        loss.backward()
        gn = torch.nn.utils.clip_grad_norm_(params, 1.0)
        opt.step()
        losses.append(loss.item())
        print(f"step {k:4d} loss {losses[-1]:.6f} grad_norm {gn.item():.6f}", flush=True)

    os.makedirs(args.out, exist_ok=True)
    np.asarray(losses, dtype="<f4").tofile(os.path.join(args.out, "pt_losses.f32"))
    save_flat_params(model, os.path.join(args.out, "pt_params_final.f32"), cfg)
    print("PT_PARITY_DONE", flush=True)


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="cmd", required=True)

    def add_cfg(sp):
        sp.add_argument("--config", choices=sorted(CONFIGS), default=None)
        sp.add_argument("--cfg-json", default=None,
                        help='e.g. \'{"family":"llama","V":512,"D":128,"L":2,"H":4,"KV":2,"FF":256,"Smax":64}\'')

    sp = sub.add_parser("parity")
    add_cfg(sp)
    sp.add_argument("--params", required=True)
    sp.add_argument("--x", required=True)
    sp.add_argument("--y", required=True)
    sp.add_argument("--steps", type=int, required=True)
    sp.add_argument("--B", type=int, required=True)
    sp.add_argument("--S", type=int, required=True)
    sp.add_argument("--lr", type=float, required=True)
    sp.add_argument("--out", required=True)
    sp.add_argument("--device", default="cuda:0")
    sp.add_argument("--attn", default="math", choices=["math", "sdpa", "sdpa_gqa"])
    sp.set_defaults(fn=cmd_parity)

    sp = sub.add_parser("gen")
    add_cfg(sp)
    sp.add_argument("--N", type=int, required=True)
    sp.add_argument("--B", type=int, required=True)
    sp.add_argument("--S", type=int, required=True)
    sp.add_argument("--seed", type=int, default=0)
    sp.add_argument("--data", default="arith", choices=["arith", "random", "repeat"])
    sp.add_argument("--out", required=True)
    sp.set_defaults(fn=cmd_gen)

    sp = sub.add_parser("layout")
    add_cfg(sp)
    sp.add_argument("--all-layers", action="store_true")
    sp.set_defaults(fn=cmd_layout)

    args = p.parse_args(argv)
    if args.config is None and args.cfg_json is None:
        p.error("need --config and/or --cfg-json")
    args.fn(args)


if __name__ == "__main__":
    main()
