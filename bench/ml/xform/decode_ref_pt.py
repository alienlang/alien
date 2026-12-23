#!/usr/bin/env python3
"""PyTorch reference data for the Alien fused-kernel KV-cache decode benchmark (Stream S2).

For each config this builds the model exactly like s2-work/pt/bench_pt_decode.py
(torch.manual_seed(42), PyTorch default init, f32, TF32 off), runs the eager
reference generation (prefill of the 8-token prompt + N teacher-forced decode
steps) on cuda:0 and writes, into <out>/<config>[_pn]/:

  weights.f32       all parameters as one flat little-endian f32 buffer in the
                    layout bench_decode_xform.aln expects (every tensor starts at
                    a multiple of 64 elements; padding is zero)
  ref_prefill.f32   prefill logits [8, V]
  ref_decode.f32    decode-step logits [N, V] (row j = logits after feeding
                    all_ids[8 + j] at position 8 + j)
  meta.json         dims, layout (name, offset, numel) and token stream

GPT-2 layout: wte[V,D] wpe[P,D] then per layer ln1_w ln1_b c_attn_w[3D,D]
c_attn_b c_proj_w[D,D] c_proj_b ln2_w ln2_b mlp_fc_w[4D,D] mlp_fc_b
mlp_proj_w[D,4D] mlp_proj_b, then ln_f_w ln_f_b (lm head tied to wte).
Llama layout: tok_emb[V,Hd] then per layer attn_norm_w wqkv[(H+2KV)*Dh,Hd]
(= cat(wq,wk,wv)) wo[Hd,H*Dh] mlp_norm_w w_gu[2I,Hd] (= cat(w_gate,w_up))
w_down[Hd,I], then norm_w lm_head[V,Hd] rope_cos[P,Dh/2] rope_sin[P,Dh/2]
(cos/sin computed on cuda exactly like LlamaModel.cos_sin).

--perturb-norms additionally overwrites every norm weight with 1 + 0.1*randn and
every LayerNorm bias with 0.1*randn (generator seed 7) so the parity check also
exercises the norm weight/bias paths (default init is w=1, b=0); its output goes
to <config>_pn.

Usage:
  /tmp/torch_python decode_ref_pt.py --configs gpt2_16,gpt2_128,llama3_16,llama3_128 \
      --out /tmp/alien-swarm/s2-work/decode_data [--perturb-norms]
"""

import argparse
import json
import math
import os
import sys
from pathlib import Path
from typing import Dict, List, Optional, Tuple

import torch
import torch.nn as nn
import torch.nn.functional as F

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _bench_common import write_compact_json

torch.backends.cuda.matmul.allow_tf32 = False
torch.backends.cudnn.allow_tf32 = False

PROMPT_LEN = 8
ALIGN = 64
PT_DECODE = "/tmp/alien-swarm/s2-work/pt/bench_pt_decode.py"


def rmsnorm(x: torch.Tensor, w: torch.Tensor, eps: float = 1e-5) -> torch.Tensor:
    """RMSNorm over the last dimension (verbatim from bench_pytorch.py)."""
    var = x.pow(2).mean(dim=-1, keepdim=True)
    return x * torch.rsqrt(var + eps) * w


# ---------------------------------------------------------------------------
# Models: verbatim copies of bench_pt_decode.py (same parameter creation order,
# hence identical seed-42 weights; checked against that module when importable).
# ---------------------------------------------------------------------------


