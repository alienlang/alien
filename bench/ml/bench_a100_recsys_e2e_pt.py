#!/usr/bin/env python3
"""PyTorch 2.8 A100 reference for End-to-End 4-Stage Multi-Task RecSys Ranking
(PLE -> 2L Low-Rank SiLU DCN-V2 -> Q/K/V -> Masked Listwise Self-Attention -> Multi-Task Masked BCE)
covering BOTH Serving Inference (p50/p99 us & QPS) and Full Training Step."""
import argparse
import datetime
import json
import subprocess
import time
import torch
import torch.nn.functional as F


def bench_pt_e2e(row, warmup=25, iters=120):
    b_req = row["b_req"]
    l_seq = row["seq_len"]
    n = b_req * l_seq
    d_raw, d_ple, rank, n_heads, dh, d_attn, nt = 48, 384, 64, 4, 64, 256, 8
    is_train = row["mode"] == "train"
    dt = torch.bfloat16

    idx_x = torch.arange(n * d_raw, device="cuda", dtype=torch.int64)
    x_raw = (((idx_x * 37 + 13) % 101).to(torch.float32) / 100.0).view(n, d_raw).to(dt)
    col_idx = torch.arange(d_ple, device="cuda", dtype=torch.long) % d_raw
    lo = torch.zeros((1, d_ple), device="cuda", dtype=torch.float32)
    iw = torch.ones((1, d_ple), device="cuda", dtype=torch.float32)

    u0 = torch.full((d_ple, rank), 0.02, device="cuda", dtype=dt, requires_grad=is_train)
    v0 = torch.full((rank, d_ple), 0.02, device="cuda", dtype=dt, requires_grad=is_train)
    b0 = torch.zeros((d_ple,), device="cuda", dtype=dt, requires_grad=is_train)
    u1 = torch.full((d_ple, rank), 0.02, device="cuda", dtype=dt, requires_grad=is_train)
    v1 = torch.full((rank, d_ple), 0.02, device="cuda", dtype=dt, requires_grad=is_train)
    b1 = torch.zeros((d_ple,), device="cuda", dtype=dt, requires_grad=is_train)
    wq = torch.full((d_ple, d_attn), 0.02, device="cuda", dtype=dt, requires_grad=is_train)
    wk = torch.full((d_ple, d_attn), 0.02, device="cuda", dtype=dt, requires_grad=is_train)
    wv = torch.full((d_ple, d_attn), 0.02, device="cuda", dtype=dt, requires_grad=is_train)
    wh = torch.full((d_attn, nt), 0.02, device="cuda", dtype=dt, requires_grad=is_train)

    bi = torch.arange(b_req, device="cuda")[:, None]
    ki = torch.arange(l_seq, device="cuda")[None, :]
    valid_k = (l_seq // 4) + ((bi * 17) % ((l_seq * 3) // 4 + 1))
    m_raw = (ki < valid_k).to(torch.float32)

    if is_train:
        idx_y = torch.arange(n * nt, device="cuda", dtype=torch.int64)
        y = (((idx_y * 13 + 5) % 2).to(torch.float32)).view(n, nt).to(dt)
    else:
        y = None
    rw = torch.ones((n, 1), device="cuda", dtype=torch.float32) if is_train else None
    tw = torch.ones((1, nt), device="cuda", dtype=torch.float32) if is_train else None
    params = (wh, wq, wk, wv, u0, v0, b0, u1, v1, b1)

    def fwd_step():
        # Stage 1: Centered Piecewise-Linear Encoding (clamp((x - lo) * iw, 0, 1) - 0.5)
        gathered = x_raw.index_select(1, col_idx).float()
        x0 = (((gathered - lo) * iw).clamp_(0.0, 1.0) - 0.5).to(dt)
        # Stage 2: 2-Layer Low-Rank SiLU-Gated DCN-V2 Cross
        h0 = (x0 @ u0) @ v0 + b0
        x1 = x0 * h0 + x0
        h1 = (x1 @ u1) @ v1 + b1
        x2 = x0 * h1 + x1
        # Stage 3: Q/K/V + Masked Short-List Self-Attention
        q = (x2 @ wq).view(b_req, l_seq, n_heads, dh).transpose(1, 2)
        k = (x2 @ wk).view(b_req, l_seq, n_heads, dh).transpose(1, 2)
        v = (x2 @ wv).view(b_req, l_seq, n_heads, dh).transpose(1, 2)
        amask = torch.where(m_raw > 0.0, 0.0, float("-inf")).to(dt).view(b_req, 1, 1, l_seq)
        ao = F.scaled_dot_product_attention(q, k, v, attn_mask=amask, scale=dh ** -0.5)
        ao_flat = ao.transpose(1, 2).reshape(n, d_attn)
        logits = ao_flat @ wh
        if not is_train:
            return logits
        # Stage 4: Multi-Task Masked/Weighted BCE + calibration counters + full backward
        zf = logits.float()
        yf = y.float()
        w = rw * tw
        bce = F.binary_cross_entropy_with_logits(zf, yf, reduction="none") * w
        loss = bce.sum()
        p = torch.sigmoid(zf)
        _cal = ((p * w).sum(0), (yf * w).sum(0), w.sum(0))
        grads = torch.autograd.grad(loss, params)
        return (loss,) + grads

    def run_and_time(fn, is_cg=False):
        for _ in range(warmup):
            fn()
        torch.cuda.synchronize()
        t0 = time.perf_counter()
        for _ in range(iters):
            fn()
        torch.cuda.synchronize()
        mean_us = (time.perf_counter() - t0) * 1e6 / iters
        if not is_train:
            lats = []
            for _ in range(100):
                ts = time.perf_counter()
                fn()
                torch.cuda.synchronize()
                lats.append((time.perf_counter() - ts) * 1e6)
            lats.sort()
            return mean_us, lats[50], lats[99]
        return mean_us, None, None

    # Sampled numerical parity check against Alien output
    ref_out = fwd_step()
    torch.cuda.synchronize()
    if not is_train:
        flat = ref_out.float().reshape(-1)
        pt_s0 = float(flat[0].item())
        pt_ss = float(flat[:64].sum().item())
        if "alien_sample_sum" in row:
            aln_ss = float(row["alien_sample_sum"])
            rel = abs(pt_ss - aln_ss) / max(abs(pt_ss), 1e-6)
            assert rel < 0.05, f"serve parity mismatch on {row['cell']}: pt={pt_ss} aln={aln_ss} rel={rel}"
            assert abs(pt_s0 - float(row["alien_sample_0"])) <= max(0.05 * abs(pt_s0), 1e-3), (
                f"serve sample_0 mismatch on {row['cell']}: pt={pt_s0} aln={row['alien_sample_0']}"
            )
    else:
        pt_loss = float(ref_out[0].float().item()) / float(n)
        pt_dwh = float(ref_out[1].float().reshape(-1)[:64].sum().item())
        if "alien_loss" in row:
            aln_loss = float(row["alien_loss"])
            rel_l = abs(pt_loss - aln_loss) / max(abs(pt_loss), 1e-6)
            assert rel_l < 0.02, f"train loss parity mismatch on {row['cell']}: pt={pt_loss} aln={aln_loss} rel={rel_l}"
            aln_dwh = float(row["alien_dwh_sum"])
            rel_g = abs(pt_dwh - aln_dwh) / max(abs(pt_dwh), 1e-3)
            assert rel_g < 0.05, f"train dwh parity mismatch on {row['cell']}: pt={pt_dwh} aln={aln_dwh} rel={rel_g}"
    del ref_out

    pe, pe50, pe99 = run_and_time(fwd_step, False)

    # Manual CUDAGraph
    s = torch.cuda.Stream()
    s.wait_stream(torch.cuda.current_stream())
    with torch.cuda.stream(s):
        for _ in range(5):
            fwd_step()
    torch.cuda.current_stream().wait_stream(s)
    g = torch.cuda.CUDAGraph()
    with torch.cuda.graph(g):
        _out = fwd_step()
    pc, pc50, pc99 = run_and_time(g.replay, True)
    return pe, pe50, pe99, pc, pc50, pc99


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--alien", required=True)
    ap.add_argument("--out", required=True)
    args = ap.parse_args()

    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False

    aln = json.load(open(args.alien))
    rows = []
    for r in aln["rows"]:
        pe, pe50, pe99, pc, pc50, pc99 = bench_pt_e2e(r)
        au = r["alien_us"]
        r2 = dict(r)
        r2["pt_eager_us"] = pe
        r2["pt_cudagraph_us"] = pc
        r2["speedup_vs_pt_eager"] = round(pe / au, 3)
        r2["speedup_vs_pt_cudagraph"] = round(pc / au, 3)
        if r["mode"] == "serve":
            r2["pt_eager_p50_us"] = pe50
            r2["pt_eager_p99_us"] = pe99
            r2["pt_cudagraph_p50_us"] = pc50
            r2["pt_cudagraph_p99_us"] = pc99
            print(f"{r['cell']:24s} | aln={au:6.1f} us (p50={r['alien_p50_us']:5.1f} p99={r['alien_p99_us']:5.1f}, QPS={r['alien_req_qps']:9.0f}) | pt_eager={pe:6.1f} ({pe/au:.2f}x) | pt_cg={pc:6.1f} ({pc/au:.2f}x)")
        else:
            print(f"{r['cell']:24s} | aln={au:6.1f} us ({r['alien_cands_per_sec']/1e6:.2f}M cands/s) | pt_eager={pe:6.1f} ({pe/au:.2f}x) | pt_cg={pc:6.1f} ({pc/au:.2f}x)")
        rows.append(r2)

    git_sha = subprocess.check_output(["git", "rev-parse", "--short", "HEAD"], text=True).strip()
    props = torch.cuda.get_device_properties(0)
    out = {
        "schema_version": 1,
        "suite": "a100_recsys_e2e_vs_pytorch",
        "provenance": {
            "date_utc": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "git_commit": git_sha,
            "reproduce_alien": "ALIEN_ML_PLAN_CG_PATCH=1 build/alien -O2 --lib-dir lib --file bench/ml/bench_a100_recsys_e2e.aln --out-elf /tmp/bench_e2e && ALIEN_ML_PLAN_CG_PATCH=1 /tmp/bench_e2e --call main -- --out /tmp/aln_recsys_e2e.json",
            "reproduce_merge": "python3 bench/ml/bench_a100_recsys_e2e_pt.py --alien /tmp/aln_recsys_e2e.json --out bench/ml/results_a100_recsys_e2e.json",
        },
        "hardware": {"gpu": props.name, "vram_gib": int(props.total_memory // (1024**3))},
        "software": {"pytorch_version": torch.__version__.split("+")[0], "cuda_version": torch.version.cuda},
        "rows": rows,
    }
    with open(args.out, "w") as f:
        json.dump(out, f, indent=2)
        f.write("\n")


if __name__ == "__main__":
    main()
