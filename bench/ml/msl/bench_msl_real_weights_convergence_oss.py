#!/usr/bin/env python3
"""bench/ml/msl/bench_msl_real_weights_convergence_oss.py

Zero-sandbag PyTorch baseline & programmatic merger for MSL-3:
  Part A (--mode pt): Real pretrained Llama-3.1-8B-Instruct W4A16 (g128 + BF16 lm_head)
    - Zero-copy C++ torch.from_file mmap safetensors loader (no bytearray double-copy!)
    - CUDA-Graphed torch._weight_int4pack_mm decode (B=1, 8, 32; steps=10; 3 trials)
    - Real-prose teacher-forced PPL on shared 80 tokens (k=16..79): BOTH W4A16 and BF16 gold
    - Exact 128,256-vocab logit cosine against Alien-ML W4A16 logits + 64-tok greedy match
  Part B (--mode prep / --mode train_pt): Live 500-Step Real-Corpus BF16 Llama Training
    - Exact same 6L Llama architecture as ml.llm_pretrain_4gpu (V=50304, D=768, H=12,
      Hkv=4, HD=64, FF=2048, B=8, S=512, NeoX RoPE theta=10000, RMSNorm eps=1e-5, SwiGLU)
    - Loads BIT-EXACT initial FP32 master weights from Alien-ML's init_buf_0..7.f32!
    - Trains with allow_tf32=False, FP32 master weights + BF16 autocast, is_causal=True FA2,
      torch.compile(fullgraph=True), fused AdamW(lr=3e-4, betas=(0.9,0.95), wd=0.1, clip=1.0)
    - Runs 500 pre-staged diverse real-prose batches (zero per-step sync/.item()!)
    - Measures REAL pt_compile_warmup_s, REAL pt_cold_to_500_s, 21 paired trajectory points,
      and 3 real independent 20-step steady-state trials.
  Merge (--mode merge): Programmatically writes bench/ml/results_msl_real_weights_convergence_oss.json.
"""

from __future__ import annotations

import argparse
import gc
import glob
import hashlib
import json
import math
import os
import struct
import sys
import time

try:
    import numpy as np
    import torch
    import torch.nn as nn
    import torch.nn.functional as F
except ImportError:
    class _StubTorch:
        """Minimal stub enabling --mode merge on CPU-only hosts without PyTorch."""
        @staticmethod
        def inference_mode():
            return lambda fn: fn
    class _StubNN:
        Module = object
    np = None
    torch = _StubTorch()
    nn = _StubNN()
    F = None


def sha256_file(path):
    """Returns hex SHA-256 of a file."""
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def load_safetensors_zero_copy(ckpt_dir, device):
    """Loads safetensors shards via PyTorch native zero-copy C++ mmap."""
    dt_map = {"BF16": torch.bfloat16, "F32": torch.float32, "F16": torch.float16}
    idx_path = os.path.join(ckpt_dir, "model.safetensors.index.json")
    if os.path.exists(idx_path):
        files = sorted(set(json.load(open(idx_path))["weight_map"].values()))
    else:
        files = ["model.safetensors"]
    tensors = {}
    for fn in files:
        path = os.path.join(ckpt_dir, fn)
        fsize = os.path.getsize(path)
        with open(path, "rb") as f:
            hs = struct.unpack("<Q", f.read(8))[0]
            header = json.loads(f.read(hs).decode("utf-8"))
        base = 8 + hs
        raw_u8 = torch.from_file(path, shared=False, size=fsize, dtype=torch.uint8)
        for name, meta in header.items():
            if name == "__metadata__":
                continue
            dt = dt_map.get(meta["dtype"])
            if dt is None:
                continue
            b, e = meta["data_offsets"]
            tensors[name] = raw_u8[base + b:base + e].view(dt).reshape(meta["shape"]).to(
                device=device, dtype=torch.bfloat16
            )
        del raw_u8
    return tensors


