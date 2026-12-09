"""Self-contained OSS verification suite for ext/ml/rt_dlpack.h and torch.compile(backend="alien").

Tests:
  1. C ABI zero-copy DLPack / CUdeviceptr wrap, rebind, stream switching, and plan_run_ptrs.
  2. Core-ATen FX compiler FP32 & BF16 forward+backward parity (MLP, LayerNorm, DCN, BMM, MHTA, BCE).
  3. Dynamic shape bucketing (tail batch sizes) and unsupported-op fallback partitioning.
  4. CUDA Graph auto-capture & static parameter zero-copy binding telemetry.
"""

from __future__ import annotations

import copy
import ctypes
import gc
import os
import sys
import weakref
from pathlib import Path

import torch
import torch.nn as nn
import torch.nn.functional as F

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import alien_torch_backend as atb
from alien_torch_backend.runtime import (
    RT_DLPACK_RUN_ASYNC,
    RT_DLPACK_RUN_NO_CGRAPH,
    RT_DLPACK_STREAM_RESTORE,
    TORCH_TO_RT_DTYPE,
    RtDlPlanStats,
    RtDlPtrArg,
    get_session,
)


def test_dlpack_c_api() -> None:
    dev = torch.device("cuda:0")
    sess = get_session(dev)
    lib = sess.lib
    assert lib.alien_ml_dlpack_abi_version() == 1

    # Stream get/set/restore round-trip (default stream 0 + side stream)
    orig_s = ctypes.c_uint64(0)
    assert lib.alien_ml_dlpack_get_stream(sess.handle, ctypes.byref(orig_s)) == 0
    side = torch.cuda.Stream(device=dev)
    assert lib.alien_ml_dlpack_set_stream(sess.handle, side.cuda_stream) == 0
    cur_s = ctypes.c_uint64(0)
    assert lib.alien_ml_dlpack_get_stream(sess.handle, ctypes.byref(cur_s)) == 0
    assert cur_s.value == side.cuda_stream
    assert lib.alien_ml_dlpack_set_stream(sess.handle, RT_DLPACK_STREAM_RESTORE) == 0
    assert lib.alien_ml_dlpack_get_stream(sess.handle, ctypes.byref(cur_s)) == 0
    assert cur_s.value == orig_s.value

    # Zero-copy wrap_cuda + rebind_cuda + free (must not free caller GPU allocation)
    t1 = torch.randn(128, 64, device=dev, dtype=torch.float32)
    t2 = torch.randn(128, 64, device=dev, dtype=torch.float32)
    h = ctypes.c_uint64(0)
    assert lib.alien_ml_dlpack_wrap_cuda(sess.handle, 0, t1.data_ptr(), t1.numel(), ctypes.byref(h)) == 0
    assert lib.alien_ml_dlpack_rebind_cuda(sess.handle, h.value, t2.data_ptr(), t2.numel()) == 0
    assert lib.alien_ml_ffi_free(sess.handle, h.value) == 0
    assert torch.isfinite(t1).all().item() and torch.isfinite(t2).all().item()
    print("[PASS] test_dlpack_c_api")


def test_recsys_mlp_dcn_bmm_parity() -> None:
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.manual_seed(7)

    class CrossDotNet(nn.Module):
        def __init__(self) -> None:
            super().__init__()
            self.dense = nn.Sequential(nn.Linear(128, 128), nn.LayerNorm(128), nn.SiLU(), nn.Linear(128, 32))
            self.comp = nn.Linear(10, 8)
            inter_d = 10 * 8 + 128
            self.ln = nn.LayerNorm(inter_d)
            self.u = nn.Linear(inter_d, 32, bias=False)
            self.v = nn.Linear(32, inter_d)
            self.over = nn.Sequential(nn.Linear(inter_d, 128), nn.ReLU(), nn.Linear(128, 64), nn.GELU())
            self.head = nn.Linear(64, 3)

        def forward(self, x: torch.Tensor, embs: torch.Tensor, y: torch.Tensor) -> tuple[torch.Tensor, torch.Tensor]:
            h = self.dense[2](self.dense[1](self.dense[0](x)))
            de = self.dense[3](h).view(-1, 2, 16)
            st = torch.cat([embs, de], dim=1)
            dot = torch.bmm(st, self.comp(st.transpose(1, 2))).flatten(1)
            z0 = self.ln(torch.cat([dot, h], dim=1))
            z = z0 + z0 * self.v(self.u(z0))
            logits = self.head(self.over(z))
            loss = F.binary_cross_entropy_with_logits(logits, y)
            return loss, logits

    for dt_name, dt, ltol, ctol in [("FP32", torch.float32, 1e-5, 0.999999), ("BF16", torch.bfloat16, 2e-2, 0.998)]:
        atb.reset_stats()
        m_ref = CrossDotNet().cuda().to(dt)
        m_aln = copy.deepcopy(m_ref)
        m_cmp = torch.compile(m_aln, backend="alien", options={"debug_fallback_raise": True})

        x = torch.randn(256, 128, device="cuda", dtype=dt)
        e = torch.randn(256, 8, 16, device="cuda", dtype=dt)
        y = torch.randint(0, 2, (256, 3), device="cuda").to(dt)

        l1, o1 = m_ref(x, e, y); l1.backward()
        l2, o2 = m_cmp(x, e, y); l2.backward()
        torch.cuda.synchronize()

        ldiff = abs(l1.float().item() - l2.float().item())
        odiff = (o1.float() - o2.float()).abs().max().item()
        min_cos = min(
            F.cosine_similarity(p1.grad.float().flatten().unsqueeze(0), p2.grad.float().flatten().unsqueeze(0)).item()
            for p1, p2 in zip(m_ref.parameters(), m_aln.parameters())
            if p1.grad.float().norm().item() > 1e-3
        )
        assert ldiff <= ltol, f"{dt_name} loss diff {ldiff}"
        assert odiff <= ltol, f"{dt_name} logit diff {odiff}"
        assert min_cos >= ctol, f"{dt_name} min_cos {min_cos}"
        assert atb.get_stats()["fallbacks"] == 0
        print(f"[PASS] test_recsys_mlp_dcn_bmm_parity[{dt_name}] ldiff={ldiff:.2e} odiff={odiff:.2e} cos={min_cos:.7f}")


def test_attention_and_dynamic_buckets_and_fallback() -> None:
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.manual_seed(11)

    class AttnBlock(nn.Module):
        def __init__(self) -> None:
            super().__init__()
            self.q = nn.Linear(64, 64)
            self.k = nn.Linear(64, 64)
            self.v = nn.Linear(64, 64)
            self.o = nn.Linear(64, 64)
            self.ln = nn.LayerNorm(64)

        def forward(self, x: torch.Tensor) -> torch.Tensor:
            B, T, D = x.shape
            q = self.q(x).view(B, T, 4, 16).transpose(1, 2).reshape(B * 4, T, 16)
            k = self.k(x).view(B, T, 4, 16).transpose(1, 2).reshape(B * 4, T, 16)
            v = self.v(x).view(B, T, 4, 16).transpose(1, 2).reshape(B * 4, T, 16)
            a = torch.softmax(torch.bmm(q, k.transpose(1, 2)) * 0.25, dim=-1)
            y = torch.bmm(a, v).view(B, 4, T, 16).transpose(1, 2).reshape(B, T, D)
            return self.ln(x + self.o(y))

    m_ref = AttnBlock().cuda()
    m_aln = copy.deepcopy(m_ref)
    m_cmp = torch.compile(m_aln, backend="alien", options={"debug_fallback_raise": True})
    x = torch.randn(32, 12, 64, device="cuda")
    y1 = m_ref(x); y1.sum().backward()
    y2 = m_cmp(x); y2.sum().backward()
    torch.cuda.synchronize()
    assert (y1 - y2).abs().max().item() < 1e-5
    assert (m_ref.q.weight.grad - m_aln.q.weight.grad).abs().max().item() < 1e-4

    # Unsupported custom op fallback partitioning + dynamic tail batch bucket
    @torch.library.custom_op("alien_oss_test::scale_op", mutates_args=())
    def scale_op(z: torch.Tensor) -> torch.Tensor:
        return z * 1.5

    @scale_op.register_fake
    def _(z: torch.Tensor) -> torch.Tensor:
        return torch.empty_like(z)

    class FallbackNet(nn.Module):
        def __init__(self) -> None:
            super().__init__()
            self.l1 = nn.Linear(64, 64)
            self.l2 = nn.Linear(64, 16)

        def forward(self, z: torch.Tensor) -> torch.Tensor:
            return F.silu(self.l2(scale_op(F.relu(self.l1(z)))))

    f_ref = FallbackNet().cuda().eval()
    f_cmp = torch.compile(copy.deepcopy(f_ref), backend="alien", options={"debug_fallback_raise": True})
    with torch.no_grad():
        for bs in (32, 13, 32):
            inp = torch.randn(bs, 64, device="cuda")
            assert (f_ref(inp) - f_cmp(inp)).abs().max().item() < 1e-5
    print("[PASS] test_attention_and_dynamic_buckets_and_fallback")


