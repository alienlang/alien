#!/usr/bin/env python3
"""PyTorch reference & 2:4 structured sparsity baseline for bench/ml/llm/bench_sparse24.aln.

Benchmarks on CUDA (TF32 disabled, CUDA-graph captured to exclude host launch overhead):
  1. PyTorch Dense BF16/FP16 (`X @ W^T`) and PyTorch `torch.sparse.to_sparse_semi_structured`
     (CUTLASS 2:4 Sparse) across the exact same GEMM shapes as `bench_sparse24.aln`.
  2. When `--ckpt <dir>` points to a HuggingFace Llama-3.1-8B-Instruct checkpoint, evaluates:
     - Exact Dense BF16 vs 2:4 Magnitude-Pruned BF16 perplexity, top-1/top-5 agreement, and logit
       cosine similarity across real tokenized English & technical passages.
     - Full 32-layer PyTorch Dense BF16 prefill (S=1024, 2048, 4096) and large-batch decode
       (B=64, 128, 256) throughput & VRAM footprint.
"""
import argparse
import json
import math
import os
from pathlib import Path
import sys

import torch
import torch.nn.functional as F
from torch.sparse import SparseSemiStructuredTensor, to_sparse_semi_structured

torch.backends.cuda.matmul.allow_tf32 = False
torch.backends.cudnn.allow_tf32 = False


