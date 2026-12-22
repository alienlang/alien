#!/usr/bin/env python3
"""PyTorch 2.8 A100 reference for End-to-End 4-Stage Multi-Task RecSys Ranking
(PLE -> 2L Low-Rank SiLU DCN-V2 -> Q/K/V -> Masked Listwise Self-Attention -> Multi-Task Masked BCE)
covering BOTH Serving Inference (p50/p99 us & QPS) and Full Training Step."""
import argparse
import datetime
import json
import math
import subprocess
import time
import torch
import torch.nn.functional as F


def det_w(shape, seed, dt, requires_grad=False):
    n = 1
    for d in shape:
        n *= d
    idx = torch.arange(n, device="cuda", dtype=torch.int64)
    vals = ((((idx * 31 + seed) % 97) - 48).to(torch.float32) / 1000.0).view(*shape).to(dt)
    return vals.detach().requires_grad_(requires_grad)


def sample_tensor_strided(t, max_k):
    flat = t.float().reshape(-1)
    n = flat.numel()
    k = min(n, max_k)
    step = n // k if k > 0 else 1
    return flat[: k * step : step].cpu().tolist()


def check_elemwise_parity(cell, name, pt_vals, aln_vals, rel_tol=0.05, abs_tol=2e-3, per_elem_rtol=0.15):
    if not (isinstance(aln_vals, list) and len(aln_vals) == len(pt_vals) and len(pt_vals) > 0):
        raise RuntimeError(
            f"{cell} {name}: missing/mismatched parity vector len(pt)={len(pt_vals)} "
            f"len(aln)={len(aln_vals) if isinstance(aln_vals, list) else None}"
        )
    se = 0.0
    sr = 0.0
    max_abs = 0.0
    for i, (pv, av) in enumerate(zip(pt_vals, aln_vals)):
        if not (math.isfinite(pv) and math.isfinite(av)):
            raise RuntimeError(f"{cell} {name}[{i}]: non-finite parity value pt={pv} aln={av}")
        d = abs(pv - av)
        elem_lim = abs_tol + per_elem_rtol * max(abs(pv), abs(av))
        if d > elem_lim:
            raise RuntimeError(
                f"{cell} {name}[{i}]: per-element parity failed pt={pv:.6f} aln={av:.6f} "
                f"abs_err={d:.6f} > lim={elem_lim:.6f} (atol={abs_tol}, per_elem_rtol={per_elem_rtol})"
            )
        if d > max_abs:
            max_abs = d
        se += d * d
        sr += pv * pv
    rel_l2 = math.sqrt(se / max(sr, 1e-12))
    if rel_l2 > rel_tol:
        raise RuntimeError(
            f"{cell} {name}: aggregate parity failed rel_l2={rel_l2:.6f} > rel_tol={rel_tol} (max_abs={max_abs:.6f})"
        )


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

    u0 = det_w((d_ple, rank), 11, dt, requires_grad=is_train)
    v0 = det_w((rank, d_ple), 17, dt, requires_grad=is_train)
    b0 = det_w((d_ple,), 23, dt, requires_grad=is_train)
    u1 = det_w((d_ple, rank), 29, dt, requires_grad=is_train)
    v1 = det_w((rank, d_ple), 37, dt, requires_grad=is_train)
    b1 = det_w((d_ple,), 41, dt, requires_grad=is_train)
    wq = det_w((d_ple, d_attn), 43, dt, requires_grad=is_train)
    wk = det_w((d_ple, d_attn), 53, dt, requires_grad=is_train)
    wv = det_w((d_ple, d_attn), 59, dt, requires_grad=is_train)
    wh = det_w((d_attn, nt), 67, dt, requires_grad=is_train)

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

    # Unconditional fail-closed elementwise numerical parity check against Alien output
    ref_out = fwd_step()
    torch.cuda.synchronize()
    if not is_train:
        if not ("alien_logits_sample" in row and "alien_sample_sum" in row and "alien_sample_0" in row):
            raise RuntimeError(f"serve parity data missing on {row['cell']}")
        check_elemwise_parity(
            row["cell"], "logits", sample_tensor_strided(ref_out, 128), row["alien_logits_sample"],
            rel_tol=0.05, abs_tol=1e-3, per_elem_rtol=0.10,
        )
        flat = ref_out.float().reshape(-1)
        pt_s0 = float(flat[0].item())
        pt_ss = float(flat[:64].sum().item())
        aln_ss = float(row["alien_sample_sum"])
        aln_s0 = float(row["alien_sample_0"])
        if not (math.isfinite(pt_ss) and math.isfinite(aln_ss) and math.isfinite(pt_s0) and math.isfinite(aln_s0)):
            raise RuntimeError(f"serve non-finite summary on {row['cell']}")
        if abs(pt_ss - aln_ss) > max(0.05 * abs(pt_ss), 1e-2):
            raise RuntimeError(f"serve parity mismatch on {row['cell']}: pt={pt_ss} aln={aln_ss}")
        if abs(pt_s0 - aln_s0) > max(0.05 * abs(pt_s0), 2e-3):
            raise RuntimeError(f"serve sample_0 mismatch on {row['cell']}: pt={pt_s0} aln={aln_s0}")
    else:
        for req_key in (
            "alien_loss", "alien_dwh_sum", "alien_dwh_sample",
            "alien_du0_sample", "alien_dv0_sample", "alien_db0_sample",
            "alien_du1_sample", "alien_dv1_sample", "alien_db1_sample",
        ):
            if req_key not in row:
                raise RuntimeError(f"train parity key {req_key} missing on {row['cell']}")
        pt_loss = float(ref_out[0].float().item()) / float(n)
        aln_loss = float(row["alien_loss"])
        if not (math.isfinite(pt_loss) and math.isfinite(aln_loss)):
            raise RuntimeError(f"train non-finite loss on {row['cell']}: pt={pt_loss} aln={aln_loss}")
        rel_l = abs(pt_loss - aln_loss) / max(abs(pt_loss), 1e-6)
        if rel_l >= 0.02:
            raise RuntimeError(f"train loss parity mismatch on {row['cell']}: pt={pt_loss} aln={aln_loss} rel={rel_l}")
        # Aggregate rel_l2 AND per-element parity on head grad + all 6 downstream DCN gradients
        check_elemwise_parity(row["cell"], "d_wh", sample_tensor_strided(ref_out[1], 64), row["alien_dwh_sample"], rel_tol=0.05, abs_tol=0.20, per_elem_rtol=0.15)
        check_elemwise_parity(row["cell"], "d_u0", sample_tensor_strided(ref_out[5], 64), row["alien_du0_sample"], rel_tol=0.05, abs_tol=0.01, per_elem_rtol=0.10)
        check_elemwise_parity(row["cell"], "d_v0", sample_tensor_strided(ref_out[6], 64), row["alien_dv0_sample"], rel_tol=0.05, abs_tol=0.01, per_elem_rtol=0.10)
        check_elemwise_parity(row["cell"], "d_b0", sample_tensor_strided(ref_out[7], 384), row["alien_db0_sample"], rel_tol=0.06, abs_tol=0.02, per_elem_rtol=0.15)
        check_elemwise_parity(row["cell"], "d_u1", sample_tensor_strided(ref_out[8], 64), row["alien_du1_sample"], rel_tol=0.05, abs_tol=0.01, per_elem_rtol=0.10)
        check_elemwise_parity(row["cell"], "d_v1", sample_tensor_strided(ref_out[9], 64), row["alien_dv1_sample"], rel_tol=0.05, abs_tol=0.01, per_elem_rtol=0.10)
        check_elemwise_parity(row["cell"], "d_b1", sample_tensor_strided(ref_out[10], 384), row["alien_db1_sample"], rel_tol=0.10, abs_tol=0.02, per_elem_rtol=0.15)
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
        r2 = {k: v for k, v in r.items() if not k.endswith("_sample")}
        r2["parity_verified"] = True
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
            "reproduce_alien": "ALIEN_ML_PLAN_CG_PATCH=1 build/alien -O2 --lib-dir lib --file bench/ml/recsys/bench_a100_recsys_e2e.aln --out-elf /tmp/bench_e2e && ALIEN_ML_PLAN_CG_PATCH=1 /tmp/bench_e2e --call main -- --out /tmp/aln_recsys_e2e.json",
            "reproduce_merge": "python3 bench/ml/recsys/bench_a100_recsys_e2e_pt.py --alien /tmp/aln_recsys_e2e.json --out bench/ml/results/results_a100_recsys_e2e.json",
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