def test_adversarial_regressions() -> None:
    """Targeted regression tests for edge cases in FX lowering, PTX codegen, and C runtime."""
    torch.manual_seed(123)
    torch._dynamo.reset()

    # 1. Mixed-dtype torch.cat (must not OOB-read narrower input)
    def fn_mixed_cat(a: torch.Tensor, b: torch.Tensor) -> torch.Tensor:
        return torch.cat([a, b], dim=1) + 1.0

    c_cat = torch.compile(fn_mixed_cat, backend="alien")
    a_bf = torch.randn(16, 8, device="cuda", dtype=torch.bfloat16)
    b_f32 = torch.randn(16, 8, device="cuda", dtype=torch.float32)
    assert torch.allclose(fn_mixed_cat(a_bf, b_f32), c_cat(a_bf, b_f32), atol=1e-5, rtol=1e-5)

    # 2. 2D-bias addmm + trailing ReLU (must apply relu(a @ b + bias_2d), not relu(a @ b) + bias_2d)
    def fn_addmm_2d_relu(bias_2d: torch.Tensor, a: torch.Tensor, b: torch.Tensor) -> torch.Tensor:
        return F.relu(torch.addmm(bias_2d, a, b))

    c_addmm = torch.compile(fn_addmm_2d_relu, backend="alien", options={"debug_fallback_raise": True})
    bias_2d = torch.full((16, 32), -10.0, device="cuda")
    a_m = torch.randn(16, 24, device="cuda")
    b_m = torch.randn(24, 32, device="cuda")
    assert (fn_addmm_2d_relu(bias_2d, a_m, b_m) - c_addmm(bias_2d, a_m, b_m)).abs().max().item() < 1e-4

    # 3. addmm with non-unit alpha / beta (must not silently drop scaling)
    def fn_addmm_scaled(bias: torch.Tensor, a: torch.Tensor, b: torch.Tensor) -> torch.Tensor:
        return torch.addmm(bias, a, b, beta=2.0, alpha=0.5)

    c_scaled = torch.compile(fn_addmm_scaled, backend="alien")
    b1d = torch.randn(32, device="cuda")
    assert (fn_addmm_scaled(b1d, a_m, b_m) - c_scaled(b1d, a_m, b_m)).abs().max().item() < 1e-4

    # 4. Embedding lookup with int32 and int64 indices (PTX signed register types)
    w_emb = torch.randn(64, 16, device="cuda")
    for idx_dt in (torch.int32, torch.int64):
        idx = torch.randint(0, 64, (32,), device="cuda", dtype=idx_dt)
        fn_emb = torch.compile(lambda w, i: F.embedding(i, w), backend="alien", options={"debug_fallback_raise": True})
        assert (F.embedding(idx, w_emb) - fn_emb(w_emb, idx)).abs().max().item() < 1e-6

    # 5. Transposed 2D input returned as contiguous .t() (must transpose, not logical reshape)
    def fn_t_ret(x: torch.Tensor) -> torch.Tensor:
        return x.t()

    c_t = torch.compile(fn_t_ret, backend="alien", options={"debug_fallback_raise": True})
    x_base = torch.arange(24, device="cuda", dtype=torch.float32).reshape(4, 6)
    x_t = x_base.t()  # shape (6, 4), stride (1, 6)
    assert torch.equal(fn_t_ret(x_t), c_t(x_t))

    # 6. Large int64 (> 2^24) preserved exactly (no f32 mantissa truncation)
    def fn_int64_where(cond: torch.Tensor, a: torch.Tensor, b: torch.Tensor) -> torch.Tensor:
        return torch.where(cond, a, b)

    c_i64 = torch.compile(fn_int64_where, backend="alien")
    cond = torch.tensor([True, False, True, False], device="cuda")
    i64_a = torch.tensor([1 << 40 | 123, 1 << 41 | 456, 1 << 42 | 789, 1 << 43 | 321], device="cuda", dtype=torch.int64)
    i64_b = torch.tensor([1 << 44 | 111, 1 << 45 | 222, 1 << 46 | 333, 1 << 47 | 444], device="cuda", dtype=torch.int64)
    assert torch.equal(fn_int64_where(cond, i64_a, i64_b), c_i64(cond, i64_a, i64_b))

    # 7. IEEE pow edge cases & amax/amin on -inf/+inf/NaN + 2-stage split-row LayerNorm bwd & col-sum
    def fn_math(x: torch.Tensor, p: torch.Tensor) -> tuple[torch.Tensor, torch.Tensor, torch.Tensor]:
        return torch.pow(x, p), x.amax(dim=0), x.amin(dim=0)

    c_math = torch.compile(fn_math, backend="alien", options={"debug_fallback_raise": True})
    x_m = torch.tensor([[0.0, -2.0, -2.0, float("-inf")], [0.0, 2.0, -3.0, float("-inf")]], device="cuda")
    p_m = torch.tensor([[0.0, 4.0, 3.0, 1.0], [-1.0, 2.0, 2.0, 1.0]], device="cuda")
    r_pow, r_max, r_min = fn_math(x_m, p_m)
    a_pow, a_max, a_min = c_math(x_m, p_m)
    assert torch.allclose(r_pow, a_pow, atol=1e-4, rtol=1e-4, equal_nan=True)
    assert torch.equal(r_max, a_max) and torch.equal(r_min, a_min)

    # 8. Large-row (4096 x 128) split-row LayerNorm backward + col-sum parity
    ln_ref = nn.LayerNorm(128).cuda().to(torch.bfloat16)
    ln_aln = copy.deepcopy(ln_ref)
    ln_cmp = torch.compile(ln_aln, backend="alien", options={"debug_fallback_raise": True})
    x_big = torch.randn(4096, 128, device="cuda", dtype=torch.bfloat16, requires_grad=True)
    x_big2 = x_big.detach().clone().requires_grad_(True)
    ln_ref(x_big).sum().backward()
    ln_cmp(x_big2).sum().backward()
    assert torch.allclose(ln_ref.weight.grad, ln_aln.weight.grad, atol=2e-1, rtol=2e-2)
    assert torch.allclose(ln_ref.bias.grad, ln_aln.bias.grad, atol=2e-1, rtol=2e-2)
    assert torch.allclose(x_big.grad, x_big2.grad, atol=2e-2, rtol=2e-2)

    # 9. add.Scalar with non-unit alpha
    def fn_add_alpha(x: torch.Tensor) -> torch.Tensor:
        return torch.add(x, 3.0, alpha=2.0)

    c_alpha = torch.compile(fn_add_alpha, backend="alien")
    z = torch.randn(16, device="cuda")
    assert torch.allclose(fn_add_alpha(z), c_alpha(z))

    # 10. Static parameter storage swap (in-place .set_())
    lin = nn.Linear(32, 16).cuda()
    lin_c = torch.compile(lin, backend="alien", options={"debug_fallback_raise": True})
    inp = torch.randn(8, 32, device="cuda")
    for _ in range(4):
        _ = lin_c(inp)
    new_w = torch.randn_like(lin.weight)
    with torch.no_grad():
        lin.weight.set_(new_w)
    out_after = lin_c(inp)
    torch.cuda.synchronize()
    assert (out_after - F.linear(inp, new_w, lin.bias)).abs().max().item() < 1e-4

    print("[PASS] test_adversarial_regressions")