class Gpt2Block(nn.Module):
    """GPT-2 Transformer block supporting both prefill and KV-cached decode."""

    def __init__(self, n_embd: int, n_head: int, eps: float):
        super().__init__()
        self.n_embd = n_embd
        self.n_head = n_head
        self.head_dim = n_embd // n_head
        self.ln_1 = nn.LayerNorm(n_embd, eps=eps)
        self.c_attn = nn.Linear(n_embd, 3 * n_embd, bias=True)
        self.c_proj = nn.Linear(n_embd, n_embd, bias=True)
        self.ln_2 = nn.LayerNorm(n_embd, eps=eps)
        self.mlp_fc = nn.Linear(n_embd, 4 * n_embd, bias=True)
        self.mlp_proj = nn.Linear(4 * n_embd, n_embd, bias=True)

    def forward(self, x, past_kv=None):
        b, t, d = x.shape
        h1 = self.ln_1(x)
        qkv = self.c_attn(h1)
        q, k, v = qkv.split(d, dim=-1)
        q = q.view(b, t, self.n_head, self.head_dim).transpose(1, 2)
        k = k.view(b, t, self.n_head, self.head_dim).transpose(1, 2)
        v = v.view(b, t, self.n_head, self.head_dim).transpose(1, 2)
        if past_kv is not None:
            k_full = torch.cat([past_kv[0], k], dim=2)
            v_full = torch.cat([past_kv[1], v], dim=2)
            scores = torch.matmul(q, k_full.transpose(-2, -1)) / math.sqrt(self.head_dim)
            weights = F.softmax(scores, dim=-1)
            attn = torch.matmul(weights, v_full)
        else:
            k_full, v_full = k, v
            attn = F.scaled_dot_product_attention(q, k_full, v_full, is_causal=True)
        merged = attn.transpose(1, 2).contiguous().view(b, t, d)
        x1 = x + self.c_proj(merged)
        h2 = self.ln_2(x1)
        fc = F.gelu(self.mlp_fc(h2))
        x2 = x1 + self.mlp_proj(fc)
        return x2, (k_full, v_full)


class Gpt2Model(nn.Module):
    """2-layer GPT-2 (tied lm head)."""

    def __init__(self, vocab_size=256, n_positions=64, n_embd=64, n_layer=2, n_head=4, eps=1e-5):
        super().__init__()
        self.wte = nn.Embedding(vocab_size, n_embd)
        self.wpe = nn.Embedding(n_positions, n_embd)
        self.blocks = nn.ModuleList([Gpt2Block(n_embd, n_head, eps) for _ in range(n_layer)])
        self.ln_f = nn.LayerNorm(n_embd, eps=eps)

    def prefill(self, token_ids):
        t = token_ids.shape[1]
        pos = torch.arange(t, dtype=torch.long, device=token_ids.device)
        x = self.wte(token_ids) + self.wpe(pos)
        kvs = []
        for blk in self.blocks:
            x, kv = blk(x, None)
            kvs.append(kv)
        h = self.ln_f(x)
        return F.linear(h, self.wte.weight), kvs, t

    def decode_step(self, token_id, past_kvs, past_len: int):
        pos = torch.full((1,), past_len, dtype=torch.long, device=token_id.device)
        x = self.wte(token_id) + self.wpe(pos)
        new_kvs = []
        for blk, pkv in zip(self.blocks, past_kvs):
            x, kv = blk(x, pkv)
            new_kvs.append(kv)
        h = self.ln_f(x)
        return F.linear(h, self.wte.weight), new_kvs, past_len + 1


def apply_rope_cs(x, cos, sin):
    """NeoX-style (rotate-half) RoPE with precomputed cos/sin."""
    half = x.shape[-1] // 2
    x1 = x[..., :half]
    x2 = x[..., half:]
    return torch.cat([x1 * cos - x2 * sin, x1 * sin + x2 * cos], dim=-1)


def repeat_kv(x, n_rep: int):
    """HF-style GQA head repeat: (B, KV, S, D) -> (B, KV*n_rep, S, D)."""
    if n_rep == 1:
        return x
    b, h, s, d = x.shape
    return x[:, :, None, :, :].expand(b, h, n_rep, s, d).reshape(b, h * n_rep, s, d)