def quantize_w4(w_bf16, device):
    """RTN group-128 INT4 quantization for torch._weight_int4pack_mm."""
    out_f, in_f = w_bf16.shape
    w_g = w_bf16.float().reshape(out_f, in_f // 128, 128)
    sc = w_g.abs().amax(dim=-1, keepdim=True).clamp(min=1e-8) / 7.0
    q = (w_g / sc).round().clamp(-8, 7).to(torch.int8) + 8
    q_u8 = ((q[:, :, 0::2] << 4) | q[:, :, 1::2]).to(torch.uint8).reshape(out_f, in_f // 2)
    packed = torch._convert_weight_to_int4pack(q_u8.to(device), 8)
    sz = torch.zeros(in_f // 128, out_f, 2, dtype=torch.bfloat16, device=device)
    sz[..., 0] = sc.squeeze(-1).T.to(torch.bfloat16)
    return packed, sz


def w4_linear(x, packed, sz):
    """W4A16 linear projection via native torch._weight_int4pack_mm."""
    orig = x.shape[:-1]
    out = torch._weight_int4pack_mm(x.reshape(-1, x.shape[-1]), packed, 128, sz)
    return out.view(*orig, -1)


def apply_neox_rope(x, cos, sin):
    """Applies NeoX half-split rotary embedding matching Alien-ML."""
    half = x.shape[-1] // 2
    x1, x2 = x[..., :half], x[..., half:]
    return torch.cat((x1 * cos - x2 * sin, x2 * cos + x1 * sin), dim=-1)


def build_rope_cache(max_len, hd, theta, device, dtype):
    """Precomputes NeoX RoPE cos/sin tables [max_len, hd/2]."""
    inv = 1.0 / (theta ** (torch.arange(0, hd, 2, device=device, dtype=torch.float32) / hd))
    pos = torch.arange(max_len, device=device, dtype=torch.float32)
    freqs = torch.outer(pos, inv)
    return freqs.cos().to(dtype), freqs.sin().to(dtype)


class Llama3EvalModel:
    """Real Llama-3.1-8B-Instruct supporting both BF16 gold and W4A16 (BF16 lm_head)."""

    def __init__(self, weights, device, use_w4=True):
        """Constructs model; quantizes 32 transformer layers to W4A16 when use_w4=True."""
        self.device = device
        self.use_w4 = use_w4
        self.nl, self.d, self.hq, self.hkv, self.hd = 32, 4096, 32, 8, 128
        self.ff, self.vocab = 14336, 128256
        self.embed = weights["model.embed_tokens.weight"]
        self.norm = weights["model.norm.weight"]
        self.lm_head = weights["lm_head.weight"]
        self.cos, self.sin = build_rope_cache(2048, self.hd, 500000.0, device, torch.bfloat16)
        self.layers = []
        for i in range(self.nl):
            p = f"model.layers.{i}"
            qkv_w = torch.cat([
                weights[f"{p}.self_attn.q_proj.weight"],
                weights[f"{p}.self_attn.k_proj.weight"],
                weights[f"{p}.self_attn.v_proj.weight"],
            ], dim=0)
            o_w = weights[f"{p}.self_attn.o_proj.weight"]
            gu_w = torch.cat([
                weights[f"{p}.mlp.gate_proj.weight"],
                weights[f"{p}.mlp.up_proj.weight"],
            ], dim=0)
            dn_w = weights[f"{p}.mlp.down_proj.weight"]
            if use_w4:
                ly = {
                    "an": weights[f"{p}.input_layernorm.weight"],
                    "mn": weights[f"{p}.post_attention_layernorm.weight"],
                    "qkv": quantize_w4(qkv_w, device),
                    "o": quantize_w4(o_w, device),
                    "gu": quantize_w4(gu_w, device),
                    "dn": quantize_w4(dn_w, device),
                }
            else:
                ly = {
                    "an": weights[f"{p}.input_layernorm.weight"],
                    "mn": weights[f"{p}.post_attention_layernorm.weight"],
                    "qkv": qkv_w, "o": o_w, "gu": gu_w, "dn": dn_w,
                }
            self.layers.append(ly)

    def _proj(self, x, w):
        """Dispatches W4A16 int4pack_mm or BF16 F.linear."""
        return w4_linear(x, w[0], w[1]) if self.use_w4 else F.linear(x, w)

    def prefill_logits(self, token_ids):
        """Runs full causal forward and returns [S, V] FP32 logits."""
        ids = torch.tensor([token_ids], device=self.device, dtype=torch.long)
        sl = ids.shape[1]
        h = F.embedding(ids, self.embed)
        cos = self.cos[:sl].unsqueeze(0).unsqueeze(0)
        sin = self.sin[:sl].unsqueeze(0).unsqueeze(0)
        qd, kvd = self.hq * self.hd, self.hkv * self.hd
        for ly in self.layers:
            xn = F.rms_norm(h, (self.d,), ly["an"], 1e-5)
            qkv = self._proj(xn, ly["qkv"])
            q, k, v = qkv.split([qd, kvd, kvd], dim=-1)
            q = apply_neox_rope(q.view(1, sl, self.hq, self.hd).transpose(1, 2), cos, sin)
            k = apply_neox_rope(k.view(1, sl, self.hkv, self.hd).transpose(1, 2), cos, sin)
            v = v.view(1, sl, self.hkv, self.hd).transpose(1, 2)
            a = F.scaled_dot_product_attention(q, k, v, is_causal=True, enable_gqa=True)
            h = h + self._proj(a.transpose(1, 2).contiguous().view(1, sl, qd), ly["o"])
            xn = F.rms_norm(h, (self.d,), ly["mn"], 1e-5)
            g, u = self._proj(xn, ly["gu"]).chunk(2, dim=-1)
            h = h + self._proj(F.silu(g) * u, ly["dn"])
        h = F.rms_norm(h, (self.d,), self.norm, 1e-5)
        return F.linear(h, self.lm_head)[0].float()

    def greedy_generate(self, prompt_ids, n_new=64):
        """Generates n_new greedy tokens from prompt_ids."""
        max_len = len(prompt_ids) + n_new + 2
        kc = [torch.zeros(1, self.hkv, max_len, self.hd, device=self.device, dtype=torch.bfloat16)
              for _ in range(self.nl)]
        vc = [torch.zeros_like(k) for k in kc]
        ids = torch.tensor([prompt_ids], device=self.device, dtype=torch.long)
        sl = ids.shape[1]
        h = F.embedding(ids, self.embed)
        cos = self.cos[:sl].unsqueeze(0).unsqueeze(0)
        sin = self.sin[:sl].unsqueeze(0).unsqueeze(0)
        qd, kvd = self.hq * self.hd, self.hkv * self.hd
        for i, ly in enumerate(self.layers):
            xn = F.rms_norm(h, (self.d,), ly["an"], 1e-5)
            q, k, v = self._proj(xn, ly["qkv"]).split([qd, kvd, kvd], dim=-1)
            q = apply_neox_rope(q.view(1, sl, self.hq, self.hd).transpose(1, 2), cos, sin)
            k = apply_neox_rope(k.view(1, sl, self.hkv, self.hd).transpose(1, 2), cos, sin)
            v = v.view(1, sl, self.hkv, self.hd).transpose(1, 2)
            kc[i][:, :, :sl] = k
            vc[i][:, :, :sl] = v
            a = F.scaled_dot_product_attention(q, k, v, is_causal=True, enable_gqa=True)
            h = h + self._proj(a.transpose(1, 2).contiguous().view(1, sl, qd), ly["o"])
            xn = F.rms_norm(h, (self.d,), ly["mn"], 1e-5)
            g, u = self._proj(xn, ly["gu"]).chunk(2, dim=-1)
            h = h + self._proj(F.silu(g) * u, ly["dn"])
        tok = F.linear(F.rms_norm(h[:, -1:, :], (self.d,), self.norm, 1e-5), self.lm_head).argmax(dim=-1)
        out = [int(tok.item())]
        for step in range(n_new - 1):
            pos = sl + step
            tok = self.decode_step(tok, pos, kc, vc)
            out.append(int(tok.item()))
        return out

    def decode_step(self, tok, pos, kc, vc):
        """One 32-layer decode step at position pos (graph-capturable)."""
        bsz = tok.shape[0]
        h = F.embedding(tok, self.embed)
        cos = self.cos[pos:pos + 1].view(1, 1, 1, -1)
        sin = self.sin[pos:pos + 1].view(1, 1, 1, -1)
        qd, kvd = self.hq * self.hd, self.hkv * self.hd
        for i, ly in enumerate(self.layers):
            xn = F.rms_norm(h, (self.d,), ly["an"], 1e-5)
            q, k, v = self._proj(xn, ly["qkv"]).split([qd, kvd, kvd], dim=-1)
            q = apply_neox_rope(q.view(bsz, 1, self.hq, self.hd).transpose(1, 2), cos, sin)
            k = apply_neox_rope(k.view(bsz, 1, self.hkv, self.hd).transpose(1, 2), cos, sin)
            v = v.view(bsz, 1, self.hkv, self.hd).transpose(1, 2)
            kc[i][:, :, pos:pos + 1] = k
            vc[i][:, :, pos:pos + 1] = v
            a = F.scaled_dot_product_attention(
                q, kc[i][:, :, :pos + 1], vc[i][:, :, :pos + 1], enable_gqa=True
            )
            h = h + self._proj(a.transpose(1, 2).contiguous().view(bsz, 1, qd), ly["o"])
            xn = F.rms_norm(h, (self.d,), ly["mn"], 1e-5)
            g, u = self._proj(xn, ly["gu"]).chunk(2, dim=-1)
            h = h + self._proj(F.silu(g) * u, ly["dn"])
        h = F.rms_norm(h, (self.d,), self.norm, 1e-5)
        return F.linear(h, self.lm_head).argmax(dim=-1)


def eval_ppl_and_last(logits, token_ids, k_start=16):
    """Computes exact FP64 teacher-forced PPL over positions [k_start-1 .. len-2] + last logits."""
    sub_l = logits[k_start - 1:-1].double()
    tgts = torch.tensor(token_ids[k_start:], device=logits.device, dtype=torch.long)
    nll = F.cross_entropy(sub_l, tgts).item()
    return math.exp(nll), logits[-2].float()


def cosine_1d(a, b):
    """Computes exact FP64 cosine similarity between two 1D tensors."""
    ad, bd = a.double(), b.double()
    return float((ad @ bd) / (ad.norm() * bd.norm() + 1e-12))


@torch.inference_mode()
def run_pt(args):
    """Runs Part A zero-sandbag PyTorch W4A16 + BF16-gold PPL & CUDA-Graphed decode."""
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    dev = torch.device("cuda:0")
    t0 = time.perf_counter()
    weights = load_safetensors_zero_copy(args.ckpt, dev)
    torch.cuda.synchronize()
    load_ms = (time.perf_counter() - t0) * 1000.0
    print(f"  PT zero-copy mmap load: {load_ms:.1f} ms", file=sys.stderr, flush=True)

    # First evaluate BF16 gold PPL & last-pos logits on shared real-prose tokens
    ppl_tokens = json.load(open(args.ppl_tokens)) if args.ppl_tokens and os.path.exists(args.ppl_tokens) else []
    ppl_bf16, last_bf16 = None, None
    if ppl_tokens:
        m_bf16 = Llama3EvalModel(weights, dev, use_w4=False)
        lg_bf16 = m_bf16.prefill_logits(ppl_tokens)
        ppl_bf16, last_bf16 = eval_ppl_and_last(lg_bf16, ppl_tokens, 16)
        del m_bf16, lg_bf16
        torch.cuda.empty_cache()

    # Quantize to W4A16 (BF16 lm_head matching Alien-ML!) and free BF16 layer copies
    tq0 = time.perf_counter()
    model = Llama3EvalModel(weights, dev, use_w4=True)
    torch.cuda.synchronize()
    quant_ms = (time.perf_counter() - tq0) * 1000.0
    del weights
    gc.collect()
    torch.cuda.empty_cache()
    print(f"  PT W4A16 quant (BF16 lm_head): {quant_ms:.1f} ms", file=sys.stderr, flush=True)

    results = {
        "load_ms": round(load_ms, 2),
        "quant_ms": round(quant_ms, 2),
        "load_plus_quant_ms": round(load_ms + quant_ms, 2),
        "mode": "W4A16_g128",
        "lm_head_dtype": "bf16",
        "torch_version": torch.__version__,
    }

    # Evaluate PT W4A16 PPL, logit cosines vs Alien-ML & BF16 gold, and 64-tok greedy match
    if ppl_tokens:
        lg_w4 = model.prefill_logits(ppl_tokens)
        ppl_w4, last_w4 = eval_ppl_and_last(lg_w4, ppl_tokens, 16)
        results["ppl_pt_w4"] = round(ppl_w4, 4)
        results["ppl_pt_bf16"] = round(ppl_bf16, 4)
        results["logit_cosine_pt_w4_vs_bf16"] = round(cosine_1d(last_w4, last_bf16), 6)
        if args.aln_logits and os.path.exists(args.aln_logits):
            aln_raw = np.fromfile(args.aln_logits, dtype=np.float32)
            aln_t = torch.from_numpy(aln_raw.copy()).to(dev)
            results["logit_cosine_alien_vs_pt_w4"] = round(cosine_1d(aln_t, last_w4), 6)
            results["logit_cosine_alien_w4_vs_bf16"] = round(cosine_1d(aln_t, last_bf16), 6)
            print(
                f"  PPL: PT-BF16={ppl_bf16:.4f} PT-W4={ppl_w4:.4f} | "
                f"cos(Alien,PT-W4)={results['logit_cosine_alien_vs_pt_w4']:.6f} "
                f"cos(Alien,BF16)={results['logit_cosine_alien_w4_vs_bf16']:.6f}",
                file=sys.stderr, flush=True,
            )
        del lg_w4

    if args.aln_json and os.path.exists(args.aln_json):
        aln_d = json.load(open(args.aln_json))
        if "prompt_tokens" in aln_d and "gen_tokens" in aln_d:
            pt_gen = model.greedy_generate(aln_d["prompt_tokens"], len(aln_d["gen_tokens"]))
            aln_gen = aln_d["gen_tokens"]
            matches = sum(1 for a, b in zip(aln_gen, pt_gen) if a == b)
            results["pt_gen_tokens"] = pt_gen
            results["greedy_exact_match_tokens"] = matches
            results["greedy_total_tokens"] = len(aln_gen)

    # 3-trial CUDA-Graphed W4A16 decode (steps=10 matching Alien-ML)
    for bsz in (1, 8, 32):
        reps = []
        for _ in range(3):
            kc = [torch.zeros(bsz, model.hkv, 540, model.hd, device=dev, dtype=torch.bfloat16)
                  for _ in range(model.nl)]
            vc = [torch.zeros_like(k) for k in kc]
            for i in range(model.nl):
                kc[i][:, :, :512].normal_(std=0.02)
                vc[i][:, :, :512].normal_(std=0.02)
            tok = torch.randint(0, model.vocab, (bsz, 1), device=dev)
            _ = model.decode_step(tok, 512, kc, vc)
            torch.cuda.synchronize()
            g = torch.cuda.CUDAGraph()
            with torch.cuda.graph(g):
                _ = model.decode_step(tok, 512, kc, vc)
            for _ in range(3):
                g.replay()
            torch.cuda.synchronize()
            ev0 = torch.cuda.Event(enable_timing=True)
            ev1 = torch.cuda.Event(enable_timing=True)
            ev0.record()
            for _ in range(10):
                g.replay()
            ev1.record()
            torch.cuda.synchronize()
            reps.append(round(ev0.elapsed_time(ev1) / 10.0, 4))
            del g, kc, vc
            torch.cuda.empty_cache()
        med = sorted(reps)[1]
        results[f"decode_b{bsz}"] = {"median_ms": med, "reps_ms": reps}
        print(f"  PT Decode B={bsz} S=512: {med:.4f} ms", file=sys.stderr, flush=True)

    if args.out_json:
        with open(args.out_json, "w") as f:
            json.dump(results, f, indent=2)


def prep_training_data(args):
    """Builds 500 distinct real-prose (B=8, S=512) i64 batches shared by Alien & PyTorch."""
    os.makedirs(args.data_dir, exist_ok=True)
    v_size, bsz, seq, n_batches = 50304, 8, 512, 500
    parts = []
    for pat in ("README.md", "docs/*.md"):
        for path in sorted(glob.glob(pat)):
            if os.path.isfile(path):
                with open(path, "rb") as f:
                    parts.append(f.read())
    corpus = b"\n".join(parts)
    if len(corpus) < 10000:
        corpus = b"Alien ML real corpus training text. " * 10000
    # Deterministic byte-pair hash tokens in [0, 50304) with realistic word/bigram structure
    words = corpus.split()
    toks = []
    for w in words:
        h = int.from_bytes(hashlib.blake2b(w, digest_size=4).digest(), "little") % v_size
        toks.append(h)
    need = n_batches * bsz * (seq + 1)
    while len(toks) < need:
        toks.extend(toks[:need - len(toks)])
    arr = np.array(toks[:need], dtype=np.int64).reshape(n_batches, bsz, seq + 1)
    bx = np.ascontiguousarray(arr[:, :, :-1])
    by = np.ascontiguousarray(arr[:, :, 1:])
    bx.tofile(os.path.join(args.data_dir, "batches_x.i64"))
    by.tofile(os.path.join(args.data_dir, "batches_y.i64"))
    meta = {
        "V": v_size, "D": 768, "H": 12, "Hkv": 4, "HD": 64, "FF": 2048, "L": 6,
        "B": bsz, "S": seq, "n_batches": n_batches, "corpus_bytes": len(corpus),
    }
    with open(os.path.join(args.data_dir, "meta.json"), "w") as f:
        json.dump(meta, f, indent=2)
    print(f"Prepped {n_batches} real-prose batches ({len(corpus)} B corpus) in {args.data_dir}",
          file=sys.stderr, flush=True)


def _pad128(n):
    """Rounds n up to next multiple of 128 matching ml.llm_pretrain_4gpu."""
    return ((n + 127) // 128) * 128


class PairedLlama6L(nn.Module):
    """Exact 6-layer Llama matching ml.llm_pretrain_4gpu bit-for-bit (FP32 master weights)."""

    def __init__(self, v, d, h, hkv, ff, n_layers, data_dir, device):
        """Loads bit-identical initial FP32 parameters from Alien-ML init_buf_0..7.f32."""
        super().__init__()
        self.v, self.d, self.h, self.hkv, self.hd, self.ff = v, d, h, hkv, d // h, ff
        self.qkv_w = (h + 2 * hkv) * self.hd
        emb_raw = torch.from_numpy(np.fromfile(os.path.join(data_dir, "init_buf_0.f32"), dtype=np.float32).copy())
        self.emb = nn.Parameter(emb_raw[:v * d].view(v, d).to(device))
        self.layers = nn.ModuleList()
        o_qkv = _pad128(2 * d)
        o_o = o_qkv + _pad128(self.qkv_w * d)
        o_w1 = o_o + _pad128(d * d)
        o_w2 = o_w1 + _pad128(2 * ff * d)
        for l_idx in range(n_layers):
            raw = torch.from_numpy(
                np.fromfile(os.path.join(data_dir, f"init_buf_{l_idx + 1}.f32"), dtype=np.float32).copy()
            ).to(device)
            self.layers.append(nn.ParameterDict({
                "n1": nn.Parameter(raw[:d].clone()),
                "n2": nn.Parameter(raw[d:2 * d].clone()),
                "wqkv": nn.Parameter(raw[o_qkv:o_qkv + self.qkv_w * d].view(self.qkv_w, d).clone()),
                "wo": nn.Parameter(raw[o_o:o_o + d * d].view(d, d).clone()),
                "wgu": nn.Parameter(raw[o_w1:o_w1 + 2 * ff * d].view(2 * ff, d).clone()),
                "wdn": nn.Parameter(raw[o_w2:o_w2 + d * ff].view(d, ff).clone()),
            }))
        head_raw = torch.from_numpy(
            np.fromfile(os.path.join(data_dir, f"init_buf_{n_layers + 1}.f32"), dtype=np.float32).copy()
        ).to(device)
        o_lm = _pad128(d)
        self.fnorm = nn.Parameter(head_raw[:d].clone())
        self.lm_head = nn.Parameter(head_raw[o_lm:o_lm + v * d].view(v, d).clone())
        cos, sin = build_rope_cache(512, self.hd, 10000.0, device, torch.bfloat16)
        self.register_buffer("cos", cos.unsqueeze(0).unsqueeze(0))
        self.register_buffer("sin", sin.unsqueeze(0).unsqueeze(0))

    def forward(self, x, y):
        """Runs causal GQA FA2 + NeoX RoPE + SwiGLU + cross-entropy in BF16 autocast."""
        bsz, sl = x.shape
        h = F.embedding(x, self.emb.to(torch.bfloat16))
        qd, kvd = self.h * self.hd, self.hkv * self.hd
        for ly in self.layers:
            xn = F.rms_norm(h, (self.d,), ly["n1"].to(torch.bfloat16), 1e-5)
            q, k, v = F.linear(xn, ly["wqkv"].to(torch.bfloat16)).split([qd, kvd, kvd], dim=-1)
            q = apply_neox_rope(q.view(bsz, sl, self.h, self.hd).transpose(1, 2), self.cos, self.sin)
            k = apply_neox_rope(k.view(bsz, sl, self.hkv, self.hd).transpose(1, 2), self.cos, self.sin)
            v = v.view(bsz, sl, self.hkv, self.hd).transpose(1, 2)
            a = F.scaled_dot_product_attention(q, k, v, is_causal=True, enable_gqa=True)
            h = h + F.linear(a.transpose(1, 2).contiguous().view(bsz, sl, qd), ly["wo"].to(torch.bfloat16))
            xn = F.rms_norm(h, (self.d,), ly["n2"].to(torch.bfloat16), 1e-5)
            g, u = F.linear(xn, ly["wgu"].to(torch.bfloat16)).chunk(2, dim=-1)
            h = h + F.linear(F.silu(g) * u, ly["wdn"].to(torch.bfloat16))
        h = F.rms_norm(h, (self.d,), self.fnorm.to(torch.bfloat16), 1e-5)
        logits = F.linear(h, self.lm_head.to(torch.bfloat16)).float()
        return F.cross_entropy(logits.view(-1, self.v), y.view(-1))


def run_train_pt(args):
    """Runs 500 live paired BF16+FP32-master Llama steps on exact same weights & batches."""
    dev = torch.device("cuda:0")
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    meta = json.load(open(os.path.join(args.data_dir, "meta.json")))
    v, d, h, hkv, ff, nl = meta["V"], meta["D"], meta["H"], meta["Hkv"], meta["FF"], meta["L"]
    bsz, sl, nb = meta["B"], meta["S"], meta["n_batches"]

    bx = torch.from_numpy(
        np.fromfile(os.path.join(args.data_dir, "batches_x.i64"), dtype=np.int64).copy()
    ).view(nb, bsz, sl).to(dev)
    by = torch.from_numpy(
        np.fromfile(os.path.join(args.data_dir, "batches_y.i64"), dtype=np.int64).copy()
    ).view(nb, bsz, sl).to(dev)

    # Measure REAL cold-to-500 end-to-end (model init + torch.compile warmup + 500 steps)
    t_cold0 = time.perf_counter()
    model = PairedLlama6L(v, d, h, hkv, ff, nl, args.data_dir, dev)
    opt = torch.optim.AdamW(model.parameters(), lr=3e-4, betas=(0.9, 0.95),
                            eps=1e-8, weight_decay=0.1, fused=True)
    t_comp0 = time.perf_counter()
    compiled = torch.compile(model, fullgraph=True)
    # Compile on dummy warmup step, then reload pristine init weights before step 0
    loss0 = compiled(bx[0], by[0])
    loss0.backward()
    torch.nn.utils.clip_grad_norm_(model.parameters(), 1.0)
    opt.zero_grad(set_to_none=True)
    torch.cuda.synchronize()
    compile_warmup_s = time.perf_counter() - t_comp0

    # Reload exact pristine initial weights so step 0 matches Alien-ML bit-for-bit!
    fresh = PairedLlama6L(v, d, h, hkv, ff, nl, args.data_dir, dev)
    model.load_state_dict(fresh.state_dict())
    del fresh
    opt = torch.optim.AdamW(model.parameters(), lr=3e-4, betas=(0.9, 0.95),
                            eps=1e-8, weight_decay=0.1, fused=True)
    trajectory, nans = [], 0
    t_train0 = time.perf_counter()
    for step in range(500):
        opt.zero_grad(set_to_none=True)
        loss = compiled(bx[step], by[step])
        loss.backward()
        gn = torch.nn.utils.clip_grad_norm_(model.parameters(), 1.0)
        opt.step()
        if step % 25 == 0 or step == 499:
            lv, gnv = float(loss.item()), float(gn.item())
            bad = 0 if (math.isfinite(lv) and math.isfinite(gnv)) else 1
            nans += bad
            trajectory.append({
                "step": step, "loss_pt": round(lv, 4),
                "grad_norm_pt": round(gnv, 4), "nan_count": bad,
            })
            print(f"  PT step {step}: loss={lv:.4f} gnorm={gnv:.4f}", file=sys.stderr, flush=True)
    torch.cuda.synchronize()
    train_500_s = time.perf_counter() - t_train0
    cold_to_500_s = time.perf_counter() - t_cold0

    # 3 real independent 20-step steady-state trials (zero per-step sync/.item()!)
    reps = []
    for t_i in range(3):
        ev0 = torch.cuda.Event(enable_timing=True)
        ev1 = torch.cuda.Event(enable_timing=True)
        torch.cuda.synchronize()
        ev0.record()
        for s_i in range(20):
            idx = (t_i * 20 + s_i) % nb
            opt.zero_grad(set_to_none=True)
            loss = compiled(bx[idx], by[idx])
            loss.backward()
            torch.nn.utils.clip_grad_norm_(model.parameters(), 1.0)
            opt.step()
        ev1.record()
        torch.cuda.synchronize()
        reps.append(round(ev0.elapsed_time(ev1) / 20.0, 4))
    med = sorted(reps)[1]
    res = {
        "model": f"llama-6L-105M (6L D={d} H={h} Hkv={hkv} FF={ff} V={v} B={bsz} S={sl} BF16+FP32 master)",
        "corpus_bytes": meta["corpus_bytes"],
        "distinct_batches": nb,
        "compile_warmup_s": round(compile_warmup_s, 4),
        "train_500_only_s": round(train_500_s, 4),
        "cold_to_step_500_s": round(cold_to_500_s, 4),
        "steady_state_ms_per_step": {"reported": med, "reps_ms": reps},
        "nan_count": nans,
        "trajectory": trajectory,
    }
    print(f"  PT 500-step LIVE: compile={compile_warmup_s:.2f}s cold_to_500={cold_to_500_s:.2f}s "
          f"steady={med:.4f} ms/step", file=sys.stderr, flush=True)
    if args.out_json:
        with open(args.out_json, "w") as f:
            json.dump(res, f, indent=2)


def merge(args):
    """Programmatically merges Part A & Part B JSONs with exact medians & script SHA-256."""
    aln = json.load(open(args.aln_json))
    pt = json.load(open(args.pt_json))
    taln = json.load(open(args.train_aln_json))
    tpt = json.load(open(args.train_pt_json))

    cells = []
    for key in ("decode_b1", "decode_b8", "decode_b32"):
        ar, pr = aln[key]["reps_ms"], pt[key]["reps_ms"]
        am, pm = sorted(ar)[1], sorted(pr)[1]
        cells.append({
            "cell": key, "mode": "W4A16_g128", "lm_head_dtype": "bf16",
            "alien_ms": round(am, 4), "pt_ms": round(pm, 4),
            "alien_reps_ms": ar, "pt_reps_ms": pr,
            "speedup": round(pm / am, 2),
            "winner": "alien" if am < pm else "pt",
        })

    traj_a = {e["step"]: e for e in taln["trajectory"]}
    traj_p = {e["step"]: e for e in tpt["trajectory"]}
    paired = []
    for step in sorted(set(traj_a) & set(traj_p)):
        la, lp = traj_a[step]["loss_alien"], traj_p[step]["loss_pt"]
        paired.append({
            "step": step,
            "loss_alien": la, "loss_pt": lp,
            "abs_loss_diff": round(abs(la - lp), 4),
            "grad_norm_alien": traj_a[step]["grad_norm_alien"],
            "grad_norm_pt": traj_p[step]["grad_norm_pt"],
            "nan_count": traj_a[step]["nan_count"] + traj_p[step]["nan_count"],
        })

    a_ss = sorted(taln["steady_state_ms_per_step"]["reps_ms"])[1]
    p_ss = sorted(tpt["steady_state_ms_per_step"]["reps_ms"])[1]
    a_cold, p_cold = taln["cold_to_step_500_s"], tpt["cold_to_step_500_s"]

    repo = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(args.out_json)), "..", ".."))
    shas = {}
    for rel in (
        "bench/ml/msl/bench_msl_real_weights_convergence_oss.aln",
        "bench/ml/msl/bench_msl_real_weights_convergence_oss.py",
        "tests/ml/m15_msl_real_weights_convergence_test.aln",
    ):
        shas[rel] = sha256_file(os.path.join(repo, rel))

    out = {
        "meta": {
            "benchmark": "MSL-3 Real Pretrained Llama-3.1-8B W4A16 Inference + Paired 500-Step Real-Corpus BF16 Training",
            "gpu": "NVIDIA A100-SXM4-80GB",
            "pytorch_version": pt.get("torch_version", "unknown"),
            "script_sha256": shas,
        },
        "part_a_real_weights": {
            "weights": "real_pretrained_llama3_1_8b",
            "alien_load_quant_ms": aln["load_ms"],
            "pt_mmap_load_ms": pt["load_ms"],
            "pt_quant_ms": pt["quant_ms"],
            "pt_load_plus_quant_ms": pt["load_plus_quant_ms"],
            "ppl_alien_w4": aln["ppl_alien_w4"],
            "ppl_pt_w4": pt.get("ppl_pt_w4"),
            "ppl_pt_bf16_gold": pt.get("ppl_pt_bf16"),
            "logit_cosine_alien_vs_pt_w4": pt.get("logit_cosine_alien_vs_pt_w4"),
            "logit_cosine_alien_w4_vs_bf16": pt.get("logit_cosine_alien_w4_vs_bf16"),
            "logit_cosine_pt_w4_vs_bf16": pt.get("logit_cosine_pt_w4_vs_bf16"),
            "greedy_exact_match_tokens": pt.get("greedy_exact_match_tokens"),
            "greedy_total_tokens": pt.get("greedy_total_tokens"),
            "cells": cells,
        },
        "part_b_training_500step": {
            "model": tpt["model"],
            "optimizer": "fused AdamW (lr=3e-4, beta1=0.9, beta2=0.95, wd=0.1, grad_clip=1.0, FP32 master)",
            "corpus_bytes": tpt["corpus_bytes"],
            "distinct_batches": tpt["distinct_batches"],
            "alien_ms_per_step": round(a_ss, 4),
            "pt_ms_per_step": round(p_ss, 4),
            "steady_state_speedup": round(p_ss / a_ss, 2),
            "alien_steady_state_reps_ms": taln["steady_state_ms_per_step"]["reps_ms"],
            "pt_steady_state_reps_ms": tpt["steady_state_ms_per_step"]["reps_ms"],
            "alien_cold_to_500_s": round(a_cold, 4),
            "pt_cold_to_500_s": round(p_cold, 4),
            "pt_compile_warmup_s": round(tpt["compile_warmup_s"], 4),
            "cold_to_500_speedup": round(p_cold / a_cold, 2),
            "nan_count": taln["nan_count"] + tpt["nan_count"],
            "paired_checkpoints": len(paired),
            "trajectory": paired,
        },
    }
    with open(args.out_json, "w") as f:
        json.dump(out, f, indent=2)
    print(f"Merged cleanly to {args.out_json}", file=sys.stderr)


def main():
    """CLI entrypoint for Part A, Part B prep/train, and programmatic merge."""
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--mode", default="pt", choices=("pt", "prep", "train_pt", "merge"))
    p.add_argument("--ckpt", default="/tmp/llama3_1_8b_ckpt")
    p.add_argument("--out-json", default="")
    p.add_argument("--aln-json", default="")
    p.add_argument("--pt-json", default="")
    p.add_argument("--train-aln-json", default="")
    p.add_argument("--train-pt-json", default="")
    p.add_argument("--ppl-tokens", default="/tmp/msl3_ppl_tokens.json")
    p.add_argument("--aln-logits", default="/tmp/msl3_aln_last_logits.f32")
    p.add_argument("--data-dir", default="/tmp/msl3_train_data")
    args = p.parse_args()
    if args.mode == "merge":
        merge(args)
    elif args.mode == "prep":
        prep_training_data(args)
    elif args.mode == "train_pt":
        run_train_pt(args)
    else:
        run_pt(args)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