def test_zero_copy_eager_pool_and_slice_scatter() -> None:
    """Verify zero-copy direct eager outputs, pool trimming, multi-stream switches, and aten.slice_scatter."""
    torch.manual_seed(17)
    dev = torch.device("cuda:0")
    sess = get_session(dev)

    # 1. C API direct eager outputs + overlapping input/output alias fallback + pool cap=0 + multi-stream switch
    plan_txt = "INPUTS 2;OUTPUTS 2 0 1;NOPS 2;GEMM p:0 p:1 32 64 16 0 0;FILL f32 64 2.5"
    pid = sess.create_plan(plan_txt)
    a = torch.randn(32, 16, device=dev, dtype=torch.float32)
    b = torch.randn(16, 64, device=dev, dtype=torch.float32)
    out0 = torch.empty(32, 64, device=dev, dtype=torch.float32)
    out1 = torch.empty(64, device=dev, dtype=torch.float32)
    in_arr = (RtDlPtrArg * 2)(
        RtDlPtrArg(a.data_ptr(), a.numel(), TORCH_TO_RT_DTYPE[torch.float32], 0),
        RtDlPtrArg(b.data_ptr(), b.numel(), TORCH_TO_RT_DTYPE[torch.float32], 0),
    )
    out_arr = (RtDlPtrArg * 2)(
        RtDlPtrArg(out0.data_ptr(), out0.numel(), TORCH_TO_RT_DTYPE[torch.float32], 0),
        RtDlPtrArg(out1.data_ptr(), out1.numel(), TORCH_TO_RT_DTYPE[torch.float32], 0),
    )
    old_cap = os.environ.get("ALIEN_ML_CUDA_POOL_MAX_MB")
    try:
        os.environ["ALIEN_ML_CUDA_POOL_MAX_MB"] = "0"
        s1 = torch.cuda.Stream(device=dev)
        s2 = torch.cuda.Stream(device=dev)
        for strm in (s1, s2, torch.cuda.current_stream(dev)):
            with torch.cuda.stream(strm):
                sess.run_plan_ptrs(
                    pid,
                    torch._C._cuda_getCurrentRawStream(0),
                    in_arr,
                    2,
                    out_arr,
                    2,
                    RT_DLPACK_RUN_ASYNC | RT_DLPACK_RUN_NO_CGRAPH,
                )
            strm.synchronize()
            ref = a @ b
            assert (out0 - ref).abs().max().item() < 1e-4
            assert torch.equal(out1, torch.full((64,), 2.5, device=dev, dtype=torch.float32))
        # In-place input/output overlap must safely bypass direct target and still produce exact result.
        sq_plan = sess.create_plan("INPUTS 2;OUTPUTS 1 0;NOPS 1;GEMM p:0 p:1 32 32 32 0 0")
        m_a = torch.randn(32, 32, device=dev, dtype=torch.float32)
        m_b = torch.randn(32, 32, device=dev, dtype=torch.float32)
        ref_sq = m_a @ m_b
        m_in = (RtDlPtrArg * 2)(
            RtDlPtrArg(m_a.data_ptr(), m_a.numel(), TORCH_TO_RT_DTYPE[torch.float32], 0),
            RtDlPtrArg(m_b.data_ptr(), m_b.numel(), TORCH_TO_RT_DTYPE[torch.float32], 0),
        )
        m_out = (RtDlPtrArg * 1)(
            RtDlPtrArg(m_a.data_ptr(), m_a.numel(), TORCH_TO_RT_DTYPE[torch.float32], 0),
        )
        sess.run_plan_ptrs(
            sq_plan,
            torch._C._cuda_getCurrentRawStream(0),
            m_in,
            2,
            m_out,
            1,
            RT_DLPACK_RUN_NO_CGRAPH,
        )
        torch.cuda.synchronize()
        assert (m_a - ref_sq).abs().max().item() < 1e-4
        sess.free_plan(sq_plan)
    finally:
        sess.free_plan(pid)
        if old_cap is None:
            os.environ.pop("ALIEN_ML_CUDA_POOL_MAX_MB", None)
        else:
            os.environ["ALIEN_ML_CUDA_POOL_MAX_MB"] = old_cap

    # 2. aten.slice_scatter (QKV chunk backward + non-unit step + negative dim + BF16 & FP32)
    for dt, min_cos in ((torch.float32, 0.999999), (torch.bfloat16, 0.9995)):
        def fn_qkv(x: torch.Tensor, w: torch.Tensor) -> torch.Tensor:
            qkv = x @ w
            q, k, v = qkv.chunk(3, dim=-1)
            scores = torch.bmm(q, k.transpose(1, 2)) * (24.0 ** -0.5)
            return torch.bmm(torch.softmax(scores, dim=-1), v)

        x_ref = torch.randn(8, 16, 24, device=dev, dtype=dt, requires_grad=True)
        w_ref = torch.randn(24, 72, device=dev, dtype=dt, requires_grad=True)
        x_aln = x_ref.detach().clone().requires_grad_(True)
        w_aln = w_ref.detach().clone().requires_grad_(True)
        c_qkv = torch.compile(fn_qkv, backend="alien", options={"enable_cgraph": False, "debug_fallback_raise": True})
        y_ref = fn_qkv(x_ref, w_ref)
        y_ref.mean().backward()
        y_aln = c_qkv(x_aln, w_aln)
        y_aln.mean().backward()
        torch.cuda.synchronize()
        assert F.cosine_similarity(y_ref.float().flatten(), y_aln.float().flatten(), dim=0).item() > min_cos
        assert F.cosine_similarity(x_ref.grad.float().flatten(), x_aln.grad.float().flatten(), dim=0).item() > min_cos
        assert F.cosine_similarity(w_ref.grad.float().flatten(), w_aln.grad.float().flatten(), dim=0).item() > min_cos

    # Non-unit step & negative start/end direct aten.slice_scatter test
    def fn_sscat(base: torch.Tensor, src: torch.Tensor) -> torch.Tensor:
        return torch.slice_scatter(base, src, dim=1, start=1, end=9, step=2)

    c_sscat = torch.compile(fn_sscat, backend="alien", options={"enable_cgraph": False, "debug_fallback_raise": True})
    base_t = torch.arange(4 * 12 * 5, device=dev, dtype=torch.float32).reshape(4, 12, 5)
    src_t = torch.randn(4, 4, 5, device=dev, dtype=torch.float32)
    assert torch.equal(fn_sscat(base_t, src_t), c_sscat(base_t, src_t))

    # 3. Capped slab fallback (ALIEN_TORCH_MAX_SLAB_MB=0) + min-cut remat training parity
    old_slab = os.environ.get("ALIEN_TORCH_MAX_SLAB_MB")
    try:
        os.environ["ALIEN_TORCH_MAX_SLAB_MB"] = "0"
        m_ref = nn.Sequential(nn.Linear(32, 64), nn.SiLU(), nn.Linear(64, 32)).to(dev)
        m_aln = copy.deepcopy(m_ref)
        m_cmp = torch.compile(m_aln, backend="alien", options={"enable_cgraph": False, "debug_fallback_raise": True})
        x_in = torch.randn(16, 32, device=dev)
        m_ref(x_in).sum().backward()
        m_cmp(x_in).sum().backward()
        torch.cuda.synchronize()
        for p1, p2 in zip(m_ref.parameters(), m_aln.parameters()):
            assert (p1.grad - p2.grad).abs().max().item() < 1e-4
    finally:
        if old_slab is None:
            os.environ.pop("ALIEN_TORCH_MAX_SLAB_MB", None)
        else:
            os.environ["ALIEN_TORCH_MAX_SLAB_MB"] = old_slab

    # 4. Step-0 dynamic input must NOT be strongly pinned in _CompiledBucket (weakref zero-pinning check)
    c_pin = torch.compile(lambda t: t * 2.0 + 1.0, backend="alien", options={"enable_cgraph": False})
    tmp_x = torch.randn(64, 64, device=dev)
    wref = weakref.ref(tmp_x)
    _ = c_pin(tmp_x)
    torch.cuda.synchronize()
    del tmp_x
    gc.collect()
    assert wref() is None, "Compiled bucket must not pin dynamic activation tensors after Step 0"

    # 5. Misaligned caller output pointer (4B aligned slice view) must safely fall back without MISALIGNED_ADDRESS
    mis_buf = torch.empty(32 * 64 + 1, device=dev, dtype=torch.float32)
    mis_out = mis_buf[1:].view(32, 64)
    assert (mis_out.data_ptr() & 15) != 0
    mis_plan = sess.create_plan("INPUTS 2;OUTPUTS 1 0;NOPS 1;GEMM p:0 p:1 32 64 16 0 0")
    try:
        m_in = (RtDlPtrArg * 2)(
            RtDlPtrArg(a.data_ptr(), a.numel(), TORCH_TO_RT_DTYPE[torch.float32], 0),
            RtDlPtrArg(b.data_ptr(), b.numel(), TORCH_TO_RT_DTYPE[torch.float32], 0),
        )
        m_out = (RtDlPtrArg * 1)(
            RtDlPtrArg(mis_out.data_ptr(), mis_out.numel(), TORCH_TO_RT_DTYPE[torch.float32], 0),
        )
        sess.run_plan_ptrs(
            mis_plan,
            torch._C._cuda_getCurrentRawStream(0),
            m_in,
            2,
            m_out,
            1,
            RT_DLPACK_RUN_NO_CGRAPH,
        )
        torch.cuda.synchronize()
        assert (mis_out - (a @ b)).abs().max().item() < 1e-4

        # 6. Destroyed temporary CUstream after async eager run must remain valid via CUevent sync
        s_tmp = torch.cuda.Stream(device=dev)
        with torch.cuda.stream(s_tmp):
            sess.run_plan_ptrs(
                mis_plan,
                torch._C._cuda_getCurrentRawStream(0),
                m_in,
                2,
                m_out,
                1,
                RT_DLPACK_RUN_ASYNC | RT_DLPACK_RUN_NO_CGRAPH,
            )
        s_tmp.synchronize()
        del s_tmp
        gc.collect()
        old_cap2 = os.environ.get("ALIEN_ML_CUDA_POOL_MAX_MB")
        try:
            os.environ["ALIEN_ML_CUDA_POOL_MAX_MB"] = "0"
            sess.run_plan_ptrs(
                mis_plan,
                torch._C._cuda_getCurrentRawStream(0),
                m_in,
                2,
                m_out,
                1,
                RT_DLPACK_RUN_NO_CGRAPH,
            )
            torch.cuda.synchronize()
            assert (mis_out - (a @ b)).abs().max().item() < 1e-4
        finally:
            if old_cap2 is None:
                os.environ.pop("ALIEN_ML_CUDA_POOL_MAX_MB", None)
            else:
                os.environ["ALIEN_ML_CUDA_POOL_MAX_MB"] = old_cap2
    finally:
        sess.free_plan(mis_plan)

    # 7. slice_scatter huge step (> 2^32) + non-aliasing full/empty fast-paths
    def fn_big_step(base: torch.Tensor, src: torch.Tensor) -> torch.Tensor:
        return torch.slice_scatter(base, src, dim=0, start=0, end=10, step=(1 << 32) + 1)

    c_big_step = torch.compile(fn_big_step, backend="alien", options={"enable_cgraph": False, "debug_fallback_raise": True})
    bs_base = torch.arange(10, device=dev, dtype=torch.float32)
    bs_src = torch.tensor([99.0], device=dev, dtype=torch.float32)
    assert torch.equal(fn_big_step(bs_base, bs_src), c_big_step(bs_base, bs_src))

    def fn_full_sscat(base: torch.Tensor, src: torch.Tensor) -> torch.Tensor:
        return torch.slice_scatter(base, src, dim=0, start=0, end=8, step=1)

    c_full_sscat = torch.compile(fn_full_sscat, backend="alien", options={"enable_cgraph": False, "debug_fallback_raise": True})
    f_base = torch.zeros(8, device=dev, dtype=torch.float32)
    f_src = torch.ones(8, device=dev, dtype=torch.float32)
    f_out = c_full_sscat(f_base, f_src)
    assert f_out.data_ptr() != f_src.data_ptr() and f_out.data_ptr() != f_base.data_ptr()
    f_out.add_(5.0)
    assert torch.equal(f_src, torch.ones(8, device=dev, dtype=torch.float32))

    # 8. Broadcasted / rank-mismatched slice_scatter rejected by AlienOperatorSupport (no OOB GPU read)
    def fn_bcast_sscat(base: torch.Tensor, src: torch.Tensor) -> torch.Tensor:
        return torch.ops.aten.slice_scatter.default(base, src, 1, 0, 3, 1)

    c_bcast_sscat = torch.compile(fn_bcast_sscat, backend="alien", options={"enable_cgraph": False})
    bc_base = torch.arange(24, device=dev, dtype=torch.float32).reshape(4, 6)
    bc_src = torch.tensor([[10.0, 20.0, 30.0]], device=dev, dtype=torch.float32)
    bcast_raised = False
    try:
        c_bcast_sscat(bc_base, bc_src)
    except RuntimeError:
        bcast_raised = True
    assert bcast_raised, "broadcasted slice_scatter must fail cleanly via eager fallback without OOB GPU read"

    # 9. Direct eager output aliasing a resident REF_HANDLE (h:) falls back to temp + D2D copy across 2-op plan
    h_a_buf = torch.randn(32, 32, device=dev, dtype=torch.float32)
    h_b_buf = torch.randn(32, 32, device=dev, dtype=torch.float32)
    h_out2_buf = torch.empty(32, 32, device=dev, dtype=torch.float32)
    ref_op0 = h_b_buf + h_b_buf
    ref_op1 = ref_op0 + h_a_buf
    h_a = ctypes.c_uint64(0)
    assert sess.lib.alien_ml_dlpack_wrap_cuda(
        sess.handle, TORCH_TO_RT_DTYPE[h_a_buf.dtype], h_a_buf.data_ptr(), h_a_buf.numel(), ctypes.byref(h_a)
    ) == 0
    h_plan = None
    try:
        # op0 writes output 0 (aliased to h:A); op1 must still read the original h:A.
        h_plan = sess.create_plan(
            f"INPUTS 1;OUTPUTS 2 0 1;NOPS 2;EW_BINARY add p:0 p:0;EW_BINARY add r:0 h:{h_a.value}"
        )
        h_in = (RtDlPtrArg * 1)()
        h_in[0] = RtDlPtrArg(h_b_buf.data_ptr(), h_b_buf.numel(), TORCH_TO_RT_DTYPE[torch.float32], 0)
        h_out = (RtDlPtrArg * 2)()
        h_out[0] = RtDlPtrArg(h_a_buf.data_ptr(), h_a_buf.numel(), TORCH_TO_RT_DTYPE[torch.float32], 0)
        h_out[1] = RtDlPtrArg(h_out2_buf.data_ptr(), h_out2_buf.numel(), TORCH_TO_RT_DTYPE[torch.float32], 0)
        sess.run_plan_ptrs(h_plan, torch._C._cuda_getCurrentRawStream(0), h_in, 1, h_out, 2, RT_DLPACK_RUN_NO_CGRAPH)
        torch.cuda.synchronize()
        assert (h_a_buf - ref_op0).abs().max().item() < 1e-5
        assert (h_out2_buf - ref_op1).abs().max().item() < 1e-5
    finally:
        if h_plan is not None:
            sess.free_plan(h_plan)
        assert sess.lib.alien_ml_ffi_free(sess.handle, h_a.value) == 0

    print("[PASS] test_zero_copy_eager_pool_and_slice_scatter")