class LlamaBlock(nn.Module):
    def __init__(self, hidden, inter, n_heads, n_kv_heads, head_dim, eps):
        super().__init__()
        self.n_heads, self.n_kv_heads, self.head_dim = n_heads, n_kv_heads, head_dim
        self.n_rep = n_heads // n_kv_heads
        self.eps = eps
        self.attn_norm_w = nn.Parameter(torch.ones(hidden))
        self.wq = nn.Linear(hidden, n_heads * head_dim, bias=False)
        self.wk = nn.Linear(hidden, n_kv_heads * head_dim, bias=False)
        self.wv = nn.Linear(hidden, n_kv_heads * head_dim, bias=False)
        self.wo = nn.Linear(n_heads * head_dim, hidden, bias=False)
        self.mlp_norm_w = nn.Parameter(torch.ones(hidden))
        self.w_gate = nn.Linear(hidden, inter, bias=False)
        self.w_up = nn.Linear(hidden, inter, bias=False)
        self.w_down = nn.Linear(inter, hidden, bias=False)

    def qkv(self, x, cos, sin):
        b, t, _ = x.shape
        h = rmsnorm(x, self.attn_norm_w, self.eps)
        q = self.wq(h).view(b, t, self.n_heads, self.head_dim).transpose(1, 2)
        k = self.wk(h).view(b, t, self.n_kv_heads, self.head_dim).transpose(1, 2)
        v = self.wv(h).view(b, t, self.n_kv_heads, self.head_dim).transpose(1, 2)
        return apply_rope_cs(q, cos, sin), apply_rope_cs(k, cos, sin), v

    def finish(self, x, attn):
        b, _, t, _ = attn.shape
        merged = attn.transpose(1, 2).contiguous().view(b, t, self.n_heads * self.head_dim)
        x1 = x + self.wo(merged)
        h2 = rmsnorm(x1, self.mlp_norm_w, self.eps)
        return x1 + self.w_down(F.silu(self.w_gate(h2)) * self.w_up(h2))

    def forward(self, x, cos, sin, past_kv=None):
        q, k, v = self.qkv(x, cos, sin)
        if past_kv is not None:
            k_full = torch.cat([past_kv[0], k], dim=2)
            v_full = torch.cat([past_kv[1], v], dim=2)
            kr = repeat_kv(k_full, self.n_rep)
            vr = repeat_kv(v_full, self.n_rep)
            scores = torch.matmul(q, kr.transpose(-2, -1)) / math.sqrt(self.head_dim)
            attn = torch.matmul(F.softmax(scores, dim=-1), vr)
        else:
            k_full, v_full = k, v
            attn = F.scaled_dot_product_attention(
                q, repeat_kv(k, self.n_rep), repeat_kv(v, self.n_rep), is_causal=True)
        return self.finish(x, attn), (k_full, v_full)


class LlamaModel(nn.Module):
    def __init__(self, vocab=512, hidden=256, inter=704, n_layers=4, n_heads=8,
                 n_kv_heads=2, head_dim=32, theta=500000.0, eps=1e-5, max_pos=256):
        super().__init__()
        self.eps = eps
        self.max_pos = max_pos
        self.tok_emb = nn.Embedding(vocab, hidden)
        self.blocks = nn.ModuleList(
            [LlamaBlock(hidden, inter, n_heads, n_kv_heads, head_dim, eps) for _ in range(n_layers)])
        self.norm_w = nn.Parameter(torch.ones(hidden))
        self.lm_head = nn.Linear(hidden, vocab, bias=False)
        half = head_dim // 2
        inv_freq = 1.0 / (theta ** (torch.arange(0, half, dtype=torch.float32) / half))
        self.register_buffer("inv_freq", inv_freq, persistent=False)

    def cos_sin(self, pos_f):
        freqs = torch.outer(pos_f, self.inv_freq)
        return freqs.cos()[None, None, :, :], freqs.sin()[None, None, :, :]

    def prefill(self, token_ids):
        t = token_ids.shape[1]
        pos = torch.arange(t, dtype=torch.float32, device=token_ids.device)
        cos, sin = self.cos_sin(pos)
        x = self.tok_emb(token_ids)
        kvs = []
        for blk in self.blocks:
            x, kv = blk(x, cos, sin, None)
            kvs.append(kv)
        return self.lm_head(rmsnorm(x, self.norm_w, self.eps)), kvs, t

    def decode_step(self, token_id, past_kvs, past_len: int):
        pos = torch.full((1,), float(past_len), dtype=torch.float32, device=token_id.device)
        cos, sin = self.cos_sin(pos)
        x = self.tok_emb(token_id)
        new_kvs = []
        for blk, pkv in zip(self.blocks, past_kvs):
            x, kv = blk(x, cos, sin, pkv)
            new_kvs.append(kv)
        return self.lm_head(rmsnorm(x, self.norm_w, self.eps)), new_kvs, past_len + 1


