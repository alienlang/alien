#!/usr/bin/env python3
"""Open-source reference worker for bench_recsys_perf_c1.aln.

Driven line-by-line over stdin/stdout so the Alien harness can strictly interleave
(BEFORE, AFTER, PyTorch/FAISS) rounds in the same quiet window.
"""

import os
import sys
import time
import math
import numpy as np
import torch
import torch.nn.functional as F

try:
    import faiss
except Exception:
    faiss = None


def det_f32(n: int, seed: int) -> np.ndarray:
    s = np.empty(n, dtype=np.int64)
    v = (seed + 1) & 0x7FFFFFFF
    for i in range(n):
        v = (v * 48271) % 2147483647
        s[i] = v
    return (((s % 1500).astype(np.float32) / 500.0) - 1.5).astype(np.float32)


def make_skew_lens(B: int, max_s: int):
    lens = []
    for b in range(B):
        if b % 7 == 0:
            lb = max_s
        elif b % 3 == 0:
            lb = max_s // 2
        else:
            lb = 16 + ((b * 13) % max(1, (max_s // 2) - 16))
        lens.append(min(lb, max_s))
    return lens


def hstu_pt_fwd_bwd(Q, K, V, bias, lens, max_s, scale, causal, run_bwd, is_bf16):
    """Padded PyTorch reference HSTU attention (same math as Alien Flash-HSTU)."""
    B, H, S, D = Q.shape
    dt = torch.bfloat16 if is_bf16 else torch.float32
    q = Q.detach().to(dt).requires_grad_(run_bwd)
    k = K.detach().to(dt).requires_grad_(run_bwd)
    v = V.detach().to(dt).requires_grad_(run_bwd)
    b_t = bias.detach().to(torch.float32).requires_grad_(run_bwd) if bias is not None else None
    mask = torch.zeros((B, 1, S, S), dtype=torch.bool)
    for bi, lb in enumerate(lens):
        if causal:
            m = torch.tril(torch.ones((lb, lb), dtype=torch.bool))
        else:
            m = torch.ones((lb, lb), dtype=torch.bool)
        mask[bi, 0, :lb, :lb] = m
    t0 = time.perf_counter()
    scores = torch.matmul(q, k.transpose(-2, -1)).float() * scale
    if b_t is not None:
        scores = scores + b_t
    w = F.silu(scores) * (1.0 / float(max_s))
    w = w.masked_fill(~mask, 0.0)
    out = torch.matmul(w.to(dt), v)
    if run_bwd:
        g = torch.ones_like(out)
        out.backward(g)
    t1 = time.perf_counter()
    return t1 - t0


def interact_pt_fwd(dense, sparse, triu_r, triu_c):
    x = torch.cat([dense.unsqueeze(1), sparse], dim=1)  # [B, T+1, D]
    z = torch.bmm(x, x.transpose(1, 2))                 # [B, T+1, T+1]
    flat = z[:, triu_r, triu_c]                         # [B, P]
    return torch.cat([dense, flat], dim=1)


def main():
    torch_threads = int(os.environ.get("BENCH_THREADS", "8"))
    torch.set_num_threads(torch_threads)
    if faiss is not None:
        faiss.omp_set_num_threads(torch_threads)

    state = {}
    print(f"READY torch={torch.__version__} faiss={getattr(faiss, '__version__', 'none')} threads={torch_threads}", flush=True)

    for raw in sys.stdin:
        line = raw.strip()
        if not line:
            continue
        parts = line.split()
        cmd = parts[0]
        if cmd == "QUIT":
            break
        elif cmd == "SET_THREADS":
            nt = int(parts[1])
            torch.set_num_threads(nt)
            if faiss is not None:
                faiss.omp_set_num_threads(nt)
            print("OK", flush=True)
        elif cmd == "HSTU_SETUP":
            # HSTU_SETUP name B H D max_s is_bf16 causal
            name = parts[1]
            B, H, D, max_s = int(parts[2]), int(parts[3]), int(parts[4]), int(parts[5])
            is_bf16 = int(parts[6]) != 0
            causal = int(parts[7]) != 0
            lens = make_skew_lens(B, max_s)
            gen = torch.Generator().manual_seed(42)
            Q = torch.randn((B, H, max_s, D), generator=gen, dtype=torch.float32) * 0.25
            K = torch.randn((B, H, max_s, D), generator=gen, dtype=torch.float32) * 0.25
            V = torch.randn((B, H, max_s, D), generator=gen, dtype=torch.float32) * 0.25
            bias = torch.randn((1, 1, max_s, max_s), generator=gen, dtype=torch.float32) * 0.1
            state[name] = (Q, K, V, bias, lens, max_s, 1.0 / math.sqrt(D), causal, is_bf16)
            print("OK", flush=True)
        elif cmd == "HSTU_RUN":
            # HSTU_RUN name run_bwd iters
            name = parts[1]
            run_bwd = int(parts[2]) != 0
            iters = int(parts[3])
            Q, K, V, bias, lens, max_s, scale, causal, is_bf16 = state[name]
            tot = 0.0
            for _ in range(iters):
                tot += hstu_pt_fwd_bwd(Q, K, V, bias, lens, max_s, scale, causal, run_bwd, is_bf16)
            print(f"OK {int((tot / iters) * 1e9)}", flush=True)
        elif cmd == "INTERACT_SETUP":
            # INTERACT_SETUP name B T D
            name = parts[1]
            B, T, D = int(parts[2]), int(parts[3]), int(parts[4])
            M = T + 1
            triu_r, triu_c = torch.triu_indices(M, M, offset=1)
            gen = torch.Generator().manual_seed(123)
            dense = torch.randn((B, D), generator=gen, dtype=torch.float32)
            sparse = torch.randn((B, T, D), generator=gen, dtype=torch.float32)
            P = T * (T + 1) // 2
            dout = torch.randn((B, D + P), generator=gen, dtype=torch.float32)
            state[name] = (dense, sparse, dout, triu_r, triu_c)
            print("OK", flush=True)
        elif cmd == "INTERACT_RUN":
            # INTERACT_RUN name run_bwd iters
            name = parts[1]
            run_bwd = int(parts[2]) != 0
            iters = int(parts[3])
            dense, sparse, dout, triu_r, triu_c = state[name]
            t0 = time.perf_counter()
            if not run_bwd:
                with torch.no_grad():
                    for _ in range(iters):
                        _ = interact_pt_fwd(dense, sparse, triu_r, triu_c)
            else:
                for _ in range(iters):
                    d_req = dense.detach().requires_grad_(True)
                    s_req = sparse.detach().requires_grad_(True)
                    out = interact_pt_fwd(d_req, s_req, triu_r, triu_c)
                    out.backward(dout)
            t1 = time.perf_counter()
            print(f"OK {int(((t1 - t0) / iters) * 1e9)}", flush=True)
        else:
            print(f"ERR unknown cmd {cmd}", flush=True)


if __name__ == "__main__":
    main()
