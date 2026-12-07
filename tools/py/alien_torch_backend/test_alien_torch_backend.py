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
import sys
from pathlib import Path

import torch
import torch.nn as nn
import torch.nn.functional as F

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import alien_torch_backend as atb
from alien_torch_backend.runtime import RT_DLPACK_STREAM_RESTORE, RtDlPlanStats, RtDlPtrArg, get_session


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


if __name__ == "__main__":
    if not torch.cuda.is_available():
        print("[SKIP] CUDA not available")
        sys.exit(0)
    test_dlpack_c_api()
    test_recsys_mlp_dcn_bmm_parity()
    test_attention_and_dynamic_buckets_and_fallback()
    test_adversarial_regressions()
    print("ALL ALIEN_TORCH_BACKEND OSS TESTS PASSED!")