CONFIGS = {
    "gpt2_16": dict(kind="gpt2", n_positions=64, n_decode=16),
    "gpt2_128": dict(kind="gpt2", n_positions=256, n_decode=128),
    "llama3_16": dict(kind="llama3", max_pos=256, n_decode=16),
    "llama3_128": dict(kind="llama3", max_pos=256, n_decode=128),
}


def build_model(cfg: Dict, mod=None) -> nn.Module:
    """Builds the config's model after torch.manual_seed(42) (optionally from another module)."""
    torch.manual_seed(42)
    if cfg["kind"] == "gpt2":
        cls = mod.Gpt2Model if mod is not None else Gpt2Model
        return cls(vocab_size=256, n_positions=cfg["n_positions"], n_embd=64, n_layer=2,
                   n_head=4, eps=1e-5)
    cls = mod.LlamaModel if mod is not None else LlamaModel
    return cls(vocab=512, hidden=256, inter=704, n_layers=4, n_heads=8, n_kv_heads=2,
               head_dim=32, theta=500000.0, eps=1e-5, max_pos=cfg["max_pos"])


def check_identical(name: str, cfg: Dict, model: nn.Module) -> str:
    """Compares our seed-42 state_dict with bench_pt_decode.py's model (if importable)."""
    if not os.path.exists(PT_DECODE):
        return "skipped (bench_pt_decode.py not found)"
    try:
        import importlib.util
        spec = importlib.util.spec_from_file_location("bench_pt_decode", PT_DECODE)
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        other = build_model(cfg, mod)
    except Exception as exc:  # noqa: BLE001 - informational only
        return f"skipped ({type(exc).__name__}: {exc})"
    a, b = model.state_dict(), other.state_dict()
    if a.keys() != b.keys():
        return "MISMATCH (state_dict keys differ)"
    for k in a:
        if not torch.equal(a[k].cpu(), b[k].cpu()):
            return f"MISMATCH ({k})"
    return "identical"


def perturb_norms(model: nn.Module) -> None:
    """Overwrites norm weights (1 + 0.1 randn) and LayerNorm biases (0.1 randn), seed 7."""
    g = torch.Generator().manual_seed(7)
    with torch.no_grad():
        for mod in model.modules():
            if isinstance(mod, nn.LayerNorm):
                mod.weight.copy_(1.0 + 0.1 * torch.randn(mod.weight.shape, generator=g))
                mod.bias.copy_(0.1 * torch.randn(mod.bias.shape, generator=g))
        for pname, p in model.named_parameters():
            if pname.endswith("norm_w"):
                p.copy_(1.0 + 0.1 * torch.randn(p.shape, generator=g))


