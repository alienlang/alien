"""Dense adapters for the token-major jagged PTX attention and BMM kernels."""

from __future__ import annotations

import ctypes
import functools
import struct

import torch

from . import ptx_jagged_attn as ptx
from .runtime import (
    RT_DLPACK_RUN_ASYNC,
    RT_DLPACK_RUN_NO_CGRAPH,
    TORCH_TO_RT_DTYPE,
    RtDlPtrArg,
    get_session,
)


def _floats(*xs):
    return tuple("s:f32:0x" + struct.pack(">f", x).hex() for x in xs)


def _ints(*xs):
    return tuple(f"s:i64:{x}" for x in xs)


class _Plan:
    def __init__(self, device, input_dtypes):
        # Lazy import so compiler can register the custom ops at import time.
        from .compiler import PlanBuilder, PlanTensor

        self.plan_id = None
        self.session = get_session(device)
        self.builder = PlanBuilder(self.session, len(input_dtypes))
        self.inputs = [PlanTensor(f"p:{i}", (), (), 0, dt) for i, dt in enumerate(input_dtypes)]

    def finish(self, outputs):
        self.plan_id = self.session.create_plan(
            self.builder.build_plan_inline([int(t.ref[2:]) for t in outputs])
        )
        self.outputs = [(t.shape, t.dtype) for t in outputs]
        return self

    def __del__(self):
        if self.plan_id is not None:
            self.session.free_plan(self.plan_id)

    def __call__(self, *inputs):
        device = inputs[0].device
        with torch.cuda.device(device):
            outputs = tuple(torch.empty(s, dtype=dt, device=device) for s, dt in self.outputs)

            def args(ts):
                return (RtDlPtrArg * len(ts))(*(
                    RtDlPtrArg(t.data_ptr(), t.numel(), TORCH_TO_RT_DTYPE[t.dtype], 0) for t in ts
                ))

            self.session.run_plan_ptrs(
                self.plan_id, torch.cuda.current_stream(device).cuda_stream,
                args(inputs), len(inputs), args(outputs), len(outputs),
                RT_DLPACK_RUN_ASYNC | RT_DLPACK_RUN_NO_CGRAPH,
            )
        return outputs


@functools.lru_cache(maxsize=128)
def _cached_offsets(batch, length, device):
    # A blocking transfer only on cache miss makes the immutable tensor safe to
    # share across PyTorch streams without a per-call wait/event.
    offsets = torch.arange(0, (batch + 1) * length, length, dtype=torch.int32).to(device)
    torch.cuda.current_stream(device).synchronize()
    return offsets


def _offsets(batch, length, device):
    if torch.cuda.is_current_stream_capturing():
        # Never publish a tensor whose initialization lives inside a graph.
        return torch.arange(0, (batch + 1) * length, length, dtype=torch.int32, device=device)
    offsets = _cached_offsets(batch, length, device)
    # A cache eviction must not recycle the allocation while a different
    # stream still has a queued PTX launch reading it.
    offsets.record_stream(torch.cuda.current_stream(device))
    return offsets


def _offset_pair(batch, lq, lk, device):
    cuq = _offsets(batch, lq, device)
    return cuq, cuq if lq == lk else _offsets(batch, lk, device)


def _pack(x):
    b, h, l, d = x.shape
    # PyTorch's vectorized contiguous copy; when x already has token-major
    # storage this is a view (the usual projection -> SDPA path).
    return x.resolve_neg().transpose(1, 2).contiguous().view(b * l, h, d)


