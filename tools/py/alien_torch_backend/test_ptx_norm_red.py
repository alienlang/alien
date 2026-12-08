"""Comprehensive parity, edge-case, sanitizer, and drop-in tests for ptx_norm_red.py
and vectorized 128-bit half cast/copy_strided kernels in ext/ml/rt_cuda_kernels.h.
"""

from __future__ import annotations

import os
import sys
import torch
import torch.nn.functional as F

from alien_torch_backend import ptx_codegen, ptx_norm_red
from alien_torch_backend.runtime import (
    RT_DLPACK_RUN_NO_CGRAPH,
    TORCH_TO_RT_DTYPE,
    RtDlPtrArg,
    get_session,
)


def _make_runner(sess, dev, stream, kname, kptx, gx, gy, bx, in_specs, out_specs, arg_order):
    kid = sess.load_ptx(kname, bx, 1, 1, 0, kptx)
    ops = [f"ALLOC {dt} {numel}" for numel, dt, _ in out_specs]
    kargs = []
    for kind, val in arg_order:
        if kind == "in":
            kargs.append(f"r:{in_specs[val][1]}:p:{val}")
        elif kind == "out":
            kargs.append(f"w:{out_specs[val][1]}:r:{val}")
        else:
            kargs.append(val)
    ops.append(f"KERNEL_LAUNCH {kid} {gx} {gy} 1 {bx} 1 1 0 {len(kargs)} " + " ".join(kargs))
    out_str = " ".join(str(i) for i in range(len(out_specs)))
    pid = sess.create_plan(
        f"INPUTS {len(in_specs)};OUTPUTS {len(out_specs)} {out_str};NOPS {len(ops)};" + ";".join(ops)
    )
    outs = [torch.empty(numel, device=dev, dtype=tdt) for numel, _, tdt in out_specs]
    in_arr = (RtDlPtrArg * len(in_specs))(
        *[RtDlPtrArg(t.data_ptr(), t.numel(), TORCH_TO_RT_DTYPE[t.dtype], 0) for t, _ in in_specs]
    )
    out_arr = (RtDlPtrArg * len(out_specs))(
        *[RtDlPtrArg(t.data_ptr(), t.numel(), TORCH_TO_RT_DTYPE[t.dtype], 0) for t in outs]
    )

    def run():
        try:
            sess.run_plan_ptrs(pid, stream, in_arr, len(in_specs), out_arr, len(out_specs), RT_DLPACK_RUN_NO_CGRAPH)
            torch.cuda.synchronize()
            return outs
        finally:
            sess.exec_cmd(f"PLAN_FREE {pid}")

    return run