def layout_entries(cfg: Dict, model: nn.Module) -> List[Tuple[str, torch.Tensor]]:
    """Ordered (name, tensor) list defining the flat weight buffer layout."""
    e: List[Tuple[str, torch.Tensor]] = []
    if cfg["kind"] == "gpt2":
        e += [("wte", model.wte.weight), ("wpe", model.wpe.weight)]
        for i, b in enumerate(model.blocks):
            e += [(f"l{i}.ln1_w", b.ln_1.weight), (f"l{i}.ln1_b", b.ln_1.bias),
                  (f"l{i}.attn_w", b.c_attn.weight), (f"l{i}.attn_b", b.c_attn.bias),
                  (f"l{i}.proj_w", b.c_proj.weight), (f"l{i}.proj_b", b.c_proj.bias),
                  (f"l{i}.ln2_w", b.ln_2.weight), (f"l{i}.ln2_b", b.ln_2.bias),
                  (f"l{i}.fc_w", b.mlp_fc.weight), (f"l{i}.fc_b", b.mlp_fc.bias),
                  (f"l{i}.mproj_w", b.mlp_proj.weight), (f"l{i}.mproj_b", b.mlp_proj.bias)]
        e += [("lnf_w", model.ln_f.weight), ("lnf_b", model.ln_f.bias)]
        return e
    e.append(("tok_emb", model.tok_emb.weight))
    for i, b in enumerate(model.blocks):
        e += [(f"l{i}.attn_norm", b.attn_norm_w),
              (f"l{i}.wqkv", torch.cat([b.wq.weight, b.wk.weight, b.wv.weight], dim=0)),
              (f"l{i}.wo", b.wo.weight),
              (f"l{i}.mlp_norm", b.mlp_norm_w),
              (f"l{i}.wgu", torch.cat([b.w_gate.weight, b.w_up.weight], dim=0)),
              (f"l{i}.wdown", b.w_down.weight)]
    e += [("norm_w", model.norm_w), ("lm_head", model.lm_head.weight)]
    pos_f = torch.arange(model.max_pos, dtype=torch.float32, device=model.inv_freq.device)
    cos, sin = model.cos_sin(pos_f)
    e += [("rope_cos", cos[0, 0]), ("rope_sin", sin[0, 0])]
    return e


def pack(entries) -> Tuple[torch.Tensor, List[Dict]]:
    """Packs tensors into one flat f32 CPU buffer with ALIGN-element aligned offsets."""
    off = 0
    lay = []
    for name, t in entries:
        off = (off + ALIGN - 1) // ALIGN * ALIGN
        lay.append(dict(name=name, offset=off, numel=t.numel(), shape=list(t.shape)))
        off += t.numel()
    buf = torch.zeros(off, dtype=torch.float32)
    for (name, t), l in zip(entries, lay):
        buf[l["offset"]:l["offset"] + l["numel"]] = t.detach().float().reshape(-1).cpu()
    return buf, lay


def write_f32(path: str, t: torch.Tensor) -> None:
    """Writes a tensor as raw little-endian f32."""
    t.detach().float().contiguous().cpu().numpy().astype("<f4").tofile(path)


def run_config(name: str, out_root: str, perturb: bool) -> Dict:
    cfg = CONFIGS[name]
    dev = torch.device("cuda:0")
    n_dec = cfg["n_decode"]
    model = build_model(cfg)
    ident = check_identical(name, cfg, model) if not perturb else "n/a (perturbed norms)"
    if perturb:
        perturb_norms(model)
    model = model.to(dev).eval()

    all_ids = [1 + ((i * 5 + 3) % 255) for i in range(PROMPT_LEN + n_dec)]
    prompt_t = torch.tensor([all_ids[:PROMPT_LEN]], dtype=torch.long, device=dev)
    step_ts = [torch.tensor([[tok]], dtype=torch.long, device=dev) for tok in all_ids[PROMPT_LEN:]]
    with torch.no_grad():
        logits, kvs, plen = model.prefill(prompt_t)
        pre = logits[0].clone()
        rows = []
        for st in step_ts:
            logits, kvs, plen = model.decode_step(st, kvs, plen)
            rows.append(logits[0, -1].clone())
        dec = torch.stack(rows)
        entries = layout_entries(cfg, model)
    torch.cuda.synchronize(dev)
    buf, lay = pack(entries)

    d = os.path.join(out_root, name + ("_pn" if perturb else ""))
    os.makedirs(d, exist_ok=True)
    write_f32(os.path.join(d, "weights.f32"), buf)
    write_f32(os.path.join(d, "ref_prefill.f32"), pre)
    write_f32(os.path.join(d, "ref_decode.f32"), dec)
    meta = dict(config=name, kind=cfg["kind"], n_decode=n_dec, prompt_len=PROMPT_LEN,
                perturbed_norms=perturb, weights_numel=int(buf.numel()), align=ALIGN,
                vocab=int(pre.shape[-1]), tokens=all_ids, layout=lay,
                same_weights_as_bench_pt_decode=ident,
                torch_version=torch.__version__, tf32=False)
    write_compact_json(os.path.join(d, "meta.json"), meta)
    print(f"{os.path.basename(d):14s} weights={buf.numel()} f32  prefill={tuple(pre.shape)} "
          f"decode={tuple(dec.shape)}  last_logit[0:3]={dec[-1, :3].tolist()}  "
          f"bench_pt_decode weights: {ident}  -> {d}", flush=True)
    return meta