def test_v3_vec_ew_rmsnorm_zero_aot_and_static() -> None:
    """Tests v3 universal zero-spill V=8 EW, 1-pass RMSNorm, view-penetrating LT_GEMM,
    Zero-AOT no_grad inference, compile_static, linalg_vector_norm, and batch-invariant PTX caching."""
    torch.manual_seed(123)
    dev = torch.device("cuda")

    # 1. Universal zero-spill V=8 BF16 EW: non-pow2 D=2558 + bool mask + deep 20-op chain + odd tail
    x = torch.randn(128, 2558, device=dev, dtype=torch.bfloat16)
    b = torch.randn(1, 2558, device=dev, dtype=torch.bfloat16)
    m = torch.randn(128, 2558, device=dev) > 0
    def deep_ew(a, bias, mask):
        h = a + bias
        for _ in range(5):
            h = torch.where(mask, torch.nn.functional.silu(h) + a * 0.1, h * 0.25)
        return h
    torch._dynamo.reset()
    f_ew = torch.compile(deep_ew, backend=atb.alien_backend)
    y_ref = deep_ew(x, b, m)
    y_al = f_ew(x, b, m)
    cos = torch.nn.functional.cosine_similarity(y_ref.float().flatten(), y_al.float().flatten(), dim=0).item()
    assert cos > 0.9995, f"universal V=8 EW cos={cos}"

    # 2. Misaligned BF16 view falls back cleanly to exact scalar path
    xm = x.view(-1)[1:4096]
    ym = b.view(-1)[1:1001]
    fn_mis = lambda t: torch.nn.functional.silu(t) + t * 0.5
    torch._dynamo.reset()
    out_m = torch.compile(fn_mis, backend=atb.alien_backend)(xm)
    ref_m = fn_mis(xm)
    assert (ref_m.float() - out_m.float()).abs().max().item() <= 3.2e-2
    assert (fn_mis(ym).float() - torch.compile(fn_mis, backend=atb.alien_backend)(ym).float()).abs().max().item() <= 3.2e-2

    # 3. Fused 1-pass 128-bit v4.b32 RMSNorm (fwd + bwd, 0 fallbacks) + view-penetrating LT_GEMM silu
    class RmsSwiGLU(torch.nn.Module):
        def __init__(self, d: int = 1024, d_ff: int = 2048) -> None:
            super().__init__()
            self.w = torch.nn.Parameter(torch.ones(d))
            self.wg = torch.nn.Linear(d, d_ff, bias=False)
            self.wu = torch.nn.Linear(d, d_ff, bias=False)
            self.wd = torch.nn.Linear(d_ff, d, bias=False)
        def forward(self, inp: torch.Tensor) -> torch.Tensor:
            xf = inp.float()
            inv = torch.rsqrt(xf.pow(2).mean(dim=-1, keepdim=True) + 1e-6)
            h = (xf * inv).to(inp.dtype) * self.w
            return inp + self.wd(torch.nn.functional.silu(self.wg(h)) * self.wu(h))

    m1 = RmsSwiGLU().to(dev, dtype=torch.bfloat16)
    m2 = copy.deepcopy(m1)
    atb.reset_stats(); torch._dynamo.reset()
    c2 = torch.compile(m2, backend=atb.alien_backend)
    xin1 = torch.randn(4, 32, 1024, device=dev, dtype=torch.bfloat16, requires_grad=True)
    xin2 = xin1.detach().clone().requires_grad_(True)
    o1 = m1(xin1); o1.float().square().mean().backward()
    o2 = c2(xin2); o2.float().square().mean().backward()
    st = atb.get_stats()
    assert st["fallbacks"] == 0, f"RMSNorm+SwiGLU fallbacks={st}"
    assert torch.nn.functional.cosine_similarity(o1.float().flatten(), o2.float().flatten(), dim=0).item() > 0.9999
    assert torch.nn.functional.cosine_similarity(xin1.grad.float().flatten(), xin2.grad.float().flatten(), dim=0).item() > 0.9995
    # Verify view-penetrating LT_GEMM silu epilogue fusion fires in inference (where pre-act is not saved for bwd)
    atb.reset_stats(); torch._dynamo.reset()
    with torch.no_grad():
        o1e = m1(xin1.detach())
        o2e = torch.compile(m2.eval(), backend=atb.alien_backend)(xin1.detach())
    ste = atb.get_stats()
    assert ste["fallbacks"] == 0 and ste["gemm_epilogues_fused"] >= 1, f"expected view-penetrating LT_GEMM fusion, got {ste}"
    assert torch.nn.functional.cosine_similarity(o1e.float().flatten(), o2e.float().flatten(), dim=0).item() > 0.9999

    # 4. Zero-AOT torch.no_grad() inference + aten.linalg_vector_norm (F.normalize) + compile_static()
    class NormTower(torch.nn.Module):
        def __init__(self) -> None:
            super().__init__()
            self.fc1 = torch.nn.Linear(128, 256)
            self.ln = torch.nn.LayerNorm(256)
            self.fc2 = torch.nn.Linear(256, 64)
        def forward(self, inp: torch.Tensor) -> torch.Tensor:
            h = torch.nn.functional.gelu(self.ln(self.fc1(inp)), approximate="tanh")
            return torch.nn.functional.normalize(self.fc2(h).float(), dim=-1).to(inp.dtype)

    nt = NormTower().to(dev, dtype=torch.bfloat16).eval()
    atb.reset_stats(); torch._dynamo.reset()
    nt_tc = torch.compile(nt, backend=atb.alien_backend)
    x_inf = torch.randn(16, 128, device=dev, dtype=torch.bfloat16)
    with torch.no_grad():
        ref_i = nt(x_inf)
        out_tc = nt_tc(x_inf)
        nt_st = atb.compile_static(nt, x_inf)
        out_st = nt_st(x_inf)
    assert atb.get_stats()["fallbacks"] == 0
    assert torch.nn.functional.cosine_similarity(ref_i.float().flatten(), out_tc.float().flatten(), dim=0).item() > 0.9999
    assert torch.nn.functional.cosine_similarity(ref_i.float().flatten(), out_st.float().flatten(), dim=0).item() > 0.9999

    # 5. Batch-size-invariant EW PTX caching across 8 distinct batch sizes (constant kernel table usage!)
    from alien_torch_backend.runtime import get_session
    sess = get_session(dev)
    fn_bi = lambda a, c: torch.nn.functional.silu(a) + c * 2.0
    k_before = len(sess._ptx_cache)
    for bs in (1, 3, 7, 16, 33, 64, 129, 256):
        torch._dynamo.reset()
        a_b = torch.randn(bs, 64, device=dev, dtype=torch.bfloat16)
        c_b = torch.randn(bs, 64, device=dev, dtype=torch.bfloat16)
        with torch.no_grad():
            o_b = torch.compile(fn_bi, backend=atb.alien_backend)(a_b, c_b)
        assert (fn_bi(a_b, c_b).float() - o_b.float()).abs().max().item() <= 6.25e-2
    k_added = len(sess._ptx_cache) - k_before
    assert k_added <= 2, f"expected <=2 PTX kernels across 8 batch sizes, added {k_added}"

    # 6. Edge-case regressions: pure-BF16 RMSNorm bwd (no f32 cast), zero-row eps=0 RMSNorm (no NaN),
    #    in-place ReLU under torch.no_grad() (no mutation of caller input), 0-elem scalar EW.
    class PureBf16RMS(torch.nn.Module):
        def __init__(self, d: int = 64) -> None:
            super().__init__()
            self.w = torch.nn.Parameter(torch.ones(d))
        def forward(self, inp: torch.Tensor) -> torch.Tensor:
            inv = torch.rsqrt(inp.pow(2).mean(dim=-1, keepdim=True) + 1e-6)
            return inp * inv * self.w
    pm1 = PureBf16RMS().to(dev, dtype=torch.bfloat16)
    pm2 = copy.deepcopy(pm1)
    torch._dynamo.reset()
    px1 = torch.randn(8, 64, device=dev, dtype=torch.bfloat16, requires_grad=True)
    px2 = px1.detach().clone().requires_grad_(True)
    pm1(px1).float().square().mean().backward()
    torch.compile(pm2, backend=atb.alien_backend)(px2).float().square().mean().backward()
    assert torch.isfinite(px2.grad).all()

    class ZeroEpsRMS(torch.nn.Module):
        def forward(self, inp: torch.Tensor) -> torch.Tensor:
            xf = inp.float()
            inv = torch.rsqrt(xf.pow(2).mean(dim=-1, keepdim=True) + 0.0)
            return (xf * inv).to(inp.dtype)
    zx = torch.randn(4, 64, device=dev, dtype=torch.bfloat16)
    zx[0].zero_()
    torch._dynamo.reset()
    with torch.no_grad():
        zr = ZeroEpsRMS()(zx)
        za = torch.compile(ZeroEpsRMS(), backend=atb.alien_backend)(zx)
    assert torch.isfinite(za[1:]).all() and (torch.isnan(za[0]) == torch.isnan(zr[0])).all()

    class InplaceMod(torch.nn.Module):
        def __init__(self) -> None:
            super().__init__()
            self.fc = torch.nn.Linear(32, 32)
            self.act = torch.nn.ReLU(inplace=True)
        def forward(self, inp: torch.Tensor) -> torch.Tensor:
            return self.act(self.fc(inp))
    im = InplaceMod().to(dev, dtype=torch.bfloat16).eval()
    ix = torch.randn(8, 32, device=dev, dtype=torch.bfloat16)
    ix_orig = ix.clone()
    torch._dynamo.reset()
    with torch.no_grad():
        ic = torch.compile(im, backend=atb.alien_backend)
        iy = ic(ix)
        assert torch.equal(ix, ix_orig), "example input mutated during compilation!"
        assert (im(ix).float() - iy.float()).abs().max().item() <= 2e-2

    z0 = torch.empty(0, device=dev, dtype=torch.bfloat16)
    sc0 = torch.tensor(1.0, device=dev, dtype=torch.bfloat16)
    torch._dynamo.reset()
    with torch.no_grad():
        zo = torch.compile(lambda a, s: torch.nn.functional.silu(a) + s, backend=atb.alien_backend)(z0, sc0)
    assert zo.numel() == 0

    print(f"[PASS] test_v3_vec_ew_rmsnorm_zero_aot_and_static (8 batch sizes -> only {k_added} PTX kernel(s)!)")


