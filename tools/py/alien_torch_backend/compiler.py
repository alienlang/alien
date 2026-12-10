"""Generic OSS torch.compile(backend="alien") Core-ATen FX compiler.

Pipeline:
  1. TorchDynamo captures FX graph -> aot_module_simplified decomposes into Core ATen ops
     and generates both Forward and Backward FX graphs automatically.
  2. CapabilityBasedPartitioner splits the graph into maximal Alien-supported CUDA subgraphs,
     cleanly falling back unsupported ops (custom ops, RNG, CPU ops) to PyTorch.
  3. Each Alien subgraph is lowered per concrete shape/dtype bucket:
       - Zero-copy view elision (view/reshape/unsqueeze/squeeze/alias/transpose-into-GEMM)
       - GEMM / AddMM / BMM + bias/activation/residual epilogue fusion (cuBLASLt / POP_GEMM_EPI)
       - Greedy multi-op elementwise DAG fusion into a single zero-spill SM_80 PTX kernel
       - Single-pass warp-shuffle LayerNorm / Softmax / LogSoftmax / Axis Reductions / Multi-Cat
  4. Executed in-process via libalien_ml_rt.so alien_ml_dlpack_plan_run_ptrs() directly on
     torch.cuda.current_stream() with automatic CUDA Graph capture & static weight binding.
"""

from __future__ import annotations

import ctypes
import hashlib
import inspect
import math
import operator
import os
import weakref
from dataclasses import dataclass
from typing import Any, Callable, Dict, List, Optional, Sequence, Set, Tuple

import torch
import torch.fx as fx
from torch._decomp import core_aten_decompositions, get_decompositions
from torch._functorch.aot_autograd import aot_module_simplified
try:
    from torch._functorch.partitioners import min_cut_rematerialization_partition
except Exception:
    min_cut_rematerialization_partition = None
from functorch.compile import make_boxed_func
from torch._subclasses.fake_tensor import FakeTensorMode
from torch.fx.passes.infra.partitioner import CapabilityBasedPartitioner
from torch.fx.passes.operator_support import OperatorSupport
from torch.fx.passes.shape_prop import ShapeProp

from . import _jagged
from . import ptx_codegen as ptx
from .runtime import (
    RT_DLPACK_ARG_STATIC,
    RT_DLPACK_RUN_ASYNC,
    RT_DLPACK_RUN_NO_CGRAPH,
    TORCH_TO_RT_DTYPE,
    TORCH_TO_RT_NAME,
    AlienDeviceSession,
    RtDlPtrArg,
    get_session,
)

aten = torch.ops.aten
# Resolve these through the defining module so lazy imports cannot defer the
# registration until after Dynamo has to resolve the FX call targets.
_DENSE_ATTENTION = _jagged.dense_attention._opoverload
_DENSE_ATTENTION_BACKWARD = _jagged.dense_attention_backward._opoverload
_JAGGED_DENSE_BMM = _jagged.jagged_dense_bmm._opoverload


@dataclass
class AlienBackendConfig:
    enable_cgraph: bool = True
    min_partition_ops: int = 1
    enable_ew_fusion: bool = True
    enable_gemm_epilogue: bool = True
    enable_min_cut_remat: bool = True
    verbose: bool = False
    debug_fallback_raise: bool = False
    enable_jagged_fusion: bool = True


_GLOBAL_STATS: Dict[str, int] = {
    "subgraphs_compiled": 0,
    "plans_built": 0,
    "plans_reused": 0,
    "fallbacks": 0,
    "sdpa_fused": 0,
    "hstu_fused": 0,
    "jagged_attention_backward": 0,
    "jagged_bmm_fused": 0,
    "ew_kernels_fused": 0,
    "gemm_epilogues_fused": 0,
}


def get_stats() -> Dict[str, int]:
    return dict(_GLOBAL_STATS)


def reset_stats() -> None:
    for k in _GLOBAL_STATS:
        _GLOBAL_STATS[k] = 0


# ---------------------------------------------------------------------------
# Supported Core-ATen Op Classification
# ---------------------------------------------------------------------------

_VIEW_OPS = {
    aten.view.default,
    aten._unsafe_view.default,
    aten.reshape.default,
    aten.unsqueeze.default,
    aten.squeeze.default,
    aten.squeeze.dim,
    aten.squeeze.dims,
    aten.alias.default,
    aten.detach.default,
}

_UNARY_EW_OPS = {
    aten.neg.default: "neg",
    aten.abs.default: "abs",
    aten.exp.default: "exp",
    aten.log.default: "log",
    aten.log1p.default: "log1p",
    aten.sqrt.default: "sqrt",
    aten.rsqrt.default: "rsqrt",
    aten.reciprocal.default: "reciprocal",
    aten.sin.default: "sin",
    aten.cos.default: "cos",
    aten.relu.default: "relu",
    aten.silu.default: "silu",
    aten.sigmoid.default: "sigmoid",
    aten.tanh.default: "tanh",
    aten.gelu.default: "gelu",
    aten.leaky_relu.default: "leaky_relu",
    aten.clamp.default: "clamp",
    aten.clamp_min.default: "clamp",
    aten.clamp_max.default: "clamp",
    aten.isnan.default: "isnan",
    aten.logical_not.default: "logical_not",
    aten._to_copy.default: "cast",
    aten.clone.default: "clone",
}

_BINARY_EW_OPS = {
    aten.add.Tensor: "add",
    aten.add.Scalar: "add",
    aten.sub.Tensor: "sub",
    aten.sub.Scalar: "sub",
    aten.rsub.Scalar: "rsub",
    aten.mul.Tensor: "mul",
    aten.mul.Scalar: "mul",
    aten.div.Tensor: "div",
    aten.div.Scalar: "div",
    aten.pow.Tensor_Scalar: "pow",
    aten.pow.Tensor_Tensor: "pow",
    aten.maximum.default: "maximum",
    aten.minimum.default: "minimum",
    aten.eq.Tensor: "eq",
    aten.eq.Scalar: "eq",
    aten.ne.Tensor: "ne",
    aten.ne.Scalar: "ne",
    aten.lt.Tensor: "lt",
    aten.lt.Scalar: "lt",
    aten.le.Tensor: "le",
    aten.le.Scalar: "le",
    aten.gt.Tensor: "gt",
    aten.gt.Scalar: "gt",
    aten.ge.Tensor: "ge",
    aten.ge.Scalar: "ge",
    aten.threshold_backward.default: "threshold_backward",
    aten.silu_backward.default: "silu_backward",
    aten.sigmoid_backward.default: "sigmoid_backward",
    aten.tanh_backward.default: "tanh_backward",
    aten.gelu_backward.default: "gelu_backward",
    aten.leaky_relu_backward.default: "leaky_relu_backward",
}

_TERNARY_EW_OPS = {
    aten.where.self: "where",
    aten.lerp.Scalar: "lerp",
    aten.lerp.Tensor: "lerp",
    aten.addcmul.default: "addcmul",
}

_LAYOUT_OPS = {
    aten.t.default,
    aten.transpose.int,
    aten.permute.default,
    aten.expand.default,
    aten.slice.Tensor,
    aten.select.int,
}

_REDUCE_OPS = {
    aten.sum.dim_IntList,
    aten.sum.default,
    aten.mean.dim,
    aten.mean.default,
    aten.amax.default,
    aten.amin.default,
}

_SUPPORTED_DTYPES = {torch.float32, torch.bfloat16, torch.float16, torch.int32, torch.int64, torch.bool}
_FLOAT_DTYPES = {torch.float32, torch.bfloat16, torch.float16}
_EW_DTYPES = {torch.float32, torch.bfloat16, torch.float16, torch.bool}


def _meta_val(node: fx.Node) -> Any:
    return node.meta.get("val", None)


def _is_cuda_tensor_val(v: Any) -> bool:
    return (
        isinstance(v, torch.Tensor)
        and v.device.type == "cuda"
        and v.dtype in _SUPPORTED_DTYPES
        and not v.is_neg()  # Raw plan pointers cannot represent a lazy neg bit.
        and all(isinstance(s, (int, torch.SymInt)) for s in v.shape)
    )


def _iter_node_tensors(node: fx.Node) -> List[torch.Tensor]:
    out: List[torch.Tensor] = []
    v = _meta_val(node)
    if isinstance(v, torch.Tensor):
        out.append(v)
    elif isinstance(v, (tuple, list)):
        out.extend(it for it in v if isinstance(it, torch.Tensor))
    for arg in node.all_input_nodes:
        av = _meta_val(arg)
        if isinstance(av, torch.Tensor):
            out.append(av)
        elif isinstance(av, (tuple, list)):
            out.extend(it for it in av if isinstance(it, torch.Tensor))
    return out


def _node_same_cuda_device(node: fx.Node) -> bool:
    ts = _iter_node_tensors(node)
    if not ts:
        return True
    dev0 = ts[0].device.index
    return all(t.device.index == dev0 for t in ts)


def _node_all_cuda_tensors(node: fx.Node) -> bool:
    v = _meta_val(node)
    if v is None:
        return False
    if isinstance(v, torch.Tensor):
        return _is_cuda_tensor_val(v)
    if isinstance(v, (tuple, list)):
        any_t = False
        for item in v:
            if item is None:
                continue
            if not _is_cuda_tensor_val(item):
                return False
            any_t = True
        return any_t
    return False


def _inputs_supported_cuda(node: fx.Node) -> bool:
    for arg in node.all_input_nodes:
        v = _meta_val(arg)
        if isinstance(v, torch.Tensor):
            if not _is_cuda_tensor_val(v):
                return False
        elif isinstance(v, (tuple, list)):
            for item in v:
                if item is not None and not _is_cuda_tensor_val(item):
                    return False
    return True


def _is_ew_node(node: fx.Node) -> bool:
    if node.op != "call_function":
        return False
    t = node.target
    if t in _UNARY_EW_OPS or t in _BINARY_EW_OPS or t in _TERNARY_EW_OPS:
        if t == aten.div.Tensor and node.kwargs.get("rounding_mode") is not None:
            return False
        if t == aten.div.Scalar and node.kwargs.get("rounding_mode") is not None:
            return False
        if t in (aten.add.Tensor, aten.sub.Tensor, aten.add.Scalar, aten.sub.Scalar, aten.rsub.Scalar):
            if float(node.kwargs.get("alpha", 1.0)) != 1.0:
                return False
        v = _meta_val(node)
        if not isinstance(v, torch.Tensor) or v.dtype not in _EW_DTYPES:
            return False
        for arg in node.all_input_nodes:
            av = _meta_val(arg)
            if isinstance(av, torch.Tensor) and av.dtype not in _EW_DTYPES:
                return False
        return True
    return False


class AlienOperatorSupport(OperatorSupport):
    """Identifies Core ATen nodes that Alien can lower into a CUDA-Graphed RtCompiledPlan."""

    def is_node_supported(self, submodules: Any, node: fx.Node) -> bool:
        if node.op != "call_function":
            return False
        t = node.target
        if t is operator.getitem:
            src = node.args[0]
            if not isinstance(src, fx.Node) or src.op != "call_function":
                return False
            if _is_plan_hstu(src) or src.target in (
                aten.native_layer_norm.default,
                aten.native_layer_norm_backward.default,
                aten.split.Tensor,
                aten.split_with_sizes.default,
            ):
                return _meta_val(node) is not None and _is_cuda_tensor_val(_meta_val(node))
            return False

        if not _node_all_cuda_tensors(node) or not _inputs_supported_cuda(node) or not _node_same_cuda_device(node):
            return False
        v = _meta_val(node)
        if isinstance(v, torch.Tensor):
            num = v.numel()
            if isinstance(num, int) and num == 0:
                return False

        if _is_plan_hstu(node):
            return True
        if t in (aten.mm.default, aten.addmm.default, aten.bmm.default):
            if t == aten.addmm.default:
                if float(node.kwargs.get("beta", 1.0)) != 1.0 or float(node.kwargs.get("alpha", 1.0)) != 1.0:
                    return False
            return isinstance(v, torch.Tensor) and v.dtype in _FLOAT_DTYPES
        if t in _VIEW_OPS:
            return True
        if t in _LAYOUT_OPS:
            return isinstance(v, torch.Tensor) and len(v.shape) <= 6
        if _is_ew_node(node):
            return isinstance(v, torch.Tensor) and len(v.shape) <= 6
        if t == aten.cat.default:
            tensors = node.args[0]
            if not isinstance(tensors, (list, tuple)) or len(tensors) < 1 or len(tensors) > 64:
                return False
            if not isinstance(v, torch.Tensor):
                return False
            return all(
                _is_cuda_tensor_val(_meta_val(x)) and _meta_val(x).dtype == v.dtype
                for x in tensors if isinstance(x, fx.Node)
            )
        if t == aten.slice_scatter.default:
            if not isinstance(v, torch.Tensor) or len(node.args) < 2:
                return False
            sv = _meta_val(node.args[0])
            rv = _meta_val(node.args[1])
            if not (_is_cuda_tensor_val(sv) and _is_cuda_tensor_val(rv)):
                return False
            if sv.dtype != rv.dtype or sv.dtype != v.dtype or len(v.shape) < 1:
                return False
            if any(isinstance(s, torch.SymInt) for s in (*sv.shape, *rv.shape, *v.shape)):
                return False  # never specialize dynamic dims inside the support check
            if len(sv.shape) != len(rv.shape) or tuple(sv.shape) != tuple(v.shape):
                return False
            dim_arg = node.args[2] if len(node.args) > 2 else node.kwargs.get("dim", 0)
            start_arg = node.args[3] if len(node.args) > 3 else node.kwargs.get("start", None)
            end_arg = node.args[4] if len(node.args) > 4 else node.kwargs.get("end", None)
            step_arg = node.args[5] if len(node.args) > 5 else node.kwargs.get("step", 1)
            def _is_plain_int(x: Any) -> bool:
                return isinstance(x, int) and not isinstance(x, bool)
            if not _is_plain_int(dim_arg):
                return False
            if start_arg is not None and not _is_plain_int(start_arg):
                return False
            if end_arg is not None and not _is_plain_int(end_arg):
                return False
            if step_arg is not None and (not _is_plain_int(step_arg) or step_arg < 1):
                return False
            ndim = len(sv.shape)
            dim = dim_arg + ndim if dim_arg < 0 else dim_arg
            if dim < 0 or dim >= ndim:
                return False
            d_dim = int(sv.shape[dim])
            step = 1 if step_arg is None else int(step_arg)
            start = 0 if start_arg is None else int(start_arg)
            end = d_dim if end_arg is None else int(end_arg)
            if start < 0:
                start += d_dim
            if end < 0:
                end += d_dim
            start = max(0, min(d_dim, start))
            end = max(0, min(d_dim, end))
            exp_dim = 0 if start >= end else (end - start + step - 1) // step
            for k in range(ndim):
                exp_k = exp_dim if k == dim else int(sv.shape[k])
                if int(rv.shape[k]) != exp_k:
                    return False
            return True
        if t in (aten.split.Tensor, aten.split_with_sizes.default):
            return True
        if t == aten.native_layer_norm.default:
            x_v = _meta_val(node.args[0])
            norm_shape = node.args[1]
            return isinstance(x_v, torch.Tensor) and x_v.dtype in _FLOAT_DTYPES and len(norm_shape) == 1
        if t == aten.native_layer_norm_backward.default:
            x_v = _meta_val(node.args[1])
            norm_shape = node.args[2]
            return isinstance(x_v, torch.Tensor) and x_v.dtype in _FLOAT_DTYPES and len(norm_shape) == 1
        if t in (aten._softmax.default, aten._log_softmax.default, aten._softmax_backward_data.default):
            x_v = _meta_val(node.args[0])
            if not isinstance(x_v, torch.Tensor) or x_v.dtype not in _FLOAT_DTYPES:
                return False
            dim = int(node.args[1]) if t != aten._softmax_backward_data.default else int(node.args[2])
            if dim < 0:
                dim += x_v.ndim
            return dim == x_v.ndim - 1
        if t in _REDUCE_OPS:
            x_v = _meta_val(node.args[0])
            return isinstance(x_v, torch.Tensor) and x_v.dtype in _FLOAT_DTYPES
        if t == aten.embedding.default:
            w_v = _meta_val(node.args[0])
            i_v = _meta_val(node.args[1])
            return (
                isinstance(w_v, torch.Tensor)
                and w_v.dtype in _FLOAT_DTYPES
                and isinstance(i_v, torch.Tensor)
                and i_v.dtype in (torch.int32, torch.int64)
            )
        if t in (aten.full.default, aten.full_like.default, aten.zeros_like.default, aten.ones_like.default):
            return isinstance(v, torch.Tensor) and v.dtype in _SUPPORTED_DTYPES
        return False


# ---------------------------------------------------------------------------
# Tensor Representation Inside Plan Lowering
# ---------------------------------------------------------------------------

@dataclass(frozen=True)
class PlanTensor:
    ref: str                 # "p:<i>" or "r:<op_idx>"
    shape: Tuple[int, ...]
    strides: Tuple[int, ...]
    offset: int
    dtype: torch.dtype

    @property
    def numel(self) -> int:
        n = 1
        for d in self.shape:
            n *= d
        return n

    @property
    def rt_dtype(self) -> str:
        return TORCH_TO_RT_NAME[self.dtype]

    @property
    def is_contiguous(self) -> bool:
        if self.offset != 0:
            return False
        exp = 1
        for d, s in zip(reversed(self.shape), reversed(self.strides)):
            if d > 1 and s != exp:
                return False
            exp *= max(1, d)
        return True


def _contig_strides(shape: Tuple[int, ...]) -> Tuple[int, ...]:
    out = [1] * len(shape)
    acc = 1
    for i in range(len(shape) - 1, -1, -1):
        out[i] = acc
        acc *= max(1, shape[i])
    return tuple(out)


def _broadcast_strides(src_shape: Tuple[int, ...], src_strides: Tuple[int, ...], out_shape: Tuple[int, ...]) -> Tuple[int, ...]:
    pad = len(out_shape) - len(src_shape)
    assert pad >= 0
    res: List[int] = [0] * pad
    for d_in, s_in, d_out in zip(src_shape, src_strides, out_shape[pad:]):
        if d_in == d_out:
            res.append(0 if d_in == 1 else s_in)
        elif d_in == 1:
            res.append(0)
        else:
            raise ValueError(f"Cannot broadcast {src_shape} to {out_shape}")
    return tuple(res)