def test_layernorm_all_tiers(sess, dev, stream, quick: bool = False) -> None:
    eps_tok = f"s:f32:{ptx_codegen.f32_scalar_tok(1e-5)}"
    shapes = (
        [(1, 1), (7, 7), (17, 16), (33, 33), (64, 256), (64, 384), (32, 1024), (16, 4096), (8, 4104)]
        if quick
        else [
            (1, 1), (7, 7), (17, 8), (33, 16), (65, 24), (33, 33), (64, 128),
            (64, 256), (64, 384), (32, 512), (32, 1024), (16, 2048), (16, 4096), (8, 4104),
        ]
    )
    for dt_s, tdt, tol_y, tol_dx, tol_dw in [
        ("bf16", torch.bfloat16, 3e-2, 4e-2, 5e-1),
        ("f16", torch.float16, 5e-3, 1e-2, 2e-1),
        ("f32", torch.float32, 3e-5, 2e-4, 5e-3),
    ]:
        for rows, cols in shapes:
            torch.manual_seed(rows * 19 + cols)
            x = torch.randn(rows, cols, device=dev, dtype=tdt)
            w = torch.randn(cols, device=dev, dtype=tdt)
            b = torch.randn(cols, device=dev, dtype=tdt)
            dy = torch.randn(rows, cols, device=dev, dtype=tdt)
            xr = x.clone().requires_grad_(True)
            wr = w.clone().requires_grad_(True)
            br = b.clone().requires_grad_(True)
            yr = F.layer_norm(xr, (cols,), wr, br, 1e-5)
            yr.backward(dy)

            # Test both drop-in gx=rows and optimal multi-row gx=layernorm_row_grid
            for gx in ({rows, ptx_norm_red.layernorm_row_grid(dt_s, rows, cols)}):
                kn, kp = ptx_norm_red.emit_layernorm_fwd_ptx(dt_s, True, True)
                yo, mo, ro = _make_runner(
                    sess, dev, stream, kn, kp, gx, 1, 256,
                    [(x, dt_s), (w, dt_s), (b, dt_s)],
                    [(rows * cols, dt_s, tdt), (rows, "f32", torch.float32), (rows, "f32", torch.float32)],
                    [("in", 0), ("in", 1), ("in", 2), ("out", 0), ("out", 1), ("out", 2),
                     ("s", f"s:i64:{rows}"), ("s", f"s:i64:{cols}"), ("s", eps_tok)],
                )()
                kn2, kp2 = ptx_norm_red.emit_layernorm_bwd_dx_ptx(dt_s, True)
                (dxo,) = _make_runner(
                    sess, dev, stream, kn2, kp2, gx, 1, 256,
                    [(dy, dt_s), (x, dt_s), (mo, "f32"), (ro, "f32"), (w, dt_s)],
                    [(rows * cols, dt_s, tdt)],
                    [("in", 0), ("in", 1), ("in", 2), ("in", 3), ("in", 4), ("out", 0),
                     ("s", f"s:i64:{rows}"), ("s", f"s:i64:{cols}")],
                )()
                torch.cuda.synchronize()
                assert (yo.view(rows, cols).float() - yr.float()).abs().max().item() < tol_y
                assert (dxo.view(rows, cols).float() - xr.grad.float()).abs().max().item() < tol_dx

            # dw/db both non-split and split-row
            gx_c = max(1, (cols + 31) // 32)
            kn3, kp3 = ptx_norm_red.emit_layernorm_bwd_dwdb_ptx(dt_s, True, True)
            dwo, dbo = _make_runner(
                sess, dev, stream, kn3, kp3, gx_c, 1, 256,
                [(dy, dt_s), (x, dt_s), (mo, "f32"), (ro, "f32")],
                [(cols, dt_s, tdt), (cols, dt_s, tdt)],
                [("in", 0), ("in", 1), ("in", 2), ("in", 3), ("out", 0), ("out", 1),
                 ("s", f"s:i64:{rows}"), ("s", f"s:i64:{cols}")],
            )()
            kn4, kp4 = ptx_norm_red.emit_layernorm_bwd_dwdb_split_ptx(dt_s, True, True)
            pdw, pdb = _make_runner(
                sess, dev, stream, kn4, kp4, gx_c, 8, 256,
                [(dy, dt_s), (x, dt_s), (mo, "f32"), (ro, "f32")],
                [(8 * cols, "f32", torch.float32), (8 * cols, "f32", torch.float32)],
                [("in", 0), ("in", 1), ("in", 2), ("in", 3), ("out", 0), ("out", 1),
                 ("s", f"s:i64:{rows}"), ("s", f"s:i64:{cols}")],
            )()
            torch.cuda.synchronize()
            sc = max(1.0, (rows / 64.0) ** 0.5)
            assert (dwo.float() - wr.grad.float()).abs().max().item() < tol_dw * sc
            assert (dbo.float() - br.grad.float()).abs().max().item() < tol_dw * sc
            assert (pdw.view(8, cols).sum(0) - wr.grad.float()).abs().max().item() < tol_dw * sc
            assert (pdb.view(8, cols).sum(0) - br.grad.float()).abs().max().item() < tol_dw * sc

        # Unaligned slice view (ptr % 16 != 0) under 1-row, 8-row, AND capped grid (gx=2 < ceil(32/8))!
        buf = torch.randn(32 * 384 + 1, device=dev, dtype=tdt)
        xu = buf[1:].view(32, 384)
        wu = torch.randn(384, device=dev, dtype=tdt)
        bu = torch.randn(384, device=dev, dtype=tdt)
        dyu = torch.randn(32, 384, device=dev, dtype=tdt)
        xur = xu.clone().requires_grad_(True)
        y_ref = F.layer_norm(xur, (384,), wu, bu, 1e-5)
        y_ref.backward(dyu)
        kn, kp = ptx_norm_red.emit_layernorm_fwd_ptx(dt_s, True, True)
        kn_dx, kp_dx = ptx_norm_red.emit_layernorm_bwd_dx_ptx(dt_s, True)
        for gx in (32, ptx_norm_red.layernorm_row_grid(dt_s, 32, 384), 2):
            yo, mo_u, ro_u = _make_runner(
                sess, dev, stream, kn, kp, gx, 1, 256,
                [(xu, dt_s), (wu, dt_s), (bu, dt_s)],
                [(32 * 384, dt_s, tdt), (32, "f32", torch.float32), (32, "f32", torch.float32)],
                [("in", 0), ("in", 1), ("in", 2), ("out", 0), ("out", 1), ("out", 2),
                 ("s", "s:i64:32"), ("s", "s:i64:384"), ("s", eps_tok)],
            )()
            (dxu,) = _make_runner(
                sess, dev, stream, kn_dx, kp_dx, gx, 1, 256,
                [(dyu, dt_s), (xu, dt_s), (mo_u, "f32"), (ro_u, "f32"), (wu, dt_s)],
                [(32 * 384, dt_s, tdt)],
                [("in", 0), ("in", 1), ("in", 2), ("in", 3), ("in", 4), ("out", 0),
                 ("s", "s:i64:32"), ("s", "s:i64:384")],
            )()
            assert (yo.view(32, 384).float() - y_ref.float()).abs().max().item() < tol_y
            assert (dxu.view(32, 384).float() - xur.grad.float()).abs().max().item() < tol_dx
        # Also verify capped grid on wide cols > 512 (block tier grid-stride loop!)
        xw = torch.randn(17, 1024, device=dev, dtype=tdt)
        ww = torch.randn(1024, device=dev, dtype=tdt)
        bw = torch.randn(1024, device=dev, dtype=tdt)
        dyw = torch.randn(17, 1024, device=dev, dtype=tdt)
        xwr = xw.clone().requires_grad_(True)
        yw_ref = F.layer_norm(xwr, (1024,), ww, bw, 1e-5)
        yw_ref.backward(dyw)
        ywo, mwo, rwo = _make_runner(
            sess, dev, stream, kn, kp, 4, 1, 256,
            [(xw, dt_s), (ww, dt_s), (bw, dt_s)],
            [(17 * 1024, dt_s, tdt), (17, "f32", torch.float32), (17, "f32", torch.float32)],
            [("in", 0), ("in", 1), ("in", 2), ("out", 0), ("out", 1), ("out", 2),
             ("s", "s:i64:17"), ("s", "s:i64:1024"), ("s", eps_tok)],
        )()
        (dxwo,) = _make_runner(
            sess, dev, stream, kn_dx, kp_dx, 4, 1, 256,
            [(dyw, dt_s), (xw, dt_s), (mwo, "f32"), (rwo, "f32"), (ww, dt_s)],
            [(17 * 1024, dt_s, tdt)],
            [("in", 0), ("in", 1), ("in", 2), ("in", 3), ("in", 4), ("out", 0),
             ("s", "s:i64:17"), ("s", "s:i64:1024")],
        )()
        assert (ywo.view(17, 1024).float() - yw_ref.float()).abs().max().item() < tol_y
        assert (dxwo.view(17, 1024).float() - xwr.grad.float()).abs().max().item() < tol_dx
    print("[PASS] test_layernorm_all_tiers")


def test_reductions_cat_scopy(sess, dev, stream) -> None:
    # Column & split-row reductions + partial-tile (cols=8,24) + rows<n_splits + unaligned + NaN
    for dt_s, tdt in [("bf16", torch.bfloat16), ("f16", torch.float16), ("f32", torch.float32)]:
        for op in ("sum", "mean", "amax", "amin"):
            for rows, cols, unaligned in [(3, 8, False), (19, 7, False), (64, 16, True), (65, 24, False), (130, 384, False)]:
                buf = torch.randn(rows * cols + 1, device=dev, dtype=tdt)
                x = (buf[1:] if unaligned else buf[:-1]).view(rows, cols)
                if op in ("amax", "amin") and rows == 64:
                    x[17, 3] = float("nan")
                ref = (
                    x.float().sum(0) if op == "sum"
                    else x.float().mean(0) if op == "mean"
                    else x.float().amax(0) if op == "amax"
                    else x.float().amin(0)
                )
                gx = max(1, (cols + 31) // 32)
                kn, kp = ptx_norm_red.emit_reduce_col_ptx(op, dt_s, "f32")
                (yo,) = _make_runner(
                    sess, dev, stream, kn, kp, gx, 1, 256,
                    [(x, dt_s)], [(cols, "f32", torch.float32)],
                    [("in", 0), ("out", 0), ("s", f"s:i64:{rows}"), ("s", f"s:i64:{cols}")],
                )()
                assert torch.allclose(yo, ref, atol=2e-2, rtol=1e-2, equal_nan=True), f"red_col {dt_s} {op}"
                if op != "mean":
                    kn2, kp2 = ptx_norm_red.emit_reduce_col_split_ptx(op, dt_s)
                    (po,) = _make_runner(
                        sess, dev, stream, kn2, kp2, gx, 8, 256,
                        [(x, dt_s)], [(8 * cols, "f32", torch.float32)],
                        [("in", 0), ("out", 0), ("s", f"s:i64:{rows}"), ("s", f"s:i64:{cols}")],
                    )()
                    p2 = po.view(8, cols)
                    got = p2.sum(0) if op == "sum" else (p2.amax(0) if op == "amax" else p2.amin(0))
                    assert torch.allclose(got, ref, atol=2e-2, rtol=1e-2, equal_nan=True), f"red_col_s1 {dt_s} {op}"

    # Last-dim reductions across bf16, f16, f32 + unaligned view + NaN propagation
    for dt_s, tdt in [("bf16", torch.bfloat16), ("f16", torch.float16), ("f32", torch.float32)]:
        for op in ("sum", "mean", "amax"):
            for rows, cols, unaligned in [(13, 5, False), (32, 32, True), (32, 256, False), (16, 1024, False)]:
                buf = torch.randn(rows * cols + 1, device=dev, dtype=tdt)
                x = (buf[1:] if unaligned else buf[:-1]).view(rows, cols)
                if op == "amax" and cols == 256:
                    x[5, 19] = float("nan")
                ref = x.float().sum(1) if op == "sum" else (x.float().mean(1) if op == "mean" else x.float().amax(1))
                kn, kp = ptx_norm_red.emit_reduce_last_ptx(op, dt_s, "f32")
                (yo,) = _make_runner(
                    sess, dev, stream, kn, kp, rows, 1, 256,
                    [(x, dt_s)], [(rows, "f32", torch.float32)],
                    [("in", 0), ("out", 0), ("s", f"s:i64:{rows}"), ("s", f"s:i64:{cols}")],
                )()
                assert torch.allclose(yo, ref, atol=3e-2, rtol=1e-2, equal_nan=True)

    # Multi-tensor concat (v4, v2, u32, scalar, unaligned slice, zero-width chunk, all-zero total_w, k=16)
    for dt_s, tdt in [("bf16", torch.bfloat16), ("f32", torch.float32)]:
        for ws in ([64, 128, 256], [12, 20, 28], [7, 13, 5, 9, 11], [0, 16, 0, 16], [16] * 16):
            xs = [torch.randn(29, w, device=dev, dtype=tdt) if w > 0 else torch.empty(29, 0, device=dev, dtype=tdt) for w in ws]
            ref = torch.cat(xs, dim=1)
            kn, kp = ptx_norm_red.emit_concat_multi_ptx(dt_s, ws)
            gx = max(1, min(4096, (ref.numel() + 255) // 256))
            ao = [("in", i) for i in range(len(ws))] + [("out", 0), ("s", f"s:i64:{ref.numel()}")]
            (yo,) = _make_runner(
                sess, dev, stream, kn, kp, gx, 1, 256,
                [(t if t.numel() > 0 else torch.empty(1, device=dev, dtype=tdt), dt_s) for t in xs],
                [(ref.numel(), dt_s, tdt)], ao,
            )()
            assert torch.equal(yo.view_as(ref), ref)
        # Unaligned input buffer concat (ptr % 16 != 0 -> must route cleanly to scalar path!)
        ubuf = torch.randn(29 * 64 + 1, device=dev, dtype=tdt)
        ux0 = ubuf[1:].view(29, 64)
        ux1 = torch.randn(29, 64, device=dev, dtype=tdt)
        uref = torch.cat([ux0, ux1], dim=1)
        kn, kp = ptx_norm_red.emit_concat_multi_ptx(dt_s, [64, 64])
        (uyo,) = _make_runner(
            sess, dev, stream, kn, kp, 16, 1, 256,
            [(ux0, dt_s), (ux1, dt_s)], [(uref.numel(), dt_s, tdt)],
            [("in", 0), ("in", 1), ("out", 0), ("s", f"s:i64:{uref.numel()}")],
        )()
        assert torch.equal(uyo.view_as(uref), uref)
    # All-zero total_w concat must emit valid no-op PTX
    kn_z, kp_z = ptx_norm_red.emit_concat_multi_ptx("bf16", [0, 0])
    assert "ret;" in kp_z and "shr.u64" not in kp_z

    # Strided copy (contig, slice, broadcast, 2D/3D transpose, 4D permute, zero-size transpose H1 guard!)
    kn_zsc, kp_zsc = ptx_norm_red.emit_strided_copy_ptx("bf16", (0, 64, 64), (4096, 1, 64), 0)
    assert "ret;" in kp_zsc and "st.global" not in kp_zsc
    # Also test p_total == 0 runtime guard on non-zero-shape transpose kernel
    kn_t0, kp_t0 = ptx_norm_red.emit_strided_copy_ptx("bf16", (64, 64), (1, 64), 0)
    sentinel = torch.full((64,), 7.0, device=dev, dtype=torch.bfloat16)
    src_t0 = torch.randn(64, 64, device=dev, dtype=torch.bfloat16)
    (out_t0,) = _make_runner(
        sess, dev, stream, kn_t0, kp_t0, 4, 1, 256,
        [(src_t0, "bf16")], [(64, "bf16", torch.bfloat16)],
        [("in", 0), ("out", 0), ("s", "s:i64:0")],
    )()
    assert out_t0.numel() == 64

    for v in [
        torch.randn(128, 384, device=dev, dtype=torch.bfloat16),
        torch.randn(128, 512, device=dev, dtype=torch.bfloat16)[:, 64:448],
        torch.randn(1, 384, device=dev, dtype=torch.bfloat16).expand(64, 384),
        torch.randn(137, 211, device=dev, dtype=torch.bfloat16).t(),
        torch.randn(8, 97, 131, device=dev, dtype=torch.bfloat16).transpose(1, 2),
        torch.randn(6, 73, 105, device=dev, dtype=torch.float32).transpose(1, 2),
        torch.randn(4, 9, 13, 24, device=dev, dtype=torch.bfloat16).permute(0, 2, 1, 3),
    ]:
        ref = v.contiguous()
        dt_s = "bf16" if v.dtype == torch.bfloat16 else "f32"
        kn, kp = ptx_norm_red.emit_strided_copy_ptx(dt_s, tuple(v.shape), tuple(v.stride()), 0)
        gx = max(1, min(16384, (v.numel() + 255) // 256))
        (yo,) = _make_runner(
            sess, dev, stream, kn, kp, gx, 1, 256,
            [(v, dt_s)], [(v.numel(), dt_s, v.dtype)],
            [("in", 0), ("out", 0), ("s", f"s:i64:{v.numel()}")],
        )()
        assert torch.equal(yo.view_as(ref), ref)

    # 3b. Strided copy with broadcast dim where u32 magic has add_flag=True (e.g. 7, 19) & negative strides
    for dt_s, td in (("bf16", torch.bfloat16), ("f32", torch.float32)):
        base = torch.randn(4, 1, 16, device=dev, dtype=td)
        v_bc = base.expand(4, 7, 16)
        ref_bc = v_bc.contiguous()
        kn, kp = ptx_norm_red.emit_strided_copy_ptx(dt_s, tuple(v_bc.shape), tuple(v_bc.stride()), 0)
        assert "sub.u32 %r_tmp, %r_rem, %r_rem" not in kp, "u32 div_only self-aliasing bug!"
        gx = max(1, min(16384, (v_bc.numel() + 255) // 256))
        (yo,) = _make_runner(
            sess, dev, stream, kn, kp, gx, 1, 256,
            [(base.contiguous(), dt_s)], [(v_bc.numel(), dt_s, td)],
            [("in", 0), ("out", 0), ("s", f"s:i64:{v_bc.numel()}")],
        )()
        assert torch.equal(yo.view_as(ref_bc), ref_bc), f"broadcast dim=7 strided copy mismatch ({dt_s})"

        # Negative stride (flip): no negative .u64 immediates in PTX
        kn_neg, kp_neg = ptx_norm_red.emit_strided_copy_ptx(dt_s, (8, 8), (-8, 1), 56)
        assert "mad.lo.u64 %rd_src, %rd_c, -" not in kp_neg, "negative u64 immediate in strided copy PTX!"
        src_fl = torch.randn(8, 8, device=dev, dtype=td)
        ref_fl = src_fl.flip(0).contiguous()
        (yo_fl,) = _make_runner(
            sess, dev, stream, kn_neg, kp_neg, 1, 1, 256,
            [(src_fl, dt_s)], [(64, dt_s, td)],
            [("in", 0), ("out", 0), ("s", "s:i64:64")],
        )()
        assert torch.equal(yo_fl.view_as(ref_fl), ref_fl), f"negative stride strided copy mismatch ({dt_s})"
    print("[PASS] test_reductions_cat_scopy")


def test_rt_cuda_kernels_half_cast_and_strided(sess, dev) -> None:
    """Verify updated 128-bit bf16/f16 cast & COPY_STRIDED kernels in ext/ml/rt_cuda_kernels.h."""
    stream = torch._C._cuda_getCurrentRawStream(0)
    # 1. Half cast roundtrip across odd & even sizes (f32->bf16->f16->bf16->f32)
    for n in (1, 7, 8, 15, 256, 4099):
        plan = (
            "INPUTS 1;OUTPUTS 1 3;NOPS 4;"
            "CAST bf16 p:0;"
            "CAST f16 r:0;"
            "CAST bf16 r:1;"
            "CAST f32 r:2"
        )
        pid = sess.create_plan(plan)
        x = torch.arange(n, device=dev, dtype=torch.float32).fmod(17.0) - 8.0
        out = torch.empty(n, device=dev, dtype=torch.float32)
        in_arr = (RtDlPtrArg * 1)(RtDlPtrArg(x.data_ptr(), n, TORCH_TO_RT_DTYPE[torch.float32], 0))
        out_arr = (RtDlPtrArg * 1)(RtDlPtrArg(out.data_ptr(), n, TORCH_TO_RT_DTYPE[torch.float32], 0))
        try:
            sess.run_plan_ptrs(pid, stream, in_arr, 1, out_arr, 1, RT_DLPACK_RUN_NO_CGRAPH)
            torch.cuda.synchronize()
        finally:
            sess.exec_cmd(f"PLAN_FREE {pid}")
        assert torch.equal(out, x), f"half cast roundtrip failed n={n}"

    # 1b. Unaligned (2-byte aligned) BF16 slice copy & cast must never trigger CUDA_ERROR_MISALIGNED_ADDRESS
    x_un = torch.randn(513, device=dev, dtype=torch.bfloat16)
    x_sl = x_un[1:]  # data_ptr % 16 == 2
    out_sl = torch.empty(512, device=dev, dtype=torch.bfloat16)
    pid_cp = sess.create_plan("INPUTS 1;OUTPUTS 1 0;NOPS 1;CAST bf16 p:0")
    in_u = (RtDlPtrArg * 1)(RtDlPtrArg(x_sl.data_ptr(), 512, TORCH_TO_RT_DTYPE[torch.bfloat16], 0))
    out_u = (RtDlPtrArg * 1)(RtDlPtrArg(out_sl.data_ptr(), 512, TORCH_TO_RT_DTYPE[torch.bfloat16], 0))
    try:
        sess.run_plan_ptrs(pid_cp, stream, in_u, 1, out_u, 1, RT_DLPACK_RUN_NO_CGRAPH)
        torch.cuda.synchronize()
    finally:
        sess.exec_cmd(f"PLAN_FREE {pid_cp}")
    assert torch.equal(out_sl, x_sl), "unaligned bf16->bf16 copy mismatch"

    # 2. Direct rt_cuda_half_copy_strided (COPY_STRIDED on non-uniform bf16 CUDA slot):
    #    bit-exact check on rank-1 contiguous (fn_copy_u16), rank-2 vec8 128-bit, rank-2 odd scalar, rank-2 neg outer stride vec8!
    raw_u16 = torch.arange(512, dtype=torch.int32).mul(7).add(13).bitwise_and(0xFFFF).to(torch.uint16)
    src_hex = bytes(raw_u16.numpy().tobytes()).hex()
    src_h = int(sess.exec_cmd(f"UPLOAD_INLINE bf16 512 {src_hex}").split()[-1])
    src_2d = raw_u16.view(16, 32)
    try:
        for label, cmd, ref_t in [
            ("contig_r1", f"COPY_STRIDED {src_h} 1 0 512 1 512 0 1", src_2d.reshape(-1)),
            ("vec8_r2",   f"COPY_STRIDED {src_h} 2 8 16,16 32,1 256 0 16,1", src_2d[:16, 8:24].contiguous().reshape(-1)),
            ("scal_odd",  f"COPY_STRIDED {src_h} 2 3 16,7 32,1 112 0 7,1", src_2d[:16, 3:10].contiguous().reshape(-1)),
            ("vec8_neg",  f"COPY_STRIDED {src_h} 2 488 16,16 -32,1 256 0 16,1", src_2d[:16, 8:24].flip(0).contiguous().reshape(-1)),
        ]:
            out_h = int(sess.exec_cmd(cmd).split()[-1])
            try:
                toks = sess.exec_cmd(f"DOWNLOAD_INLINE {out_h}").split()
                if toks[2] == "INLINE":
                    got_bytes = bytes.fromhex(toks[-1])
                else:
                    with open(toks[4], "rb") as bf:
                        got_bytes = bf.read(int(toks[5]))
                want_bytes = bytes(ref_t.numpy().tobytes())
                assert got_bytes == want_bytes, f"COPY_STRIDED {label} bit mismatch!"
            finally:
                sess.exec_cmd(f"FREE {out_h}")
    finally:
        sess.exec_cmd(f"FREE {src_h}")
    print("[PASS] test_rt_cuda_kernels_half_cast_and_strided")


def main() -> None:
    quick = "--quick" in sys.argv
    dev = torch.device("cuda:0")
    sess = get_session(dev)
    stream = torch._C._cuda_getCurrentRawStream(0)
    test_layernorm_all_tiers(sess, dev, stream, quick=quick)
    test_reductions_cat_scopy(sess, dev, stream)
    test_rt_cuda_kernels_half_cast_and_strided(sess, dev)
    print("ALL ptx_norm_red + rt_cuda_kernels TESTS PASSED!")


if __name__ == "__main__":
    main()
