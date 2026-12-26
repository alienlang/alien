#!/usr/bin/env python3
"""PyTorch 6-stage Full-Stack RecSys baseline (Eager + Manual CUDAGraph + torch.compile+CUDAGraph).

Matches bench_a100_recsys_fullstack.aln cell-for-cell using the unweakened single-call packed
F.embedding_bag layout across all 26 tables, embs @ w_sp + ple_v sparse projection + PLE residual
(fused by Inductor under torch.compile), deterministic non-uniform zero-mean BF16 weights/inputs,
exact mean-BCE loss & gradient scale, and full 14-parameter autograd backward in train mode:
  1. 26 jagged EmbeddingBag tables packed into one table (D=64, pool=4, sum, BF16)
  2. Piecewise-Linear Encoding (48 raw -> 384 PLE, BF16)
  3. Sparse projection [N, 1664]@[1664, 384] + PLE residual (embs @ w_sp + ple_v)
  4. 2L Low-Rank DCN-V2 (r=64, D=384)
  5. 4-head masked Listwise SDPA (D=256)
  6. 8-task x 6-expert MMoE (softmax + bmm, H=256)
  7. 8-task head + weighted masked BCE loss (+ full autograd backward in train mode).
"""
import argparse
import sys
from pathlib import Path
import torch
import torch.nn.functional as F

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _bench_common import (
    gpu_hw_info,
    software_info,
    time_eager_cg_and_compile,
    utc_now_iso,
    write_compact_json,
)

torch.backends.cuda.matmul.allow_tf32 = False
torch.backends.cudnn.allow_tf32 = False

CELLS = [
    ("fullstack_serve_b16_l20_t26_mmoe8", "serve", 16, 20, 200),
    ("fullstack_serve_b64_l20_t26_mmoe8", "serve", 64, 20, 150),
    ("fullstack_serve_b256_l20_t26_mmoe8", "serve", 256, 20, 100),
    ("fullstack_train_b128_l20_t26_mmoe8", "train", 128, 20, 50),
    ("fullstack_train_b256_l20_t26_mmoe8", "train", 256, 20, 30),
]


def _det_bf16(shape, seed: int, scale: float, requires_grad: bool = False) -> torch.Tensor:
    """Bit-identical to bench_ml_recsys_common.aln:make-det-bf16!."""
    n = 1
    for d in shape:
        n *= d
    idx = torch.arange(n, device="cuda", dtype=torch.int64)
    h = (((idx * 2654435761 + seed) & 0xFFFFFFFF) >> 16) & 1023
    t = ((h.float() * (1.0 / 512.0) - 1.0) * float(scale)).to(torch.bfloat16).view(*shape).contiguous()
    if requires_grad:
        t.requires_grad_(True)
    return t


def _load_bin(path: Path, dtype: torch.dtype, shape) -> torch.Tensor:
    raw = path.read_bytes()
    return torch.frombuffer(bytearray(raw), dtype=dtype).clone().view(*shape).cuda()


def _rel_l2(a: torch.Tensor, b: torch.Tensor) -> float:
    af = a.float().reshape(-1)
    bf = b.float().reshape(-1)
    denom = float(torch.linalg.vector_norm(bf).item())
    diff = float(torch.linalg.vector_norm(af - bf).item())
    if denom < 1e-6:
        return diff
    return diff / denom


