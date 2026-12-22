#!/usr/bin/env python3
"""PyTorch 2.8 A100 baseline + JSON merger for 9-Module Full-Stack RecSys v2 E2E."""
import argparse, datetime, json, math, re, subprocess, time
import torch
import torch.nn.functional as F

def run_serve_pt(b_req, l_seq, iters=120):
    n = b_req * l_seq
    t_emb, d_emb, pool, rows_pt = 26, 64, 4, 16384
    tot_rows, nbags = t_emb * rows_pt, n * t_emb
    nnz, d_sparse = nbags * pool, t_emb * d_emb
    d_raw, d_ple, rank, n_heads, dh, d_attn, h_ffn = 48, 384, 64, 4, 64, 256, 512
    nt, ne, h_mm = 8, 6, 256
    dt = torch.bfloat16

    emb_w = torch.full((tot_rows, d_emb), 0.02, device="cuda", dtype=dt)
    idx = torch.arange(nnz, device="cuda", dtype=torch.int64)
    bag = idx // pool
    tbl = bag % t_emb
    emb_idx = tbl * rows_pt + ((idx * 131 + 17) % rows_pt)
    emb_off = torch.arange(nbags, device="cuda", dtype=torch.int64) * pool
    w_sp = torch.full((d_sparse, d_ple), 0.01, device="cuda", dtype=dt)
    raw_x = torch.full((n, d_raw), 0.5, device="cuda", dtype=dt)
    col_idx = torch.arange(d_ple, device="cuda", dtype=torch.int64) % d_raw
    lo = torch.zeros((d_ple,), device="cuda", dtype=torch.float32)
    iw = torch.ones((d_ple,), device="cuda", dtype=torch.float32)
    u0 = torch.full((d_ple, rank), 0.02, device="cuda", dtype=dt)
    v0 = torch.full((rank, d_ple), 0.02, device="cuda", dtype=dt)
    b0 = torch.zeros((d_ple,), device="cuda", dtype=dt)
    u1 = torch.full((d_ple, rank), 0.02, device="cuda", dtype=dt)
    v1 = torch.full((rank, d_ple), 0.02, device="cuda", dtype=dt)
    b1 = torch.zeros((d_ple,), device="cuda", dtype=dt)
    wq = torch.full((d_ple, d_attn), 0.02, device="cuda", dtype=dt)
    wk = torch.full((d_ple, d_attn), 0.02, device="cuda", dtype=dt)
    wv = torch.full((d_ple, d_attn), 0.02, device="cuda", dtype=dt)
    sl = torch.tensor([(l_seq // 2) + (i % (l_seq // 2 + 1)) for i in range(b_req)], device="cuda", dtype=torch.int32)
    rab = torch.full((1, 1, l_seq, l_seq), 0.01, device="cuda", dtype=torch.float32)
    causal_mask = torch.tril(torch.ones((l_seq, l_seq), device="cuda", dtype=torch.bool))
    pos = torch.arange(l_seq, device="cuda", dtype=torch.int32)
    valid_q = pos.unsqueeze(0) < sl.unsqueeze(1)  # [B, L]
    valid_m = (valid_q.unsqueeze(2) & valid_q.unsqueeze(1) & causal_mask.unsqueeze(0)).unsqueeze(1)
    ln_g = torch.ones((d_attn,), device="cuda", dtype=dt)
    w_gu = torch.full((d_attn, 2 * h_ffn), 0.02, device="cuda", dtype=dt)
    w_dn = torch.full((h_ffn, d_attn), 0.02, device="cuda", dtype=dt)
    we = torch.full((d_attn, ne * h_mm), 0.02, device="cuda", dtype=dt)
    wg = torch.full((d_attn, nt * ne), 0.02, device="cuda", dtype=dt)
    wh = torch.full((nt * h_mm, nt), 0.02, device="cuda", dtype=dt)
    scale, alpha = 0.125, 1.0 / l_seq

    def fn():
        e = F.embedding_bag(emb_idx, emb_w, emb_off, mode="sum").view(n, d_sparse)
        sp = e @ w_sp
        pl = torch.clamp((raw_x[:, col_idx].float() - lo) * iw, 0.0, 1.0).to(dt)
        x0 = sp + pl
        x1 = x0 * ((x0 @ u0) @ v0 + b0) + x0
        x2 = x0 * ((x1 @ u1) @ v1 + b1) + x1
        q = (x2 @ wq).view(b_req, n_heads, l_seq, dh)
        k = (x2 @ wk).view(b_req, n_heads, l_seq, dh)
        v = (x2 @ wv).view(b_req, n_heads, l_seq, dh)
        sc = torch.matmul(q.float(), k.float().transpose(-2, -1)) * scale + rab
        att = torch.where(valid_m, F.silu(sc) * alpha, torch.zeros_like(sc))
        ho = torch.matmul(att.to(dt), v).reshape(n, d_attn)
        # Fused Residual + RMSNorm + SiLU
        xf = (ho + q.reshape(n, d_attn)).float()
        r = torch.rsqrt((xf * xf).mean(dim=-1, keepdim=True) + 1e-5)
        ln = F.silu((xf * r) * ln_g.float()).to(dt)
        # Packed SwiGLU FFN
        gu = ln @ w_gu
        g, u = gu.chunk(2, dim=-1)
        ffn = (F.silu(g) * u) @ w_dn
        # MMoE + Head
        ex = (ffn @ we).view(n, ne, h_mm)
        gt = torch.softmax((ffn @ wg).view(n, nt, ne).float(), dim=-1).to(dt)
        mm = torch.bmm(gt, ex).view(n, nt * h_mm)
        return mm @ wh

    with torch.no_grad():
        for _ in range(25): fn()
        torch.cuda.synchronize()
        t0 = time.perf_counter()
        for _ in range(iters): fn()
        torch.cuda.synchronize()
        eager_us = (time.perf_counter() - t0) * 1e6 / iters

        cg = torch.cuda.CUDAGraph()
        with torch.cuda.graph(cg):
            _o = fn()
        for _ in range(25): cg.replay()
        torch.cuda.synchronize()
        t0 = time.perf_counter()
        for _ in range(iters): cg.replay()
        torch.cuda.synchronize()
        cg_us = (time.perf_counter() - t0) * 1e6 / iters
    return eager_us, cg_us

def run_train_pt(b_req, l_seq, iters=40):
    n = b_req * l_seq
    t_emb, d_emb, pool, rows_pt = 26, 64, 4, 16384
    tot_rows, nbags = t_emb * rows_pt, n * t_emb
    nnz, d_sparse = nbags * pool, t_emb * d_emb
    d_raw, d_ple, rank, n_heads, dh, d_attn, h_ffn = 48, 384, 64, 4, 64, 256, 512
    nt, ne, h_mm = 8, 6, 256
    dt = torch.bfloat16

    emb_w = torch.full((tot_rows, d_emb), 0.02, device="cuda", dtype=dt, requires_grad=True)
    idx = torch.arange(nnz, device="cuda", dtype=torch.int64)
    bag = idx // pool
    tbl = bag % t_emb
    emb_idx = tbl * rows_pt + ((idx * 131 + 17) % rows_pt)
    emb_off = torch.arange(nbags, device="cuda", dtype=torch.int64) * pool
    w_sp = torch.full((d_sparse, d_ple), 0.01, device="cuda", dtype=dt, requires_grad=True)
    raw_x = torch.full((n, d_raw), 0.5, device="cuda", dtype=dt)
    col_idx = torch.arange(d_ple, device="cuda", dtype=torch.int64) % d_raw
    lo = torch.zeros((d_ple,), device="cuda", dtype=torch.float32)
    iw = torch.ones((d_ple,), device="cuda", dtype=torch.float32)
    u0 = torch.full((d_ple, rank), 0.02, device="cuda", dtype=dt, requires_grad=True)
    v0 = torch.full((rank, d_ple), 0.02, device="cuda", dtype=dt, requires_grad=True)
    b0 = torch.zeros((d_ple,), device="cuda", dtype=dt, requires_grad=True)
    u1 = torch.full((d_ple, rank), 0.02, device="cuda", dtype=dt, requires_grad=True)
    v1 = torch.full((rank, d_ple), 0.02, device="cuda", dtype=dt, requires_grad=True)
    b1 = torch.zeros((d_ple,), device="cuda", dtype=dt, requires_grad=True)
    wq = torch.full((d_ple, d_attn), 0.02, device="cuda", dtype=dt, requires_grad=True)
    wk = torch.full((d_ple, d_attn), 0.02, device="cuda", dtype=dt, requires_grad=True)
    wv = torch.full((d_ple, d_attn), 0.02, device="cuda", dtype=dt, requires_grad=True)
    sl = torch.tensor([(l_seq // 2) + (i % (l_seq // 2 + 1)) for i in range(b_req)], device="cuda", dtype=torch.int32)
    rab = torch.full((1, 1, l_seq, l_seq), 0.01, device="cuda", dtype=torch.float32)
    causal_mask = torch.tril(torch.ones((l_seq, l_seq), device="cuda", dtype=torch.bool))
    pos = torch.arange(l_seq, device="cuda", dtype=torch.int32)
    valid_q = pos.unsqueeze(0) < sl.unsqueeze(1)
    valid_m = (valid_q.unsqueeze(2) & valid_q.unsqueeze(1) & causal_mask.unsqueeze(0)).unsqueeze(1)
    ln_g = torch.ones((d_attn,), device="cuda", dtype=dt, requires_grad=True)
    w_gu = torch.full((d_attn, 2 * h_ffn), 0.02, device="cuda", dtype=dt, requires_grad=True)
    p_m = torch.full((d_attn, 2 * h_ffn), 0.02, device="cuda", dtype=torch.float32, requires_grad=True)
    g_m = torch.zeros_like(p_m)
    w_dn = torch.full((h_ffn, d_attn), 0.02, device="cuda", dtype=dt, requires_grad=True)
    we = torch.full((d_attn, ne * h_mm), 0.02, device="cuda", dtype=dt, requires_grad=True)
    wg = torch.full((d_attn, nt * ne), 0.02, device="cuda", dtype=dt, requires_grad=True)
    wh = torch.full((nt * h_mm, nt), 0.02, device="cuda", dtype=dt, requires_grad=True)
    y = torch.zeros((n, nt), device="cuda", dtype=torch.float32)
    rw = torch.ones((n, 1), device="cuda", dtype=torch.float32)
    tw = torch.ones((1, nt), device="cuda", dtype=torch.float32)
    opt = torch.optim.AdamW([p_m], lr=1e-3, betas=(0.9, 0.999), eps=1e-8, weight_decay=0.01, fused=True, capturable=True)
    p_m.grad = torch.zeros_like(p_m); opt.step()
    params = [emb_w, w_sp, u0, v0, b0, u1, v1, b1, wq, wk, wv, ln_g, w_gu, w_dn, we, wg, wh]
    scale, alpha = 0.125, 1.0 / l_seq

    def fn():
        for p in params: p.grad = None
        e = F.embedding_bag(emb_idx, emb_w, emb_off, mode="sum").view(n, d_sparse)
        sp = e @ w_sp
        pl = torch.clamp((raw_x[:, col_idx].float() - lo) * iw, 0.0, 1.0).to(dt)
        x0 = sp + pl
        x1 = x0 * ((x0 @ u0) @ v0 + b0) + x0
        x2 = x0 * ((x1 @ u1) @ v1 + b1) + x1
        q = (x2 @ wq).view(b_req, n_heads, l_seq, dh)
        k = (x2 @ wk).view(b_req, n_heads, l_seq, dh)
        v = (x2 @ wv).view(b_req, n_heads, l_seq, dh)
        sc = torch.matmul(q.float(), k.float().transpose(-2, -1)) * scale + rab
        att = torch.where(valid_m, F.silu(sc) * alpha, torch.zeros_like(sc))
        ho = torch.matmul(att.to(dt), v).reshape(n, d_attn)
        xf = (ho + q.reshape(n, d_attn)).float()
        r = torch.rsqrt((xf * xf).mean(dim=-1, keepdim=True) + 1e-5)
        ln = F.silu((xf * r) * ln_g.float()).to(dt)
        gu = ln @ w_gu
        g, u = gu.chunk(2, dim=-1)
        ffn = (F.silu(g) * u) @ w_dn
        ex = (ffn @ we).view(n, ne, h_mm)
        gt = torch.softmax((ffn @ wg).view(n, nt, ne).float(), dim=-1).to(dt)
        mm = torch.bmm(gt, ex).view(n, nt * h_mm)
        logits = mm @ wh
        loss = (F.binary_cross_entropy_with_logits(logits.float(), y, reduction="none") * rw * tw).mean()
        loss.backward()
        # Fused AdamW + grad-norm clip + BF16 shadow update matching Alien m35 step!
        g_m.copy_(w_gu.grad)
        p_m.grad = g_m
        gn = torch.linalg.vector_norm(g_m)
        g_m.mul_(torch.clamp(1.0 / (gn + 1e-6), max=1.0))
        opt.step()
        with torch.no_grad():
            w_gu.copy_(p_m)
        return loss

    for _ in range(10): fn()
    torch.cuda.synchronize()
    t0 = time.perf_counter()
    for _ in range(iters): fn()
    torch.cuda.synchronize()
    eager_us = (time.perf_counter() - t0) * 1e6 / iters

    cg = torch.cuda.CUDAGraph()
    with torch.cuda.graph(cg):
        _l = fn()
    for _ in range(10): cg.replay()
    torch.cuda.synchronize()
    t0 = time.perf_counter()
    for _ in range(iters): cg.replay()
    torch.cuda.synchronize()
    cg_us = (time.perf_counter() - t0) * 1e6 / iters
    return eager_us, cg_us

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--alien-log", required=True)
    ap.add_argument("--out", required=True)
    args = ap.parse_args()
    rows = []
    for ln in open(args.alien_log):
        if not ln.startswith("ALIEN_V2 "): continue
        toks = ln.strip().split()
        cell = toks[1]
        kv = dict(t.split("=", 1) for t in toks[2:])
        mode = kv["mode"]
        b_req = int(kv["b_req"]); l_seq = int(kv["l_seq"])
        aus = float(kv["us"])
        if mode == "serve":
            eu, cu = run_serve_pt(b_req, l_seq)
            row = {
                "cell": cell, "mode": mode, "b_req": b_req, "l_seq": l_seq,
                "alien_us": round(aus, 3), "alien_p50_us": round(float(kv["p50"]), 3),
                "alien_p99_us": round(float(kv["p99"]), 3),
                "alien_reqs_per_s": round(float(kv["reqs_s"]), 1),
                "pt_eager_us": round(eu, 3), "pt_cudagraph_us": round(cu, 3),
                "speedup_vs_pt_eager": round(eu / aus, 3),
                "speedup_vs_pt_cudagraph": round(cu / aus, 3),
            }
        else:
            eu, cu = run_train_pt(b_req, l_seq)
            row = {
                "cell": cell, "mode": mode, "b_req": b_req, "l_seq": l_seq,
                "alien_us": round(aus, 3), "alien_cands_per_s": round(float(kv["cands_s"]), 1),
                "pt_eager_us": round(eu, 3), "pt_cudagraph_us": round(cu, 3),
                "speedup_vs_pt_eager": round(eu / aus, 3),
                "speedup_vs_pt_cudagraph": round(cu / aus, 3),
            }
        rows.append(row)
        print(f"V2 {cell:40s} alien={aus:7.1f}us pt_e={eu:7.1f}us pt_cg={cu:7.1f}us vs_e={eu/aus:.2f}x vs_cg={cu/aus:.2f}x")
    git_sha = subprocess.check_output(["git", "rev-parse", "--short=9", "HEAD"]).decode().strip()
    doc = {
        "schema_version": 1,
        "suite": "a100_recsys_fullstack_v2_9mod_vs_pytorch",
        "provenance": {
            "date_utc": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "git_commit": git_sha,
            "reproduce_alien": "ALIEN_ML_PLAN_CG_PATCH=1 build/alien -O2 --lib-dir lib --file bench/ml/recsys/bench_a100_recsys_fullstack_v2.aln --out-elf /tmp/bench_fsv2 && ALIEN_ML_PLAN_CG_PATCH=1 /tmp/bench_fsv2 --call main > /tmp/aln_fsv2.log",
            "reproduce_merge": "python3 bench/ml/recsys/bench_a100_recsys_fullstack_v2_pt.py --alien-log /tmp/aln_fsv2.log --out bench/ml/results_a100_recsys_fullstack_v2.json"
        },
        "hardware": {"gpu": torch.cuda.get_device_name(0), "vram_gib": int(torch.cuda.get_device_properties(0).total_memory // (1024**3))},
        "software": {"pytorch_version": torch.__version__, "cuda_version": torch.version.cuda},
        "rows": rows,
    }
    json.dump(doc, open(args.out, "w"), indent=2)
    print("WROTE", args.out)

if __name__ == "__main__":
    main()