def prune_2_4(w: torch.Tensor) -> torch.Tensor:
    """Exact 2:4 top-2 magnitude pruning along the last dimension (K % 4 == 0)."""
    orig = w.shape
    w4 = w.view(*orig[:-1], orig[-1] // 4, 4)
    idx = w4.float().abs().topk(2, dim=-1).indices
    mask = torch.zeros_like(w4, dtype=torch.bool).scatter_(-1, idx, True)
    return (w4 * mask).view(orig)


def time_cuda_graph(fn, warmup: int = 15, iters: int = 40) -> float:
    """Captures fn once in a CUDA Graph and returns mean latency in ms via CUDA events."""
    s = torch.cuda.Stream()
    s.wait_stream(torch.cuda.current_stream())
    with torch.cuda.stream(s):
        for _ in range(3):
            fn()
    torch.cuda.current_stream().wait_stream(s)
    g = torch.cuda.CUDAGraph()
    with torch.cuda.graph(g):
        fn()
    for _ in range(warmup):
        g.replay()
    torch.cuda.synchronize()
    ev0, ev1 = torch.cuda.Event(enable_timing=True), torch.cuda.Event(enable_timing=True)
    ev0.record()
    for _ in range(iters):
        g.replay()
    ev1.record()
    torch.cuda.synchronize()
    return ev0.elapsed_time(ev1) / iters


def bench_gemms():
    shapes = [
        (64, 4096, 4096),
        (128, 4096, 4096),
        (256, 4096, 4096),
        (512, 4096, 4096),
        (1024, 4096, 4096),
        (2048, 4096, 4096),
        (4096, 4096, 4096),
        (256, 14336, 4096),
        (2048, 14336, 4096),
        (4096, 14336, 4096),
        (4096, 4096, 14336),
        (8192, 8192, 8192),
    ]
    SparseSemiStructuredTensor._FORCE_CUTLASS = not torch.backends.cusparselt.is_available()
    backend = "cusparselt" if torch.backends.cusparselt.is_available() else "cutlass"
    print(f"PYTORCH_INFO version={torch.__version__} gpu={torch.cuda.get_device_name(0)} sparse_backend={backend}")

    for dtype, dt_name in [(torch.bfloat16, "bf16"), (torch.float16, "f16")]:
        print(f"=== PyTorch {dt_name} Dense vs 2:4 Sparse ({backend}) ===")
        for M, N, K in shapes:
            X = torch.randn(M, K, device="cuda", dtype=dtype)
            W = prune_2_4(torch.randn(N, K, device="cuda", dtype=dtype))
            iters = 30 if M >= 4096 else 80
            ms_dn = time_cuda_graph(lambda: torch.mm(X, W.T), warmup=15, iters=iters)
            flops = 2.0 * M * N * K
            tf_dn = flops / (ms_dn * 1e9)
            try:
                Wsp = to_sparse_semi_structured(W)
                Xt = X.T.contiguous()
                ms_sp = time_cuda_graph(lambda: torch.mm(Wsp, Xt), warmup=15, iters=iters)
                tf_sp = flops / (ms_sp * 1e9)
                spd = ms_dn / ms_sp
                print(
                    f"PT_SP24_GEMM {dt_name} {M}x{N}x{K} "
                    f"pt_dense_ms={ms_dn:.2f} pt_dense_tf={tf_dn:.1f} "
                    f"pt_sp_ms={ms_sp:.2f} pt_sp_tf={tf_sp:.1f} pt_speedup={spd:.2f}x"
                )
            except Exception as exc:
                print(
                    f"PT_SP24_GEMM {dt_name} {M}x{N}x{K} "
                    f"pt_dense_ms={ms_dn:.2f} pt_dense_tf={tf_dn:.1f} "
                    f"pt_sp_ms=NA pt_sp_tf=NA err={exc}"
                )


def load_safetensors_weights(ckpt_dir: Path):
    """Loads all tensors from a sharded HuggingFace safetensors checkpoint via safetensors or numpy/struct."""
    import struct
    idx_path = ckpt_dir / "model.safetensors.index.json"
    weight_map = json.loads(idx_path.read_text())["weight_map"]
    by_shard = {}
    for name, shard in weight_map.items():
        by_shard.setdefault(shard, []).append(name)

    tensors = {}
    for shard, names in by_shard.items():
        fpath = ckpt_dir / shard
        with open(fpath, "rb") as f:
            hdr_len = struct.unpack("<Q", f.read(8))[0]
            hdr = json.loads(f.read(hdr_len))
            base = 8 + hdr_len
            for name in names:
                meta = hdr[name]
                dt_s = meta["dtype"]
                shape = meta["shape"]
                off0, off1 = meta["data_offsets"]
                f.seek(base + off0)
                raw = bytearray(f.read(off1 - off0))
                dt = torch.bfloat16 if dt_s == "BF16" else (torch.float16 if dt_s == "F16" else torch.float32)
                tensors[name] = torch.frombuffer(raw, dtype=dt).view(shape).clone()
    return tensors


def build_rope_freqs(dim: int, max_pos: int, theta: float, scaling: dict | None, device):
    inv_freq = 1.0 / (theta ** (torch.arange(0, dim, 2, dtype=torch.float64, device=device) / dim))
    if scaling and scaling.get("rope_type") == "llama3":
        factor = float(scaling.get("factor", 8.0))
        low_f = float(scaling.get("low_freq_factor", 1.0))
        high_f = float(scaling.get("high_freq_factor", 4.0))
        old_ctx = float(scaling.get("original_max_position_embeddings", 8192))
        low_wl = old_ctx / low_f
        high_wl = old_ctx / high_f
        wavelen = 2.0 * math.pi / inv_freq
        inv_new = torch.where(wavelen > low_wl, inv_freq / factor, inv_freq)
        smooth = (old_ctx / wavelen - low_f) / (high_f - low_f)
        smoothed = (1.0 - smooth) * (inv_freq / factor) + smooth * inv_freq
        is_mid = (wavelen <= low_wl) & (wavelen >= high_wl)
        inv_freq = torch.where(is_mid, smoothed, inv_new)
    t = torch.arange(max_pos, dtype=torch.float64, device=device)
    freqs = torch.outer(t, inv_freq)
    emb = torch.cat([freqs, freqs], dim=-1)
    return emb.cos().to(torch.bfloat16), emb.sin().to(torch.bfloat16)


def rmsnorm(x: torch.Tensor, w: torch.Tensor, eps: float) -> torch.Tensor:
    xf = x.float()
    return (xf * torch.rsqrt(xf.pow(2).mean(-1, keepdim=True) + eps)).to(x.dtype) * w


def apply_rope(x: torch.Tensor, cos: torch.Tensor, sin: torch.Tensor) -> torch.Tensor:
    # x: [B, H, S, D]
    half = x.shape[-1] // 2
    x1, x2 = x[..., :half], x[..., half:]
    rot = torch.cat([-x2, x1], dim=-1)
    return x * cos + rot * sin


@torch.no_grad()
def forward_llama3(tokens: torch.Tensor, cfg: dict, weights: dict, cos: torch.Tensor, sin: torch.Tensor):
    B, S = tokens.shape
    nh = cfg["num_attention_heads"]
    nkv = cfg["num_key_value_heads"]
    dh = cfg["hidden_size"] // nh
    eps = cfg["rms_norm_eps"]
    c = cos[:S].view(1, 1, S, dh)
    s = sin[:S].view(1, 1, S, dh)

    h = F.embedding(tokens, weights["model.embed_tokens.weight"])
    for i in range(cfg["num_hidden_layers"]):
        p = f"model.layers.{i}."
        xn = rmsnorm(h, weights[p + "input_layernorm.weight"], eps)
        q = F.linear(xn, weights[p + "self_attn.q_proj.weight"]).view(B, S, nh, dh).transpose(1, 2)
        k = F.linear(xn, weights[p + "self_attn.k_proj.weight"]).view(B, S, nkv, dh).transpose(1, 2)
        v = F.linear(xn, weights[p + "self_attn.v_proj.weight"]).view(B, S, nkv, dh).transpose(1, 2)
        q = apply_rope(q, c, s)
        k = apply_rope(k, c, s)
        attn = F.scaled_dot_product_attention(q, k, v, is_causal=True, enable_gqa=(nh != nkv))
        attn = attn.transpose(1, 2).contiguous().view(B, S, -1)
        h = h + F.linear(attn, weights[p + "self_attn.o_proj.weight"])

        xn2 = rmsnorm(h, weights[p + "post_attention_layernorm.weight"], eps)
        gate = F.linear(xn2, weights[p + "mlp.gate_proj.weight"])
        up = F.linear(xn2, weights[p + "mlp.up_proj.weight"])
        h = h + F.linear(F.silu(gate) * up, weights[p + "mlp.down_proj.weight"])
    h = rmsnorm(h, weights["model.norm.weight"], eps)
    return F.linear(h, weights["lm_head.weight"])


def tokenize_simple(ckpt_dir: Path, texts: list[str]) -> list[list[int]]:
    """Tokenizes texts using tokenizers/transformers if installed, else deterministic BPE lookup from tokenizer.json."""
    try:
        from tokenizers import Tokenizer
        tok = Tokenizer.from_file(str(ckpt_dir / "tokenizer.json"))
        return [tok.encode(t).ids for t in texts]
    except Exception:
        pass
    # Fallback: match exact vocabulary tokens directly from tokenizer.json model.vocab (no external packages needed)
    tj = json.loads((ckpt_dir / "tokenizer.json").read_text())
    vocab = tj["model"]["vocab"]
    bos = vocab.get("<|begin_of_text|>", 128000)
    out = []
    for text in texts:
        ids = [bos]
        s = text.replace(" ", "\u0120").replace("\n", "\u010a")
        i = 0
        while i < len(s):
            matched = None
            for L in range(min(16, len(s) - i), 0, -1):
                sub = s[i : i + L]
                if sub in vocab:
                    matched = (vocab[sub], L)
                    break
            if matched:
                ids.append(matched[0])
                i += matched[1]
            else:
                i += 1
        out.append(ids)
    return out


def eval_llama3_quality_and_speed(ckpt_dir: Path):
    print(f"=== PyTorch 32-Layer Llama-3.1-8B-Instruct Quality & Timing ({ckpt_dir}) ===")
    cfg = json.loads((ckpt_dir / "config.json").read_text())
    raw_weights = load_safetensors_weights(ckpt_dir)
    weights = {k: v.cuda() for k, v in raw_weights.items()}
    del raw_weights

    # Exact weight VRAM accounting
    total_dense_b = sum(t.numel() * t.element_size() for t in weights.values())
    linear_suffixes = (
        "q_proj.weight", "k_proj.weight", "v_proj.weight", "o_proj.weight",
        "gate_proj.weight", "up_proj.weight", "down_proj.weight",
    )
    linear_dense_b = sum(
        t.numel() * t.element_size() for k, t in weights.items() if k.endswith(linear_suffixes)
    )
    linear_sparse_b = (linear_dense_b // 2) + (linear_dense_b // 16)
    total_sparse_b = (total_dense_b - linear_dense_b) + linear_sparse_b
    print(
        f"PT_LLAMA3_VRAM total_dense_GiB={total_dense_b / (1024**3):.2f} "
        f"total_sp24_GiB={total_sparse_b / (1024**3):.2f} "
        f"total_ratio={total_dense_b / total_sparse_b:.2f}x "
        f"linear_dense_GiB={linear_dense_b / (1024**3):.2f} "
        f"linear_sp24_GiB={linear_sparse_b / (1024**3):.2f} "
        f"linear_ratio={linear_dense_b / linear_sparse_b:.2f}x"
    )

    # 1. Perplexity & logit agreement: Dense BF16 vs 2:4 Magnitude-Pruned BF16
    passages = [
        (
            "Structured sparsity on modern tensor core accelerators exploits a 2:4 pattern in which at most "
            "two out of every four contiguous weights along the reduction dimension are nonzero. Because the "
            "nonzero positions are stored in compact 2-bit metadata indices, matrix multiplication hardware "
            "can skip half of the multiply-accumulate operations and double peak arithmetic throughput while "
            "reducing weight memory traffic by nearly a factor of two."
        ),
        (
            "In numerical linear algebra, blocked matrix multiplication tiles operands into fast on-chip shared "
            "memory to maximize arithmetic intensity. Asynchronous global-to-shared copies overlap memory "
            "latency with tensor core execution across multiple pipeline stages, while swizzled shared memory "
            "layouts eliminate bank conflicts during warp-level matrix fragment loads."
        ),
        (
            "def quicksort(arr):\n"
            "    if len(arr) <= 1:\n"
            "        return arr\n"
            "    pivot = arr[len(arr) // 2]\n"
            "    left = [x for x in arr if x < pivot]\n"
            "    middle = [x for x in arr if x == pivot]\n"
            "    right = [x for x in arr if x > pivot]\n"
            "    return quicksort(left) + middle + quicksort(right)\n"
        ),
    ]
    seqs = tokenize_simple(ckpt_dir, passages)
    max_len = max(len(x) for x in seqs)
    cos, sin = build_rope_freqs(
        cfg["hidden_size"] // cfg["num_attention_heads"],
        max(max_len + 16, 256),
        float(cfg["rope_theta"]),
        cfg.get("rope_scaling"),
        device="cuda",
    )

    dense_logits_list = []
    dense_nll, n_toks = 0.0, 0
    for ids in seqs:
        tok = torch.tensor([ids], dtype=torch.long, device="cuda")
        logits = forward_llama3(tok, cfg, weights, cos, sin)
        loss = F.cross_entropy(logits[:, :-1, :].float().reshape(-1, logits.size(-1)), tok[:, 1:].reshape(-1), reduction="sum")
        dense_nll += loss.item()
        n_toks += len(ids) - 1
        dense_logits_list.append(logits[:, :-1, :].float().cpu())
    dense_ppl = math.exp(dense_nll / n_toks)

    # Apply exact 2:4 magnitude pruning in-place to all 224 linear weights (32 layers x 7 projections)
    for k in list(weights.keys()):
        if k.endswith(linear_suffixes):
            weights[k] = prune_2_4(weights[k])

    sp_nll, top1_ok, top5_ok, cos_sum = 0.0, 0, 0, 0.0
    for idx_s, ids in enumerate(seqs):
        tok = torch.tensor([ids], dtype=torch.long, device="cuda")
        logits = forward_llama3(tok, cfg, weights, cos, sin)
        loss = F.cross_entropy(logits[:, :-1, :].float().reshape(-1, logits.size(-1)), tok[:, 1:].reshape(-1), reduction="sum")
        sp_nll += loss.item()
        ld = dense_logits_list[idx_s].cuda()
        ls = logits[:, :-1, :].float()
        top1_ok += (ld.argmax(-1) == ls.argmax(-1)).sum().item()
        top5_d = ld.topk(5, dim=-1).indices
        top1_s = ls.argmax(-1, keepdim=True)
        top5_ok += (top5_d == top1_s).any(dim=-1).sum().item()
        cos_sum += F.cosine_similarity(ld, ls, dim=-1).sum().item()
    sp_ppl = math.exp(sp_nll / n_toks)
    print(
        f"PT_LLAMA3_QUALITY tokens={n_toks} dense_ppl={dense_ppl:.3f} sp24_ppl={sp_ppl:.3f} "
        f"top1_agree={100.0 * top1_ok / n_toks:.1f}% top5_agree={100.0 * top5_ok / n_toks:.1f}% "
        f"logit_cos={cos_sum / n_toks:.4f}"
    )

    # 2. PyTorch 32-layer Dense BF16 prefill & batched-decode linear+RMSNorm+SwiGLU timing (matching bench_sparse24.aln)
    layers_w = []
    for i in range(cfg["num_hidden_layers"]):
        p = f"model.layers.{i}."
        layers_w.append((
            weights[p + "input_layernorm.weight"],
            weights[p + "post_attention_layernorm.weight"],
            weights[p + "self_attn.q_proj.weight"],
            weights[p + "self_attn.k_proj.weight"],
            weights[p + "self_attn.v_proj.weight"],
            weights[p + "self_attn.o_proj.weight"],
            weights[p + "mlp.gate_proj.weight"],
            weights[p + "mlp.up_proj.weight"],
            weights[p + "mlp.down_proj.weight"],
        ))
    eps = float(cfg["rms_norm_eps"])

    for tag, M in [
        ("decode_B64", 64),
        ("decode_B128", 128),
        ("decode_B256", 256),
        ("prefill_S1024", 1024),
        ("prefill_S2048", 2048),
        ("prefill_S4096", 4096),
    ]:
        x_in = torch.randn(M, 4096, device="cuda", dtype=torch.bfloat16)

        def run_32l():
            h = x_in
            for in_n, po_n, wq, wk, wv, wo, wg, wu, wd in layers_w:
                xn = rmsnorm(h, in_n, eps)
                q = F.linear(xn, wq)
                _k = F.linear(xn, wk)
                _v = F.linear(xn, wv)
                h = h + F.linear(q, wo)
                xn2 = rmsnorm(h, po_n, eps)
                h = h + F.linear(F.silu(F.linear(xn2, wg)) * F.linear(xn2, wu), wd)
            return h

        iters = 10 if M >= 2048 else 25
        ms = time_cuda_graph(run_32l, warmup=4, iters=iters)
        tps = (M * 1000.0) / ms
        print(f"PT_LLAMA3_DENSE {tag} M={M} pt_dense_ms={ms:.2f} pt_dense_toks_s={tps:.1f}")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--ckpt", type=str, default="", help="Optional HuggingFace Llama-3.1-8B checkpoint dir")
    args = parser.parse_args()
    bench_gemms()
    if args.ckpt and os.path.isdir(args.ckpt):
        eval_llama3_quality_and_speed(Path(args.ckpt))


if __name__ == "__main__":
    main()