def run_cell(cell, mode, b_req, l_seq, iters, compile_modes, parity_dir=""):
    device = "cuda"
    n = b_req * l_seq
    t_emb, d_emb, pool, rows_pt = 26, 64, 4, 16384
    tot_rows, nbags = t_emb * rows_pt, n * t_emb
    nnz, d_sparse = nbags * pool, t_emb * d_emb
    d_raw, d_ple, rank, nh, dh, d_attn = 48, 384, 64, 4, 64, 256
    nt, ne, h_mm = 8, 6, 256
    req_grad = mode == "train"
    dt = torch.bfloat16

    emb_w = _det_bf16((tot_rows, d_emb), 1, 0.05, req_grad)
    idx = torch.arange(nnz, device=device, dtype=torch.int64)
    bag = idx // pool
    tbl = bag % t_emb
    emb_idx = tbl * rows_pt + ((idx * 131 + 17) % rows_pt)
    emb_off = torch.arange(nbags, device=device, dtype=torch.int64) * pool

    w_sp = _det_bf16((d_sparse, d_ple), 2, 0.03, req_grad)
    raw_x = _det_bf16((n, d_raw), 3, 0.5, False)
    col_idx = torch.arange(d_ple, device=device, dtype=torch.int64) % d_raw
    bin_lo = torch.full((d_ple,), -0.5, device=device, dtype=torch.float32)
    bin_iw = torch.ones(d_ple, device=device, dtype=torch.float32)

    u0 = _det_bf16((d_ple, rank), 4, 0.05, req_grad)
    v0 = _det_bf16((rank, d_ple), 5, 0.05, req_grad)
    b0 = torch.zeros(d_ple, device=device, dtype=dt, requires_grad=req_grad)
    u1 = _det_bf16((d_ple, rank), 6, 0.05, req_grad)
    v1 = _det_bf16((rank, d_ple), 7, 0.05, req_grad)
    b1 = torch.zeros(d_ple, device=device, dtype=dt, requires_grad=req_grad)

    wq = _det_bf16((d_ple, d_attn), 8, 0.05, req_grad)
    wk = _det_bf16((d_ple, d_attn), 9, 0.05, req_grad)
    wv = _det_bf16((d_ple, d_attn), 10, 0.05, req_grad)
    sl = torch.tensor(
        [(l_seq // 2) + (bi % (l_seq // 2 + 1)) for bi in range(b_req)],
        device=device,
        dtype=torch.int32,
    )
    pos = torch.arange(l_seq, device=device, dtype=torch.int32)
    mask = (pos.unsqueeze(0) < sl.unsqueeze(1)).view(b_req, 1, 1, l_seq)
    w_exp = _det_bf16((d_attn, ne * h_mm), 11, 0.05, req_grad)
    w_gate = _det_bf16((d_attn, nt * ne), 12, 0.05, req_grad)
    w_head = _det_bf16((nt * h_mm, nt), 13, 0.05, req_grad)
    y = torch.zeros((n, nt), device=device, dtype=dt)

    params = [emb_w, w_sp, u0, v0, b0, u1, v1, b1, wq, wk, wv, w_exp, w_gate, w_head]

    def step():
        if req_grad:
            for p in params:
                p.grad = None
        embs = F.embedding_bag(emb_idx, emb_w, emb_off, mode="sum").view(n, d_sparse)
        ple_v = (((raw_x[:, col_idx].float() - bin_lo) * bin_iw).clamp(0.0, 1.0) - 0.5).to(dt)
        x0 = embs @ w_sp + ple_v
        x1 = x0 * ((x0 @ u0) @ v0 + b0) + x0
        x2 = x0 * ((x1 @ u1) @ v1 + b1) + x1
        q = (x2 @ wq).view(b_req, l_seq, nh, dh).transpose(1, 2)
        k = (x2 @ wk).view(b_req, l_seq, nh, dh).transpose(1, 2)
        v = (x2 @ wv).view(b_req, l_seq, nh, dh).transpose(1, 2)
        o = F.scaled_dot_product_attention(q, k, v, attn_mask=mask).transpose(1, 2).reshape(n, d_attn)
        exps = (o @ w_exp).view(n, ne, h_mm)
        gates = F.softmax((o @ w_gate).view(n, nt, ne).float(), dim=-1).to(dt)
        mm_out = torch.bmm(gates, exps).reshape(n, nt * h_mm)
        logits = mm_out @ w_head
        if not req_grad:
            return logits
        loss = F.binary_cross_entropy_with_logits(logits.float(), y.float(), reduction="mean")
        loss.backward()
        return loss

    parity = {}
    if parity_dir:
        pdir = Path(parity_dir)
        ctx_p = torch.no_grad() if not req_grad else torch.enable_grad()
        # Run parity on the exact same unconstrained default SDPA backend used for timing!
        with ctx_p:
            out = step()
        torch.cuda.synchronize()
        if not req_grad:
            p_log = pdir / f"{cell}_logits.bin"
            if p_log.exists():
                a_log = _load_bin(p_log, dt, (n, nt))
                parity["logits_rel_l2"] = round(_rel_l2(a_log, out), 6)
        else:
            p_loss = pdir / f"{cell}_loss.bin"
            if p_loss.exists():
                # Alien rl-stats-reduce sums per-task means (T * global mean)
                a_loss = _load_bin(p_loss, torch.float32, (1,)) / float(nt)
                parity["loss_rel_l2"] = round(_rel_l2(a_loss, out.view(1)), 6)
            for tag, pt_g, bin_dt in [
                ("dwh", w_head.grad, dt),
                ("dwemb", emb_w.grad, torch.float32),
                ("dwexp", w_exp.grad, dt),
                ("dwgat", w_gate.grad, dt),
                ("dwq", wq.grad, dt),
                ("dwk", wk.grad, dt),
                ("dwv", wv.grad, dt),
                ("dwsp", w_sp.grad, dt),
                ("du0", u0.grad, dt),
                ("dv0", v0.grad, dt),
                ("db0", b0.grad, dt),
                ("du1", u1.grad, dt),
                ("dv1", v1.grad, dt),
                ("db1", b1.grad, dt),
            ]:
                pf = pdir / f"{cell}_{tag}.bin"
                if pf.exists():
                    ag = _load_bin(pf, bin_dt, pt_g.shape)
                    parity[f"{tag}_rel_l2"] = round(_rel_l2(ag, pt_g), 6)
                    if tag in ("db0", "db1"):
                        parity[f"{tag}_max_abs"] = round(float((ag.float() - pt_g.float()).abs().max().item()), 8)
        del out
        for p in params:
            p.grad = None
        print(f"PARITY_6K {cell} {parity}", flush=True)

    ctx = torch.no_grad() if not req_grad else torch.enable_grad()
    with ctx:
        eager_us, cg_us, compile_cg_us, compile_mode, mode_details = time_eager_cg_and_compile(
            step,
            warmup=15,
            iters=iters,
            prewarm_stream=True,
            prewarm_steps=3,
            compile_modes=compile_modes,
            return_details=True,
        )
    print(
        f"PT_6K {cell} mode={mode} eager_us={eager_us:.3f} cg_us={cg_us:.3f} "
        f"compile_cg_us={compile_cg_us:.3f} compile_mode={compile_mode}",
        flush=True,
    )
    row = {
        "cell": cell,
        "mode": mode,
        "b_req": b_req,
        "seq_len": l_seq,
        "pt_eager_us": round(eager_us, 3),
        "pt_cudagraph_us": round(cg_us, 3),
        "pt_compile_cg_us": round(compile_cg_us, 3),
        "pt_compile_mode": compile_mode,
        "pt_compile_mode_details": mode_details,
        "pt_best_us": round(min(eager_us, cg_us, compile_cg_us), 3),
    }
    if parity:
        row["parity"] = parity
    return row


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--json-out", default="")
    ap.add_argument("--parity-dir", default="")
    ap.add_argument("--compile-modes", default="default,max-autotune-no-cudagraphs")
    args = ap.parse_args()
    compile_modes = tuple(m.strip() for m in args.compile_modes.split(",") if m.strip())
    if not compile_modes:
        raise SystemExit("--compile-modes must specify at least one mode")
    rows = []
    for c, m, b, l, it in CELLS:
        rows.append(run_cell(c, m, b, l, it, compile_modes, parity_dir=args.parity_dir))
        torch.cuda.empty_cache()
    if args.json_out:
        doc = {
            "suite": "recsys_fullstack_6kernel_pt",
            "date_utc": utc_now_iso(),
            "hardware": gpu_hw_info(),
            "software": software_info(),
            "tf32_enabled": False,
            "rows": rows,
        }
        write_compact_json(args.json_out, doc)


if __name__ == "__main__":
    main()