def read_f32(path: str) -> torch.Tensor:
    """Reads a raw little-endian f32 file."""
    import numpy as np
    return torch.from_numpy(np.fromfile(path, dtype="<f4").astype("float32"))


def check(data_root: str, out_root: str, runs: List[str]) -> int:
    """Independent (CPU) parity check of the logits written by bench_decode_xform.aln plus a
    summary table of its RESULT lines (<out>/<run>/result.json). Returns 1 on any failure."""
    bad = 0
    print("| run | nodes/step | prefill max_abs | decode max_abs (all steps) | A: N steps/RPC ms/tok "
          "(GPU) | B: 1 step/RPC ms/tok | C: 1 graph ms/tok (GPU) |")
    print("|---|---|---|---|---|---|---|")
    for run in runs:
        d, o = os.path.join(data_root, run), os.path.join(out_root, run)
        try:
            pre = (read_f32(os.path.join(o, "alien_prefill.f32")) -
                   read_f32(os.path.join(d, "ref_prefill.f32"))).abs()
            dec = (read_f32(os.path.join(o, "alien_decode.f32")) -
                   read_f32(os.path.join(d, "ref_decode.f32"))).abs()
            with open(os.path.join(o, "result.json")) as fh:
                r = json.load(fh)
        except (OSError, RuntimeError, ValueError) as exc:
            print(f"| {run} | ERROR {type(exc).__name__}: {exc} |")
            bad = 1
            continue
        pmax = float(pre.max()) if bool(torch.isfinite(pre).all()) else float("nan")
        dmax = float(dec.max()) if bool(torch.isfinite(dec).all()) else float("nan")
        ok = pmax < 1e-4 and dmax < 1e-4 and r.get("parity_ok") is True
        bad |= 0 if ok else 1
        print(f"| {run} | {r['nodes_step']} | {pmax:.2e} | {dmax:.2e} | "
              f"{r['step_graph_repeat_ms_per_tok']:.4f} ({r['step_graph_repeat_gpu_ms_per_tok']:.4f}) | "
              f"{r['step_graph_per_rpc_ms_per_tok']:.4f} | {r['full_graph_ms_per_tok']:.4f} "
              f"({r['full_graph_gpu_ms_per_tok']:.4f}) |{'' if ok else ' PARITY FAIL'}")
    return bad


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--configs", default="gpt2_16,gpt2_128,llama3_16,llama3_128")
    ap.add_argument("--out", default="/tmp/alien-swarm/s2-work/decode_data")
    ap.add_argument("--perturb-norms", action="store_true")
    ap.add_argument("--check", metavar="ALIEN_OUT",
                    help="instead of generating, compare <ALIEN_OUT>/<run>/alien_*.f32 against "
                         "<out>/<run>/ref_*.f32 for the comma-separated --configs run names")
    args = ap.parse_args()
    names = [c.strip() for c in args.configs.split(",") if c.strip()]
    if args.check:
        return check(args.out, args.check, names)
    for name in names:
        run_config(name, args.out, args.perturb_norms)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
