#!/usr/bin/env python3
"""PyTorch baseline for full-stack RecSys v2 (Eager + Manual CUDAGraph + torch.compile+CUDAGraph).

Matches bench_a100_recsys_fullstack_v2.aln cell-for-cell:
  - Single-call packed F.embedding_bag + e @ w_sp + pl sparse-projection + PLE residual
    (fused by Inductor under torch.compile) on deterministic non-uniform zero-mean BF16 weights
  - True BSHD <-> BHSD multi-head layout permute + BF16 TensorCore HSTU Q@K^T
    (torch.bmm(..., out_dtype=torch.float32) in serve, torch.bmm(...).float() in train)
  - Exact mean-BCE loss & gradient scale and full 17-parameter autograd backward
  - Zero-initialized AdamW state (v_0 = 0, step = 0) reset cleanly between timed arms/modes.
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

STANDALONE_CELLS = [
    ("fullstack_v2_serve_b16_l64_hstu_swiglu", "serve", 16, 64, 120),
    ("fullstack_v2_serve_b64_l64_hstu_swiglu", "serve", 64, 64, 120),
    ("fullstack_v2_serve_b128_l64_hstu_swiglu", "serve", 128, 64, 120),
    ("fullstack_v2_train_b32_l64_hstu_adamw", "train", 32, 64, 40),
    ("fullstack_v2_train_b64_l64_hstu_adamw", "train", 64, 64, 40),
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
    return diff / max(denom, 1e-12)


def run_serve_pt(
    b_req,
    l_seq,
    iters=120,
    compile_modes=("default", "max-autotune-no-cudagraphs"),
    parity_dir="",
    cell="",
):
    n = b_req * l_seq
    t_emb, d_emb, pool, rows_pt = 26, 64, 4, 16384
    tot_rows, nbags = t_emb * rows_pt, n * t_emb
    nnz, d_sparse = nbags * pool, t_emb * d_emb
    d_raw, d_ple, rank, n_heads, dh, d_attn, h_ffn = 48, 384, 64, 4, 64, 256, 512
    nt, ne, h_mm = 8, 6, 256
    dt = torch.bfloat16

    emb_w = _det_bf16((tot_rows, d_emb), 1, 0.05)
    idx = torch.arange(nnz, device="cuda", dtype=torch.int64)
    bag = idx // pool
    tbl = bag % t_emb
    emb_idx = tbl * rows_pt + ((idx * 131 + 17) % rows_pt)
    emb_off = torch.arange(nbags, device="cuda", dtype=torch.int64) * pool
    w_sp = _det_bf16((d_sparse, d_ple), 2, 0.03)
    raw_x = _det_bf16((n, d_raw), 3, 0.5)
    col_idx = torch.arange(d_ple, device="cuda", dtype=torch.int64) % d_raw
    lo = torch.full((d_ple,), -0.5, device="cuda", dtype=torch.float32)
    iw = torch.ones((d_ple,), device="cuda", dtype=torch.float32)
    u0 = _det_bf16((d_ple, rank), 4, 0.05)
    v0 = _det_bf16((rank, d_ple), 5, 0.05)
    b0 = torch.zeros((d_ple,), device="cuda", dtype=dt)
    u1 = _det_bf16((d_ple, rank), 6, 0.05)
    v1 = _det_bf16((rank, d_ple), 7, 0.05)
    b1 = torch.zeros((d_ple,), device="cuda", dtype=dt)
    wq = _det_bf16((d_ple, d_attn), 8, 0.05)
    wk = _det_bf16((d_ple, d_attn), 9, 0.05)
    wv = _det_bf16((d_ple, d_attn), 10, 0.05)
    sl = torch.tensor(
        [(l_seq // 2) + (i % (l_seq // 2 + 1)) for i in range(b_req)],
        device="cuda",
        dtype=torch.int32,
    )
    rab = torch.full((1, 1, l_seq, l_seq), 0.01, device="cuda", dtype=torch.float32)
    causal_mask = torch.tril(torch.ones((l_seq, l_seq), device="cuda", dtype=torch.bool))
    pos = torch.arange(l_seq, device="cuda", dtype=torch.int32)
    valid_q = pos.unsqueeze(0) < sl.unsqueeze(1)
    valid_m = (valid_q.unsqueeze(2) & valid_q.unsqueeze(1) & causal_mask.unsqueeze(0)).unsqueeze(1)
    ln_g = torch.ones((d_attn,), device="cuda", dtype=dt)
    w_gu = _det_bf16((d_attn, 2 * h_ffn), 11, 0.05)
    w_dn = _det_bf16((h_ffn, d_attn), 12, 0.05)
    we = _det_bf16((d_attn, ne * h_mm), 13, 0.05)
    wg = _det_bf16((d_attn, nt * ne), 14, 0.05)
    wh = _det_bf16((nt * h_mm, nt), 15, 0.05)
    scale, alpha = 0.125, 1.0 / l_seq
    bh = b_req * n_heads

    def fn():
        e = F.embedding_bag(emb_idx, emb_w, emb_off, mode="sum").view(n, d_sparse)
        pl = (torch.clamp((raw_x[:, col_idx].float() - lo) * iw, 0.0, 1.0) - 0.5).to(dt)
        x0 = e @ w_sp + pl
        x1 = x0 * ((x0 @ u0) @ v0 + b0) + x0
        x2 = x0 * ((x1 @ u1) @ v1 + b1) + x1
        q_raw = x2 @ wq
        # True BSHD [B,L,H,Dh] -> BHSD [B,H,L,Dh] layout permute before HSTU!
        q_bh = q_raw.view(b_req, l_seq, n_heads, dh).transpose(1, 2).contiguous().view(bh, l_seq, dh)
        k_bh = (x2 @ wk).view(b_req, l_seq, n_heads, dh).transpose(1, 2).contiguous().view(bh, l_seq, dh)
        v_bh = (x2 @ wv).view(b_req, l_seq, n_heads, dh).transpose(1, 2).contiguous().view(bh, l_seq, dh)
        # BF16 TensorCore GEMM with FP32 accumulation (matching Alien HSTU BHLD MMA)
        sc = torch.bmm(q_bh, k_bh.transpose(-1, -2), out_dtype=torch.float32).view(b_req, n_heads, l_seq, l_seq) * scale + rab
        att = torch.where(valid_m, F.silu(sc) * alpha, torch.zeros_like(sc))
        ho = torch.bmm(att.to(dt).view(bh, l_seq, l_seq), v_bh).view(b_req, n_heads, l_seq, dh).transpose(1, 2).contiguous().view(n, d_attn)
        xf = (ho + q_raw).float()
        r = torch.rsqrt((xf * xf).mean(dim=-1, keepdim=True) + 1e-5)
        ln = F.silu((xf * r) * ln_g.float()).to(dt)
        gu = ln @ w_gu
        g, u = gu.chunk(2, dim=-1)
        ffn = (F.silu(g) * u) @ w_dn
        ex = (ffn @ we).view(n, ne, h_mm)
        gt = torch.softmax((ffn @ wg).view(n, nt, ne).float(), dim=-1).to(dt)
        mm = torch.bmm(gt, ex).view(n, nt * h_mm)
        return mm @ wh

    parity = {}
    if parity_dir and cell:
        p_log = Path(parity_dir) / f"{cell}_logits.bin"
        if p_log.exists():
            with torch.no_grad():
                out = fn()
            torch.cuda.synchronize()
            a_log = _load_bin(p_log, dt, (n, nt))
            parity["logits_rel_l2"] = round(_rel_l2(a_log, out), 6)
            print(f"PARITY_V2 {cell} {parity}", flush=True)

    _last_clk = [0]

    def _serve_reset():
        _last_clk[0] = _stabilize_gpu_clock(500)

    with torch.no_grad():
        eu, cu, ccu, cm, details = time_eager_cg_and_compile(
            fn,
            warmup=25,
            iters=iters,
            prewarm_stream=True,
            prewarm_steps=3,
            compile_modes=compile_modes,
            reset_fn=_serve_reset,
            return_details=True,
        )
    post_clk = _read_sm_clock_mhz()
    return eu, cu, ccu, cm, details, parity, (post_clk or _last_clk[0])


def run_train_pt(
    b_req,
    l_seq,
    iters=40,
    compile_modes=("default", "max-autotune-no-cudagraphs"),
    parity_dir="",
    cell="",
    parity_steps=1,
):
    n = b_req * l_seq
    t_emb, d_emb, pool, rows_pt = 26, 64, 4, 16384
    tot_rows, nbags = t_emb * rows_pt, n * t_emb
    nnz, d_sparse = nbags * pool, t_emb * d_emb
    d_raw, d_ple, rank, n_heads, dh, d_attn, h_ffn = 48, 384, 64, 4, 64, 256, 512
    nt, ne, h_mm = 8, 6, 256
    dt = torch.bfloat16

    emb_w = _det_bf16((tot_rows, d_emb), 1, 0.05, True)
    idx = torch.arange(nnz, device="cuda", dtype=torch.int64)
    bag = idx // pool
    tbl = bag % t_emb
    emb_idx = tbl * rows_pt + ((idx * 131 + 17) % rows_pt)
    emb_off = torch.arange(nbags, device="cuda", dtype=torch.int64) * pool
    w_sp = _det_bf16((d_sparse, d_ple), 2, 0.03, True)
    raw_x = _det_bf16((n, d_raw), 3, 0.5, False)
    col_idx = torch.arange(d_ple, device="cuda", dtype=torch.int64) % d_raw
    lo = torch.full((d_ple,), -0.5, device="cuda", dtype=torch.float32)
    iw = torch.ones((d_ple,), device="cuda", dtype=torch.float32)
    u0 = _det_bf16((d_ple, rank), 4, 0.05, True)
    v0 = _det_bf16((rank, d_ple), 5, 0.05, True)
    b0 = torch.zeros((d_ple,), device="cuda", dtype=dt, requires_grad=True)
    u1 = _det_bf16((d_ple, rank), 6, 0.05, True)
    v1 = _det_bf16((rank, d_ple), 7, 0.05, True)
    b1 = torch.zeros((d_ple,), device="cuda", dtype=dt, requires_grad=True)
    wq = _det_bf16((d_ple, d_attn), 8, 0.05, True)
    wk = _det_bf16((d_ple, d_attn), 9, 0.05, True)
    wv = _det_bf16((d_ple, d_attn), 10, 0.05, True)
    sl = torch.tensor(
        [(l_seq // 2) + (i % (l_seq // 2 + 1)) for i in range(b_req)],
        device="cuda",
        dtype=torch.int32,
    )
    rab = torch.full((1, 1, l_seq, l_seq), 0.01, device="cuda", dtype=torch.float32)
    causal_mask = torch.tril(torch.ones((l_seq, l_seq), device="cuda", dtype=torch.bool))
    pos = torch.arange(l_seq, device="cuda", dtype=torch.int32)
    valid_q = pos.unsqueeze(0) < sl.unsqueeze(1)
    valid_m = (valid_q.unsqueeze(2) & valid_q.unsqueeze(1) & causal_mask.unsqueeze(0)).unsqueeze(1)
    ln_g = torch.ones((d_attn,), device="cuda", dtype=dt, requires_grad=True)
    w_gu_init = _det_bf16((d_attn, 2 * h_ffn), 11, 0.05, False)
    w_gu = w_gu_init.clone().requires_grad_(True)
    p_m = w_gu_init.float().clone().requires_grad_(True)
    g_m = torch.zeros_like(p_m)
    w_dn = _det_bf16((h_ffn, d_attn), 12, 0.05, True)
    we = _det_bf16((d_attn, ne * h_mm), 13, 0.05, True)
    wg = _det_bf16((d_attn, nt * ne), 14, 0.05, True)
    wh = _det_bf16((nt * h_mm, nt), 15, 0.05, True)
    y = torch.zeros((n, nt), device="cuda", dtype=torch.float32)
    rw = torch.ones((n, 1), device="cuda", dtype=torch.float32)
    tw = torch.ones((1, nt), device="cuda", dtype=torch.float32)
    opt = torch.optim.AdamW(
        [p_m], lr=1e-4, betas=(0.9, 0.999), eps=1e-8, weight_decay=0.01, fused=True, capturable=True
    )
    # Pre-allocate persistent AdamW state tensors initialized to exact zero (no dummy step!)
    opt.state[p_m] = {
        "step": torch.zeros((), device="cuda", dtype=torch.float32),
        "exp_avg": torch.zeros_like(p_m),
        "exp_avg_sq": torch.zeros_like(p_m),
    }
    params = [emb_w, w_sp, u0, v0, b0, u1, v1, b1, wq, wk, wv, ln_g, w_gu, w_dn, we, wg, wh]
    scale, alpha = 0.125, 1.0 / l_seq
    bh = b_req * n_heads

    _last_clk = [0]

    def reset_state(boost: bool = True):
        with torch.no_grad():
            p_m.copy_(w_gu_init.float())
            w_gu.copy_(w_gu_init)
            st = opt.state[p_m]
            st["step"].zero_()
            st["exp_avg"].zero_()
            st["exp_avg_sq"].zero_()
        if boost:
            _last_clk[0] = _stabilize_gpu_clock(500)

    def fn():
        for p in params:
            p.grad = None
        e = F.embedding_bag(emb_idx, emb_w, emb_off, mode="sum").view(n, d_sparse)
        pl = (torch.clamp((raw_x[:, col_idx].float() - lo) * iw, 0.0, 1.0) - 0.5).to(dt)
        x0 = e @ w_sp + pl
        x1 = x0 * ((x0 @ u0) @ v0 + b0) + x0
        x2 = x0 * ((x1 @ u1) @ v1 + b1) + x1
        q_raw = x2 @ wq
        # True BSHD [B,L,H,Dh] -> BHSD [B,H,L,Dh] layout permute before HSTU!
        q_bh = q_raw.view(b_req, l_seq, n_heads, dh).transpose(1, 2).contiguous().view(bh, l_seq, dh)
        k_bh = (x2 @ wk).view(b_req, l_seq, n_heads, dh).transpose(1, 2).contiguous().view(bh, l_seq, dh)
        v_bh = (x2 @ wv).view(b_req, l_seq, n_heads, dh).transpose(1, 2).contiguous().view(bh, l_seq, dh)
        # BF16 TensorCore GEMM with FP32 accumulation in both fwd and bwd (out_dtype has no autograd derivative in PyTorch 2.11)
        sc = torch.bmm(q_bh, k_bh.transpose(-1, -2)).float().view(b_req, n_heads, l_seq, l_seq) * scale + rab
        att = torch.where(valid_m, F.silu(sc) * alpha, torch.zeros_like(sc))
        ho = torch.bmm(att.to(dt).view(bh, l_seq, l_seq), v_bh).view(b_req, n_heads, l_seq, dh).transpose(1, 2).contiguous().view(n, d_attn)
        xf = (ho + q_raw).float()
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
        g_m.copy_(w_gu.grad)
        p_m.grad = g_m
        gn = torch.linalg.vector_norm(g_m)
        g_m.mul_(torch.clamp(1.0 / (gn + 1e-6), max=1.0))
        opt.step()
        with torch.no_grad():
            w_gu.copy_(p_m)
        return loss

    parity = {}
    if parity_dir and cell:
        pdir = Path(parity_dir)
        p_st = pdir / f"{cell}_state.bin"
        nsteps = parity_steps
        if p_st.exists():
            a_st = _load_bin(p_st, torch.float64, (3,))
            nsteps = int(round(float(a_st[0].item())))
        reset_state(boost=False)
        for _ in range(nsteps):
            loss = fn()
        torch.cuda.synchronize()
        p_loss = pdir / f"{cell}_loss.bin"
        if p_loss.exists():
            a_loss = _load_bin(p_loss, torch.float32, (1,)) / float(nt)
            parity["loss_rel_l2"] = round(_rel_l2(a_loss, loss.view(1)), 6)
        for tag, pt_t, bin_dt in [
            ("dwh", wh.grad, dt),
            ("dwemb", emb_w.grad, torch.float32),
            ("dwe", we.grad, dt),
            ("dwg", wg.grad, dt),
            ("dwdn", w_dn.grad, dt),
            ("dwq", wq.grad, dt),
            ("dwk", wk.grad, dt),
            ("dwv", wv.grad, dt),
            ("dwsp", w_sp.grad, dt),
            ("dwgu", w_gu.grad, dt),
            ("dgamma", ln_g.grad, dt),
            ("du0", u0.grad, dt),
            ("dv0", v0.grad, dt),
            ("db0", b0.grad, dt),
            ("du1", u1.grad, dt),
            ("dv1", v1.grad, dt),
            ("db1", b1.grad, dt),
            ("p_master", p_m.detach(), torch.float32),
            ("wbf", w_gu.detach(), dt),
        ]:
            pf = pdir / f"{cell}_{tag}.bin"
            if pf.exists():
                at = _load_bin(pf, bin_dt, pt_t.shape)
                parity[f"{tag}_rel_l2"] = round(_rel_l2(at, pt_t), 6)
        del loss
        for p in params:
            p.grad = None
        parity["steps_matched"] = nsteps
        print(f"PARITY_V2 {cell} {parity}", flush=True)

    eu, cu, ccu, cm, details = time_eager_cg_and_compile(
        fn,
        warmup=15,
        iters=iters,
        prewarm_stream=True,
        prewarm_steps=3,
        compile_modes=compile_modes,
        reset_fn=reset_state,
        return_details=True,
    )
    post_clk = _read_sm_clock_mhz()
    return eu, cu, ccu, cm, details, parity, (post_clk or _last_clk[0])


def _read_sm_clock_mhz() -> int:
    try:
        import subprocess as _sp
        _r = _sp.run(
            ["nvidia-smi", "--query-gpu=clocks.sm", "--format=csv,noheader,nounits"],
            capture_output=True, text=True, check=False, timeout=5,
        )
        for _ln in _r.stdout.splitlines():
            _s = _ln.strip()
            if _s.isdigit():
                return int(_s)
    except Exception:
        pass
    return 0


def _stabilize_gpu_clock(iters: int = 500) -> int:
    with torch.no_grad():
        _wa = torch.full((4096, 4096), 0.01, device="cuda", dtype=torch.bfloat16)
        _wb = torch.full((4096, 4096), 0.01, device="cuda", dtype=torch.bfloat16)
        for _ in range(iters):
            _wc = _wa @ _wb
        torch.cuda.synchronize()
        clk = _read_sm_clock_mhz()
        del _wa, _wb, _wc
    return clk


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--json-out", default="")
    ap.add_argument("--parity-dir", default="")
    ap.add_argument("--compile-modes", default="default,max-autotune-no-cudagraphs")
    args = ap.parse_args()
    compile_modes = tuple(m.strip() for m in args.compile_modes.split(",") if m.strip())
    if not compile_modes:
        raise SystemExit("--compile-modes must specify at least one mode")

    # Initial 500-iter non-zero (0.01) 4096x4096 BF16 Tensor Core clock stabilization (locks A100 at 1410 MHz)
    _stabilize_gpu_clock(500)
    torch.cuda.empty_cache()

    rows = []
    for cell, mode, b_req, l_seq, iters in STANDALONE_CELLS:
        if mode == "serve":
            eu, cu, ccu, cm, details, parity, sm_clk = run_serve_pt(
                b_req, l_seq, iters=iters, compile_modes=compile_modes, parity_dir=args.parity_dir, cell=cell
            )
        else:
            eu, cu, ccu, cm, details, parity, sm_clk = run_train_pt(
                b_req, l_seq, iters=iters, compile_modes=compile_modes, parity_dir=args.parity_dir, cell=cell
            )
        torch.cuda.empty_cache()
        print(
            f"PT_V2 {cell} mode={mode} eager_us={eu:.3f} cg_us={cu:.3f} "
            f"compile_cg_us={ccu:.3f} compile_mode={cm} sm_clock_mhz={sm_clk}",
            flush=True,
        )
        row = {
            "cell": cell,
            "mode": mode,
            "b_req": b_req,
            "l_seq": l_seq,
            "pt_eager_us": round(eu, 3),
            "pt_cudagraph_us": round(cu, 3),
            "pt_compile_cg_us": round(ccu, 3),
            "pt_compile_mode": cm,
            "pt_compile_mode_details": details,
            "pt_best_us": round(min(eu, cu, ccu), 3),
            "sm_clock_mhz": sm_clk,
        }
        if parity:
            row["parity"] = parity
        rows.append(row)
    if args.json_out:
        doc = {
            "suite": "recsys_fullstack_v2_9mod_pt",
            "date_utc": utc_now_iso(),
            "hardware": gpu_hw_info(),
            "software": software_info(),
            "tf32_enabled": False,
            "rows": rows,
        }
        write_compact_json(args.json_out, doc)


if __name__ == "__main__":
    main()