def _unpack(x, batch):
    return x.view(batch, x.shape[0] // batch, *x.shape[1:]).transpose(1, 2)


_BF = torch.bfloat16
_FP = torch.float32
_I32 = torch.int32


def _stage(pb, kernel, grid, block, args, shapes, scalars):
    name, source = kernel
    kid = pb.sess.load_ptx(name, block, 1, 1, 0, source)
    outs = [pb.alloc(dt, shape) for shape, dt in shapes]
    pb.launch(kid, grid[0], block, [
        *(f"r:{t.rt_dtype}:{t.ref}" for t in args),
        *(f"w:{t.rt_dtype}:{t.ref}" for t in outs),
        *scalars,
    ], gy=grid[1])
    return outs


def emit_attention(pb, inputs, b, h, hk, lq, lk, d, scale, norm, mode, norm_at, backward, export_delta=False):
    hstu = mode >= 2
    args = _ints(b, b * lq, b * lk, h, hk)
    m = (f"s:i32:{mode}",)
    oq = ((b * lq, h, d), _BF)
    kv = ((b * lk, hk, d), _BF)
    stat = ((h, b * lq), _FP)
    if not backward:
        return _stage(
            pb, ptx.emit_jagged_attn_fwd_ptx("bf16", d, "sm_80", "bf16", hstu_rounding=norm_at),
            ptx.jagged_attn_fwd_grid(b, h, lq), 128,
            inputs, (oq, stat), args + _floats(scale, norm) + m,
        )
    q, k, v, grad, out, lse, cuq, cuk = inputs
    if hstu:
        delta = lse
    else:
        (delta,) = _stage(
            pb, ptx.emit_jagged_attn_bwd_delta_ptx("bf16", "bf16", d, "sm_80"),
            ptx.jagged_attn_bwd_delta_grid(b * lq, h), 256,
            (out, grad), (stat,), _ints(b * lq, h) + _floats(1.0),
        )
    common = (q, k, v, grad, lse, delta, cuq, cuk)
    (dq,) = _stage(
        pb, ptx.emit_jagged_attn_bwd_dq_ptx("bf16", "bf16", d, "sm_80", "bf16", hstu_rounding=norm_at),
        ptx.jagged_attn_bwd_dq_grid(b, h, lq), 128, common,
        (oq,), args + _floats(scale, norm, 1.0 if hstu else scale) + m,
    )
    dk, dv = _stage(
        pb, ptx.emit_jagged_attn_bwd_dkv_ptx("bf16", "bf16", d, "sm_80", "bf16", hstu_rounding=norm_at),
        ptx.jagged_attn_bwd_dkv_grid(b, hk, lk, head_dim=d), 128, common,
        (kv, kv), args + _floats(scale, norm, 1.0 if hstu else scale, norm) + m,
    )
    return (dq, dk, dv, delta) if export_delta and not hstu else (dq, dk, dv)


@functools.lru_cache(maxsize=128)
def _attention_plan(device, b, h, hk, lq, lk, d, scale, norm, mode, norm_at, backward):
    dtypes = (_BF, _BF, _BF, _BF, _BF, _FP, _I32, _I32) if backward else (_BF, _BF, _BF, _I32, _I32)
    p = _Plan(device, dtypes)
    outs = emit_attention(p.builder, p.inputs, b, h, hk, lq, lk, d, scale, norm, mode, norm_at, backward, export_delta=True)
    return p.finish(outs)


def _capture_scores(q, k, scale, mode, hk):
    if q.shape[1] != hk:
        k = k.repeat_interleave(q.shape[1] // hk, dim=1)
    scores = q @ k.transpose(-2, -1)
    scores = scores * scale
    visible = None
    if mode & 1:
        visible = torch.ones(scores.shape[-2:], dtype=torch.bool, device=q.device).tril()
    return scores, visible


def _capture_forward(q, k, v, scale, norm, mode, norm_at):
    # An externally captured graph cannot join the runtime's stream-pool event.
    # Use only PyTorch operations so allocations and launches belong to that graph.
    if mode >= 2:
        scores, visible = _capture_scores(q, k, scale, mode, k.shape[1])
        p = torch.nn.functional.silu(scores)
        if visible is not None:
            p = torch.where(visible, p, 0.)
        out = (p * norm if norm_at == 1 else p) @ v
        if norm_at == 2:
            out = out * norm
        lse = q.new_zeros((q.shape[1], q.shape[0] * q.shape[2]), dtype=_FP)
    else:
        scores, visible = _capture_scores(q.float(), k.float(), scale, mode, k.shape[1])
        if visible is not None:
            scores = scores.masked_fill(~visible, float("-inf"))
        out = torch.nn.functional.scaled_dot_product_attention(
            q, k, v, is_causal=bool(mode), scale=scale, enable_gqa=q.shape[1] != k.shape[1],
        )
        lse = scores.logsumexp(-1).transpose(0, 1).contiguous().flatten(1)
    return _unpack(_pack(out), q.shape[0]), lse


def _capture_backward(grad, q, k, v, out, lse, scale, norm, mode, norm_at):
    if mode >= 2:
        scores, visible = _capture_scores(q, k, scale, mode, k.shape[1])
        p = torch.nn.functional.silu(scores)
        if visible is not None:
            p = torch.where(visible, p, 0.)
        if norm_at == 2:
            grad = grad * norm
        dp = grad @ v.transpose(-2, -1)
        if norm_at == 1:
            p, dp = p * norm, dp * norm
        if visible is not None:
            dp = torch.where(visible, dp, 0.)
        ds = torch.ops.aten.silu_backward.default(dp, scores) * scale
        return (ds @ k, ds.transpose(-2, -1) @ q, p.transpose(-2, -1) @ grad)

    b, h, lq, _ = q.shape
    hk = k.shape[1]
    group = h // hk
    qf, kf, vf, df = q.float(), k.float(), v.float(), grad.float()
    scores, visible = _capture_scores(qf, kf, scale, mode, hk)
    if visible is not None:
        scores = scores.masked_fill(~visible, float("-inf"))
    p = torch.exp(scores - lse.reshape(h, b, lq).transpose(0, 1).unsqueeze(-1))
    dp = df @ vf.repeat_interleave(group, dim=1).transpose(-2, -1)
    ds = p * (dp - (df * out.float()).sum(dim=-1, keepdim=True)) * scale
    dq = ds @ kf.repeat_interleave(group, dim=1)
    dk = (ds.transpose(-2, -1) @ qf).unflatten(1, (hk, group)).sum(2)
    dv = (p.transpose(-2, -1) @ df).unflatten(1, (hk, group)).sum(2)
    return dq.to(q.dtype), dk.to(k.dtype), dv.to(v.dtype)


def attention_forward(q, k, v, scale, norm, mode, norm_at):
    b, h, lq, d = q.shape
    _, hk, lk, _ = k.shape
    with torch.cuda.device(q.device):
        if torch.cuda.is_current_stream_capturing():
            return _capture_forward(q, k, v, scale, norm, mode, norm_at)
        plan = _attention_plan(q.device, b, h, hk, lq, lk, d, scale, norm, mode, norm_at, False)
        out, lse = plan(_pack(q), _pack(k), _pack(v), *_offset_pair(b, lq, lk, q.device))
    return _unpack(out, b), lse


def attention_backward(grad, q, k, v, out, lse, scale, norm, mode, norm_at):
    b, h, lq, d = q.shape
    _, hk, lk, _ = k.shape
    with torch.cuda.device(q.device):
        if torch.cuda.is_current_stream_capturing():
            grads = _capture_backward(grad, q, k, v, out, lse, scale, norm, mode, norm_at)
            return tuple(_unpack(_pack(g), b) for g in grads)
        # For post-matmul normalization the eager backward first rounds dY*n.
        # The kernel normalization is then one for both dP and dV.
        if norm_at == 2 and norm != 1.0:
            grad, norm = grad * norm, 1.0
        plan = _attention_plan(q.device, b, h, hk, lq, lk, d, scale, norm, mode, norm_at, True)
        packed_q = _pack(q)
        outputs = plan(
            packed_q, _pack(k), _pack(v), _pack(grad),
            _pack(out) if mode < 2 else packed_q, lse.resolve_neg().contiguous(),
            *_offset_pair(b, lq, lk, q.device),
        )
    return tuple(_unpack(t, b) for t in outputs[:3])


@torch.library.custom_op("alien::_dense_attention", mutates_args=(), device_types="cuda")
def dense_attention(
    q: torch.Tensor, k: torch.Tensor, v: torch.Tensor, scale: float,
    norm: float, mode: int, norm_at: int,
) -> tuple[torch.Tensor, torch.Tensor]:
    return attention_forward(q, k, v, scale, norm, mode, norm_at)


@dense_attention.register_fake
def _fake_attention(q, k, v, scale, norm, mode, norm_at):
    b, h, l, d = q.shape
    return q.new_empty((b, l, h, d)).transpose(1, 2), q.new_empty((h, b * l), dtype=_FP)


@torch.library.custom_op("alien::_dense_attention_backward", mutates_args=(), device_types="cuda")
def dense_attention_backward(
    grad: torch.Tensor, q: torch.Tensor, k: torch.Tensor, v: torch.Tensor,
    out: torch.Tensor, lse: torch.Tensor, scale: float, norm: float, mode: int, norm_at: int,
) -> tuple[torch.Tensor, torch.Tensor, torch.Tensor]:
    return attention_backward(grad, q, k, v, out, lse, scale, norm, mode, norm_at)


@dense_attention_backward.register_fake
def _fake_attention_backward(grad, q, k, v, out, lse, scale, norm, mode, norm_at):
    return tuple(t.new_empty((t.shape[0], t.shape[2], t.shape[1], t.shape[3])).transpose(1, 2) for t in (q, k, v))


def _setup_attention(ctx, inputs, output):
    q, k, v, scale, norm, mode, norm_at = inputs
    out, lse = output
    ctx.save_for_backward(q, k, v, out if mode < 2 else q, lse)
    ctx.params = (scale, norm, mode, norm_at)
    ctx.mark_non_differentiable(lse)


def _attention_autograd(ctx, grad, grad_lse):
    return (*dense_attention_backward(grad, *ctx.saved_tensors, *ctx.params), None, None, None, None)


dense_attention.register_autograd(_attention_autograd, setup_context=_setup_attention)


def _jagged_rows(values, offsets):
    return torch.bucketize(torch.arange(values.shape[0], device=values.device), offsets[1:], right=True)


@torch.library.custom_op("alien::jagged_dense_bmm", mutates_args=())
def jagged_dense_bmm(values: torch.Tensor, dense: torch.Tensor, offsets: torch.Tensor, max_seq_len: int) -> torch.Tensor:
    """Multiply each segment of [total, K] by its matrix from [B, K, N].

    Offsets must be nondecreasing with endpoints 0 and total. max_seq_len may
    overestimate, but must not underestimate, the longest segment.
    """
    rows = _jagged_rows(values, offsets)
    return torch.bmm(values.unsqueeze(1), dense.index_select(0, rows)).squeeze(1)


@jagged_dense_bmm.register_fake
def _fake_bmm(values, dense, offsets, max_seq_len):
    return values.new_empty((values.shape[0], dense.shape[-1]))


def _pad_jagged(values, starts, ends, max_seq_len):
    total, width = values.shape
    source = starts[:, None] + torch.arange(max_seq_len, device=values.device)
    source = torch.where(source < ends[:, None], source, total)
    padded = torch.cat((values, values.new_zeros((1, width))))
    return padded.index_select(0, source.flatten()).reshape(starts.numel(), max_seq_len, width)


def _setup_bmm(ctx, inputs, output):
    ctx.save_for_backward(*inputs[:3])
    ctx.max_seq_len = inputs[3]


def _bmm_autograd(ctx, grad):
    values, dense, offsets = ctx.saved_tensors
    starts, ends = offsets[:-1], offsets[1:]
    length = min(ctx.max_seq_len, values.shape[0])
    padded_grad = _pad_jagged(grad, starts, ends, length)
    padded_values = _pad_jagged(values, starts, ends, length)
    # Segment GEMMs avoid a [total, K, N] outer product and per-row BF16 atomics.
    acc_dtype = torch.float32 if values.dtype in (torch.bfloat16, torch.float16) else values.dtype
    dy = torch.bmm(padded_values.transpose(1, 2).to(acc_dtype), padded_grad.to(acc_dtype)).to(dense.dtype)
    padded_dx = torch.bmm(padded_grad, dense.transpose(1, 2))
    rows = _jagged_rows(values, offsets)
    within = torch.arange(values.shape[0], device=values.device) - starts.index_select(0, rows)
    dx = padded_dx.flatten(0, 1).index_select(0, rows * length + within)
    return dx, dy, None, None


jagged_dense_bmm.register_autograd(_bmm_autograd, setup_context=_setup_bmm)


@functools.lru_cache(maxsize=128)
def _bmm_plan(device, batch, total, k, n, max_seq_len, offset_dtype):
    p = _Plan(device, (_BF, _BF, offset_dtype))
    (out,) = _stage(
        p.builder, ptx.emit_jagged_dense_bmm_ptx(), ptx.jagged_dense_bmm_grid(batch, max_seq_len, n), 128,
        p.inputs, (((total, n), _BF),), _ints(batch, total, k, n) + _floats(1., 1.),
    )
    return p.finish((out,))


def fused_jagged_bmm(values, dense, offsets, max_seq_len):
    b, k, n = dense.shape
    with torch.cuda.device(values.device):
        if torch.cuda.is_current_stream_capturing():
            return jagged_dense_bmm(values, dense, offsets, max_seq_len)
        (out,) = _bmm_plan(values.device, b, values.shape[0], k, n, max_seq_len, _I32)(
            values.resolve_neg().contiguous(), dense.resolve_neg().contiguous(),
            offsets.to(_I32).resolve_neg().contiguous(),
        )
    return out


@functools.lru_cache(maxsize=128)
def _emit_pack_bf16(shape, strides, offset):
    # Each thread transfers one 16-byte consecutive head-dimension slice.
    # The scalar path covers externally offset (unaligned) tensor storage.
    _, seq, heads, dim = shape
    step = dim // 8
    sb, sl, sh, _ = strides
    name = "alien_pack_dense_bf16"
    scalar = "\n".join(
        f"    ld.global.b16 %e, [%src+{i}]; st.global.b16 [%dst+{i}], %e;"
        for i in range(0, 16, 2)
    )
    code = f""".version 7.8
.target sm_80
.address_size 64
.visible .entry {name}(.param .u64 px, .param .u64 nx, .param .u64 py, .param .u64 ny,
                       .param .s64 n_vec) {{
    .reg .pred %p;
    .reg .b16 %e;
    .reg .b32 %v<4>;
    .reg .u32 %t, %block, %i, %d, %h, %l, %b;
    .reg .u64 %wide, %n, %src, %dst, %px, %py, %off;
    mov.u32 %t, %tid.x;
    mov.u32 %block, %ctaid.x;
    mad.lo.u32 %i, %block, 256, %t;
    cvt.u64.u32 %wide, %i;
    ld.param.u64 %n, [n_vec];
    setp.ge.u64 %p, %wide, %n;
    @%p ret;
    ld.param.u64 %px, [px];
    ld.param.u64 %py, [py];
    mad.lo.u64 %dst, %wide, 16, %py;
    rem.u32 %d, %i, {step};
    div.u32 %i, %i, {step};
    rem.u32 %h, %i, {heads};
    div.u32 %i, %i, {heads};
    rem.u32 %l, %i, {seq};
    div.u32 %b, %i, {seq};
    mul.wide.u32 %off, %d, 16;
    cvt.u64.u32 %wide, %h;
    mad.lo.u64 %off, %wide, {2 * sh}, %off;
    cvt.u64.u32 %wide, %l;
    mad.lo.u64 %off, %wide, {2 * sl}, %off;
    cvt.u64.u32 %wide, %b;
    mad.lo.u64 %off, %wide, {2 * sb}, %off;
    add.u64 %off, %off, {2 * offset};
    add.u64 %src, %px, %off;
    or.b64 %off, %src, %dst;
    and.b64 %off, %off, 15;
    setp.ne.u64 %p, %off, 0;
    @%p bra UNALIGNED;
    ld.global.v4.b32 {{%v0, %v1, %v2, %v3}}, [%src];
    st.global.v4.b32 [%dst], {{%v0, %v1, %v2, %v3}};
    ret;
UNALIGNED:
{scalar}
    ret;
}}
"""
    return name, code


def pack_plan_bf16(pb, x):
    """Materialize contiguous [B,L,H,D] with vector loads from any head layout."""
    if x.is_contiguous or x.strides[-1] != 1 or x.numel // 8 >= 2 ** 31:
        return pb.ensure_contiguous(x)
    vectors = x.numel // 8
    (out,) = _stage(pb, _emit_pack_bf16(x.shape, x.strides, x.offset), ((vectors + 255) // 256, 1),
                    256, (x,), ((x.shape, _BF),), _ints(vectors))
    return out
