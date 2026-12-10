"""PyTorch 2.8 6-stage Full-Stack RecSys baseline (Eager + Manual CUDAGraph) on A100-40GB.

Matches bench_a100_recsys_fullstack.aln cell-for-cell:
  1. 26 jagged nn.EmbeddingBag tables (D=64, pool=4, sum, BF16)
  2. Piecewise-Linear Encoding (48 raw -> 384 PLE, BF16)
  3. Sparse projection [N, 1664]@[1664, 384] + PLE residual
  4. 2L Low-Rank DCN-V2 (r=64, D=384)
  5. 4-head masked Listwise SDPA (D=256)
  6. 8-task x 6-expert MMoE (softmax + bmm, H=256)
  7. 8-task head + weighted masked BCE loss (+ full autograd backward in train mode).
"""
import time
import torch
import torch.nn as nn
import torch.nn.functional as F

torch.backends.cuda.matmul.allow_tf32 = False

def run_cell(cell, mode, b_req, l_seq, iters):
    device = "cuda"
    n = b_req * l_seq
    t_emb, d_emb, pool, rows_pt = 26, 64, 4, 16384
    d_raw, d_ple, rank, nh, dh, d_attn = 48, 384, 64, 4, 64, 256
    nt, ne, h_mm = 8, 6, 256
    req_grad = (mode == "train")

    bags = nn.ModuleList([nn.EmbeddingBag(rows_pt, d_emb, mode="sum", dtype=torch.bfloat16, device=device)
                          for _ in range(t_emb)])
    for b in bags:
        b.weight.requires_grad_(req_grad)
    idx_list = [torch.randint(0, rows_pt, (n * pool,), device=device, dtype=torch.int64) for _ in range(t_emb)]
    off = torch.arange(0, n * pool, pool, device=device, dtype=torch.int64)

    w_sp = torch.full((t_emb * d_emb, d_ple), 0.01, device=device, dtype=torch.bfloat16, requires_grad=req_grad)
    raw_x = torch.full((n, d_raw), 0.5, device=device, dtype=torch.bfloat16)
    col_idx = torch.arange(d_ple, device=device) % d_raw
    bin_lo = torch.zeros(d_ple, device=device, dtype=torch.float32)
    bin_iw = torch.ones(d_ple, device=device, dtype=torch.float32)

    u0 = torch.full((d_ple, rank), 0.02, device=device, dtype=torch.bfloat16, requires_grad=req_grad)
    v0 = torch.full((rank, d_ple), 0.02, device=device, dtype=torch.bfloat16, requires_grad=req_grad)
    b0 = torch.zeros(d_ple, device=device, dtype=torch.bfloat16, requires_grad=req_grad)
    u1 = torch.full((d_ple, rank), 0.02, device=device, dtype=torch.bfloat16, requires_grad=req_grad)
    v1 = torch.full((rank, d_ple), 0.02, device=device, dtype=torch.bfloat16, requires_grad=req_grad)
    b1 = torch.zeros(d_ple, device=device, dtype=torch.bfloat16, requires_grad=req_grad)

    wq = torch.full((d_ple, d_attn), 0.02, device=device, dtype=torch.bfloat16, requires_grad=req_grad)
    wk = torch.full((d_ple, d_attn), 0.02, device=device, dtype=torch.bfloat16, requires_grad=req_grad)
    wv = torch.full((d_ple, d_attn), 0.02, device=device, dtype=torch.bfloat16, requires_grad=req_grad)
    mask = torch.ones((b_req, 1, 1, l_seq), device=device, dtype=torch.bool)
    w_exp = torch.full((d_attn, ne * h_mm), 0.02, device=device, dtype=torch.bfloat16, requires_grad=req_grad)
    w_gate = torch.full((d_attn, nt * ne), 0.02, device=device, dtype=torch.bfloat16, requires_grad=req_grad)
    w_head = torch.full((nt * h_mm, nt), 0.02, device=device, dtype=torch.bfloat16, requires_grad=req_grad)
    y = torch.zeros((n, nt), device=device, dtype=torch.bfloat16)

    params = [w_sp, u0, v0, b0, u1, v1, b1, wq, wk, wv, w_exp, w_gate, w_head] + [b.weight for b in bags]

    def step():
        embs = torch.cat([bags[t](idx_list[t], off) for t in range(t_emb)], dim=1)
        ple_v = ((raw_x[:, col_idx].float() - bin_lo) * bin_iw).clamp(0.0, 1.0).to(torch.bfloat16)
        x0 = embs @ w_sp + ple_v
        x1 = x0 * ((x0 @ u0) @ v0 + b0) + x0
        x2 = x0 * ((x1 @ u1) @ v1 + b1) + x1
        q = (x2 @ wq).view(b_req, l_seq, nh, dh).transpose(1, 2)
        k = (x2 @ wk).view(b_req, l_seq, nh, dh).transpose(1, 2)
        v = (x2 @ wv).view(b_req, l_seq, nh, dh).transpose(1, 2)
        o = F.scaled_dot_product_attention(q, k, v, attn_mask=mask).transpose(1, 2).reshape(n, d_attn)
        exps = (o @ w_exp).view(n, ne, h_mm)
        gates = F.softmax((o @ w_gate).view(n, nt, ne).float(), dim=-1).to(torch.bfloat16)
        mm_out = torch.bmm(gates, exps).reshape(n, nt * h_mm)
        logits = mm_out @ w_head
        if not req_grad:
            return logits
        for p in params:
            p.grad = None
        loss = F.binary_cross_entropy_with_logits(logits.float(), y.float())
        loss.backward()
        return loss

    ctx = torch.no_grad() if not req_grad else torch.enable_grad()
    with ctx:
        for _ in range(15): step()
        torch.cuda.synchronize()
        t0 = time.perf_counter()
        for _ in range(iters): step()
        torch.cuda.synchronize()
        eager_us = (time.perf_counter() - t0) * 1e6 / iters

        s = torch.cuda.Stream()
        with torch.cuda.stream(s):
            for _ in range(3): step()
        torch.cuda.current_stream().wait_stream(s)
        g = torch.cuda.CUDAGraph()
        with torch.cuda.graph(g):
            _out = step()
        for _ in range(15): g.replay()
        torch.cuda.synchronize()
        t0 = time.perf_counter()
        for _ in range(iters): g.replay()
        torch.cuda.synchronize()
        cg_us = (time.perf_counter() - t0) * 1e6 / iters
    print(f"PT_6K {cell} mode={mode} eager_us={eager_us:.1f} cg_us={cg_us:.1f}")

if __name__ == "__main__":
    run_cell("fullstack_serve_b16_l20_t26_mmoe8",  "serve",  16, 20, 200)
    run_cell("fullstack_serve_b64_l20_t26_mmoe8",  "serve",  64, 20, 150)
    run_cell("fullstack_serve_b256_l20_t26_mmoe8", "serve", 256, 20, 100)
    run_cell("fullstack_train_b128_l20_t26_mmoe8", "train", 128, 20,  50)
    run_cell("fullstack_train_b256_l20_t26_mmoe8", "train", 256, 20,  30)