def _match_batched_last2_transpose(
    shape: Tuple[int, ...], strides: Tuple[int, ...], offset: int
) -> Optional[Tuple[int, int, int, int]]:
    """Matches a contiguous-batch (possibly row-padded) last-2-dim transpose [B, W, Hin] viewed as [..., H, W]."""
    if offset != 0 or len(shape) < 2:
        return None
    H, W = shape[-2], shape[-1]
    if H < 16 or W < 16:
        return None
    Hin = strides[-1]
    if strides[-2] != 1 or Hin < H:
        return None
    exp = Hin * W
    B = 1
    for d in range(len(shape) - 3, -1, -1):
        dim_sz = shape[d]
        if dim_sz > 1 and strides[d] != exp:
            return None
        B *= dim_sz
        exp *= dim_sz
    if (
        B >= (1 << 31)
        or H >= (1 << 31)
        or W >= (1 << 31)
        or Hin >= (1 << 31)
        or B * ((H + 63) // 64) * ((W + 63) // 64) >= (1 << 31)
    ):
        return None
    return (B, H, W, Hin)


def _pad_or_slice_2d(
    pb: "PlanBuilder", src: PlanTensor, r_in: int, c_in: int, r_out: int, c_out: int
) -> PlanTensor:
    if r_in == r_out and c_in == c_out:
        return src
    out = pb.alloc(src.dtype, (r_out, c_out))
    kname, kptx = ptx.emit_pad_or_slice_2d_ptx(src.rt_dtype)
    kid = pb.sess.load_ptx(kname, 256, 1, 1, 0, kptx)
    gx = max(1, min(16384, (r_out + 7) // 8))
    pb.launch(
        kid,
        gx,
        256,
        [
            f"r:{src.rt_dtype}:{src.ref}",
            f"w:{out.rt_dtype}:{out.ref}",
            f"s:i64:{r_in}",
            f"s:i64:{c_in}",
            f"s:i64:{r_out}",
            f"s:i64:{c_out}",
        ],
    )
    return out


class PlanBuilder:
    """Builds an Alien PLAN_CREATE_INLINE command string and manages PTX kernel loading."""

    def __init__(self, sess: AlienDeviceSession, n_inputs: int) -> None:
        self.sess = sess
        self.n_inputs = n_inputs
        self.ops: List[str] = []
        self.reg_numels: Dict[int, int] = {}
        self.constant_inputs: List[torch.Tensor] = []
        self.jagged_offsets: Dict[Tuple[int, int], PlanTensor] = {}
        # reg -> (alloc_idx, launch_idx, kid, src_ref, B, H, W, producer_fx_node)
        self.tr64_copy_info: Dict[int, Tuple[int, int, int, str, int, int, int, Optional[fx.Node]]] = {}

    def add_op(self, op_str: str, numel: Optional[int] = None) -> int:
        idx = len(self.ops)
        self.ops.append(op_str)
        if numel is not None:
            self.reg_numels[idx] = numel
        return idx

    def alloc(self, dtype: torch.dtype, shape: Tuple[int, ...]) -> PlanTensor:
        numel = math.prod(shape) if shape else 1
        dt_name = TORCH_TO_RT_NAME[dtype]
        reg = self.add_op(f"ALLOC {dt_name} {numel} UNINIT", numel=numel)
        return PlanTensor(f"r:{reg}", shape, _contig_strides(shape), 0, dtype)

    def launch(self, kid: int, gx: int, bx: int, args: Sequence[str], gy: int = 1) -> int:
        arg_str = " ".join(args)
        return self.add_op(f"KERNEL_LAUNCH {kid} {gx} {gy} 1 {bx} 1 1 0 {len(args)} {arg_str}")

    def ensure_contiguous(self, t: PlanTensor) -> PlanTensor:
        same_size = True
        if t.ref.startswith("r:"):
            rn = self.reg_numels.get(int(t.ref[2:]))
            if rn is not None and rn != t.numel:
                same_size = False
        if t.is_contiguous and same_size:
            return t
        if t.dtype == torch.bfloat16 and t.numel >= 65536:
            tr_m = _match_batched_last2_transpose(t.shape, t.strides, t.offset)
            if tr_m is not None:
                B, H, W, Hin = tr_m
                out = self.alloc(t.dtype, t.shape)
                kname, kptx = ptx.emit_transpose_smem64_bf16_ptx("copy")
                kid = self.sess.load_ptx(kname, 256, 1, 1, 0, kptx)
                tot_t = B * ((H + 63) // 64) * ((W + 63) // 64)
                gx = max(1, min(16384, tot_t))
                self.launch(
                    kid, gx, 256,
                    [f"r:bf16:{t.ref}", f"w:bf16:{out.ref}", f"s:i64:{B}", f"s:i64:{H}", f"s:i64:{W}", f"s:i64:{W}", f"s:i64:{Hin}"],
                )
                return out
        # Fast warp-per-row slice for right-padded 2D/ND views (e.g., zero-copy pad_mm output [M, N] stride (pN, 1)).
        if (
            t.offset == 0
            and len(t.shape) >= 2
            and t.strides[-1] == 1
            and t.strides[-2] > t.shape[-1]
            and t.dtype in (torch.bfloat16, torch.float16, torch.float32)
        ):
            c_out = t.shape[-1]
            c_in = t.strides[-2]
            exp_s = c_in
            outer_ok = True
            rows = 1
            for d in range(len(t.shape) - 2, -1, -1):
                if t.shape[d] > 1 and t.strides[d] != exp_s:
                    outer_ok = False
                    break
                rows *= t.shape[d]
                exp_s *= t.shape[d]
            if outer_ok:
                sl = _pad_or_slice_2d(self, t, rows, c_in, rows, c_out)
                return PlanTensor(sl.ref, t.shape, _contig_strides(t.shape), 0, t.dtype)
        out = self.alloc(t.dtype, t.shape)
        kname, kptx = ptx.emit_strided_copy_ptx(t.rt_dtype, t.shape, t.strides, t.offset)
        kid = self.sess.load_ptx(kname, 256, 1, 1, 0, kptx)
        gx = max(1, min(16384, (t.numel + 255) // 256))
        self.launch(
            kid, gx, 256,
            [f"r:{t.rt_dtype}:{t.ref}", f"w:{out.rt_dtype}:{out.ref}", f"s:i64:{t.numel}"],
        )
        return out

    def clone_tensor(self, t: PlanTensor) -> PlanTensor:
        out = self.alloc(t.dtype, t.shape)
        if t.numel == 0:
            return out
        kname, kptx = ptx.emit_strided_copy_ptx(t.rt_dtype, t.shape, t.strides, t.offset)
        kid = self.sess.load_ptx(kname, 256, 1, 1, 0, kptx)
        gx = max(1, min(16384, (t.numel + 255) // 256))
        self.launch(
            kid, gx, 256,
            [f"r:{t.rt_dtype}:{t.ref}", f"w:{out.rt_dtype}:{out.ref}", f"s:i64:{t.numel}"],
        )
        return out

    def constant_input(self, tensor: torch.Tensor) -> PlanTensor:
        ref = f"p:{self.n_inputs}"
        self.n_inputs += 1
        self.constant_inputs.append(tensor)
        return PlanTensor(ref, tuple(tensor.shape), tuple(tensor.stride()), 0, tensor.dtype)

    def build_plan_inline(self, out_regs: Sequence[int]) -> str:
        header = f"INPUTS {self.n_inputs};OUTPUTS {len(out_regs)} " + " ".join(str(r) for r in out_regs)
        return f"{header};NOPS {len(self.ops)};" + ";".join(self.ops)


# ---------------------------------------------------------------------------
# Subgraph Lowerer (FX Graph -> Compiled Alien Plan)
# ---------------------------------------------------------------------------

def _as_2d_gemm_input(pb: PlanBuilder, t: PlanTensor) -> Tuple[PlanTensor, bool]:
    """Returns (contiguous_base, transposed_flag) for a 2D GEMM operand."""
    assert len(t.shape) == 2
    m, n = t.shape
    if t.is_contiguous:
        return t, False
    # Exact 2D transpose view: strides == (1, m), offset == 0
    if t.offset == 0 and t.strides == (1, m):
        base = PlanTensor(t.ref, (n, m), (m, 1), 0, t.dtype)
        return base, True
    return pb.ensure_contiguous(t), False


def _as_3d_bmm_input(pb: PlanBuilder, t: PlanTensor) -> Tuple[PlanTensor, bool]:
    """Returns (contiguous_base, transposed_last2_flag) for a 3D BMM operand."""
    assert len(t.shape) == 3
    b, m, n = t.shape
    if t.is_contiguous:
        return t, False
    if t.offset == 0 and t.strides == (m * n, 1, m):
        base = PlanTensor(t.ref, (b, n, m), (m * n, m, 1), 0, t.dtype)
        return base, True
    return pb.ensure_contiguous(t), False


def _resolve_scalar(arg: Any, int_env: Dict[fx.Node, int]) -> Any:
    if isinstance(arg, fx.Node) and arg in int_env:
        return int_env[arg]
    return arg


def _extract_ew_op(node: fx.Node, val_map: Dict[fx.Node, int], add_const: Callable[[float], int],
                   add_input: Callable[[fx.Node], int], out_shape: Tuple[int, ...],
                   ops_out: List[Tuple], next_vid: List[int], int_env: Dict[fx.Node, int]) -> int:
    """Translates one FX elementwise node into fused PTX SSA op(s)."""

    def _get(arg: Any) -> int:
        if isinstance(arg, fx.Node):
            if arg in int_env:
                return add_const(float(int_env[arg]))
            if arg in val_map:
                return val_map[arg]
            vid = add_input(arg)
            val_map[arg] = vid
            return vid
        if isinstance(arg, bool):
            return add_const(1.0 if arg else 0.0)
        return add_const(float(arg))

    def _new_vid() -> int:
        v = next_vid[0]
        next_vid[0] += 1
        return v

    t = node.target
    if t in _UNARY_EW_OPS:
        op_name = _UNARY_EW_OPS[t]
        src_v = _get(node.args[0])
        if op_name == "clone":
            return src_v
        dst = _new_vid()
        if op_name == "gelu":
            approx = node.kwargs.get("approximate", "none")
            ops_out.append(("unary", dst, "gelu_tanh" if approx == "tanh" else "gelu", src_v, ()))
        elif op_name == "leaky_relu":
            slope = float(node.args[1]) if len(node.args) > 1 else 0.01
            ops_out.append(("unary", dst, "leaky_relu", src_v, (slope,)))
        elif op_name == "clamp":
            if t == aten.clamp.default:
                lo = float(node.args[1]) if len(node.args) > 1 and node.args[1] is not None else None
                hi = float(node.args[2]) if len(node.args) > 2 and node.args[2] is not None else None
            elif t == aten.clamp_min.default:
                lo, hi = float(node.args[1]), None
            else:
                lo, hi = None, float(node.args[1])
            ops_out.append(("unary", dst, "clamp", src_v, (lo, hi)))
        elif op_name == "cast":
            target_dt = TORCH_TO_RT_NAME[_meta_val(node).dtype]
            ops_out.append(("unary", dst, "cast", src_v, (target_dt,)))
        else:
            ops_out.append(("unary", dst, op_name, src_v, ()))
        return dst

    if t in _BINARY_EW_OPS:
        op_name = _BINARY_EW_OPS[t]
        if t == aten.pow.Tensor_Scalar and not isinstance(node.args[1], fx.Node):
            exp_v = float(node.args[1])
            lhs_v = _get(node.args[0])
            if exp_v == 2.0:
                dst = _new_vid()
                ops_out.append(("unary", dst, "square", lhs_v, ()))
                return dst
            if exp_v == 3.0:
                sq = _new_vid()
                ops_out.append(("unary", sq, "square", lhs_v, ()))
                dst = _new_vid()
                ops_out.append(("binary", dst, "mul", sq, lhs_v, ()))
                return dst
            if exp_v == 0.5:
                dst = _new_vid()
                ops_out.append(("unary", dst, "sqrt", lhs_v, ()))
                return dst
            if exp_v == -0.5:
                dst = _new_vid()
                ops_out.append(("unary", dst, "rsqrt", lhs_v, ()))
                return dst
            if exp_v == -1.0:
                dst = _new_vid()
                ops_out.append(("unary", dst, "reciprocal", lhs_v, ()))
                return dst
            if exp_v == -2.0:
                sq = _new_vid()
                ops_out.append(("unary", sq, "square", lhs_v, ()))
                dst = _new_vid()
                ops_out.append(("unary", dst, "reciprocal", sq, ()))
                return dst
            if exp_v == 1.0:
                return lhs_v
            if exp_v == 0.0:
                return add_const(1.0)
        lhs_v = _get(node.args[0])
        rhs_v = _get(node.args[1])
        dst = _new_vid()
        if op_name == "rsub":
            ops_out.append(("binary", dst, "sub", rhs_v, lhs_v, ()))
        elif op_name == "threshold_backward":
            thr = float(node.args[2]) if len(node.args) > 2 else 0.0
            ops_out.append(("binary", dst, "threshold_backward", lhs_v, rhs_v, (thr,)))
        elif op_name == "leaky_relu_backward":
            slope = float(node.args[2]) if len(node.args) > 2 else 0.01
            ops_out.append(("binary", dst, "leaky_relu_backward", lhs_v, rhs_v, (slope,)))
        elif op_name == "gelu_backward":
            approx = node.kwargs.get("approximate", "none")
            ops_out.append(("binary", dst, "gelu_tanh_backward" if approx == "tanh" else "gelu_backward", lhs_v, rhs_v, ()))
        else:
            ops_out.append(("binary", dst, op_name, lhs_v, rhs_v, ()))
        return dst

    if t in _TERNARY_EW_OPS:
        op_name = _TERNARY_EW_OPS[t]
        a_v = _get(node.args[0])
        b_v = _get(node.args[1])
        c_v = _get(node.args[2])
        dst = _new_vid()
        if op_name == "addcmul":
            val = float(node.kwargs.get("value", 1.0))
            if val != 1.0:
                scaled = _new_vid()
                cv = add_const(val)
                ops_out.append(("binary", scaled, "mul", b_v, cv, ()))
                b_v = scaled
        ops_out.append(("ternary", dst, op_name, a_v, b_v, c_v))
        return dst

    raise ValueError(f"Unexpected EW target: {t}")


def _lower_ew_group(
    pb: PlanBuilder,
    group: List[fx.Node],
    env: Dict[fx.Node, PlanTensor],
    external_outputs: List[fx.Node],
    int_env: Dict[fx.Node, int],
) -> None:
    """Compiles a fused group of elementwise FX nodes into ONE PTX kernel launch."""
    out_shape = tuple(int(d) for d in _meta_val(group[-1]).shape)
    total_elems = math.prod(out_shape) if out_shape else 1
    group_set = set(group)

    in_nodes: List[fx.Node] = []
    in_index: Dict[fx.Node, int] = {}
    in_tensors: List[PlanTensor] = []
    in_specs: List[Tuple[str, Tuple[int, ...]]] = []
    ops_out: List[Tuple] = []
    val_map: Dict[fx.Node, int] = {}
    next_vid = [0]

    def _new_vid() -> int:
        v = next_vid[0]
        next_vid[0] += 1
        return v

    def _add_const(c: float) -> int:
        vid = _new_vid()
        ops_out.append(("const", vid, c))
        return vid

    def _add_input(n: fx.Node) -> int:
        pt = env[n]
        if pt.offset != 0:
            pt = pb.ensure_contiguous(pt)
            env[n] = pt
        if n not in in_index:
            in_index[n] = len(in_nodes)
            in_nodes.append(n)
            in_tensors.append(pt)
            bcast_st = _broadcast_strides(pt.shape, pt.strides, out_shape)
            in_specs.append((pt.rt_dtype, bcast_st))
        vid = _new_vid()
        ops_out.append(("load", vid, in_index[n]))
        return vid

    for n in group:
        val_map[n] = _extract_ew_op(n, val_map, _add_const, _add_input, out_shape, ops_out, next_vid, int_env)

    # Check Alien's RT_MAX_KERNEL_ARGS limit (48 total args: n_in + n_out + 1 <= 48)
    assert len(in_tensors) + len(external_outputs) + 1 <= 48

    out_pts: List[PlanTensor] = []
    out_specs: List[Tuple[str, int]] = []
    for onode in external_outputs:
        odt = _meta_val(onode).dtype
        opt = pb.alloc(odt, out_shape)
        out_pts.append(opt)
        out_specs.append((opt.rt_dtype, val_map[onode]))
        env[onode] = opt

    _c_st = _contig_strides(out_shape)

    # Fast path: 64x64 bank-conflict-free SMEM tiled batched BF16 transpose (pure, +contig, +rowbias).
    if (
        len(out_pts) == 1
        and out_pts[0].dtype == torch.bfloat16
        and total_elems >= 65536
        and len(out_shape) >= 2
        and all(t.dtype == torch.bfloat16 for t in in_tensors)
    ):
        opt = out_pts[0]
        if len(in_tensors) == 1 and ops_out == [("load", 0, 0)]:
            tr_m = _match_batched_last2_transpose(out_shape, in_specs[0][1], in_tensors[0].offset)
            if tr_m is not None:
                B, H, W, Hin = tr_m
                kname, kptx = ptx.emit_transpose_smem64_bf16_ptx("copy")
                kid = pb.sess.load_ptx(kname, 256, 1, 1, 0, kptx)
                gx = max(1, min(16384, B * ((H + 63) // 64) * ((W + 63) // 64)))
                alloc_idx = int(opt.ref[2:])
                launch_idx = pb.launch(
                    kid, gx, 256,
                    [f"r:bf16:{in_tensors[0].ref}", f"w:bf16:{opt.ref}", f"s:i64:{B}", f"s:i64:{H}", f"s:i64:{W}", f"s:i64:{W}", f"s:i64:{Hin}"],
                )
                if Hin == H:
                    pb.tr64_copy_info[alloc_idx] = (alloc_idx, launch_idx, kid, in_tensors[0].ref, B, H, W, external_outputs[0])
                return
        elif (
            len(in_tensors) == 2
            and len(ops_out) == 3
            and ops_out[0] == ("load", 0, 0)
            and ops_out[1] == ("load", 1, 1)
            and ops_out[2][0] == "binary"
            and ops_out[2][2] == "add"
            and {ops_out[2][3], ops_out[2][4]} == {0, 1}
            and out_specs[0][1] == ops_out[2][1]
        ):
            for tr_i, aux_i in ((0, 1), (1, 0)):
                tr_m = _match_batched_last2_transpose(out_shape, in_specs[tr_i][1], in_tensors[tr_i].offset)
                if tr_m is None or in_tensors[aux_i].offset != 0:
                    continue
                B, H, W, Hin = tr_m
                aux_st = in_specs[aux_i][1]
                mode_hit = None
                if list(aux_st) == list(_c_st):
                    mode_hit = "add_contig"
                elif aux_st[-2] == 1 and all(aux_st[d] == 0 for d in range(len(aux_st)) if d != len(aux_st) - 2):
                    mode_hit = "add_rowbias"
                if mode_hit is not None:
                    kname, kptx = ptx.emit_transpose_smem64_bf16_ptx(mode_hit)
                    kid = pb.sess.load_ptx(kname, 256, 1, 1, 0, kptx)
                    gx = max(1, min(16384, B * ((H + 63) // 64) * ((W + 63) // 64)))
                    pb.launch(
                        kid, gx, 256,
                        [
                            f"r:bf16:{in_tensors[tr_i].ref}",
                            f"r:bf16:{in_tensors[aux_i].ref}",
                            f"w:bf16:{opt.ref}",
                            f"s:i64:{B}",
                            f"s:i64:{H}",
                            f"s:i64:{W}",
                            f"s:i64:{W}",
                            f"s:i64:{Hin}",
                        ],
                    )
                    if len(group) > 1:
                        _GLOBAL_STATS["ew_kernels_fused"] += 1
                    return

    _norm_ins = tuple(
        (dt, "S" if all(st == 0 for st in sts) else ("C" if (not out_shape or list(sts) == list(_c_st)) else sts))
        for dt, sts in in_specs
    )
    _all_cs = all(tag in ("S", "C") for _, tag in _norm_ins)
    _u32_flag = total_elems < (1 << 31)
    _sig_shape = () if _all_cs else ((-1,) + tuple(out_shape[1:]) if out_shape else ())
    sig = repr((_norm_ins, out_specs, ops_out, _sig_shape, _u32_flag)).encode("utf-8")
    kname = f"alien_ew_{hashlib.sha256(sig).hexdigest()[:12]}"
    kptx = ptx.emit_fused_ew_ptx(kname, in_specs, out_specs, ops_out, out_shape)
    vw = ptx.ew_vec_width(in_specs, out_specs, ops_out, out_shape)
    kid = pb.sess.load_ptx(kname, 256, 1, 1, 0, kptx)
    eff_work = max(1, (total_elems + vw - 1) // vw)
    gx = max(1, min(16384, (eff_work + 255) // 256))
    kargs = [f"r:{t.rt_dtype}:{t.ref}" for t in in_tensors]
    kargs.extend(f"w:{t.rt_dtype}:{t.ref}" for t in out_pts)
    kargs.append(f"s:i64:{total_elems}")
    pb.launch(kid, gx, 256, kargs)
    if len(group) > 1:
        _GLOBAL_STATS["ew_kernels_fused"] += 1


def _lower_view_or_layout(
    pb: PlanBuilder, node: fx.Node, env: Dict[fx.Node, PlanTensor], int_env: Dict[fx.Node, int]
) -> None:
    t = node.target
    src = env[node.args[0]]
    out_meta = _meta_val(node)
    out_shape = tuple(int(d) for d in out_meta.shape)

    if t in _VIEW_OPS:
        if t in (aten.view.default, aten._unsafe_view.default, aten.reshape.default):
            # Zero-copy view propagation for right-padded 2D tensors (e.g. pad_mm [M, N] stride (pN, 1) -> [B, W, N] stride (W*pN, pN, 1)).
            if (
                not src.is_contiguous
                and src.offset == 0
                and len(src.shape) == 2
                and src.strides[1] == 1
                and src.strides[0] > src.shape[1]
                and len(out_shape) >= 2
                and out_shape[-1] == src.shape[1]
                and math.prod(out_shape[:-1]) == src.shape[0]
            ):
                pN = src.strides[0]
                outer_cs = _contig_strides(out_shape[:-1])
                new_st = tuple(s * pN for s in outer_cs) + (1,)
                env[node] = PlanTensor(src.ref, out_shape, new_st, 0, out_meta.dtype)
                return
            base = pb.ensure_contiguous(src)
            env[node] = PlanTensor(base.ref, out_shape, _contig_strides(out_shape), 0, out_meta.dtype)
            return
        if t == aten.unsqueeze.default:
            dim = int(node.args[1])
            if dim < 0:
                dim += len(src.shape) + 1
            new_st = list(src.strides)
            ins_st = src.strides[dim] * src.shape[dim] if dim < len(src.shape) else 1
            new_st.insert(dim, ins_st)
            env[node] = PlanTensor(src.ref, out_shape, tuple(new_st), src.offset, src.dtype)
            return
        if t in (aten.squeeze.default, aten.squeeze.dim, aten.squeeze.dims):
            if t == aten.squeeze.default:
                keep = [i for i, d in enumerate(src.shape) if d != 1]
            elif t == aten.squeeze.dim:
                d0 = int(node.args[1])
                if d0 < 0:
                    d0 += len(src.shape)
                keep = [i for i in range(len(src.shape)) if not (i == d0 and src.shape[i] == 1)]
            else:
                dims = {int(d) % len(src.shape) for d in node.args[1]} if src.shape else set()
                keep = [i for i in range(len(src.shape)) if not (i in dims and src.shape[i] == 1)]
            new_st = tuple(src.strides[i] for i in keep)
            env[node] = PlanTensor(src.ref, out_shape, new_st, src.offset, src.dtype)
            return
        env[node] = src
        return

    if t == aten.t.default:
        assert len(src.shape) == 2
        env[node] = PlanTensor(src.ref, (src.shape[1], src.shape[0]), (src.strides[1], src.strides[0]), src.offset, src.dtype)
        return
    if t == aten.transpose.int:
        d0, d1 = int(node.args[1]), int(node.args[2])
        ndim = len(src.shape)
        if d0 < 0:
            d0 += ndim
        if d1 < 0:
            d1 += ndim
        sh, st = list(src.shape), list(src.strides)
        sh[d0], sh[d1] = sh[d1], sh[d0]
        st[d0], st[d1] = st[d1], st[d0]
        env[node] = PlanTensor(src.ref, tuple(sh), tuple(st), src.offset, src.dtype)
        return
    if t == aten.permute.default:
        dims = [int(d) % len(src.shape) for d in node.args[1]]
        sh = tuple(src.shape[d] for d in dims)
        st = tuple(src.strides[d] for d in dims)
        env[node] = PlanTensor(src.ref, sh, st, src.offset, src.dtype)
        return
    if t == aten.expand.default:
        bcast_st = _broadcast_strides(src.shape, src.strides, out_shape)
        env[node] = PlanTensor(src.ref, out_shape, bcast_st, src.offset, src.dtype)
        return
    if t == aten.slice.Tensor:
        dim = int(_resolve_scalar(node.args[1], int_env)) if len(node.args) > 1 else 0
        if dim < 0:
            dim += len(src.shape)
        size = src.shape[dim]
        start = 0 if len(node.args) <= 2 or node.args[2] is None else int(_resolve_scalar(node.args[2], int_env))
        step = 1 if len(node.args) <= 4 or node.args[4] is None else int(_resolve_scalar(node.args[4], int_env))
        if start < 0:
            start = max(0, start + size)
        start = min(start, size)
        new_off = src.offset + start * src.strides[dim]
        new_st = list(src.strides)
        new_st[dim] = src.strides[dim] * step
        env[node] = PlanTensor(src.ref, out_shape, tuple(new_st), new_off, src.dtype)
        return
    if t == aten.select.int:
        dim = int(_resolve_scalar(node.args[1], int_env))
        if dim < 0:
            dim += len(src.shape)
        idx = int(_resolve_scalar(node.args[2], int_env))
        if idx < 0:
            idx += src.shape[dim]
        new_off = src.offset + idx * src.strides[dim]
        new_st = tuple(src.strides[i] for i in range(len(src.shape)) if i != dim)
        env[node] = PlanTensor(src.ref, out_shape, new_st, new_off, src.dtype)
        return
    raise ValueError(f"Unsupported layout op: {t}")


def _lower_gemm_like(
    pb: PlanBuilder,
    node: fx.Node,
    env: Dict[fx.Node, PlanTensor],
    consumed: Set[fx.Node],
    enable_epilogue: bool,
    graph_out_set: Optional[Set[fx.Node]] = None,
) -> None:
    t = node.target
    if t == aten.bmm.default:
        a_base, ta = _as_3d_bmm_input(pb, env[node.args[0]])
        b_base, tb = _as_3d_bmm_input(pb, env[node.args[1]])
        B, M, K = env[node.args[0]].shape
        N = env[node.args[1]].shape[2]
        reg = pb.add_op(f"BMM {a_base.ref} {b_base.ref} {B} {M} {N} {K} {int(ta)} {int(tb)}", numel=B * M * N)
        env[node] = PlanTensor(f"r:{reg}", (B, M, N), _contig_strides((B, M, N)), 0, a_base.dtype)
        return

    bias_pt: Optional[PlanTensor] = None
    if t == aten.addmm.default:
        bias_raw = env[node.args[0]]
        if bias_raw.numel == env[node.args[2]].shape[1] and len(bias_raw.shape) == 1:
            bias_pt = pb.ensure_contiguous(bias_raw)
        a_raw, b_raw = env[node.args[1]], env[node.args[2]]
    else:
        a_raw, b_raw = env[node.args[0]], env[node.args[1]]

    a_base, ta = _as_2d_gemm_input(pb, a_raw)
    b_base, tb = _as_2d_gemm_input(pb, b_raw)
    M, K = a_raw.shape
    N = b_raw.shape[1]
    dt = a_base.dtype

    # Try fusing single-consumer bias add and/or activation (relu/silu/gelu/sigmoid/tanh).
    tail_node = node
    act_name = "none"
    res_pt: Optional[PlanTensor] = None

    if enable_epilogue and len(tail_node.users) == 1:
        u = next(iter(tail_node.users))
        if bias_pt is None and u.op == "call_function" and u.target == aten.add.Tensor and float(u.kwargs.get("alpha", 1.0)) == 1.0:
            other = u.args[1] if u.args[0] is tail_node else u.args[0]
            if isinstance(other, fx.Node) and other in env:
                ov = env[other]
                if ov.dtype == dt and ov.shape == (N,):
                    bias_pt = pb.ensure_contiguous(ov)
                    consumed.add(u)
                    tail_node = u

    # Do NOT fuse trailing activation when addmm has a non-1D bias (otherwise act would apply before 2D bias).
    gouts = graph_out_set or set()
    mid_view_node: Optional[fx.Node] = None
    final_shape: Tuple[int, ...] = (M, N)
    can_fuse_act = enable_epilogue and (t != aten.addmm.default or bias_pt is not None)
    if can_fuse_act and len(tail_node.users) == 1 and tail_node not in gouts:
        u = next(iter(tail_node.users))
        cand_act = u
        v_node: Optional[fx.Node] = None
        if (
            u.op == "call_function"
            and u.target in (aten.view.default, aten._unsafe_view.default, aten.reshape.default)
            and u not in gouts
            and len(u.users) == 1
        ):
            v_meta = _meta_val(u)
            if isinstance(v_meta, torch.Tensor) and v_meta.numel() == M * N:
                v_node = u
                cand_act = next(iter(u.users))
        if cand_act.op == "call_function" and cand_act.target in (
            aten.relu.default, aten.silu.default, aten.sigmoid.default, aten.tanh.default, aten.gelu.default
        ):
            if cand_act.target == aten.gelu.default:
                act_name = "gelu_tanh" if cand_act.kwargs.get("approximate", "none") == "tanh" else "gelu"
            else:
                act_name = _UNARY_EW_OPS[cand_act.target]
            if v_node is not None:
                mid_view_node = v_node
                final_shape = tuple(int(d) for d in _meta_val(v_node).shape)
                consumed.add(v_node)
            consumed.add(cand_act)
            tail_node = cand_act

    # Align-8 padding for huge odd-dimension BF16/FP16 GEMMs (avoids slow Turing align1 kernels).
    lt_supported_act = act_name in ("none", "relu", "silu", "gelu_tanh")
    pad_min_fma = int(os.environ.get("ALIEN_PAD_MM_MIN_FMA", "20000000000"))
    pad_applied = False
    pM, pN, pK = M, N, K
    if (
        pad_min_fma > 0
        and dt in (torch.bfloat16, torch.float16)
        and M > 0 and N > 0 and K > 0
        and ((M & 7) or (N & 7) or (K & 7))
        and (M * N * K >= pad_min_fma)
        and lt_supported_act
        and (t != aten.addmm.default or bias_pt is not None)
        and a_base.offset == 0 and b_base.offset == 0
    ):
        pM = (M + 7) & ~7
        pN = (N + 7) & ~7
        pK = (K + 7) & ~7
        # Fuse pad-K directly into an exclusively-owned preceding SMEM64 transpose by walking the full view chain.
        a_fused_tr = False
        a_fx_node = node.args[1] if t == aten.addmm.default else node.args[0]
        if (
            not ta
            and pM == M
            and pK > K
            and pK < (1 << 31)
            and a_base.ref.startswith("r:")
            and isinstance(a_fx_node, fx.Node)
        ):
            reg_a = int(a_base.ref[2:])
            tr_info = pb.tr64_copy_info.get(reg_a)
            if tr_info is not None:
                alloc_idx, launch_idx, tr_kid, tr_src, tr_B, tr_H, tr_W, tr_prod = tr_info
                if (
                    tr_prod is not None
                    and tr_B * tr_H == M
                    and tr_W == K
                    and tr_B * ((tr_H + 63) // 64) * ((pK + 63) // 64) < (1 << 31)
                ):
                    cur_n: Optional[fx.Node] = a_fx_node
                    seen_chain: Set[fx.Node] = set()
                    chain_exclusive = True
                    while cur_n is not None and cur_n not in seen_chain:
                        seen_chain.add(cur_n)
                        if cur_n in gouts or len(cur_n.users) != 1:
                            chain_exclusive = False
                            break
                        if cur_n is tr_prod:
                            break
                        if cur_n.op == "call_function" and cur_n.target in _VIEW_OPS and cur_n.args and isinstance(cur_n.args[0], fx.Node):
                            cur_n = cur_n.args[0]
                            continue
                        chain_exclusive = False
                        break
                    if chain_exclusive and cur_n is tr_prod:
                        new_numel = tr_B * tr_H * pK
                        pb.ops[alloc_idx] = f"ALLOC bf16 {new_numel} UNINIT"
                        pb.reg_numels[alloc_idx] = new_numel
                        new_gx = max(1, min(16384, tr_B * ((tr_H + 63) // 64) * ((pK + 63) // 64)))
                        tr_args = [
                            f"r:bf16:{tr_src}", f"w:bf16:r:{alloc_idx}",
                            f"s:i64:{tr_B}", f"s:i64:{tr_H}", f"s:i64:{tr_W}", f"s:i64:{pK}", f"s:i64:{tr_H}",
                        ]
                        pb.ops[launch_idx] = f"KERNEL_LAUNCH {tr_kid} {new_gx} 1 1 256 1 1 0 {len(tr_args)} " + " ".join(tr_args)
                        pb.tr64_copy_info.pop(reg_a, None)
                        a_base = PlanTensor(a_base.ref, (pM, pK), (pK, 1), 0, dt)
                        a_fused_tr = True
        if not a_fused_tr:
            a_base = _pad_or_slice_2d(pb, a_base, K if ta else M, M if ta else K, pK if ta else pM, pM if ta else pK)
        b_base = _pad_or_slice_2d(pb, b_base, N if tb else K, K if tb else N, pN if tb else pK, pK if tb else pN)
        if bias_pt is not None and pN != N:
            bias_pt = _pad_or_slice_2d(pb, bias_pt, 1, N, 1, pN)
            bias_pt = PlanTensor(bias_pt.ref, (pN,), (1,), 0, dt)
        pad_applied = True

    # Fast path 1: First-class cuBLASLt fused GEMM+bias+activation (POP_LT_GEMM)
    if (
        pM > 0 and pN > 0 and pK > 0
        and dt in (torch.float32, torch.bfloat16, torch.float16)
        and lt_supported_act
        and (bias_pt is not None or act_name != "none")
        and (t != aten.addmm.default or bias_pt is not None)
    ):
        base_act = "gelu" if act_name == "gelu_tanh" else act_name
        if bias_pt is not None:
            ep = "bias" if base_act == "none" else f"{base_act}_bias"
            b_ref = bias_pt.ref
        else:
            ep = base_act
            b_ref = "none"
        if dt == torch.float32 and bool(torch.backends.cuda.matmul.allow_tf32):
            ep = f"{ep}_tf32"
        reg = pb.add_op(f"LT_GEMM {ep} {a_base.ref} {b_base.ref} {b_ref} {pM} {pN} {pK} {int(ta)} {int(tb)}", numel=pM * pN)
        if pad_applied and (pM != M or pN != N):
            if mid_view_node is None and tail_node not in gouts and pM == M:
                # Zero-copy right-padded strided view: lets downstream SMEM64 transpose read [M, pN] directly!
                out_pt_2d = PlanTensor(f"r:{reg}", (M, N), (pN, 1), 0, dt)
                out_pt_fin = out_pt_2d
            else:
                raw_out = _pad_or_slice_2d(pb, PlanTensor(f"r:{reg}", (pM, pN), _contig_strides((pM, pN)), 0, dt), pM, pN, M, N)
                out_pt_2d = PlanTensor(raw_out.ref, (M, N), _contig_strides((M, N)), 0, dt)
                out_pt_fin = PlanTensor(raw_out.ref, final_shape, _contig_strides(final_shape), 0, dt)
        else:
            out_pt_2d = PlanTensor(f"r:{reg}", (M, N), _contig_strides((M, N)), 0, dt)
            out_pt_fin = PlanTensor(f"r:{reg}", final_shape, _contig_strides(final_shape), 0, dt)
        env[tail_node] = out_pt_fin
        if mid_view_node is not None:
            env[mid_view_node] = out_pt_fin
        if tail_node is not node:
            env[node] = out_pt_2d
        _GLOBAL_STATS["gemm_epilogues_fused"] += 1
        return

    # Plain cuBLASLt GEMM (FP32 / BF16 / FP16)
    gemm_reg = pb.add_op(f"GEMM {a_base.ref} {b_base.ref} {pM} {pN} {pK} {int(ta)} {int(tb)}", numel=pM * pN)
    if pad_applied and (pM != M or pN != N):
        if bias_pt is None and act_name == "none" and res_pt is None and node not in gouts and pM == M:
            # Zero-copy right-padded strided view: eliminates pad_or_slice_2d whenever downstream is SMEM64 transpose!
            gemm_pt = PlanTensor(f"r:{gemm_reg}", (M, N), (pN, 1), 0, dt)
        else:
            gemm_pt = _pad_or_slice_2d(pb, PlanTensor(f"r:{gemm_reg}", (pM, pN), _contig_strides((pM, pN)), 0, dt), pM, pN, M, N)
    else:
        gemm_pt = PlanTensor(f"r:{gemm_reg}", (M, N), _contig_strides((M, N)), 0, dt)

    # Handle non-1D addmm bias (rare 2D bias) via residual add
    if t == aten.addmm.default and bias_pt is None:
        raw_b = env[node.args[0]]
        if raw_b.shape == (M, N):
            res_pt = pb.ensure_contiguous(raw_b)
        else:
            # Broadcasted bias (e.g. (1, N)): reshape to 1D if possible
            if raw_b.numel == N:
                bias_pt = PlanTensor(pb.ensure_contiguous(raw_b).ref, (N,), (1,), 0, dt)
            else:
                res_pt = pb.ensure_contiguous(
                    PlanTensor(raw_b.ref, (M, N), _broadcast_strides(raw_b.shape, raw_b.strides, (M, N)), raw_b.offset, dt)
                )

    if bias_pt is not None or act_name != "none" or res_pt is not None:
        out_pt = pb.alloc(dt, (M, N))
        kname, kptx = ptx.emit_bias_act_res_ptx(
            out_pt.rt_dtype, act_name, bias_pt is not None, res_pt is not None
        )
        kid = pb.sess.load_ptx(kname, 256, 1, 1, 0, kptx)
        gx = max(1, min(4096, (M * N + 255) // 256))
        kargs = [f"r:{gemm_pt.rt_dtype}:{gemm_pt.ref}"]
        if bias_pt is not None:
            kargs.append(f"r:{bias_pt.rt_dtype}:{bias_pt.ref}")
        if res_pt is not None:
            kargs.append(f"r:{res_pt.rt_dtype}:{res_pt.ref}")
        kargs.extend([f"w:{out_pt.rt_dtype}:{out_pt.ref}", f"s:i64:{M * N}", f"s:i64:{N}"])
        pb.launch(kid, gx, 256, kargs)
        out_pt_fin = PlanTensor(out_pt.ref, final_shape, _contig_strides(final_shape), 0, dt)
        env[tail_node] = out_pt_fin
        if mid_view_node is not None:
            env[mid_view_node] = out_pt_fin
        if tail_node is not node:
            env[node] = out_pt
        _GLOBAL_STATS["gemm_epilogues_fused"] += 1
        return

    env[node] = gemm_pt


def _lower_special_op(
    pb: PlanBuilder,
    node: fx.Node,
    env: Dict[fx.Node, PlanTensor],
    tuple_env: Dict[fx.Node, Tuple[Optional[PlanTensor], ...]],
    int_env: Dict[fx.Node, int],
) -> None:
    t = node.target
    if t is operator.getitem:
        src_node, idx = node.args[0], int(node.args[1])
        env[node] = tuple_env[src_node][idx]
        return

    if t in (aten.full.default, aten.full_like.default, aten.zeros_like.default, aten.ones_like.default):
        out_meta = _meta_val(node)
        shape = tuple(int(d) for d in out_meta.shape)
        numel = math.prod(shape) if shape else 1
        dt_name = TORCH_TO_RT_NAME[out_meta.dtype]
        if t == aten.zeros_like.default:
            val = 0
        elif t == aten.ones_like.default:
            val = 1
        else:
            val = _resolve_scalar(node.args[1], int_env)
        if out_meta.dtype in (torch.float32, torch.bfloat16, torch.float16):
            vtok = ptx.f32_scalar_tok(float(val)) if out_meta.dtype == torch.float32 else str(float(val))
        elif out_meta.dtype == torch.bool:
            vtok = "1" if bool(val) else "0"
        else:
            vtok = str(int(val))
        reg = pb.add_op(f"FILL {dt_name} {numel} {vtok}", numel=numel)
        env[node] = PlanTensor(f"r:{reg}", shape, _contig_strides(shape), 0, out_meta.dtype)
        return

    if _is_plan_hstu(node):
        tuple_env[node] = _lower_hstu_in_plan(pb, node, env)
        return

    if t == aten.cat.default:
        in_nodes = list(node.args[0])
        dim = int(node.args[1]) if len(node.args) > 1 else 0
        out_meta = _meta_val(node)
        out_shape = tuple(int(d) for d in out_meta.shape)
        if dim < 0:
            dim += len(out_shape)
        pts = [pb.ensure_contiguous(env[n]) for n in in_nodes]
        if len(pts) == 1:
            env[node] = pts[0]
            return
        inner = math.prod(out_shape[dim + 1:]) if dim + 1 < len(out_shape) else 1
        # Chunk into groups of <= 16 tensors per fused multi-cat launch (RT_MAX_KERNEL_ARGS = 48).
        cur = pts
        while len(cur) > 1:
            next_cur: List[PlanTensor] = []
            for start in range(0, len(cur), 16):
                batch = cur[start:start + 16]
                if len(batch) == 1:
                    next_cur.append(batch[0])
                    continue
                widths = [p.shape[dim] * inner for p in batch]
                cat_shape = list(out_shape)
                cat_shape[dim] = sum(p.shape[dim] for p in batch)
                cat_shape_t = tuple(cat_shape)
                out_pt = pb.alloc(out_meta.dtype, cat_shape_t)
                kname, kptx = ptx.emit_concat_multi_ptx(out_pt.rt_dtype, widths)
                kid = pb.sess.load_ptx(kname, 256, 1, 1, 0, kptx)
                gx = max(1, min(4096, (out_pt.numel + 255) // 256))
                kargs = [f"r:{p.rt_dtype}:{p.ref}" for p in batch]
                kargs.extend([f"w:{out_pt.rt_dtype}:{out_pt.ref}", f"s:i64:{out_pt.numel}"])
                pb.launch(kid, gx, 256, kargs)
                next_cur.append(out_pt)
            cur = next_cur
        env[node] = cur[0]
        return

    if t == aten.slice_scatter.default:
        self_pt = pb.ensure_contiguous(env[node.args[0]])
        src_pt = pb.ensure_contiguous(env[node.args[1]])
        dim = int(_resolve_scalar(node.args[2], int_env)) if len(node.args) > 2 else int(node.kwargs.get("dim", 0))
        start_arg = node.args[3] if len(node.args) > 3 else node.kwargs.get("start", None)
        end_arg = node.args[4] if len(node.args) > 4 else node.kwargs.get("end", None)
        step_arg = node.args[5] if len(node.args) > 5 else node.kwargs.get("step", 1)
        out_shape = self_pt.shape
        ndim = len(out_shape)
        if dim < 0:
            dim += ndim
        d_dim = out_shape[dim]
        step = 1 if step_arg is None else int(_resolve_scalar(step_arg, int_env))
        if step <= 0:
            raise ValueError(f"slice_scatter requires step >= 1, got {step}")
        start = 0 if start_arg is None else int(_resolve_scalar(start_arg, int_env))
        end = d_dim if end_arg is None else int(_resolve_scalar(end_arg, int_env))
        if start < 0:
            start += d_dim
        if end < 0:
            end += d_dim
        start = max(0, min(d_dim, start))
        end = max(0, min(d_dim, end))
        if start >= end or src_pt.numel == 0 or self_pt.numel == 0:
            env[node] = pb.clone_tensor(self_pt)
            return
        exp_dim = (end - start + step - 1) // step
        exp_shape = out_shape[:dim] + (exp_dim,) + out_shape[dim + 1:]
        if src_pt.shape != exp_shape:
            raise ValueError(f"slice_scatter requires exact src shape {exp_shape}, got {src_pt.shape}")
        if start == 0 and end == d_dim and step == 1 and src_pt.shape == out_shape:
            env[node] = pb.clone_tensor(src_pt)
            return
        inner = math.prod(out_shape[dim + 1:]) if dim + 1 < ndim else 1
        out_pt = pb.alloc(self_pt.dtype, out_shape)
        kname, kptx = ptx.emit_slice_scatter_ptx(
            out_pt.rt_dtype, d_dim, inner, start, end, step, src_pt.shape[dim], out_pt.numel
        )
        kid = pb.sess.load_ptx(kname, 256, 1, 1, 0, kptx)
        gx = max(1, min(4096, (out_pt.numel + 255) // 256))
        pb.launch(
            kid,
            gx,
            256,
            [
                f"r:{self_pt.rt_dtype}:{self_pt.ref}",
                f"r:{src_pt.rt_dtype}:{src_pt.ref}",
                f"w:{out_pt.rt_dtype}:{out_pt.ref}",
                f"s:i64:{out_pt.numel}",
            ],
        )
        env[node] = out_pt
        return

    if t in (aten.split.Tensor, aten.split_with_sizes.default):
        src = env[node.args[0]]
        dim = int(_resolve_scalar(node.args[2], int_env)) if len(node.args) > 2 else 0
        if dim < 0:
            dim += len(src.shape)
        if t == aten.split.Tensor:
            sz = int(_resolve_scalar(node.args[1], int_env))
            total = src.shape[dim]
            sizes = [sz] * (total // sz) + ([total % sz] if total % sz else [])
        else:
            sizes = [int(_resolve_scalar(s, int_env)) for s in node.args[1]]
        outs: List[PlanTensor] = []
        off = src.offset
        for s in sizes:
            sh = list(src.shape)
            sh[dim] = s
            outs.append(PlanTensor(src.ref, tuple(sh), src.strides, off, src.dtype))
            off += s * src.strides[dim]
        tuple_env[node] = tuple(outs)
        return

    if t == aten.native_layer_norm.default:
        x = pb.ensure_contiguous(env[node.args[0]])
        norm_shape = node.args[1]
        w_arg = node.args[2] if len(node.args) > 2 else None
        b_arg = node.args[3] if len(node.args) > 3 else None
        eps = float(node.args[4]) if len(node.args) > 4 else 1e-5
        cols = int(norm_shape[0])
        rows = x.numel // cols
        w_pt = pb.ensure_contiguous(env[w_arg]) if isinstance(w_arg, fx.Node) else None
        b_pt = pb.ensure_contiguous(env[b_arg]) if isinstance(b_arg, fx.Node) else None
        y_pt = pb.alloc(x.dtype, x.shape)
        mr_shape = x.shape[:-1] + (1,)
        m_pt = pb.alloc(torch.float32, mr_shape)
        r_pt = pb.alloc(torch.float32, mr_shape)
        kname, kptx = ptx.emit_layernorm_fwd_ptx(x.rt_dtype, w_pt is not None, b_pt is not None)
        kid = pb.sess.load_ptx(kname, 256, 1, 1, 0, kptx)
        kargs = [f"r:{x.rt_dtype}:{x.ref}"]
        if w_pt is not None:
            kargs.append(f"r:{w_pt.rt_dtype}:{w_pt.ref}")
        if b_pt is not None:
            kargs.append(f"r:{b_pt.rt_dtype}:{b_pt.ref}")
        kargs.extend([
            f"w:{y_pt.rt_dtype}:{y_pt.ref}",
            f"w:f32:{m_pt.ref}",
            f"w:f32:{r_pt.ref}",
            f"s:i64:{rows}",
            f"s:i64:{cols}",
            f"s:f32:{ptx.f32_scalar_tok(eps)}",
        ])
        pb.launch(kid, ptx.layernorm_row_grid(x.rt_dtype, rows, cols), 256, kargs)
        tuple_env[node] = (y_pt, m_pt, r_pt)
        return

    if t == aten.native_layer_norm_backward.default:
        dy = pb.ensure_contiguous(env[node.args[0]])
        x = pb.ensure_contiguous(env[node.args[1]])
        cols = int(node.args[2][0])
        rows = x.numel // cols
        mean_pt = pb.ensure_contiguous(env[node.args[3]])
        rstd_pt = pb.ensure_contiguous(env[node.args[4]])
        w_arg = node.args[5]
        w_pt = pb.ensure_contiguous(env[w_arg]) if isinstance(w_arg, fx.Node) else None
        mask = list(node.args[7])
        dx_pt: Optional[PlanTensor] = None
        dw_pt: Optional[PlanTensor] = None
        db_pt: Optional[PlanTensor] = None
        if mask[0]:
            dx_pt = pb.alloc(x.dtype, x.shape)
            kname, kptx = ptx.emit_layernorm_bwd_dx_ptx(x.rt_dtype, w_pt is not None)
            kid = pb.sess.load_ptx(kname, 256, 1, 1, 0, kptx)
            kargs = [
                f"r:{dy.rt_dtype}:{dy.ref}",
                f"r:{x.rt_dtype}:{x.ref}",
                f"r:f32:{mean_pt.ref}",
                f"r:f32:{rstd_pt.ref}",
            ]
            if w_pt is not None:
                kargs.append(f"r:{w_pt.rt_dtype}:{w_pt.ref}")
            kargs.extend([f"w:{dx_pt.rt_dtype}:{dx_pt.ref}", f"s:i64:{rows}", f"s:i64:{cols}"])
            pb.launch(kid, ptx.layernorm_row_grid(x.rt_dtype, rows, cols), 256, kargs)
        if mask[1] or mask[2]:
            dw_pt = pb.alloc(x.dtype, (cols,)) if mask[1] else None
            db_pt = pb.alloc(x.dtype, (cols,)) if mask[2] else None
            gx = max(1, (cols + 31) // 32)
            if rows >= 2048 and gx < 48:
                # 2-stage deterministic split-row reduction saturates all GPU SMs with 0 atomics!
                n_splits = min(32, max(8, min(128 // gx, rows // 256)))
                pdw = pb.alloc(torch.float32, (n_splits, cols)) if mask[1] else None
                pdb = pb.alloc(torch.float32, (n_splits, cols)) if mask[2] else None
                kname, kptx = ptx.emit_layernorm_bwd_dwdb_split_ptx(x.rt_dtype, bool(mask[1]), bool(mask[2]))
                kid = pb.sess.load_ptx(kname, 256, 1, 1, 0, kptx)
                kargs = [
                    f"r:{dy.rt_dtype}:{dy.ref}",
                    f"r:{x.rt_dtype}:{x.ref}",
                    f"r:f32:{mean_pt.ref}",
                    f"r:f32:{rstd_pt.ref}",
                ]
                if pdw is not None:
                    kargs.append(f"w:f32:{pdw.ref}")
                if pdb is not None:
                    kargs.append(f"w:f32:{pdb.ref}")
                kargs.extend([f"s:i64:{rows}", f"s:i64:{cols}"])
                pb.launch(kid, gx, 256, kargs, gy=n_splits)
                k2name, k2ptx = ptx.emit_reduce_col_ptx("sum", "f32", x.rt_dtype)
                k2id = pb.sess.load_ptx(k2name, 256, 1, 1, 0, k2ptx)
                if pdw is not None and dw_pt is not None:
                    pb.launch(k2id, gx, 256, [f"r:f32:{pdw.ref}", f"w:{dw_pt.rt_dtype}:{dw_pt.ref}", f"s:i64:{n_splits}", f"s:i64:{cols}"])
                if pdb is not None and db_pt is not None:
                    pb.launch(k2id, gx, 256, [f"r:f32:{pdb.ref}", f"w:{db_pt.rt_dtype}:{db_pt.ref}", f"s:i64:{n_splits}", f"s:i64:{cols}"])
            else:
                kname, kptx = ptx.emit_layernorm_bwd_dwdb_ptx(x.rt_dtype, bool(mask[1]), bool(mask[2]))
                kid = pb.sess.load_ptx(kname, 256, 1, 1, 0, kptx)
                kargs = [
                    f"r:{dy.rt_dtype}:{dy.ref}",
                    f"r:{x.rt_dtype}:{x.ref}",
                    f"r:f32:{mean_pt.ref}",
                    f"r:f32:{rstd_pt.ref}",
                ]
                if dw_pt is not None:
                    kargs.append(f"w:{dw_pt.rt_dtype}:{dw_pt.ref}")
                if db_pt is not None:
                    kargs.append(f"w:{db_pt.rt_dtype}:{db_pt.ref}")
                kargs.extend([f"s:i64:{rows}", f"s:i64:{cols}"])
                pb.launch(kid, gx, 256, kargs)
        tuple_env[node] = (dx_pt, dw_pt, db_pt)
        return

    if t in (aten._softmax.default, aten._log_softmax.default):
        x = pb.ensure_contiguous(env[node.args[0]])
        cols = x.shape[-1]
        rows = x.numel // cols
        out_pt = pb.alloc(x.dtype, x.shape)
        kname, kptx = ptx.emit_softmax_fwd_ptx(x.rt_dtype, t == aten._log_softmax.default)
        kid = pb.sess.load_ptx(kname, 256, 1, 1, 0, kptx)
        pb.launch(kid, rows, 256, [f"r:{x.rt_dtype}:{x.ref}", f"w:{out_pt.rt_dtype}:{out_pt.ref}", f"s:i64:{rows}", f"s:i64:{cols}"])
        env[node] = out_pt
        return

    if t == aten._softmax_backward_data.default:
        dy = pb.ensure_contiguous(env[node.args[0]])
        y = pb.ensure_contiguous(env[node.args[1]])
        cols = y.shape[-1]
        rows = y.numel // cols
        dx = pb.alloc(y.dtype, y.shape)
        kname, kptx = ptx.emit_softmax_bwd_ptx(y.rt_dtype)
        kid = pb.sess.load_ptx(kname, 256, 1, 1, 0, kptx)
        pb.launch(kid, rows, 256, [f"r:{dy.rt_dtype}:{dy.ref}", f"r:{y.rt_dtype}:{y.ref}", f"w:{dx.rt_dtype}:{dx.ref}", f"s:i64:{rows}", f"s:i64:{cols}"])
        env[node] = dx
        return

    if t in _REDUCE_OPS:
        x = pb.ensure_contiguous(env[node.args[0]])
        out_meta = _meta_val(node)
        out_shape = tuple(int(d) for d in out_meta.shape)
        if t in (aten.sum.default, aten.mean.default):
            dims = list(range(len(x.shape)))
        else:
            raw_dims = node.args[1] if len(node.args) > 1 and node.args[1] else list(range(len(x.shape)))
            dims = sorted({int(d) % len(x.shape) for d in raw_dims})
        op_name = (
            "sum" if t in (aten.sum.dim_IntList, aten.sum.default)
            else "mean" if t in (aten.mean.dim, aten.mean.default)
            else "amax" if t == aten.amax.default else "amin"
        )
        # Fast path: full-tensor floating-point reduction to scalar (2-stage 256-CTA parallel when large & divisible by 256).
        if len(dims) == len(x.shape) and op_name in ("sum", "mean", "amax"):
            out_pt = pb.alloc(out_meta.dtype, out_shape)
            if (
                x.dtype in _FLOAT_DTYPES
                and out_meta.dtype in _FLOAT_DTYPES
                and x.numel >= 65536
                and (x.numel & 255) == 0
            ):
                part_pt = pb.alloc(torch.float32, (256,))
                k1name, k1ptx = ptx.emit_reduce_last_ptx(op_name, x.rt_dtype, "f32")
                k1id = pb.sess.load_ptx(k1name, 256, 1, 1, 0, k1ptx)
                pb.launch(k1id, 256, 256, [f"r:{x.rt_dtype}:{x.ref}", f"w:f32:{part_pt.ref}", "s:i64:256", f"s:i64:{x.numel // 256}"])
                k2name, k2ptx = ptx.emit_reduce_last_ptx(op_name, "f32", out_pt.rt_dtype)
                k2id = pb.sess.load_ptx(k2name, 256, 1, 1, 0, k2ptx)
                pb.launch(k2id, 1, 256, [f"r:f32:{part_pt.ref}", f"w:{out_pt.rt_dtype}:{out_pt.ref}", "s:i64:1", "s:i64:256"])
            else:
                kname, kptx = ptx.emit_reduce_last_ptx(op_name, x.rt_dtype, out_pt.rt_dtype)
                kid = pb.sess.load_ptx(kname, 256, 1, 1, 0, kptx)
                pb.launch(kid, 1, 256, [f"r:{x.rt_dtype}:{x.ref}", f"w:{out_pt.rt_dtype}:{out_pt.ref}", "s:i64:1", f"s:i64:{x.numel}"])
            env[node] = PlanTensor(out_pt.ref, out_shape, _contig_strides(out_shape), 0, out_meta.dtype)
            return
        cur = x
        # Reduce dimensions from highest index to lowest so remaining indices stay valid.
        for idx_i, d in enumerate(reversed(dims)):
            is_last_step = idx_i == len(dims) - 1
            outer = math.prod(cur.shape[:d]) if d > 0 else 1
            red_len = cur.shape[d]
            inner = math.prod(cur.shape[d + 1:]) if d + 1 < len(cur.shape) else 1
            step_shape = cur.shape[:d] + cur.shape[d + 1:]
            step_dt = out_meta.dtype if is_last_step else torch.float32
            out_pt = pb.alloc(step_dt, step_shape if not is_last_step else out_shape)
            if inner == 1 and op_name in ("sum", "mean", "amax"):
                kname, kptx = ptx.emit_reduce_last_ptx(op_name, cur.rt_dtype, out_pt.rt_dtype)
                kid = pb.sess.load_ptx(kname, 256, 1, 1, 0, kptx)
                pb.launch(kid, outer, 256, [f"r:{cur.rt_dtype}:{cur.ref}", f"w:{out_pt.rt_dtype}:{out_pt.ref}", f"s:i64:{outer}", f"s:i64:{red_len}"])
            elif outer == 1 and red_len >= 16:
                gx = max(1, (inner + 31) // 32)
                if red_len >= 2048 and gx < 48 and op_name in ("sum", "amax", "amin"):
                    n_splits = min(32, max(8, min(128 // gx, red_len // 256)))
                    part_pt = pb.alloc(torch.float32, (n_splits, inner))
                    k1name, k1ptx = ptx.emit_reduce_col_split_ptx(op_name, cur.rt_dtype)
                    k1id = pb.sess.load_ptx(k1name, 256, 1, 1, 0, k1ptx)
                    pb.launch(k1id, gx, 256, [f"r:{cur.rt_dtype}:{cur.ref}", f"w:f32:{part_pt.ref}", f"s:i64:{red_len}", f"s:i64:{inner}"], gy=n_splits)
                    k2name, k2ptx = ptx.emit_reduce_col_ptx(op_name, "f32", out_pt.rt_dtype)
                    k2id = pb.sess.load_ptx(k2name, 256, 1, 1, 0, k2ptx)
                    pb.launch(k2id, gx, 256, [f"r:f32:{part_pt.ref}", f"w:{out_pt.rt_dtype}:{out_pt.ref}", f"s:i64:{n_splits}", f"s:i64:{inner}"])
                else:
                    kname, kptx = ptx.emit_reduce_col_ptx(op_name, cur.rt_dtype, out_pt.rt_dtype)
                    kid = pb.sess.load_ptx(kname, 256, 1, 1, 0, kptx)
                    pb.launch(kid, gx, 256, [f"r:{cur.rt_dtype}:{cur.ref}", f"w:{out_pt.rt_dtype}:{out_pt.ref}", f"s:i64:{red_len}", f"s:i64:{inner}"])
            else:
                kname, kptx = ptx.emit_reduce_axis_ptx(op_name, cur.rt_dtype, out_pt.rt_dtype)
                kid = pb.sess.load_ptx(kname, 256, 1, 1, 0, kptx)
                gx = max(1, (outer * inner + 255) // 256)
                pb.launch(kid, gx, 256, [f"r:{cur.rt_dtype}:{cur.ref}", f"w:{out_pt.rt_dtype}:{out_pt.ref}", f"s:i64:{outer}", f"s:i64:{red_len}", f"s:i64:{inner}"])
            cur = out_pt
        env[node] = PlanTensor(cur.ref, out_shape, _contig_strides(out_shape), 0, out_meta.dtype)
        return

    if t == aten.embedding.default:
        w = pb.ensure_contiguous(env[node.args[0]])
        idx = pb.ensure_contiguous(env[node.args[1]])
        dim = w.shape[1]
        out_shape = idx.shape + (dim,)
        out_pt = pb.alloc(w.dtype, out_shape)
        kname, kptx = ptx.emit_embedding_fwd_ptx(w.rt_dtype, idx.rt_dtype)
        kid = pb.sess.load_ptx(kname, 256, 1, 1, 0, kptx)
        gx = max(1, min(4096, (out_pt.numel + 255) // 256))
        pb.launch(kid, gx, 256, [f"r:{w.rt_dtype}:{w.ref}", f"r:{idx.rt_dtype}:{idx.ref}", f"w:{out_pt.rt_dtype}:{out_pt.ref}", f"s:i64:{out_pt.numel}", f"s:i64:{dim}"])
        env[node] = out_pt
        return

    raise ValueError(f"Unsupported special op: {t}")


# ---------------------------------------------------------------------------
# Compiled Plan Wrapper & Shape-Bucketed Subgraph Runner
# ---------------------------------------------------------------------------



def _try_lower_rmsnorm(
    pb: PlanBuilder,
    start_node: fx.Node,
    env: Dict[fx.Node, PlanTensor],
    consumed: Set[fx.Node],
    graph_out_set: Set[fx.Node],
) -> bool:
    """Matches fused RMSNorm subgraph:
      (opt _to_copy f32) -> pow(2)/mul(x,x) -> mean([-1], keepdim=True) -> add(eps) -> rsqrt
      -> mul(x_f32, rstd) -> (opt _to_copy orig_dt) -> (opt mul(weight))
    and lowers to 1-pass vectorized 128-bit alien_rmsnorm_fwd_* PTX!
    """
    # Anchor at x_f32 = _to_copy(x, f32) OR sq = pow(x, 2.0) / mul(x, x)
    n = start_node
    x_node = None
    x_cast = None
    sq_node = None
    if n.target == aten._to_copy.default and n.kwargs.get("dtype") == torch.float32 and n.kwargs.get("device") is None and isinstance(n.args[0], fx.Node):
        # Must be used ONLY by (sq, mul(x_f32, inv)) or (sq1, sq2, mul)
        x_cast = n
        x_node = n.args[0]
        if x_node not in env:
            return False
        for u in n.users:
            if u.target == aten.pow.Tensor_Scalar and len(u.args) >= 2 and float(u.args[1]) == 2.0:
                sq_node = u
                break
            if u.target == aten.mul.Tensor and u.args[0] is n and u.args[1] is n:
                sq_node = u
                break
        if sq_node is None:
            return False
        x_work = x_cast
    elif n.target == aten.pow.Tensor_Scalar and len(n.args) >= 2 and isinstance(n.args[0], fx.Node) and float(n.args[1]) == 2.0:
        sq_node = n
        x_node = n.args[0]
        x_work = x_node
        if x_node not in env:
            return False
    elif n.target == aten.mul.Tensor and isinstance(n.args[0], fx.Node) and n.args[0] is n.args[1]:
        sq_node = n
        x_node = n.args[0]
        x_work = x_node
        if x_node not in env:
            return False
    else:
        return False

    x_pt = env[x_node]
    if x_pt.dtype not in (torch.bfloat16, torch.float32) or len(x_pt.shape) < 2:
        return False
    N = x_pt.shape[-1]
    M = x_pt.numel // max(1, N)
    if M <= 0 or N <= 0:
        return False

    # sq -> mean([-1], keepdim=True)
    if len(sq_node.users) != 1 or sq_node in graph_out_set:
        return False
    mean_node = next(iter(sq_node.users))
    if mean_node.target != aten.mean.dim or len(mean_node.args) < 3:
        return False
    dims = mean_node.args[1]
    keepdim = bool(mean_node.args[2])
    if not keepdim or not isinstance(dims, (list, tuple)) or len(dims) != 1:
        return False
    dim = int(dims[0])
    if dim < 0:
        dim += len(x_pt.shape)
    if dim != len(x_pt.shape) - 1:
        return False
    if len(mean_node.users) != 1 or mean_node in graph_out_set:
        return False

    # mean -> add(eps)
    add_node = next(iter(mean_node.users))
    if add_node.target != aten.add.Tensor or float(add_node.kwargs.get("alpha", 1.0)) != 1.0:
        return False
    eps = None
    if add_node.args[0] is mean_node and isinstance(add_node.args[1], (int, float)):
        eps = float(add_node.args[1])
    elif add_node.args[1] is mean_node and isinstance(add_node.args[0], (int, float)):
        eps = float(add_node.args[0])
    if eps is None or len(add_node.users) != 1 or add_node in graph_out_set:
        return False

    # add -> rsqrt
    rsqrt_node = next(iter(add_node.users))
    if rsqrt_node.target != aten.rsqrt.default:
        return False

    # rsqrt -> mul(x_work, rsqrt)
    mul_norm = None
    for u in rsqrt_node.users:
        if u.target == aten.mul.Tensor and ((u.args[0] is x_work and u.args[1] is rsqrt_node) or (u.args[1] is x_work and u.args[0] is rsqrt_node)):
            mul_norm = u
            break
    if mul_norm is None:
        return False

    # Check x_cast only used by sq_node and mul_norm (if present)
    if x_cast is not None:
        if x_cast in graph_out_set or any(u not in (sq_node, mul_norm) for u in x_cast.users):
            return False

    # Check if rsqrt_node is needed outside mul_norm (e.g. saved for backward!)
    save_rstd = (rsqrt_node in graph_out_set) or any(u is not mul_norm for u in rsqrt_node.users)
    if save_rstd and _meta_val(rsqrt_node).dtype != torch.float32:
        return False

    # Follow optional cast back + optional weight multiply
    chain = [sq_node, mean_node, add_node, rsqrt_node, mul_norm]
    if x_cast is not None:
        chain.append(x_cast)

    tail = mul_norm
    out_dt = _meta_val(tail).dtype
    if len(tail.users) == 1 and tail not in graph_out_set:
        u = next(iter(tail.users))
        if u.target == aten._to_copy.default and u.kwargs.get("device") is None and u.kwargs.get("dtype") in (torch.bfloat16, torch.float32):
            tail = u
            out_dt = u.kwargs["dtype"]
            chain.append(u)

    w_pt: Optional[PlanTensor] = None
    if len(tail.users) == 1 and tail not in graph_out_set:
        u = next(iter(tail.users))
        if u.target == aten.mul.Tensor:
            other = u.args[1] if u.args[0] is tail else u.args[0]
            if isinstance(other, fx.Node) and other in env:
                cand_w = env[other]
                if cand_w.shape == (N,) and cand_w.dtype in (torch.bfloat16, torch.float32):
                    w_pt = pb.ensure_contiguous(cand_w)
                    tail = u
                    out_dt = _meta_val(tail).dtype
                    chain.append(u)

    if out_dt not in (torch.bfloat16, torch.float32):
        return False

    x_c = pb.ensure_contiguous(x_pt)
    y_pt = pb.alloc(out_dt, x_pt.shape)
    rs_pt: Optional[PlanTensor] = None
    if save_rstd:
        rs_shape = tuple(int(d) for d in _meta_val(rsqrt_node).shape)
        rs_pt = pb.alloc(torch.float32, rs_shape)

    kname, kptx = ptx.emit_rmsnorm_fwd_ptx(
        x_c.rt_dtype, y_pt.rt_dtype, w_pt is not None, (w_pt.rt_dtype if w_pt else ""), save_rstd, N
    )
    kid = pb.sess.load_ptx(kname, 256, 1, 1, 0, kptx)
    kargs = [f"r:{x_c.rt_dtype}:{x_c.ref}"]
    if w_pt is not None:
        kargs.append(f"r:{w_pt.rt_dtype}:{w_pt.ref}")
    kargs.append(f"w:{y_pt.rt_dtype}:{y_pt.ref}")
    if rs_pt is not None:
        kargs.append(f"w:f32:{rs_pt.ref}")
    kargs.extend([f"s:i64:{M}", f"s:i64:{N}", f"s:f32:{eps}"])
    pb.launch(kid, M, 256, kargs)

    env[tail] = y_pt
    if rs_pt is not None:
        env[rsqrt_node] = rs_pt
    for cn in chain:
        consumed.add(cn)
    _GLOBAL_STATS["ew_kernels_fused"] += 1
    return True


class _CompiledBucket:
    def __init__(
        self,
        sess: AlienDeviceSession,
        plan_id: Optional[int],
        n_in: int,
        in_dtypes: List[int],
        in_torch_dtypes: List[torch.dtype],
        in_numels: List[int],
        in_shapes: List[Tuple[int, ...]],
        in_strides: List[Tuple[int, ...]],
        in_need_contig: List[bool],
        in_is_param: List[bool],
        out_specs: List[Tuple],
        constant_inputs: List[torch.Tensor],
        enable_cgraph: bool,
        dev_idx: int,
    ) -> None:
        self.sess = sess
        self.plan_id = plan_id
        self.n_in = n_in
        self.constant_inputs = tuple(constant_inputs)
        self.n_plan_in = n_in + len(self.constant_inputs)
        self.tensor_arg_indices: List[int] = list(range(n_in))
        self.int_arg_checks: List[Tuple[int, int]] = []
        self.dev_idx = dev_idx
        self.dev = torch.device("cuda", dev_idx)
        self.in_torch_dtypes = in_torch_dtypes
        self.in_shapes = in_shapes
        self.in_strides = in_strides
        self.in_need_contig = in_need_contig
        self.out_specs = out_specs
        self.n_plan_out = sum(1 for spec in out_specs if spec[0] == "plan")
        self.in_args = (RtDlPtrArg * max(1, self.n_plan_in))()
        for i in range(n_in):
            self.in_args[i].numel = in_numels[i]
            self.in_args[i].dtype = in_dtypes[i]
            self.in_args[i].flags = 0
        for i, tensor in enumerate(self.constant_inputs, start=n_in):
            self.in_args[i] = RtDlPtrArg(tensor.data_ptr(), tensor.numel(), TORCH_TO_RT_DTYPE[tensor.dtype], RT_DLPACK_ARG_STATIC)
        self.out_args = (RtDlPtrArg * max(1, self.n_plan_out))()

        # Pre-compute 256B-aligned output slab layout grouped by dtype (1 as_strided per output, 0 slices!).
        plan_dts = {spec[3] for spec in out_specs if spec[0] == "plan"}
        self._single_dt = next(iter(plan_dts)) if len(plan_dts) == 1 else None
        self._slab_views: List[Tuple[int, int, Tuple[int, ...], Tuple[int, ...]]] = []
        slab_elems = 0
        if self._single_dt is not None:
            eb = ptx.DTYPE_BYTES[TORCH_TO_RT_NAME[self._single_dt]]
            align_elems = max(1, 256 // eb)
        else:
            eb = 4
            align_elems = 64
        p_idx = 0
        total_out_bytes = 0
        for spec in out_specs:
            if spec[0] == "plan":
                _, _, shape, dt = spec
                numel = math.prod(shape) if shape else 1
                self.out_args[p_idx].numel = numel
                self.out_args[p_idx].dtype = TORCH_TO_RT_DTYPE[dt]
                self.out_args[p_idx].flags = 0
                total_out_bytes += numel * ptx.DTYPE_BYTES[TORCH_TO_RT_NAME[dt]]
                self._slab_views.append((slab_elems, slab_elems * eb, shape, _contig_strides(shape)))
                slab_elems = ((slab_elems + numel + align_elems - 1) // align_elems) * align_elems
                p_idx += 1
        self._slab_elems = slab_elems
        # Cap contiguous output slabs so giant backward graphs reuse PyTorch caching allocator blocks.
        max_slab_mb = int(os.environ.get("ALIEN_TORCH_MAX_SLAB_MB", "256"))
        self._use_slab = (
            self.n_plan_out >= 2
            and self._single_dt is not None
            and (max_slab_mb <= 0 or total_out_bytes <= (max_slab_mb << 20))
        )
        # Skip CUDA Graph staging on large dynamic-IO subgraphs where D2D copy cost dominates launch overhead.
        total_dyn_in_bytes = sum(
            in_numels[i] * ptx.DTYPE_BYTES[TORCH_TO_RT_NAME[in_torch_dtypes[i]]]
            for i in range(n_in)
            if not in_is_param[i]
        )
        cg_max_mb = int(os.environ.get("ALIEN_TORCH_CG_MAX_IO_MB", "96"))
        use_cg = enable_cgraph and (
            cg_max_mb <= 0 or (total_dyn_in_bytes + total_out_bytes) <= (cg_max_mb << 20)
        )
        self.run_flags = RT_DLPACK_RUN_ASYNC if use_cg else (RT_DLPACK_RUN_ASYNC | RT_DLPACK_RUN_NO_CGRAPH)
        self._prev_ptrs: List[int] = [0] * n_in
        self._prev_refs: List[Optional[weakref.ReferenceType]] = [None] * n_in
        self._stable_hits: List[int] = [0] * n_in
        self._dyn_indices: List[int] = list(range(n_in))
        self._static_indices: List[int] = []
        self._calls = 0

    def __del__(self) -> None:
        if getattr(self, "plan_id", None) is not None:
            try:
                self.sess.free_plan(self.plan_id)
            except Exception:
                pass
            self.plan_id = None

    def __call__(self, args: Tuple[Any, ...]) -> Any:
        t_args = tuple(args[k] for k in self.tensor_arg_indices) if len(self.tensor_arg_indices) != len(args) else args
        in_arr = self.in_args
        need_contig = self.in_need_contig
        prev_ptrs = self._prev_ptrs
        prev_refs = self._prev_refs
        keep_alive: List[torch.Tensor] = []

        if self._calls < 3:
            self._calls += 1
            stable_hits = self._stable_hits
            for i in range(self.n_in):
                t = t_args[i]
                is_param = isinstance(t, torch.nn.Parameter)
                if need_contig[i] and not t.is_contiguous():
                    t = t.contiguous()
                    keep_alive.append(t)
                ptr = t.data_ptr()
                in_arr[i].dev_ptr = ptr
                prev_obj = prev_refs[i]() if prev_refs[i] is not None else None
                same_live = (prev_obj is t and ptr == prev_ptrs[i] and not need_contig[i])
                if same_live or (self._calls == 1 and is_param and not need_contig[i]):
                    if same_live:
                        stable_hits[i] += 1
                    else:
                        prev_ptrs[i] = ptr
                    in_arr[i].flags = RT_DLPACK_ARG_STATIC
                else:
                    prev_ptrs[i] = ptr
                    stable_hits[i] = 0
                    in_arr[i].flags = 0
                prev_refs[i] = weakref.ref(t)
            if self._calls == 3:
                self._static_indices = [i for i in range(self.n_in) if stable_hits[i] >= 2 and not need_contig[i]]
                self._dyn_indices = [i for i in range(self.n_in) if i not in self._static_indices]
                for i in self._dyn_indices:
                    prev_refs[i] = None
                    in_arr[i].flags = 0
        else:
            # Verify both live object identity and data_ptr() (catches storage swaps without pinning HBM).
            for i in self._static_indices:
                t = t_args[i]
                ptr = t.data_ptr()
                prev_obj = prev_refs[i]() if prev_refs[i] is not None else None
                if ptr != prev_ptrs[i] or t is not prev_obj:
                    in_arr[i].dev_ptr = ptr
                    if ptr != prev_ptrs[i]:
                        prev_ptrs[i] = ptr
                        in_arr[i].flags = 0
                    prev_refs[i] = weakref.ref(t)
            for i in self._dyn_indices:
                t = t_args[i]
                if need_contig[i] and not t.is_contiguous():
                    t = t.contiguous()
                    keep_alive.append(t)
                in_arr[i].dev_ptr = t.data_ptr()

        out_arr = self.out_args
        results: List[torch.Tensor] = []
        if self._use_slab and self._slab_elems > 0:
            slab = torch.empty(self._slab_elems, dtype=self._single_dt, device=self.dev)
            base_ptr = slab.data_ptr()
            as_strided = slab.as_strided
            slab_views = self._slab_views
            p_idx = 0
            for spec in self.out_specs:
                kind = spec[0]
                if kind == "plan":
                    el_off, byte_off, shape, strides = slab_views[p_idx]
                    out_arr[p_idx].dev_ptr = base_ptr + byte_off
                    results.append(as_strided(shape, strides, el_off))
                    p_idx += 1
                elif kind == "plan_alias":
                    _, res_i, shape, strides, rel_off = spec
                    src = results[res_i]
                    results.append(src.as_strided(shape, strides, src.storage_offset() + rel_off))
                elif kind == "view":
                    _, src_i, shape, strides, rel_off = spec
                    src = t_args[src_i]
                    results.append(src.as_strided(shape, strides, src.storage_offset() + rel_off))
                else:
                    _, src_i, shape, _ = spec
                    results.append(t_args[src_i].reshape(shape))
        else:
            dev = self.dev
            p_idx = 0
            for spec in self.out_specs:
                kind = spec[0]
                if kind == "plan":
                    _, _, shape, dt = spec
                    t_out = torch.empty(shape, dtype=dt, device=dev)
                    out_arr[p_idx].dev_ptr = t_out.data_ptr()
                    results.append(t_out)
                    p_idx += 1
                elif kind == "plan_alias":
                    _, res_i, shape, strides, rel_off = spec
                    src = results[res_i]
                    results.append(src.as_strided(shape, strides, src.storage_offset() + rel_off))
                elif kind == "view":
                    _, src_i, shape, strides, rel_off = spec
                    src = t_args[src_i]
                    results.append(src.as_strided(shape, strides, src.storage_offset() + rel_off))
                else:
                    _, src_i, shape, _ = spec
                    results.append(t_args[src_i].reshape(shape))

        if self.plan_id is not None and self.n_plan_out > 0:
            if self.constant_inputs:
                stream = torch.cuda.current_stream(self.dev_idx)
                for tensor in self.constant_inputs:
                    tensor.record_stream(stream)
                cu_stream = stream.cuda_stream
            else:
                cu_stream = torch._C._cuda_getCurrentRawStream(self.dev_idx)
            if self._calls <= 1:
                # Release idle PyTorch CachingAllocator blocks before first-run CUDA Graph capture.
                if torch.cuda.memory_reserved(self.dev_idx) - torch.cuda.memory_allocated(self.dev_idx) > (256 << 20):
                    torch.cuda.empty_cache()
            try:
                self.sess.run_plan_ptrs(
                    self.plan_id, cu_stream, in_arr, self.n_plan_in, out_arr, self.n_plan_out, self.run_flags
                )
            except RuntimeError as exc:
                if "ERR_OOM" in str(exc) or "allocation failed" in str(exc):
                    torch.cuda.empty_cache()
                    self.sess.run_plan_ptrs(
                        self.plan_id, cu_stream, in_arr, self.n_plan_in, out_arr, self.n_plan_out, self.run_flags
                    )
                else:
                    raise
        return results[0] if len(results) == 1 else tuple(results)


class AlienSubgraphModule(torch.nn.Module):
    """Shape-bucketed compiled Alien subgraph embedded in a partitioned FX GraphModule."""

    def __init__(self, gm: fx.GraphModule, cfg: AlienBackendConfig) -> None:
        super().__init__()
        self.gm = gm
        self.cfg = cfg
        self._buckets: Dict[Tuple, _CompiledBucket] = {}
        self._last_bucket: Optional[_CompiledBucket] = None
        self._last_n_in: int = -1
        self._eager_fallback = False
        self._has_hstu = any(_is_plan_hstu(n) for n in gm.graph.nodes if n.op == "call_function")
        _GLOBAL_STATS["subgraphs_compiled"] += 1

    def _compile_bucket(self, args: Tuple[Any, ...]) -> _CompiledBucket:
        tensor_arg_indices = [i for i, a in enumerate(args) if isinstance(a, torch.Tensor)]
        int_arg_checks = [(i, int(a)) for i, a in enumerate(args) if isinstance(a, int)]
        dev = args[tensor_arg_indices[0]].device
        dev_idx = dev.index if dev.index is not None else torch.cuda.current_device()
        sess = get_session(dev)
        sess.sync_tf32(bool(torch.backends.cuda.matmul.allow_tf32))

        placeholders = [n for n in self.gm.graph.nodes if n.op == "placeholder"]
        need_reprop = any(
            isinstance(a, int)
            or not isinstance(_meta_val(ph), torch.Tensor)
            or any(not isinstance(s, int) for s in _meta_val(ph).shape)
            or tuple(_meta_val(ph).shape) != tuple(a.shape)
            for ph, a in zip(placeholders, args)
        )
        if need_reprop:
            with FakeTensorMode() as fake_mode:
                fake_args = [fake_mode.from_tensor(a) if isinstance(a, torch.Tensor) else a for a in args]
                ShapeProp(self.gm).propagate(*fake_args)
                for n in self.gm.graph.nodes:
                    tm = n.meta.get("tensor_meta")
                    if tm is not None and isinstance(getattr(tm, "shape", None), torch.Size):
                        n.meta["val"] = fake_mode.from_tensor(
                            torch.empty(tm.shape, dtype=tm.dtype, device="meta")
                        )
                    elif isinstance(tm, (tuple, list)):
                        n.meta["val"] = tuple(
                            fake_mode.from_tensor(torch.empty(it.shape, dtype=it.dtype, device="meta"))
                            if (it is not None and isinstance(getattr(it, "shape", None), torch.Size)) else None
                            for it in tm
                        )
        pb = PlanBuilder(sess, len(tensor_arg_indices))
        env: Dict[fx.Node, PlanTensor] = {}
        tuple_env: Dict[fx.Node, Tuple[Optional[PlanTensor], ...]] = {}
        int_env: Dict[fx.Node, int] = {}
        in_dtypes: List[int] = []
        in_torch_dtypes: List[torch.dtype] = []
        in_numels: List[int] = []
        in_shapes: List[Tuple[int, ...]] = []
        in_strides: List[Tuple[int, ...]] = []
        in_need_contig: List[bool] = []
        in_is_param: List[bool] = []
        p_slot = 0
        for ph, val in zip(placeholders, args):
            if not isinstance(val, torch.Tensor):
                if isinstance(val, int):
                    int_env[ph] = int(val)
                continue
            tensor = val
            sh = tuple(int(d) for d in tensor.shape)
            st = tuple(int(s) for s in tensor.stride())
            is_contig = tensor.is_contiguous()
            is_2d_t = (len(sh) == 2 and st == (1, sh[0]))
            is_3d_t = (len(sh) == 3 and st == (sh[1] * sh[2], 1, sh[1]))
            if is_contig or is_2d_t or is_3d_t:
                env[ph] = PlanTensor(f"p:{p_slot}", sh, st, 0, tensor.dtype)
                in_need_contig.append(False)
            else:
                env[ph] = PlanTensor(f"p:{p_slot}", sh, _contig_strides(sh), 0, tensor.dtype)
                in_need_contig.append(True)
            in_dtypes.append(TORCH_TO_RT_DTYPE[tensor.dtype])
            in_torch_dtypes.append(tensor.dtype)
            in_numels.append(tensor.numel())
            in_shapes.append(sh)
            in_strides.append(st)
            in_is_param.append(isinstance(tensor, torch.nn.Parameter))
            p_slot += 1

        nodes = [n for n in self.gm.graph.nodes if n.op == "call_function"]
        out_node = next(n for n in self.gm.graph.nodes if n.op == "output")
        raw_outs = out_node.args[0]
        single_out = isinstance(raw_outs, fx.Node)
        out_list: List[fx.Node] = [raw_outs] if single_out else list(raw_outs)
        graph_out_set = set(out_list)

        consumed: Set[fx.Node] = set()
        i = 0
        while i < len(nodes):
            n = nodes[i]
            if n in consumed:
                i += 1
                continue
            if n.target in _VIEW_OPS or n.target in _LAYOUT_OPS:
                _lower_view_or_layout(pb, n, env, int_env)
                i += 1
                continue
            if n.target in (aten.mm.default, aten.addmm.default, aten.bmm.default):
                _lower_gemm_like(pb, n, env, consumed, self.cfg.enable_gemm_epilogue, graph_out_set)
                i += 1
                continue
            if _try_lower_rmsnorm(pb, n, env, consumed, graph_out_set):
                i += 1
                continue
            if _is_ew_node(n):
                if not self.cfg.enable_ew_fusion:
                    _lower_ew_group(pb, [n], env, [n], int_env)
                    i += 1
                    continue
                group: List[fx.Node] = [n]
                group_shape = tuple(int(d) for d in _meta_val(n).shape)
                ext_inputs: Set[fx.Node] = {a for a in n.all_input_nodes if a not in group and a not in int_env}
                j = i + 1
                while j < len(nodes):
                    cand = nodes[j]
                    if cand in consumed or not _is_ew_node(cand):
                        break
                    cand_shape = tuple(int(d) for d in _meta_val(cand).shape)
                    if cand_shape != group_shape:
                        break
                    new_ext = ext_inputs | {a for a in cand.all_input_nodes if a not in group and a is not cand and a not in int_env}
                    if len(new_ext) + len(group) + 2 > 44:
                        break
                    group.append(cand)
                    ext_inputs = new_ext
                    j += 1
                group_set = set(group)
                ext_outs = [
                    gn for gn in group
                    if gn in graph_out_set or any(u not in group_set for u in gn.users)
                ]
                if not ext_outs:
                    ext_outs = [group[-1]]
                _lower_ew_group(pb, group, env, ext_outs, int_env)
                i = j
                continue
            _lower_special_op(pb, n, env, tuple_env, int_env)
            i += 1

        out_specs: List[Tuple] = []
        plan_out_regs: List[int] = []
        reg_to_res_idx: Dict[int, int] = {}
        for onode in out_list:
            pt = env[onode]
            if pt.ref.startswith("p:"):
                in_i = int(pt.ref[2:])
                in_is_contig = (in_strides[in_i] == _contig_strides(in_shapes[in_i]))
                if pt.is_contiguous and pt.numel == in_numels[in_i] and in_is_contig and not in_need_contig[in_i]:
                    out_specs.append(("input", in_i, pt.shape, pt.dtype))
                elif not in_need_contig[in_i]:
                    out_specs.append(("view", in_i, pt.shape, pt.strides, pt.offset))
                elif pt.shape == in_shapes[in_i] and pt.is_contiguous and pt.numel == in_numels[in_i]:
                    # An identity on a normalized input is still an alias of
                    # the actual input, not an allocation produced by the plan.
                    out_specs.append(("view", in_i, pt.shape, in_strides[in_i], 0))
                else:
                    cpt = pb.ensure_contiguous(pt)
                    if cpt.ref.startswith("p:"):
                        cpt = pb.clone_tensor(cpt)
                    reg_i = int(cpt.ref[2:])
                    if reg_i in reg_to_res_idx:
                        out_specs.append(("plan_alias", reg_to_res_idx[reg_i], cpt.shape, cpt.strides, 0))
                    else:
                        p_idx = len(plan_out_regs)
                        plan_out_regs.append(reg_i)
                        reg_to_res_idx[reg_i] = len(out_specs)
                        out_specs.append(("plan", p_idx, cpt.shape, cpt.dtype))
            else:
                raw_reg = int(pt.ref[2:])
                if raw_reg in reg_to_res_idx:
                    out_specs.append(("plan_alias", reg_to_res_idx[raw_reg], pt.shape, pt.strides, pt.offset))
                else:
                    cpt = pb.ensure_contiguous(pt)
                    reg_i = int(cpt.ref[2:])
                    if reg_i in reg_to_res_idx:
                        out_specs.append(("plan_alias", reg_to_res_idx[reg_i], cpt.shape, cpt.strides, 0))
                    else:
                        p_idx = len(plan_out_regs)
                        plan_out_regs.append(reg_i)
                        reg_to_res_idx[reg_i] = len(out_specs)
                        out_specs.append(("plan", p_idx, cpt.shape, cpt.dtype))

        plan_id: Optional[int] = None
        if plan_out_regs and pb.ops:
            plan_inline = pb.build_plan_inline(plan_out_regs)
            plan_id = sess.create_plan(plan_inline)
            _GLOBAL_STATS["plans_built"] += 1

        bucket = _CompiledBucket(
            sess=sess,
            plan_id=plan_id,
            n_in=len(tensor_arg_indices),
            in_dtypes=in_dtypes,
            in_torch_dtypes=in_torch_dtypes,
            in_numels=in_numels,
            in_shapes=in_shapes,
            in_strides=in_strides,
            in_need_contig=in_need_contig,
            in_is_param=in_is_param,
            out_specs=out_specs,
            constant_inputs=pb.constant_inputs,
            enable_cgraph=self.cfg.enable_cgraph,
            dev_idx=dev_idx,
        )
        bucket.tensor_arg_indices = tensor_arg_indices
        bucket.int_arg_checks = int_arg_checks
        return bucket

    def forward(self, *args: Any) -> Any:
        if self._eager_fallback or not args:
            return self.gm(*args)
        # The plan binds raw pointers, which cannot encode PyTorch's lazy neg bit.
        # The standalone HSTU adapter resolves it without changing input aliases.
        if self._has_hstu and any(isinstance(a, torch.Tensor) and a.is_neg() for a in args):
            return self.gm(*args)
        # External capture must not use Alien's pooled runtime or publish a
        # bucket containing graph-private constants. The eager adapter uses
        # PyTorch kernels in that case, for both cold and warmed buckets.
        if self._has_hstu:
            first_tensor = next((a for a in args if isinstance(a, torch.Tensor)), None)
            if first_tensor is not None and first_tensor.is_cuda:
                with torch.cuda.device(first_tensor.device):
                    if torch.cuda.is_current_stream_capturing():
                        return self.gm(*args)
        b = self._last_bucket
        if b is not None and len(args) == self._last_n_in:
            ok = True
            for idx, exp_v in b.int_arg_checks:
                if args[idx] != exp_v:
                    ok = False
                    break
            if ok:
                t_idx = b.tensor_arg_indices
                dev_i = b.dev_idx
                in_dts = b.in_torch_dtypes
                for i in b._dyn_indices:
                    a = args[t_idx[i]]
                    if (
                        not isinstance(a, torch.Tensor)
                        or not a.is_cuda
                        or a.get_device() != dev_i
                        or a.dtype != in_dts[i]
                        or a.shape != b.in_shapes[i]
                        or a.stride() != b.in_strides[i]
                    ):
                        ok = False
                        break
            if ok:
                t_idx = b.tensor_arg_indices
                dev_i = b.dev_idx
                in_dts = b.in_torch_dtypes
                prev_refs = b._prev_refs
                prev_ptrs = b._prev_ptrs
                for i in b._static_indices:
                    a = args[t_idx[i]]
                    ref = prev_refs[i]
                    if ref is not None and a is ref() and a.data_ptr() == prev_ptrs[i] and a.dtype == in_dts[i] and a.shape == b.in_shapes[i] and a.stride() == b.in_strides[i]:
                        continue
                    if (
                        not isinstance(a, torch.Tensor)
                        or not a.is_cuda
                        or a.get_device() != dev_i
                        or a.dtype != in_dts[i]
                        or a.shape != b.in_shapes[i]
                        or a.stride() != b.in_strides[i]
                    ):
                        ok = False
                        break
            if ok:
                _GLOBAL_STATS["plans_reused"] += 1
                return b(args)

        key = tuple(
            (a.get_device(), a.dtype, a.shape, a.stride()) if isinstance(a, torch.Tensor) else ("int", a)
            for a in args
        )
        bucket = self._buckets.get(key)
        if bucket is None:
            if not all((isinstance(a, torch.Tensor) and a.is_cuda) or isinstance(a, int) for a in args):
                return self.gm(*args)
            t_devs = {a.get_device() for a in args if isinstance(a, torch.Tensor)}
            if len(t_devs) != 1:
                return self.gm(*args)
            try:
                bucket = self._compile_bucket(args)
                self._buckets[key] = bucket
            except Exception:
                _GLOBAL_STATS["fallbacks"] += 1
                if self.cfg.debug_fallback_raise:
                    raise
                self._eager_fallback = True
                return self.gm(*args)
        else:
            _GLOBAL_STATS["plans_reused"] += 1
        self._last_bucket = bucket
        self._last_n_in = len(args)
        return bucket(args)


# ---------------------------------------------------------------------------
# Public torch.compile Backend Entrypoint
# ---------------------------------------------------------------------------

def _build_decompositions() -> Dict[Any, Callable]:
    decomps = dict(core_aten_decompositions())
    # Decompose high-level ops commonly seen in RecSys/MLP/Transformer graphs into Core ATen.
    extra = get_decompositions([
        aten.binary_cross_entropy_with_logits.default,
        aten.binary_cross_entropy.default,
        aten.hardsigmoid.default,
        aten.hardswish.default,
        aten.mish.default,
        aten.elu.default,
        aten.elu_backward.default,
        aten.mse_loss.default,
        aten.smooth_l1_loss.default,
        aten.huber_loss.default,
        aten.dropout.default,
        aten.linalg_vector_norm.default,
    ])
    decomps.update(extra)
    # Keep native_layer_norm, _softmax, _log_softmax, addmm, mm, bmm, gelu intact for fused kernels!
    for keep in (
        aten.native_layer_norm.default,
        aten.native_layer_norm_backward.default,
        aten._softmax.default,
        aten._log_softmax.default,
        aten._softmax_backward_data.default,
        aten.addmm.default,
        aten.mm.default,
        aten.bmm.default,
        aten.gelu.default,
        aten.gelu_backward.default,
        aten.silu.default,
        aten.silu_backward.default,
        aten.sigmoid.default,
        aten.sigmoid_backward.default,
        aten.tanh.default,
        aten.tanh_backward.default,
        aten.relu.default,
        aten.threshold_backward.default,
        aten.embedding.default,
    ):
        decomps.pop(keep, None)
    return decomps


_FRESH_ALLOC_OPS = {
    aten.empty.memory_format,
    aten.empty_strided.default,
    aten.empty_permuted.default,
    aten.empty_like.default,
    aten.zeros.default,
    aten.zeros_like.default,
    aten.ones.default,
    aten.ones_like.default,
    aten.full.default,
    aten.full_like.default,
    aten.new_empty.default,
    aten.new_zeros.default,
    aten.new_full.default,
}

_SINGLE_VIEW_OPS = {
    aten.view.default,
    aten._unsafe_view.default,
    aten.reshape.default,
    aten.as_strided.default,
    aten.unsqueeze.default,
    aten.squeeze.default,
    aten.squeeze.dim,
    aten.squeeze.dims,
}


def _is_dead_fresh_buffer(node: fx.Node, consumer: fx.Node, fused_gm: fx.GraphModule) -> bool:
    """True iff `node` is backed by a proven fresh allocation exclusively consumed by `consumer`."""
    cur = node
    seen: Set[fx.Node] = set()
    while cur not in seen:
        seen.add(cur)
        if len(cur.users) != 1:
            return False
        if cur.op != "call_function":
            return False
        if cur.target in _FRESH_ALLOC_OPS:
            return True
        if cur.target in _SINGLE_VIEW_OPS and cur.args and isinstance(cur.args[0], fx.Node):
            cur = cur.args[0]
            continue
        return False
    return False


def _count_fx_nodes(obj: Any, counts: Dict[fx.Node, int]) -> None:
    if isinstance(obj, fx.Node):
        counts[obj] = counts.get(obj, 0) + 1
    elif isinstance(obj, (list, tuple)):
        for x in obj:
            _count_fx_nodes(x, counts)
    elif isinstance(obj, dict):
        for v in obj.values():
            _count_fx_nodes(v, counts)


class _FastTritonKernelModule(torch.nn.Module):
    """Pre-resolved low-overhead runner for PyTorch triton_kernel_wrapper_{functional,mutation}.

    Eliminates per-call `user_defined_kernel_grid_fn_code` + `exec()` overhead (~1.3-3.0ms/call)
    and elides provably-dead `tensors_to_clone` DtoD copies while preserving exact semantics.
    """

    def __init__(
        self,
        kernel: Any,
        constant_args: Dict[str, Any],
        grid_fn: Any,
        arg_names: Tuple[str, ...],
        launch_kwargs: Tuple[str, ...],
        is_functional: bool,
        tensors_to_clone: Tuple[str, ...],
        inplace_keys: Set[str],
        has_tensor_bases: bool,
        dyn_grid_matcher: Optional[Callable] = None,
    ) -> None:
        super().__init__()
        self._kernel = kernel
        self._const_args = dict(constant_args)
        self._grid_fn = grid_fn
        self._dyn_grid_matcher = dyn_grid_matcher
        self._arg_names = arg_names
        self._launch_kwargs = set(launch_kwargs)
        self._is_functional = is_functional
        self._tensors_to_clone = tensors_to_clone
        self._inplace_keys = inplace_keys
        self._has_tensor_bases = has_tensor_bases

        # Pre-compute positional arg extraction plan once at compile time.
        self._pos_plan: List[Tuple[bool, str, Any]] = []  # (is_kw, name, const_val)
        consumed_const: Set[str] = set()
        consumed_kw: Set[str] = set()
        for name in arg_names:
            if name in self._launch_kwargs:
                break
            if name in self._const_args:
                self._pos_plan.append((False, name, self._const_args[name]))
                consumed_const.add(name)
            else:
                self._pos_plan.append((True, name, None))
                consumed_kw.add(name)
        self._pos_kw_set = consumed_kw
        self._rem_const = {k: v for k, v in self._const_args.items() if k not in consumed_const}

        # Direct Autotuner config cache (public JITFunction launch API; never retries post-launch exceptions).
        _inner_fn = getattr(kernel, "fn", None)
        self._is_autotuner = (
            hasattr(kernel, "configs")
            and _inner_fn is not None
            and hasattr(_inner_fn, "__getitem__")
            and hasattr(kernel, "keys")
            and hasattr(kernel, "cache")
            and not getattr(kernel, "pre_hook", None)
            and not getattr(kernel, "post_hook", None)
            and not getattr(kernel, "reset_to_zero", None)
        )
        self._auto_keys: Tuple[str, ...] = tuple(getattr(kernel, "keys", ())) if self._is_autotuner else ()
        self._cfg_cache: Dict[Tuple, Tuple[Any, Dict[str, Any]]] = {}

    def forward(
        self,
        kwargs: Dict[str, Any],
        tensor_bases: Optional[Dict[str, torch.Tensor]] = None,
        dyn_grid: Optional[List[Any]] = None,
    ) -> Any:
        if self._is_functional:
            if (
                self._inplace_keys
                and not self._has_tensor_bases
                and not tensor_bases
                and all(
                    (k in self._inplace_keys)
                    or (isinstance(kwargs.get(k), torch.Tensor) and kwargs[k].is_contiguous())
                    for k in self._tensors_to_clone
                )
            ):
                run_kw = {
                    k: (v if k in self._inplace_keys else (v.clone() if k in self._tensors_to_clone else v))
                    for k, v in kwargs.items()
                }
            else:
                from torch._higher_order_ops.user_kernel_hop import clone_mutated_arg
                run_kw = {
                    k: (
                        v
                        if k in self._inplace_keys
                        else (clone_mutated_arg(k, v, tensor_bases) if k in self._tensors_to_clone else v)
                    )
                    for k, v in kwargs.items()
                }
        else:
            run_kw = kwargs

        if dyn_grid is not None:
            if len(dyn_grid) == 1:
                grid_fn = dyn_grid[0]
            else:
                matcher = self._dyn_grid_matcher
                grid_fn = lambda meta, _dg=dyn_grid, _m=matcher: _dg[_m(meta)]
        else:
            grid_fn = self._grid_fn

        pos_args: List[Any] = []
        rem_kw: Dict[str, Any] = {}
        pos_kw_set = self._pos_kw_set
        for is_kw, name, cval in self._pos_plan:
            if is_kw:
                if name in run_kw:
                    pos_args.append(run_kw[name])
                else:
                    break
            else:
                pos_args.append(cval)
        n_pos_taken = len(pos_args)
        if n_pos_taken == len(self._pos_plan):
            for k, v in run_kw.items():
                if k not in pos_kw_set:
                    rem_kw[k] = v
            rem_const = self._rem_const
        else:
            taken_names = {self._pos_plan[i][1] for i in range(n_pos_taken)}
            for k, v in run_kw.items():
                if k not in taken_names:
                    rem_kw[k] = v
            rem_const = {k: v for k, v in self._const_args.items() if k not in taken_names}

        if self._is_autotuner and len(self._kernel.configs) > 1:
            all_named = {**self._const_args, **run_kw}
            # Match Autotuner key exactly (including device index so configs never cross GPUs).
            if all(ak in all_named for ak in self._auto_keys):
                auto_key_parts: List[Any] = [all_named[ak] for ak in self._auto_keys]
                devs: List[Any] = []
                for name in self._arg_names:
                    v = all_named.get(name)
                    if hasattr(v, "dtype"):
                        auto_key_parts.append(str(v.dtype))
                        if isinstance(v, torch.Tensor) and v.is_cuda:
                            devs.append(v.get_device())
                auto_key = tuple(auto_key_parts)
                ckey = (auto_key, tuple(devs), torch.cuda.current_device() if torch.cuda.is_available() else -1)
                hit = self._cfg_cache.get(ckey)
                if hit is not None:
                    _, cfg_kw = hit
                    merged_meta = {**all_named, **cfg_kw}
                    g = grid_fn(merged_meta) if callable(grid_fn) else grid_fn
                    merged_kw = {**rem_const, **rem_kw, **cfg_kw}
                    self._kernel.fn[g](*pos_args, **merged_kw)
                else:
                    self._kernel[grid_fn](*pos_args, **rem_kw, **rem_const)
                    best_cfg = self._kernel.cache.get(auto_key)
                    if best_cfg is not None and not getattr(best_cfg, "pre_hook", None):
                        try:
                            cfg_kw = dict(best_cfg.all_kwargs())
                            pos_taken_names = {self._pos_plan[i][1] for i in range(n_pos_taken)}
                            if not any(ck in pos_taken_names for ck in cfg_kw):
                                self._cfg_cache[ckey] = (best_cfg, cfg_kw)
                        except Exception:
                            pass
            else:
                self._kernel[grid_fn](*pos_args, **rem_kw, **rem_const)
        else:
            self._kernel[grid_fn](*pos_args, **rem_kw, **rem_const)

        if self._is_functional:
            return {k: run_kw[k] for k in self._tensors_to_clone}
        return None


def _has_fx_node(obj: Any) -> bool:
    if isinstance(obj, fx.Node):
        return True
    if isinstance(obj, (list, tuple)):
        return any(_has_fx_node(x) for x in obj)
    if isinstance(obj, dict):
        return any(_has_fx_node(v) for v in obj.values())
    return False


def _rewrite_triton_wrappers(fused_gm: fx.GraphModule) -> None:
    """Replaces triton_kernel_wrapper_{functional,mutation} nodes with pre-resolved fast runners."""
    if os.environ.get("ALIEN_FAST_TRITON_WRAP", "1") == "0":
        return
    try:
        from torch._higher_order_ops.triton_kernel_wrap import (
            kernel_side_table,
            triton_kernel_wrapper_functional,
            triton_kernel_wrapper_mutation,
        )
    except Exception:
        return

    count = 0
    for node in list(fused_gm.graph.nodes):
        if node.op != "call_function":
            continue
        is_func = (node.target is triton_kernel_wrapper_functional)
        is_mut = (node.target is triton_kernel_wrapper_mutation)
        if not (is_func or is_mut):
            continue
        kw = node.kwargs
        if kw.get("tma_descriptor_metadata"):
            continue
        try:
            kernel = kernel_side_table.get_kernel(kw["kernel_idx"])
            const_args = kernel_side_table.get_constant_args(kw["constant_args_idx"])
            grid = kw["grid"]
            grid_is_dyn = _has_fx_node(grid)
            dyn_matcher: Optional[Callable] = None
            grid_fn: Any = None
            if grid_is_dyn:
                if len(grid) > 1:
                    if not (hasattr(kernel, "fn") and hasattr(kernel, "configs")):
                        continue
                    # Compile a static config-index matcher ONCE (maps config dict -> index 0..len(grid)-1).
                    from torch._inductor.codegen.wrapper import user_defined_kernel_grid_fn_code
                    idx_grids = [(i,) for i in range(len(grid))]
                    fn_name, code = user_defined_kernel_grid_fn_code(
                        kernel.fn.__name__, kernel.configs, idx_grids
                    )
                    ns: Dict[str, Any] = {}
                    exec(code, ns)
                    idx_fn = ns[fn_name]
                    dyn_matcher = lambda cfg_d, _f=idx_fn: _f(cfg_d)[0]
            else:
                if len(grid) == 1:
                    grid_fn = grid[0]
                else:
                    if not (hasattr(kernel, "fn") and hasattr(kernel, "configs")):
                        continue
                    from torch._inductor.codegen.wrapper import user_defined_kernel_grid_fn_code
                    fn_name, code = user_defined_kernel_grid_fn_code(
                        kernel.fn.__name__, kernel.configs, grid
                    )
                    ns = {}
                    exec(code, ns)
                    grid_fn = ns[fn_name]
            arg_names = tuple(kernel.arg_names)
            launch_kw = tuple(kw.get("launch_kwargs") or ())
            tensors_to_clone = tuple(kw.get("tensors_to_clone") or ()) if is_func else ()
            t_bases = kw.get("tensor_bases")
            has_bases = bool(t_bases)
            call_kwargs = kw["kwargs"]
            inplace_keys: Set[str] = set()
            if is_func and isinstance(call_kwargs, dict):
                # Count EVERY FX reference across kwargs, tensor_bases, and grid so aliased buffers are never elided.
                node_occ: Dict[fx.Node, int] = {}
                _count_fx_nodes(call_kwargs, node_occ)
                _count_fx_nodes(t_bases, node_occ)
                _count_fx_nodes(grid, node_occ)
                base_dict = t_bases if isinstance(t_bases, dict) else {}
                for ck in tensors_to_clone:
                    v = call_kwargs.get(ck)
                    if not isinstance(v, fx.Node) or node_occ.get(v, 0) != 1:
                        continue
                    if ck in base_dict:
                        bnode = base_dict[ck]
                        # Safe to elide base clone iff bnode appears ONLY in t_bases[ck] (occ==1),
                        # is a proven fresh alloc whose only users are {v, node}, and v is its exclusive view.
                        if (
                            isinstance(bnode, fx.Node)
                            and node_occ.get(bnode, 0) == 1
                            and bnode.op == "call_function"
                            and bnode.target in _FRESH_ALLOC_OPS
                            and len(v.users) == 1
                            and v.op == "call_function"
                            and v.target in _SINGLE_VIEW_OPS
                            and v.args
                            and v.args[0] is bnode
                            and set(bnode.users.keys()) <= {v, node}
                        ):
                            inplace_keys.add(ck)
                    elif _is_dead_fresh_buffer(v, node, fused_gm):
                        inplace_keys.add(ck)

            mod_name = f"_alien_fast_triton_{count}"
            runner = _FastTritonKernelModule(
                kernel=kernel,
                constant_args=const_args,
                grid_fn=grid_fn,
                arg_names=arg_names,
                launch_kwargs=launch_kw,
                is_functional=is_func,
                tensors_to_clone=tensors_to_clone,
                inplace_keys=inplace_keys,
                has_tensor_bases=has_bases,
                dyn_grid_matcher=dyn_matcher,
            )
        except Exception:
            continue
        # Commit graph mutation only after all setup succeeded cleanly.
        count += 1
        setattr(fused_gm, mod_name, runner)
        with fused_gm.graph.inserting_before(node):
            if grid_is_dyn:
                new_n = fused_gm.graph.call_module(
                    mod_name, args=(call_kwargs, t_bases if has_bases else None, grid)
                )
            elif has_bases:
                new_n = fused_gm.graph.call_module(mod_name, args=(call_kwargs, t_bases))
            else:
                new_n = fused_gm.graph.call_module(mod_name, args=(call_kwargs,))
            new_n.meta = dict(node.meta)
        node.replace_all_uses_with(new_n)
        fused_gm.graph.erase_node(node)


def _is_plan_hstu(node):
    return (node.target in (_DENSE_ATTENTION, _DENSE_ATTENTION_BACKWARD)
            and type(node.args[-2]) is int and node.args[-2] >= 2 and node.args[-1] == 1)


def _lower_hstu_in_plan(pb, node, env):
    backward = node.target is _DENSE_ATTENTION_BACKWARD
    scale, norm, mode, norm_at = node.args[-4:]
    q, k, v = (env[n] for n in node.args[int(backward):int(backward) + 3])
    b, h, lq, d = q.shape
    _, hk, lk, _ = k.shape

    def pack(t):
        b, h, l, d = t.shape
        sb, sh, sl, sd = t.strides
        p = PlanTensor(t.ref, (b, l, h, d), (sb, sl, sh, sd), t.offset, t.dtype)
        p = _jagged.pack_plan_bf16(pb, p)
        return PlanTensor(p.ref, (b * l, h, d), (h * d, d, 1), p.offset, p.dtype)

    def unpack(t):
        _, ht, d = t.shape
        l = t.shape[0] // b
        return PlanTensor(t.ref, (b, ht, l, d), (l * ht * d, d, ht * d, 1), t.offset, t.dtype)

    def offsets(l):
        key = (b, l)
        if key not in pb.jagged_offsets:
            device = torch.device("cuda", pb.sess.device_id)
            with torch.cuda.device(device):
                pb.jagged_offsets[key] = pb.constant_input(_jagged._offsets(b, l, device))
        return pb.jagged_offsets[key]

    pq, pk, pv = (pack(t) for t in (q, k, v))
    cuq, cuk = offsets(lq), offsets(lk)
    args = (pq, pk, pv)
    if backward:
        args += (pack(env[node.args[0]]), pq, env[node.args[5]])
    outputs = _jagged.emit_attention(pb, (*args, cuq, cuk), b, h, hk, lq, lk, d,
                                     scale, norm, mode, norm_at, backward)
    if backward:
        return tuple(unpack(t) for t in outputs)
    return unpack(outputs[0]), outputs[1]


# ---------------------------------------------------------------------------
# Dense attention recognition and jagged custom-op lowering.
# ---------------------------------------------------------------------------

_SDPA = torch.nn.functional.scaled_dot_product_attention
_FLASH = aten._scaled_dot_product_flash_attention.default
_EFFICIENT = aten._scaled_dot_product_efficient_attention.default
_FLASH_BWD = aten._scaled_dot_product_flash_attention_backward.default
_EFFICIENT_BWD = aten._scaled_dot_product_efficient_attention_backward.default
_MATMUL = (operator.matmul, torch.matmul, aten.matmul.default, "matmul")
_MUL = (operator.mul, torch.mul, aten.mul.Tensor, aten.mul.Scalar, "mul")


def _fx_value(arg):
    if isinstance(arg, fx.Node):
        return arg.meta.get("val", arg.meta.get("example_value"))
    return arg


def _static_tensor(arg, rank, dtype=None):
    t = _fx_value(arg)
    if (isinstance(t, torch.Tensor) and t.ndim == rank and t.layout == torch.strided
            and t.is_cuda and (dtype is None or t.dtype == dtype)
            and all(type(s) is int and s > 0 for s in t.shape)):
        return t
    return None


def _attention_shape(q, k, v, causal, gqa):
    q, k, v = (_static_tensor(x, 4, torch.bfloat16) for x in (q, k, v))
    if q is None or k is None or v is None or not (q.device == k.device == v.device):
        return None
    b, h, l, d = q.shape
    bk, hk, lk, dk = k.shape
    if (d not in (32, 64, 128) or d != dk or k.shape != v.shape or b != bk
            or (causal and l != lk) or (h != hk and (not gqa or h % hk))
            or b * max(l, lk) >= 2 ** 31 or b * h >= 2 ** 31 or (max(l, lk) + 31) // 32 > 65535
            or not _supports_jagged_ptx(q.device)):
        return None
    return q.shape


def _supports_jagged_ptx(device):
    return torch.version.hip is None and torch.cuda.get_device_capability(device) >= (8, 0)


def _float32_literal(x):
    return type(x) in (float, int) and -3.402823466e38 <= x <= 3.402823466e38


def _bind_fx(n, names, defaults=()):
    values = dict(defaults)
    if len(n.args) > len(names) or any(k not in names for k in n.kwargs):
        return None
    values.update(n.kwargs)
    values.update(zip(names, n.args))
    return tuple(values.get(name) for name in names)


def _op_args(n):
    schema_args = n.target._schema.arguments
    return _bind_fx(n, [a.name for a in schema_args],
                    [(a.name, a.default_value) for a in schema_args if a.has_default_value()])


def _call(n, targets):
    return isinstance(n, fx.Node) and n.op in ("call_function", "call_method") and n.target in targets


def _unscale(n):
    if _call(n, _MUL) and len(n.args) == 2 and not n.kwargs:
        a, b = n.args
        if isinstance(a, fx.Node) and _float32_literal(b):
            return a, float(b), True
        if isinstance(b, fx.Node) and _float32_literal(a):
            return b, float(a), True
    return n, 1.0, False


def _causal_tril_mask(mask, q, k):
    # Only fuse a mask whose values are proved by the graph, not a mask input
    # that happened to be triangular in an example or on one iteration.
    if not _call(mask, (torch.tril, aten.tril.default, "tril")):
        return False
    args = _bind_fx(mask, ("input", "diagonal"), (("diagonal", 0),))
    if not args or type(args[1]) is not int or args[1] != 0:
        return False
    base = args[0]
    if not _call(base, (torch.ones, aten.ones.default)):
        return False
    t = _fx_value(base)
    return (isinstance(t, torch.Tensor) and t.dtype == torch.bool
            and t.device == q.device and 2 <= t.ndim <= q.ndim
            and all(type(s) is int and s == 1 for s in t.shape[:-2])
            and tuple(t.shape[-2:]) == (q.shape[2], k.shape[2]))


def _match_hstu(node):
    mm, norm, post = _unscale(node)
    if not _call(mm, _MATMUL) or len(mm.args) != 2 or mm.kwargs:
        return None
    if post and len(mm.users) > 1:
        # Leave the scalar multiply in FX if the unscaled matmul is also live.
        return None
    p, v = mm.args
    p, pre_norm, pre = _unscale(p)
    if pre and post:
        return None
    mask = None
    if _call(p, (torch.where, aten.where.ScalarOther)):
        if len(p.args) != 3 or p.kwargs or type(p.args[2]) not in (int, float) or p.args[2] != 0:
            return None
        mask, p, _ = p.args
    if not _call(p, (torch.nn.functional.silu, aten.silu.default)) or len(p.args) != 1:
        return None
    if set(p.kwargs) - {"inplace"} or p.kwargs.get("inplace", False) is not False:
        return None
    mm_qk, scale, _ = _unscale(p.args[0])
    if not _call(mm_qk, _MATMUL) or len(mm_qk.args) != 2 or mm_qk.kwargs:
        return None
    q, kt = mm_qk.args
    if not _call(kt, ("transpose", torch.transpose, aten.transpose.int)) or len(kt.args) != 3 or kt.kwargs:
        return None
    k, a, b = kt.args
    if type(a) is not int or type(b) is not int or {a, b} not in ({-2, -1}, {2, 3}, {2, -1}, {-2, 3}):
        return None
    if _attention_shape(q, k, v, mask is not None, False) is None:
        return None
    if any(_static_tensor(x, 4, torch.bfloat16) is None for x in (node, mm_qk, mm)):
        return None
    if mask is not None and not _causal_tril_mask(mask, _fx_value(q), _fx_value(k)):
        return None
    return q, k, v, scale, pre_norm if pre else norm, 2 + (mask is not None), 2 if post else 1


def _aten_lse(lse, shape):
    if not math.prod(shape):
        return lse.new_empty(shape)
    b, h, padded = shape
    l = lse.shape[1] // b
    lse = lse.view(h, b, l).transpose(0, 1)
    return torch.nn.functional.pad(lse, (0, padded - l), value=float("inf")).contiguous()


def _aten_out_layout(out, stride):
    if out.stride() == stride:
        return out
    return torch.empty_strided(out.shape, stride, dtype=out.dtype, device=out.device).copy_(out)


def _is_static_bf16_layout(val):
    return (isinstance(val, torch.Tensor) and val.dtype == torch.bfloat16
            and all(type(s) is int for s in val.stride()))


def _preserve_required_attention_layout(gm, original, out):
    # Pointwise operations and casts may propagate strides to later consumers.
    # Preserve eager layout rather than trying to enumerate such operations.
    return gm.graph.call_function(_aten_out_layout, (out, tuple(_fx_value(original).stride())))


_INPLACE_OPERATORS = {
    "iadd", "iand", "iconcat", "ifloordiv", "ilshift", "imatmul", "imod", "imul",
    "ior", "ipow", "irshift", "isub", "itruediv", "ixor", "setitem", "delitem",
}


def _has_mutating_op(gm):
    for n in gm.graph.nodes:
        if n.op == "call_module":
            return True
        if n.op == "call_method" and (
            n.target in {f"__{name}__" for name in _INPLACE_OPERATORS}
            or n.target.endswith("_") and not n.target.endswith("__")
        ):
            return True
        if n.op == "call_function":
            schema = getattr(n.target, "_schema", None)
            name = getattr(n.target, "__name__", "")
            if (getattr(schema, "is_mutable", False) or name.strip("_") in _INPLACE_OPERATORS
                    or (name.endswith("_") and not name.endswith("__"))
                    or n.kwargs.get("inplace") is not None and n.kwargs["inplace"] is not False
                    or n.kwargs.get("out") is not None):
                return True
            if getattr(n.target, "__module__", None) == "torch.nn.functional" and schema is None:
                # Catch optional positional inplace arguments before functionalization.
                try:
                    signature = inspect.signature(n.target)
                except (ValueError, TypeError):
                    continue
                if "inplace" in signature.parameters:
                    bound = signature.bind_partial(*n.args, **n.kwargs)
                    if bound.arguments.get("inplace", False) is not False:
                        return True
    return False


def _rewrite_attention_forward(gm, explicit_only=False):
    """Replace eligible Dynamo nodes before AOT so autograd saves the fused LSE.

    The ATen fused variants expose backend-specific auxiliary outputs. We only
    rewrite when every observable tuple projection is output or LSE; debug,
    RNG and variable-length metadata are left with their native producer.
    """
    # Dynamo graphs precede functionalization. A matched value may have been
    # mutated through an alias, and dead-code elimination must keep side effects.
    if not explicit_only and _has_mutating_op(gm):
        return False
    changed = False
    for n in reversed(list(gm.graph.nodes)):
        if not n.users:
            continue
        t = n.target
        users = None
        if n.op == "call_function" and t in (_SDPA, aten.scaled_dot_product_attention.default):
            if explicit_only:
                continue
            args = _bind_fx(n, ("query", "key", "value", "attn_mask", "dropout_p", "is_causal", "scale", "enable_gqa"),
                            (("dropout_p", 0.), ("is_causal", False), ("enable_gqa", False)))
            if args is None:
                continue
            q, k, v, mask, drop, causal, scale, gqa = args
            if mask is not None:
                continue
        elif n.op == "call_function" and t in (_FLASH, _EFFICIENT):
            users = [u for u in n.users if u.users]
            if not users or any(u.op != "call_function" or u.target is not operator.getitem
                                or len(u.args) != 2 or u.args[1] not in (0, 1) for u in users):
                continue
            if t is _FLASH:
                q, k, v, drop, causal, debug, scale = _op_args(n)
                if debug is not False:
                    continue
            else:
                q, k, v, bias, compute_lse, drop, causal, scale = _op_args(n)
                if bias is not None or type(compute_lse) is not bool or (torch.is_grad_enabled() and not compute_lse):
                    continue
            gqa = True
        elif not explicit_only:
            matched = _match_hstu(n)
            if matched is None or not _is_static_bf16_layout(_fx_value(n)):
                continue
            # Match outer multiplication first (reverse topological order).
            with gm.graph.inserting_before(n):
                fused = gm.graph.call_function(_DENSE_ATTENTION, matched)
                out = gm.graph.call_function(operator.getitem, (fused, 0))
                out = _preserve_required_attention_layout(gm, n, out)
            n.replace_all_uses_with(out)
            out.meta = dict(n.meta)
            gm.graph.erase_node(n)
            _GLOBAL_STATS["hstu_fused"] += 1
            changed = True
            continue
        else:
            continue
        if type(causal) is not bool or type(gqa) is not bool or not _float32_literal(drop) or drop != 0:
            continue
        shape = _attention_shape(q, k, v, causal, gqa)
        if shape is None or (scale is not None and not _float32_literal(scale)):
            continue
        b, h, l, d = shape
        if users is None:
            try:
                min_seq = int(os.environ.get("ALIEN_JAGGED_SDPA_MIN_SEQ", "256"))
            except ValueError:
                min_seq = 256
            if l < min_seq:
                continue
        val = _fx_value(n)
        if users is not None:
            if not isinstance(val, (tuple, list)) or len(val) < 2 or not isinstance(val[1], torch.Tensor):
                continue
            lse_shape = tuple(val[1].shape)
            if not all(type(s) is int for s in lse_shape):
                continue
            if math.prod(lse_shape) and (len(lse_shape) != 3 or lse_shape[:2] != (b, h) or lse_shape[2] < l):
                continue
        out_val = val if users is None else val[0]
        if not _is_static_bf16_layout(out_val):
            continue
        with gm.graph.inserting_before(n):
            fused = gm.graph.call_function(_DENSE_ATTENTION,
                                           (q, k, v, d ** -0.5 if scale is None else float(scale), 1., int(causal), 0))
            out = gm.graph.call_function(operator.getitem, (fused, 0))
            if users is not None:
                out = gm.graph.call_function(_aten_out_layout, (out, tuple(val[0].stride())))
                lse = gm.graph.call_function(operator.getitem, (fused, 1))
                lse = gm.graph.call_function(_aten_lse, (lse, lse_shape))
            else:
                out = _preserve_required_attention_layout(gm, n, out)
        if users is None:
            n.replace_all_uses_with(out)
            out.meta = dict(n.meta)
        else:
            for u in users:
                u.replace_all_uses_with(out if u.args[1] == 0 else lse)
                (out if u.args[1] == 0 else lse).meta = dict(u.meta)
        _GLOBAL_STATS["sdpa_fused"] += 1
        changed = True
    if changed:
        gm.graph.eliminate_dead_code()
        gm.graph.lint()
        gm.recompile()
    return changed


def _aten_attention_backward(grad, q, k, v, out, lse, scale, causal, layouts):
    b, h, l, _ = q.shape
    packed_lse = lse[..., :l].transpose(0, 1).contiguous().view(h, b * l)
    grads = _jagged.attention_backward(grad, q, k, v, out, packed_lse, scale, 1., int(causal), 0)
    return tuple(_aten_out_layout(g, stride) if stride is not None else None
                 for g, stride in zip(grads, layouts)) + (None,) * (len(layouts) - len(grads))


def _lower_jagged_ops(gm):
    _rewrite_attention_forward(gm, explicit_only=True)
    changed = False
    for n in gm.graph.nodes:
        if n.op != "call_function":
            continue
        if n.target is _DENSE_ATTENTION:
            if not _is_plan_hstu(n):
                n.target = _jagged.attention_forward
                changed = True
        elif n.target is _DENSE_ATTENTION_BACKWARD:
            if not _is_plan_hstu(n):
                n.target = _jagged.attention_backward
                changed = True
            _GLOBAL_STATS["jagged_attention_backward"] += 1
        elif n.target in (_FLASH_BWD, _EFFICIENT_BWD):
            if n.target is _FLASH_BWD:
                grad, q, k, v, out, lse, cq, ck, mq, mk, drop, causal, _, _, scale = _op_args(n)
                if cq is not None or ck is not None or type(mq) is not int or type(mk) is not int:
                    continue
                mask = None
            else:
                grad, q, k, v, bias, out, lse, _, _, drop, mask, causal, scale = _op_args(n)
                if bias is not None or not isinstance(mask, (list, tuple)) or len(mask) != 4 or any(type(m) is not bool for m in mask) or mask[3]:
                    continue
                mask = tuple(mask)
            if type(causal) is not bool or not _float32_literal(drop) or drop != 0:
                continue
            shape = _attention_shape(q, k, v, causal, True)
            stat, do, o = _static_tensor(lse, 3, torch.float32), _static_tensor(grad, 4, torch.bfloat16), _static_tensor(out, 4, torch.bfloat16)
            if (shape is None or stat is None or do is None or o is None or do.shape != shape or o.shape != shape
                    or stat.shape[:2] != shape[:2] or stat.shape[2] < shape[2]
                    or not (stat.device == do.device == o.device == _fx_value(q).device)
                    or (scale is not None and not _float32_literal(scale))):
                continue
            if n.target is _FLASH_BWD and (mq != shape[2] or mk != _fx_value(k).shape[2]):
                continue
            vals = _fx_value(n)
            expected = (shape, _fx_value(k).shape, _fx_value(v).shape)
            if (not isinstance(vals, (tuple, list)) or len(vals) != (3 if mask is None else 4)
                    or (len(vals) == 4 and vals[3] is not None)
                    or any(t is not None and (not isinstance(t, torch.Tensor)
                           or t.shape != s or not all(type(x) is int for x in t.stride()))
                           for t, s in zip(vals, expected))):
                continue
            layouts = tuple(tuple(t.stride()) if t is not None else None for t in vals)
            n.target = _aten_attention_backward
            n.args = (grad, q, k, v, out, lse, shape[3] ** -0.5 if scale is None else float(scale), causal, layouts)
            n.kwargs = {}
            _GLOBAL_STATS["jagged_attention_backward"] += 1
            changed = True
        elif n.target is _JAGGED_DENSE_BMM:
            x, y, offsets, max_len = _op_args(n)
            xv, yv, ov = _static_tensor(x, 2, torch.bfloat16), _static_tensor(y, 3, torch.bfloat16), _static_tensor(offsets, 1)
            if (xv is None or yv is None or ov is None or ov.dtype not in (torch.int32, torch.int64)
                    or not (xv.device == yv.device == ov.device) or xv.shape[1] != yv.shape[1]
                    or ov.numel() != yv.shape[0] + 1 or xv.shape[0] >= 2 ** 31
                    or type(max_len) is not int or not (0 < max_len < 2 ** 31)
                    or not _supports_jagged_ptx(xv.device)):
                continue
            grid = _jagged.ptx.jagged_dense_bmm_grid(yv.shape[0], max_len, yv.shape[2])
            if grid[0] >= 2 ** 31 or grid[1] > 65535:
                continue
            n.target = _jagged.fused_jagged_bmm
            n.args = (x, y, offsets, max_len)
            n.kwargs = {}
            _GLOBAL_STATS["jagged_bmm_fused"] += 1
            changed = True
    if changed:
        gm.graph.eliminate_dead_code()
        gm.graph.lint()
        gm.recompile()


def _compile_fx_partitioned(gm: fx.GraphModule, example_inputs: Sequence[Any], cfg: AlienBackendConfig) -> fx.GraphModule:
    # Only partition if at least one CUDA tensor exists in the graph.
    has_cuda = any(isinstance(x, torch.Tensor) and x.is_cuda for x in example_inputs)
    if not has_cuda:
        return gm

    # Fold static aten.sym_size.int and CSE duplicate SymInt queries on intermediate tensors so they don't split partitions.
    sym_size_op = getattr(getattr(aten, "sym_size", None), "int", None)
    if sym_size_op is not None:
        folded_any = False
        _const_binops = {
            operator.mul: operator.mul,
            operator.add: operator.add,
            operator.sub: operator.sub,
            operator.floordiv: operator.floordiv,
        }
        sym_seen: Dict[Tuple[int, Any], fx.Node] = {}
        for node in list(gm.graph.nodes):
            if node.op == "call_function" and node.target is sym_size_op:
                sv = node.meta.get("val")
                if not (isinstance(sv, int) and not isinstance(sv, bool)) and len(node.args) == 2:
                    a0, dim = node.args[0], node.args[1]
                    if isinstance(a0, fx.Node) and isinstance(dim, int):
                        tv = a0.meta.get("val")
                        if isinstance(tv, torch.Tensor) and -tv.ndim <= dim < tv.ndim:
                            dval = tv.shape[dim]
                            if isinstance(dval, int) and not isinstance(dval, bool):
                                sv = dval
                if isinstance(sv, int) and not isinstance(sv, bool):
                    node.replace_all_uses_with(int(sv))
                    gm.graph.erase_node(node)
                    folded_any = True
                elif isinstance(sv, torch.SymInt):
                    snode = getattr(sv, "node", None)
                    senv = getattr(snode, "shape_env", None)
                    sexpr = getattr(snode, "expr", None)
                    if senv is not None and sexpr is not None:
                        skey = (id(senv), sexpr)
                        prev = sym_seen.get(skey)
                        if prev is not None:
                            node.replace_all_uses_with(prev)
                            gm.graph.erase_node(node)
                            folded_any = True
                        else:
                            sym_seen[skey] = node
            elif (
                node.op == "call_function"
                and node.target in _const_binops
                and len(node.args) == 2
                and isinstance(node.args[0], int)
                and not isinstance(node.args[0], bool)
                and isinstance(node.args[1], int)
                and not isinstance(node.args[1], bool)
            ):
                if node.target is operator.floordiv and node.args[1] == 0:
                    continue
                res = _const_binops[node.target](int(node.args[0]), int(node.args[1]))
                node.replace_all_uses_with(int(res))
                gm.graph.erase_node(node)
                folded_any = True
        if folded_any:
            gm.graph.eliminate_dead_code()
            gm.recompile()

    if cfg.enable_jagged_fusion:
        _lower_jagged_ops(gm)

    part = CapabilityBasedPartitioner(
        gm,
        AlienOperatorSupport(),
        allows_single_node_partition=(cfg.min_partition_ops <= 1),
    )
    partitions = part.propose_partitions()
    if cfg.min_partition_ops > 1:
        partitions = [p for p in partitions if len(p.nodes) >= cfg.min_partition_ops]
    if not partitions:
        _rewrite_triton_wrappers(gm)
        gm.recompile()
        return gm

    fused_gm = part.fuse_partitions(partitions)
    for node in list(fused_gm.graph.nodes):
        if node.op == "call_module":
            submod = fused_gm.get_submodule(node.target)
            if isinstance(submod, fx.GraphModule):
                # Re-attach meta['val'] onto subgraph nodes? fuse_partitions preserves node.meta!
                wrapped = AlienSubgraphModule(submod, cfg)
                setattr(fused_gm, node.target, wrapped)
    _rewrite_triton_wrappers(fused_gm)
    fused_gm.recompile()
    non_ph = [n for n in fused_gm.graph.nodes if n.op != "placeholder"]
    if (
        len(non_ph) == 2
        and non_ph[0].op == "call_module"
        and non_ph[1].op == "output"
        and isinstance(fused_gm.get_submodule(non_ph[0].target), AlienSubgraphModule)
    ):
        phs = [n for n in fused_gm.graph.nodes if n.op == "placeholder"]
        call_n, out_n = non_ph[0], non_ph[1]
        out_val = out_n.args[0]
        if list(call_n.args) == phs and not call_n.kwargs:
            sub = fused_gm.get_submodule(call_n.target)
            if out_val is call_n:
                return sub.forward
            if isinstance(out_val, tuple) and len(out_val) == 1 and out_val[0] is call_n:
                return lambda *a, _f=sub.forward: (_f(*a),)
            if isinstance(out_val, list) and len(out_val) == 1 and out_val[0] is call_n:
                return lambda *a, _f=sub.forward: [_f(*a)]
    return fused_gm


def alien_backend(
    gm: fx.GraphModule,
    example_inputs: Sequence[Any],
    *,
    options: Optional[Dict[str, Any]] = None,
) -> Callable:
    """Generic OSS torch.compile(backend="alien") compiler entrypoint."""
    opts = options or {}
    cfg = AlienBackendConfig(
        enable_cgraph=bool(opts.get("enable_cgraph", os.environ.get("ALIEN_TORCH_CGRAPH", "1") != "0")),
        min_partition_ops=int(opts.get("min_partition_ops", int(os.environ.get("ALIEN_TORCH_MIN_OPS", "1")))),
        enable_ew_fusion=bool(opts.get("enable_ew_fusion", True)),
        enable_gemm_epilogue=bool(opts.get("enable_gemm_epilogue", True)),
        enable_min_cut_remat=bool(
            opts.get("enable_min_cut_remat", os.environ.get("ALIEN_TORCH_MINCUT", "1") != "0")
        ),
        verbose=bool(opts.get("verbose", os.environ.get("ALIEN_TORCH_VERBOSE", "0") == "1")),
        debug_fallback_raise=bool(opts.get("debug_fallback_raise", os.environ.get("ALIEN_TORCH_RAISE", "0") == "1")),
        enable_jagged_fusion=bool(opts.get("enable_jagged_fusion", os.environ.get("ALIEN_TORCH_JAGGED", "1") != "0")),
    )

    decomps = _build_decompositions()

    rewrote_attention = cfg.enable_jagged_fusion and _rewrite_attention_forward(gm)
    use_aot_attention = rewrote_attention or (cfg.enable_jagged_fusion and any(
        n.op == "call_function" and n.target in (_FLASH_BWD, _EFFICIENT_BWD) for n in gm.graph.nodes
    ))

    # Fast inference path: bypass AOTAutograd wrapper overhead under torch.no_grad() / inference_mode().
    # Uses tracing_mode="fake" so caller example_inputs and module buffers are never mutated, and
    # bails out cleanly to AOTAutograd if any mutating/in-place op is present.
    def _has_symint(xs: Sequence[Any]) -> bool:
        for x in xs:
            if isinstance(x, torch.SymInt):
                return True
            if isinstance(x, torch.Tensor) and any(isinstance(s, torch.SymInt) for s in x.shape):
                return True
        return False

    if (
        not torch.is_grad_enabled()
        and not use_aot_attention  # Keep custom-op fake layout and saved-statistic contracts in AOT.
        and os.environ.get("ALIEN_TORCH_FORCE_AOT", "0") != "1"
        and not _has_symint(example_inputs)
    ):
        try:
            from torch.fx.experimental.proxy_tensor import make_fx
            has_cuda = any(isinstance(x, torch.Tensor) and x.is_cuda for x in example_inputs)
            if has_cuda:
                from torch._subclasses.fake_tensor import FakeTensor
                already_fake = any(isinstance(x, FakeTensor) for x in example_inputs)
                with torch.no_grad():
                    if already_fake:
                        decomp_gm = make_fx(gm, decomposition_table=decomps, tracing_mode="real")(*example_inputs)
                    else:
                        decomp_gm = make_fx(gm, decomposition_table=decomps, tracing_mode="fake", _allow_non_fake_inputs=True)(*example_inputs)
                if not _has_mutating_op(decomp_gm):
                    return _compile_fx_partitioned(decomp_gm, example_inputs, cfg)
        except Exception:
            pass

    def fw_compiler(fw_gm: fx.GraphModule, fw_inputs: Sequence[Any]) -> Callable:
        return make_boxed_func(_compile_fx_partitioned(fw_gm, fw_inputs, cfg))

    def bw_compiler(bw_gm: fx.GraphModule, bw_inputs: Sequence[Any]) -> Callable:
        return make_boxed_func(_compile_fx_partitioned(bw_gm, bw_inputs, cfg))

    aot_kwargs: Dict[str, Any] = {
        "fw_compiler": fw_compiler,
        "bw_compiler": bw_compiler,
        "decompositions": decomps,
    }
    if cfg.enable_min_cut_remat and min_cut_rematerialization_partition is not None:
        aot_kwargs["partition_fn"] = min_cut_rematerialization_partition

    return aot_module_simplified(
        gm,
        example_inputs,
        **aot_kwargs,
    )


def compile_static(
    mod: torch.nn.Module,
    *example_inputs: Any,
    options: Optional[Dict[str, Any]] = None,
) -> Callable:
    """AOT zero-Dynamo inference compiler: traces once via make_fx into a single Alien CUDA Graph."""
    from torch.fx.experimental.proxy_tensor import make_fx

    opts = options or {}
    cfg = AlienBackendConfig(
        enable_cgraph=bool(opts.get("enable_cgraph", os.environ.get("ALIEN_TORCH_CGRAPH", "1") != "0")),
        min_partition_ops=int(opts.get("min_partition_ops", int(os.environ.get("ALIEN_TORCH_MIN_OPS", "1")))),
        enable_ew_fusion=bool(opts.get("enable_ew_fusion", True)),
        enable_gemm_epilogue=bool(opts.get("enable_gemm_epilogue", True)),
        enable_min_cut_remat=False,
        verbose=bool(opts.get("verbose", os.environ.get("ALIEN_TORCH_VERBOSE", "0") == "1")),
        debug_fallback_raise=bool(opts.get("debug_fallback_raise", os.environ.get("ALIEN_TORCH_RAISE", "0") == "1")),
        enable_jagged_fusion=bool(opts.get("enable_jagged_fusion", os.environ.get("ALIEN_TORCH_JAGGED", "1") != "0")),
    )
    if getattr(mod, "training", False):
        raise ValueError("compile_static requires an eval-mode module (call mod.eval() first)")
    decomps = _build_decompositions()
    with torch.no_grad():
        gm = make_fx(mod, decomposition_table=decomps, tracing_mode="fake", _allow_non_fake_inputs=True)(*example_inputs)
        for gn in gm.graph.nodes:
            if gn.op == "call_function":
                schema = getattr(gn.target, "_schema", None)
                if schema is not None and getattr(schema, "is_mutable", False):
                    raise ValueError(f"compile_static does not support mutating op {gn.target}; use torch.compile(backend='alien')")
        return _compile_fx_partitioned(gm, example_inputs, cfg)