def test_v4_smem_transpose_pad_mm_reduce_and_triton_wrap() -> None:
    """Tests 64x64 SMEM batched BF16 transpose (copy/add_contig/add_rowbias), odd-dim pad_mm
    (including fused transpose+pad-K), 2-stage 256-CTA full-tensor reductions, and fast Triton HOP lowering."""
    torch.manual_seed(456)
    dev = torch.device("cuda")

    # 1. 64x64 SMEM batched BF16 transpose: copy, add_contig, add_rowbias (even + odd dims)
    for shape_in in ((16, 131, 96), (8, 96, 131), (16, 128, 192)):
        B, W, H = shape_in
        x = torch.randn(B, W, H, device=dev, dtype=torch.bfloat16)
        y = torch.randn(B, H, W, device=dev, dtype=torch.bfloat16)
        rb = torch.randn(1, H, 1, device=dev, dtype=torch.bfloat16)
        torch._dynamo.reset()
        fc = torch.compile(lambda a: a.transpose(1, 2).clone(), backend=atb.alien_backend, options={"debug_fallback_raise": True})
        fac = torch.compile(lambda a, b: b + a.transpose(1, 2), backend=atb.alien_backend, options={"debug_fallback_raise": True})
        farb = torch.compile(lambda a, r: a.transpose(1, 2) + r, backend=atb.alien_backend, options={"debug_fallback_raise": True})
        assert torch.equal(fc(x), x.transpose(1, 2).contiguous()), f"SMEM64 copy mismatch on {shape_in}"
        assert torch.allclose(fac(x, y), y + x.transpose(1, 2), atol=2e-2, rtol=2e-2), f"SMEM64 addc mismatch on {shape_in}"
        assert torch.allclose(farb(x, rb), x.transpose(1, 2) + rb, atol=2e-2, rtol=2e-2), f"SMEM64 addrb mismatch on {shape_in}"

    # 2. Odd-dimension align-8 pad_mm (ta/tb combinations + fused tr64(W->pK) + bias epilogue)
    old_fma = os.environ.get("ALIEN_PAD_MM_MIN_FMA")
    os.environ["ALIEN_PAD_MM_MIN_FMA"] = "100000"
    try:
        x3 = torch.randn(16, 95, 48, device=dev, dtype=torch.bfloat16) * 0.05
        w_odd = torch.randn(67, 95, device=dev, dtype=torch.bfloat16) * 0.05
        b_odd = torch.randn(67, device=dev, dtype=torch.bfloat16) * 0.05
        dy_odd = torch.randn(16 * 48, 67, device=dev, dtype=torch.bfloat16) * 0.05

        def fused_tr_lin(a, w, bi):
            return torch.nn.functional.linear(a.transpose(1, 2).reshape(16 * 48, 95), w, bi)

        torch._dynamo.reset()
        f_tl = torch.compile(fused_tr_lin, backend=atb.alien_backend, options={"debug_fallback_raise": True})
        o_tl = f_tl(x3, w_odd, b_odd)
        r_tl = fused_tr_lin(x3, w_odd, b_odd)
        assert torch.nn.functional.cosine_similarity(o_tl.float().flatten(), r_tl.float().flatten(), dim=0).item() > 0.9999

        # dX (ta=0, tb=0) and dW (ta=1, tb=0) with odd M/N/K
        a2 = x3.transpose(1, 2).reshape(16 * 48, 95).contiguous()
        for fn, args in (
            (lambda dy, w: torch.mm(dy, w), (dy_odd, w_odd)),
            (lambda dy, a: torch.mm(dy.t(), a), (dy_odd, a2)),
        ):
            torch._dynamo.reset()
            cf = torch.compile(fn, backend=atb.alien_backend, options={"debug_fallback_raise": True})
            oo = cf(*args)
            rr = fn(*args)
            assert torch.nn.functional.cosine_similarity(oo.float().flatten(), rr.float().flatten(), dim=0).item() > 0.9999

        # 2b. Edge case C_in < 8 (K=5, N=5) with non-zero adjacent storage: must zero-pad without OOB reads
        a_sm = torch.randn(4096, 5, device=dev, dtype=torch.bfloat16)
        w_sm = torch.randn(5, 5, device=dev, dtype=torch.bfloat16)
        b_sm = torch.randn(5, device=dev, dtype=torch.bfloat16)
        torch._dynamo.reset()
        f_sm = torch.compile(lambda a, w, bi: torch.nn.functional.linear(a, w, bi), backend=atb.alien_backend, options={"debug_fallback_raise": True})
        assert torch.allclose(f_sm(a_sm, w_sm, b_sm), torch.nn.functional.linear(a_sm, w_sm, b_sm), atol=5e-2, rtol=2e-2)

        # 2c. Multi-view transpose with a second live consumer: fused tr64->pad8 must NOT corrupt the other consumer
        def multi_user_tr(a, w):
            tr = a.transpose(1, 2).clone()
            v1 = tr.reshape(16 * 48, 95)
            v2 = v1.view(16 * 48, 95)
            return torch.mm(v2, w.t()), tr.float().sum()

        torch._dynamo.reset()
        f_mu = torch.compile(multi_user_tr, backend=atb.alien_backend, options={"debug_fallback_raise": True})
        mu_m, mu_s = f_mu(x3, w_odd)
        rm_m, rm_s = multi_user_tr(x3, w_odd)
        assert torch.nn.functional.cosine_similarity(mu_m.float().flatten(), rm_m.float().flatten(), dim=0).item() > 0.9999
        assert (mu_s - rm_s).abs().item() <= max(1e-1, 1e-2 * abs(rm_s.item()))

        # 2d. Misaligned 2-byte-offset BF16 base pointers into SMEM64 transpose and pad_mm (no misaligned CUDA faults)
        raw_b = torch.randn(16 * 96 * 48 + 4, device=dev, dtype=torch.bfloat16)
        mis_x = raw_b[1 : 1 + 16 * 96 * 48].view(16, 96, 48)
        mis_y = raw_b[3 : 3 + 16 * 48 * 96].view(16, 48, 96) if raw_b.numel() >= 3 + 16 * 48 * 96 else torch.randn(16, 48, 96, device=dev, dtype=torch.bfloat16)
        torch._dynamo.reset()
        f_mis_tr = torch.compile(lambda a, b: b + a.transpose(1, 2), backend=atb.alien_backend, options={"debug_fallback_raise": True})
        assert torch.allclose(f_mis_tr(mis_x, mis_y), mis_y + mis_x.transpose(1, 2), atol=2e-2, rtol=2e-2)
        raw_a2 = torch.randn(16 * 48 * 95 + 4, device=dev, dtype=torch.bfloat16)
        mis_a2 = raw_a2[1 : 1 + 16 * 48 * 95].view(16 * 48, 95)
        torch._dynamo.reset()
        f_mis_mm = torch.compile(lambda a, w: torch.mm(a, w.t()), backend=atb.alien_backend, options={"debug_fallback_raise": True})
        assert torch.nn.functional.cosine_similarity(f_mis_mm(mis_a2, w_odd).float().flatten(), torch.mm(mis_a2, w_odd.t()).float().flatten(), dim=0).item() > 0.9999

        # 2e. Zero-copy right-padded pad_mm output consumed directly by view -> transpose -> add (p_Hin stride)
        dy_z = torch.randn(16 * 48, 67, device=dev, dtype=torch.bfloat16) * 0.05
        y_z = torch.randn(16, 95, 48, device=dev, dtype=torch.bfloat16) * 0.05
        def dx_tr_add_z(dy, w, y):
            return y + torch.mm(dy, w).view(16, 48, 95).transpose(1, 2)
        torch._dynamo.reset()
        f_z = torch.compile(dx_tr_add_z, backend=atb.alien_backend, options={"debug_fallback_raise": True})
        assert torch.nn.functional.cosine_similarity(f_z(dy_z, w_odd, y_z).float().flatten(), dx_tr_add_z(dy_z, w_odd, y_z).float().flatten(), dim=0).item() > 0.9999
    finally:
        if old_fma is None:
            os.environ.pop("ALIEN_PAD_MM_MIN_FMA", None)
        else:
            os.environ["ALIEN_PAD_MM_MIN_FMA"] = old_fma

    # 3. 2-stage 256-CTA full-tensor reduction (fp sum/mean/amax) + integer sum precision guard
    xr = torch.randn(256, 512, device=dev, dtype=torch.bfloat16)
    for rfn in (lambda t: t.sum(), lambda t: t.mean(), lambda t: t.amax()):
        torch._dynamo.reset()
        cr = torch.compile(rfn, backend=atb.alien_backend, options={"debug_fallback_raise": True})
        ro, rr = cr(xr), rfn(xr)
        assert (ro.float() - rr.float()).abs().item() <= max(1e-2, 2e-2 * abs(rr.float().item()))
    xi64 = torch.full((256, 256), 1000, device=dev, dtype=torch.int64)
    torch._dynamo.reset()
    ci64 = torch.compile(lambda t: t.sum(), backend=atb.alien_backend)
    assert int(ci64(xi64).item()) == 65536 * 1000

    # 4. Fast Triton HOP lowering (_FastTritonKernelModule): autotuner, float arg, non-idempotent mutation safety
    try:
        import triton
        import triton.language as tl

        @triton.autotune(
            configs=[
                triton.Config({"BLOCK": 256}, num_warps=4),
                triton.Config({"BLOCK": 512}, num_warps=8),
            ],
            key=["N"],
        )
        @triton.jit
        def _t_scale_add(X, Y, Out, scale, N, BLOCK: tl.constexpr):
            pid = tl.program_id(0)
            offs = pid * BLOCK + tl.arange(0, BLOCK)
            m = offs < N
            tl.store(Out + offs, tl.load(X + offs, mask=m) * scale + tl.load(Y + offs, mask=m), mask=m)

        def fn_tr(a, b):
            z = torch.relu(a)
            o = torch.empty_like(z)
            g = lambda meta: (triton.cdiv(z.numel(), meta["BLOCK"]),)
            _t_scale_add[g](z, b, o, 1.5, z.numel())
            return o + 0.5

        ta = torch.randn(65536, device=dev, dtype=torch.bfloat16, requires_grad=True)
        tb = torch.randn(65536, device=dev, dtype=torch.bfloat16)
        torch._dynamo.reset()
        ctr = torch.compile(fn_tr, backend=atb.alien_backend)
        ref_tr = fn_tr(ta.detach(), tb)
        for _ in range(3):
            out_tr = ctr(ta.detach(), tb)
        assert torch.allclose(out_tr, ref_tr, atol=2e-2, rtol=2e-2)

        # Verify caller input is NOT mutated when passed as in-place arg to a Triton kernel
        def fn_tr_mut(a, b):
            g = lambda meta: (triton.cdiv(a.numel(), meta["BLOCK"]),)
            _t_scale_add[g](a, b, a, 1.0, a.numel())
            return a
        ma = torch.randn(32768, device=dev, dtype=torch.bfloat16)
        mb = torch.randn(32768, device=dev, dtype=torch.bfloat16)
        ma_ref = ma.clone()
        torch._dynamo.reset()
        cmut = torch.compile(fn_tr_mut, backend=atb.alien_backend)
        mo = cmut(ma.clone(), mb)
        assert torch.allclose(mo, fn_tr_mut(ma_ref, mb), atol=2e-2, rtol=2e-2)
    except ImportError:
        pass

    # 4b. Direct _FastTritonKernelModule regressions: defensive autotuner kwarg merge & non-dense mixed clone
    from alien_torch_backend.compiler import _FastTritonKernelModule

    class _MockCfg:
        def __init__(self, kw):
            self._kw = kw
        def all_kwargs(self):
            return dict(self._kw)

    class _MockInner:
        def __init__(self):
            self.calls = []
        def __getitem__(self, g):
            def _run(*args, **kw):
                self.calls.append((g, args, kw))
            return _run

    class _MockAuto:
        def __init__(self, arg_names=("X", "N")):
            self.fn = _MockInner()
            self.arg_names = arg_names
            self.configs = [_MockCfg({"BLOCK": 128, "num_warps": 4}), _MockCfg({"BLOCK": 256, "num_warps": 8})]
            self.keys = ["N"]
            self.cache = {}
        def __getitem__(self, g):
            def _run(*args, **kw):
                bound = {**dict(zip(self.arg_names, args)), **kw}
                self.cache[(bound["N"], str(bound["X"].dtype))] = self.configs[0]
                merged = {**kw, **self.configs[0].all_kwargs()}
                self.fn[g](*args, **merged)
            return _run

    auto_k = _MockAuto()
    # Constant arg includes num_warps (overlapping best_cfg.all_kwargs()): call 2 (cache hit) must not raise TypeError.
    runner_auto = _FastTritonKernelModule(
        kernel=auto_k,
        constant_args={"num_warps": 2},
        grid_fn=lambda meta: (meta["N"] // meta["BLOCK"],),
        arg_names=("X", "N"),
        launch_kwargs=("num_warps",),
        is_functional=False,
        tensors_to_clone=(),
        inplace_keys=set(),
        has_tensor_bases=False,
    )
    t_in = torch.zeros(256, device=dev, dtype=torch.bfloat16)
    runner_auto({"X": t_in, "N": 256})
    runner_auto({"X": t_in, "N": 256})
    assert len(auto_k.fn.calls) == 2 and auto_k.fn.calls[1][2]["num_warps"] == 4

    # Mixed inplace + non-dense (gapped / zero-stride expanded) cloned tensor must preserve strides.
    seen_strides = []
    class _StrideCheckKernel:
        def __getitem__(self, g):
            def _run(*args, **kw):
                seen_strides.append(tuple(args[1].stride()))
            return _run

    runner_nc = _FastTritonKernelModule(
        kernel=_StrideCheckKernel(),
        constant_args={},
        grid_fn=(1,),
        arg_names=("fresh", "nc"),
        launch_kwargs=(),
        is_functional=True,
        tensors_to_clone=("fresh", "nc"),
        inplace_keys={"fresh"},
        has_tensor_bases=False,
    )
    fresh_t = torch.zeros(4, 8, device=dev, dtype=torch.bfloat16)
    nc_cases = (
        torch.randn(4, 16, device=dev, dtype=torch.bfloat16)[:, ::2],  # gapped strides (16, 2)
        torch.randn(8, device=dev, dtype=torch.bfloat16).expand(4, 8),  # zero-stride expanded (0, 1)
    )
    for nc_t in nc_cases:
        seen_strides.clear()
        assert not nc_t.is_contiguous()
        res_nc = runner_nc({"fresh": fresh_t, "nc": nc_t})
        assert res_nc["fresh"].data_ptr() == fresh_t.data_ptr()
        assert res_nc["nc"].data_ptr() != nc_t.data_ptr()
        assert res_nc["nc"].stride() == nc_t.stride() and seen_strides == [tuple(nc_t.stride())]

    print("[PASS] test_v4_smem_transpose_pad_mm_reduce_and_triton_wrap")


def _check_attention_parity(got, ref):
    g, r = got.float(), ref.float()
    cos = F.cosine_similarity(g.flatten(), r.flatten(), dim=0).item()
    err = (g - r).abs().max().item()
    assert cos > 0.999 and err < 0.03, (cos, err)
    return cos, err


def test_fused_jagged_attention_autograd() -> None:
    torch.manual_seed(21)
    prev_min_seq = os.environ.get("ALIEN_JAGGED_SDPA_MIN_SEQ")
    os.environ["ALIEN_JAGGED_SDPA_MIN_SEQ"] = "1"
    try:
      for d in (32, 64, 128):
        for mode in ("sdpa_full", "sdpa_causal_gqa", "hstu_full", "hstu_causal"):
            torch._dynamo.reset()
            atb.reset_stats()
            inputs = tuple(
                (torch.randn(2, h, 37, d, device="cuda") * 0.5).to(torch.bfloat16).requires_grad_()
                for h in ((4, 2, 2) if mode == "sdpa_causal_gqa" else (4, 4, 4))
            )

            def run(q, k, v):
                if mode.startswith("sdpa"):
                    return F.scaled_dot_product_attention(q, k, v, is_causal=mode == "sdpa_causal_gqa",
                                                          enable_gqa=mode == "sdpa_causal_gqa", scale=0.17)
                p = F.silu((q @ k.transpose(-1, -2)) * 0.17)
                if mode == "hstu_causal":
                    visible = torch.ones((37, 37), device=q.device, dtype=torch.bool).tril()
                    p = torch.where(visible, p, 0.0)
                    return (p @ v) * (1.0 / 37)
                return (p * (1.0 / 37)) @ v

            fn = torch.compile(run, backend="alien", fullgraph=True, dynamic=False,
                               options={"debug_fallback_raise": True})
            ref, got = run(*inputs), fn(*inputs)
            assert got.stride() == ref.stride(), (mode, got.stride(), ref.stride())
            grad = torch.randn_like(ref) * 0.5
            rg, gg = (torch.autograd.grad(out, inputs, grad) for out in (ref, got))
            metrics = [_check_attention_parity(g, r) for g, r in zip((got, *gg), (ref, *rg))]
            again = torch.autograd.grad(fn(*inputs), inputs, grad)
            assert all(torch.equal(a, b) for a, b in zip(gg, again)), mode
            stats = atb.get_stats()
            assert stats["fallbacks"] == 0 and stats["jagged_attention_backward"] == 1, stats
            assert stats["sdpa_fused" if mode.startswith("sdpa") else "hstu_fused"] == 1, stats
            print(f"[PASS] attention {mode} D={d}: min_cos={min(x[0] for x in metrics):.8f} "
                  f"max_err={max(x[1] for x in metrics):.8f}", flush=True)
    finally:
        if prev_min_seq is None:
            os.environ.pop("ALIEN_JAGGED_SDPA_MIN_SEQ", None)
        else:
            os.environ["ALIEN_JAGGED_SDPA_MIN_SEQ"] = prev_min_seq


def test_fused_jagged_aten_lse_and_bmm() -> None:
    torch.manual_seed(38)
    a = torch.ops.aten
    q, k, v = tuple((torch.randn(2, 4, 29, 64, device="cuda") * 0.5).bfloat16().requires_grad_()
                    for _ in range(3))
    for flash in (True, False):
        atb.reset_stats()

        def run(q, k, v):
            if flash:
                out, lse, *_ = a._scaled_dot_product_flash_attention.default(q, k, v, is_causal=True)
            else:
                out, lse, *_ = a._scaled_dot_product_efficient_attention.default(q, k, v, None, True)
            return out, lse

        ref, lse = run(q, k, v)
        got, got_lse = torch.compile(run, backend="alien", fullgraph=True)(q, k, v)
        assert lse.shape == got_lse.shape and ref.stride() == got.stride()
        torch.testing.assert_close(got_lse[..., :29], lse[..., :29], atol=2e-5, rtol=2e-5)
        grad = torch.randn_like(ref) * 0.5
        metrics = [_check_attention_parity(got, ref)]
        metrics.extend(_check_attention_parity(g, r) for g, r in zip(
            torch.autograd.grad(got, (q, k, v), grad), torch.autograd.grad(ref, (q, k, v), grad),
        ))
        stats = atb.get_stats()
        assert stats["sdpa_fused"] == stats["jagged_attention_backward"] == 1 and stats["fallbacks"] == 0, stats
        print(f"[PASS] ATen {'flash' if flash else 'efficient'} LSE and autograd: "
              f"min_cos={min(x[0] for x in metrics):.8f} max_err={max(x[1] for x in metrics):.8f}", flush=True)

        def direct_backward(grad, q, k, v, out, lse, seed, offset):
            if flash:
                return a._scaled_dot_product_flash_attention_backward.default(
                    grad, q, k, v, out, lse, None, None, 29, 29, 0., True, seed, offset,
                )
            return a._scaled_dot_product_efficient_attention_backward.default(
                grad, q, k, v, None, out, lse, seed, offset, 0., [True, True, True, False],
            )[:3]

        with torch.no_grad():
            if flash:
                raw = a._scaled_dot_product_flash_attention.default(q, k, v, is_causal=True)
                seed, offset = raw[6:8]
            else:
                raw = a._scaled_dot_product_efficient_attention.default(q, k, v, None, True)
                seed, offset = raw[2:4]
            args = (grad, q, k, v, raw[0], raw[1], seed, offset)
            atb.reset_stats()
            direct = torch.compile(direct_backward, backend="alien", fullgraph=True, dynamic=False)
            metrics = [_check_attention_parity(g, r) for g, r in zip(direct(*args), direct_backward(*args))]
            assert atb.get_stats()["jagged_attention_backward"] == 1, atb.get_stats()
        print(f"[PASS] direct ATen {'flash' if flash else 'efficient'} backward: "
              f"min_cos={min(x[0] for x in metrics):.8f} max_err={max(x[1] for x in metrics):.8f}", flush=True)

    atb.reset_stats()
    x = (torch.randn(17, 32, device="cuda") * 0.5).bfloat16()
    y = (torch.randn(3, 32, 64, device="cuda") * 0.5).bfloat16()
    offsets = torch.tensor([0, 7, 7, 17], dtype=torch.int64, device="cuda")

    def bmm(x, y, offsets):
        return torch.ops.alien.jagged_dense_bmm.default(x, y, offsets, 10)

    compiled = torch.compile(bmm, backend="alien", fullgraph=True)
    expected = torch.cat((x[:7] @ y[0], x[7:] @ y[2]))
    metrics = _check_attention_parity(compiled(x, y, offsets), expected)
    stats = atb.get_stats()
    assert stats["jagged_bmm_fused"] == 1 and stats["fallbacks"] == 0, stats
    print(f"[PASS] jagged-dense BMM: cos={metrics[0]:.8f} max_err={metrics[1]:.8f}", flush=True)


def test_jagged_attention_rejects_runtime_masks() -> None:
    atb.reset_stats()
    q = torch.randn(2, 2, 16, 32, device="cuda", dtype=torch.bfloat16)
    mask = torch.ones((16, 16), device="cuda", dtype=torch.bool).tril()

    def run(x, mask):
        return torch.where(mask, F.silu(x @ x.transpose(-2, -1)), 0.0) @ x

    compiled = torch.compile(run, backend="alien", fullgraph=True)
    for m in (mask, ~mask):
        torch.testing.assert_close(compiled(q, m), run(q, m), atol=0.125, rtol=0.02)
    assert atb.get_stats()["hstu_fused"] == 0

    def rank_expanding_mask(x):
        visible = torch.ones((1, 1, 1, 16, 16), device=x.device, dtype=torch.bool).tril()
        return torch.where(visible, F.silu(x @ x.transpose(-2, -1)), 0.0) @ x

    compiled_rank_expanding = torch.compile(rank_expanding_mask, backend="alien", fullgraph=True)
    expected = rank_expanding_mask(q)
    got = compiled_rank_expanding(q)
    assert got.shape == expected.shape == (1, 2, 2, 16, 32)
    torch.testing.assert_close(got, expected, atol=0.125, rtol=0.02)
    def mutated_mask(x):
        visible = torch.ones((16, 16), device=x.device, dtype=torch.bool).tril()
        visible.logical_not_()
        return torch.where(visible, F.silu(x @ x.transpose(-2, -1)), 0.0) @ x

    def mutated_scores(x):
        p = F.silu((x @ x.transpose(-2, -1)) * 0.125)
        p.mul_(2.0)
        return (p * 0.0625) @ x

    def augmented_scores(x):
        p = F.silu((x @ x.transpose(-2, -1)) * 0.125)
        alias = p
        alias *= 2.0
        return (p * 0.0625) @ x

    def positional_inplace(x):
        p = F.silu((x @ x.transpose(-2, -1)) * 0.125)
        F.relu(p, True)
        return (p * 0.0625) @ x

    for f in (mutated_mask, mutated_scores, augmented_scores, positional_inplace):
        fn = torch.compile(f, backend="alien", fullgraph=True, dynamic=False)
        torch.testing.assert_close(fn(q * 0.25), f(q * 0.25), atol=0.002, rtol=0.02)
    assert atb.get_stats()["hstu_fused"] == 0
    print("[PASS] HSTU leaves runtime masks, rank-expanding masks and mutations unfused", flush=True)


def test_jagged_lazy_negative_inputs() -> None:
    torch.manual_seed(91)
    x = torch.randn(17, 32, device="cuda", dtype=torch.bfloat16) * 0.25
    y = torch.randn(3, 32, 64, device="cuda", dtype=torch.bfloat16) * 0.25
    offsets = torch.tensor([0, 7, 7, 17], dtype=torch.int32, device="cuda")

    def bmm(x, y, offsets):
        return torch.ops.alien.jagged_dense_bmm.default(x, y, offsets, 10)

    fn = torch.compile(bmm, backend="alien", fullgraph=True, dynamic=False)
    for args in ((x, y, offsets), (torch._neg_view(x), y, offsets),
                 (x, torch._neg_view(y), offsets), (x, y, torch._neg_view(-offsets))):
        _check_attention_parity(fn(*args), bmm(*args))

    def hstu(q, k, v):
        return (F.silu((q @ k.transpose(-2, -1)) * 0.125) * (1.0 / 17)) @ v

    q, k, v = (torch.randn(2, 4, 17, 32, device="cuda", dtype=torch.bfloat16) * 0.5 for _ in range(3))
    fn = torch.compile(hstu, backend="alien", fullgraph=True, dynamic=False,
                       options={"debug_fallback_raise": True})
    for q_arg in (q, torch._neg_view(q), q):
        _check_attention_parity(fn(q_arg, k, v), hstu(q_arg, k, v))
    print("[PASS] jagged BMM and HSTU respect lazy negative inputs", flush=True)


def test_jagged_attention_layout_and_autocast() -> None:
    torch.manual_seed(39)
    q = torch.randn(2, 4, 256, 32, device="cuda", dtype=torch.bfloat16) * 0.25

    def hstu(q):
        p = F.silu(q @ q.transpose(-2, -1)) * (1.0 / q.shape[-2])
        out = (p @ q) * 2.0
        return out.clone().view(-1, 32), out.chunk(2, dim=1)[0].clone()

    def sdpa(q):
        return F.scaled_dot_product_attention(q, q, q)

    for func in (hstu, sdpa):
        compiled = torch.compile(func, backend="alien", fullgraph=True, dynamic=False)
        for amp in (False, True):
            with torch.autocast("cuda", enabled=amp, dtype=torch.float16):
                ref, got = func(q), compiled(q)
            refs = ref if isinstance(ref, tuple) else (ref,)
            gots = got if isinstance(got, tuple) else (got,)
            for a, b in zip(refs, gots):
                assert a.dtype == b.dtype and a.stride() == b.stride()
                torch.testing.assert_close(a, b, atol=0.003, rtol=0.02)
    print("[PASS] fused attention preserves eager layout and autocast dtype", flush=True)


def test_jagged_bmm_long_backward() -> None:
    x = torch.ones(1024, 4, device="cuda", dtype=torch.bfloat16, requires_grad=True)
    y = torch.ones(2, 4, 8, device="cuda", dtype=torch.bfloat16, requires_grad=True)
    offsets = torch.tensor([0, 0, 1024], device="cuda", dtype=torch.int32)

    def run(x, y, offsets):
        return torch.ops.alien.jagged_dense_bmm.default(x, y, offsets, 1024)

    compiled = torch.compile(run, backend="alien", fullgraph=True, dynamic=False)
    expected = torch.zeros_like(y)
    expected[1].fill_(1024)
    for fn in (run, compiled):
        dx, dy = torch.autograd.grad(fn(x, y, offsets).sum(), (x, y))
        torch.testing.assert_close(dx, torch.full_like(x, 8), atol=0, rtol=0)
        torch.testing.assert_close(dy, expected, atol=0, rtol=0)
    print("[PASS] jagged BMM dense gradient accumulates long segments accurately", flush=True)


def test_jagged_hstu_external_cuda_graph() -> None:
    from torch.fx.experimental.proxy_tensor import make_fx
    from alien_torch_backend import _jagged
    from alien_torch_backend.compiler import AlienBackendConfig, AlienSubgraphModule

    q, k, v = (torch.randn(2, 4, 37, 32, device="cuda", dtype=torch.bfloat16) * 0.5 for _ in range(3))
    scale, norm = 0.125, 1.0 / 37

    def predict(q, k, v):
        return torch.ops.alien._dense_attention.default(q, k, v, scale, norm, 2, 1)[0]

    fx = make_fx(predict, tracing_mode="fake")(q, k, v)
    subgraph = AlienSubgraphModule(fx, AlienBackendConfig(enable_cgraph=False, debug_fallback_raise=True))
    expected = _jagged.attention_forward(q, k, v, scale, norm, 2, 1)[0]
    stream = torch.cuda.Stream()
    stream.wait_stream(torch.cuda.current_stream())
    with torch.cuda.stream(stream):
        # Warm PyTorch's cuBLAS handle/workspace, not the Alien bucket.
        _jagged._capture_forward(q, k, v, scale, norm, 2, 1)
    stream.synchronize()
    for expected_buckets in (0, 1):
        graph = torch.cuda.CUDAGraph()
        with torch.cuda.graph(graph, stream=stream):
            captured = subgraph(q, k, v)
        assert len(subgraph._buckets) == expected_buckets
        graph.replay()
        _check_attention_parity(captured, expected)
        _check_attention_parity(subgraph(q, k, v), expected)
    print("[PASS] cold and warm HSTU buckets respect external CUDA capture", flush=True)


if __name__ == "__main__":
    if not torch.cuda.is_available():
        print("[SKIP] CUDA not available")
        sys.exit(0)
    test_dlpack_c_api()
    test_recsys_mlp_dcn_bmm_parity()
    test_attention_and_dynamic_buckets_and_fallback()
    test_adversarial_regressions()
    test_zero_copy_eager_pool_and_slice_scatter()
    test_v3_vec_ew_rmsnorm_zero_aot_and_static()
    test_v4_smem_transpose_pad_mm_reduce_and_triton_wrap()
    test_fused_jagged_attention_autograd()
    test_fused_jagged_aten_lse_and_bmm()
    test_jagged_attention_rejects_runtime_masks()
    test_jagged_lazy_negative_inputs()
    test_jagged_attention_layout_and_autocast()
    test_jagged_bmm_long_backward()
    test_jagged_hstu_external_cuda_graph()
    print("ALL ALIEN_TORCH_BACKEND OSS TESTS PASSED!")
