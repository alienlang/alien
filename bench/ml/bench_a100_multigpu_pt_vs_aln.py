#!/usr/bin/env python3
"""bench/ml/bench_a100_multigpu_pt_vs_aln.py -- 2x & 4x A100 Multi-GPU PyTorch Baseline.

Strongest apples-to-apples PyTorch multi-GPU baseline matching
`bench/ml/bench_a100_multigpu_pt_vs_aln.aln` across three workloads:
  1. Collective microbench (W=2 & W=4, BF16): AllReduce (4 KB..64 MB), AllGather (1/16/64 MB),
     ReduceScatter (1/16/64 MB) captured inside static CUDA Graphs (zero Python launch overhead).
  2. TP2 & TP4 Llama-3-8B BF16 Inference (32 layers, d=4096, H=32, Hkv=8, Dh=128, ff=14336):
     Decode (B=1, 8, 32, kv_len=128) & Prefill (B=1, S=128, 512) with SDPA FlashAttention,
     optional `torch.compile` fused elementwise ops, and full 32-layer static CUDA Graph capture.
  3. DP4 Overlapped FSDP/ZeRO-2 Llama-3-1B BF16 Training Step (4 GPUs, 16 layers, d=2048,
     H=32, Hkv=8, Dh=64, ff=8192, B=2/GPU, S=512): double-buffered FlatParameter AllGather
     prefetch + async gradient ReduceScatter on a dedicated high-priority CUDA comm stream
     synchronized via CUDA events, SDPA FlashAttention fwd+bwd, and fused GPU AdamW.

Uses native `torch.distributed` NCCL when available, and automatically falls back to Gloo
control-plane bootstrap + direct `libnccl.so.2` on PyTorch CUDA streams when a host's PyTorch
build ships with stubbed NCCL.
"""

from __future__ import annotations

import argparse
import ctypes
import ctypes.util
import json
import math
import os
import re
import statistics
import sys
import time
from typing import Any, Dict, List, Optional, Tuple

import torch
import torch.distributed as dist
import torch.multiprocessing as mp
import torch.nn as nn
import torch.nn.functional as F

try:
    import torch.distributed._symmetric_memory as symm_mem
except Exception:
    symm_mem = None

NCCL_BF16 = 9
NCCL_SUM = 0
NCCL_AVG = 4
SYMM_MAX_BYTES = 512 * 1024


class NcclUniqueId(ctypes.Structure):
    _fields_ = [("internal", ctypes.c_byte * 128)]


class CommBackend:
    """Unified CUDA-stream communicator (native torch.distributed / libnccl + PyTorch symm_mem)."""

    def __init__(self, rank: int, world: int, port: int, use_native_nccl: bool, use_symm: bool = True) -> None:
        self.rank = rank
        self.world = world
        self.native = use_native_nccl
        self.lib: Optional[ctypes.CDLL] = None
        self.comm: Optional[ctypes.c_void_p] = None
        self.oop_nccl_checked = False
        self.oop_nccl_version = ""
        self.oop_nccl_backend = ""
        self.symm_ok = False
        self.symm_group = None
        self.symm_buf: Optional[torch.Tensor] = None

        # Enable direct PCIe P2P in NCCL on W=2 (faster on 2-GPU PHB); keep NCCL auto-SHM on
        # W>=4 where forcing PCIe P2P collapses large-message PHB bandwidth by >10x.
        if world == 2:
            os.environ.setdefault("NCCL_P2P_LEVEL", "SYS")
        torch.cuda.set_device(rank)
        store = dist.TCPStore("127.0.0.1", port, world, rank == 0)
        if self.native:
            dist.init_process_group("nccl", store=store, rank=rank, world_size=world)
            self.backend_name = "torch.distributed.nccl"
        else:
            dist.init_process_group("gloo", store=store, rank=rank, world_size=world)
            lib_path = os.environ.get("ALIEN_ML_NCCL_LIB") or ctypes.util.find_library("nccl") or "libnccl.so.2"
            lib = ctypes.CDLL(lib_path)
            lib.ncclGetUniqueId.argtypes = [ctypes.POINTER(NcclUniqueId)]
            lib.ncclGetUniqueId.restype = ctypes.c_int
            lib.ncclCommInitRank.argtypes = [
                ctypes.POINTER(ctypes.c_void_p),
                ctypes.c_int,
                NcclUniqueId,
                ctypes.c_int,
            ]
            lib.ncclCommInitRank.restype = ctypes.c_int
            lib.ncclAllReduce.argtypes = [
                ctypes.c_void_p,
                ctypes.c_void_p,
                ctypes.c_size_t,
                ctypes.c_int,
                ctypes.c_int,
                ctypes.c_void_p,
                ctypes.c_void_p,
            ]
            lib.ncclAllReduce.restype = ctypes.c_int
            lib.ncclAllGather.argtypes = [
                ctypes.c_void_p,
                ctypes.c_void_p,
                ctypes.c_size_t,
                ctypes.c_int,
                ctypes.c_void_p,
                ctypes.c_void_p,
            ]
            lib.ncclAllGather.restype = ctypes.c_int
            lib.ncclReduceScatter.argtypes = [
                ctypes.c_void_p,
                ctypes.c_void_p,
                ctypes.c_size_t,
                ctypes.c_int,
                ctypes.c_int,
                ctypes.c_void_p,
                ctypes.c_void_p,
            ]
            lib.ncclReduceScatter.restype = ctypes.c_int
            lib.ncclCommDestroy.argtypes = [ctypes.c_void_p]
            lib.ncclCommDestroy.restype = ctypes.c_int

            uid = NcclUniqueId()
            if rank == 0:
                rc = lib.ncclGetUniqueId(ctypes.byref(uid))
                if rc != 0:
                    raise RuntimeError(f"ncclGetUniqueId failed: {rc}")
            uid_t = torch.tensor(list(bytes(uid)), dtype=torch.uint8)
            dist.broadcast(uid_t, src=0)
            uid_b = NcclUniqueId.from_buffer_copy(bytes(uid_t.tolist()))
            comm = ctypes.c_void_p()
            rc = lib.ncclCommInitRank(ctypes.byref(comm), world, uid_b, rank)
            if rc != 0:
                raise RuntimeError(f"ncclCommInitRank failed: {rc}")
            self.lib = lib
            self.comm = comm
            self.backend_name = "libnccl_direct_stream"

        if use_symm and symm_mem is not None and world >= 2:
            try:
                pg = dist.group.WORLD
                symm_mem.enable_symm_mem_for_group(pg.group_name)
                buf = symm_mem.empty((SYMM_MAX_BYTES // 2,), dtype=torch.bfloat16, device=f"cuda:{rank}")
                symm_mem.rendezvous(buf, group=pg)
                # Warm up one_shot_all_reduce outside capture
                _ = torch.ops.symm_mem.one_shot_all_reduce(buf[:2048], "sum", pg.group_name)
                torch.cuda.synchronize()
                self.symm_group = pg.group_name
                self.symm_buf = buf
                self.symm_ok = True
            except Exception:
                self.symm_ok = False
                self.symm_group = None
                self.symm_buf = None

    def symm_all_reduce_bf16(self, t: torch.Tensor) -> torch.Tensor:
        """Runs PyTorch native symm_mem one_shot_all_reduce on a symmetric buffer slice."""
        n = t.numel()
        if self.symm_buf is not None and t.data_ptr() == self.symm_buf.data_ptr():
            return torch.ops.symm_mem.one_shot_all_reduce(t, "sum", self.symm_group)
        s = self.symm_buf[:n]
        s.copy_(t.reshape(-1))
        out = torch.ops.symm_mem.one_shot_all_reduce(s, "sum", self.symm_group)
        return out.view_as(t)

    def all_reduce_bf16(
        self, t: torch.Tensor, stream: Optional[torch.cuda.Stream] = None, prefer_symm: bool = False
    ) -> torch.Tensor:
        if (
            prefer_symm
            and self.symm_ok
            and stream is None
            and t.numel() * 2 <= SYMM_MAX_BYTES
            and t.numel() > 0
            and (t.numel() * 2) % 16 == 0
        ):
            return self.symm_all_reduce_bf16(t)
        if self.native:
            if stream is not None:
                with torch.cuda.stream(stream):
                    dist.all_reduce(t, op=dist.ReduceOp.SUM)
            else:
                dist.all_reduce(t, op=dist.ReduceOp.SUM)
            return t
        st = stream if stream is not None else torch.cuda.current_stream()
        rc = self.lib.ncclAllReduce(
            ctypes.c_void_p(t.data_ptr()),
            ctypes.c_void_p(t.data_ptr()),
            t.numel(),
            NCCL_BF16,
            NCCL_SUM,
            self.comm,
            ctypes.c_void_p(st.cuda_stream),
        )
        if rc != 0:
            raise RuntimeError(f"ncclAllReduce failed: {rc}")
        return t

    def _load_nccl_lib(self) -> Optional[ctypes.CDLL]:
        """Finds libnccl preferring PyTorch's bundled nvidia.nccl wheel, then env/process/system."""
        cands: List[Optional[str]] = []
        try:
            import nvidia.nccl as _nv_nccl  # type: ignore

            nv_dir = os.path.dirname(getattr(_nv_nccl, "__file__", "") or "")
            if nv_dir:
                p = os.path.join(nv_dir, "lib", "libnccl.so.2")
                if os.path.exists(p):
                    cands.append(p)
        except Exception:
            pass
        env_p = os.environ.get("ALIEN_ML_NCCL_LIB")
        if env_p:
            cands.append(env_p)
        cands.append(None)  # Process-loaded / statically-linked NCCL symbols via RTLD_DEFAULT
        found = ctypes.util.find_library("nccl")
        if found:
            cands.append(found)
        cands.append("libnccl.so.2")
        for cand in cands:
            try:
                lib = ctypes.CDLL(cand)
                if not (
                    hasattr(lib, "ncclAllReduce")
                    and hasattr(lib, "ncclCommInitRank")
                    and hasattr(lib, "ncclGetUniqueId")
                    and hasattr(lib, "ncclGetVersion")
                ):
                    continue
                # NCCL_BF16 (enum 9) requires NCCL >= 2.10.0 (ncclGetVersion >= 21000).
                if self._query_nccl_version_int(lib) < 21000:
                    continue
                return lib
            except OSError:
                continue
        return None

    def _query_nccl_version_int(self, lib: ctypes.CDLL) -> int:
        try:
            lib.ncclGetVersion.argtypes = [ctypes.POINTER(ctypes.c_int)]
            lib.ncclGetVersion.restype = ctypes.c_int
            ver = ctypes.c_int(0)
            if lib.ncclGetVersion(ctypes.byref(ver)) == 0 and ver.value > 0:
                return int(ver.value)
        except Exception:
            pass
        return 0

    def _query_nccl_version(self, lib: ctypes.CDLL) -> str:
        v = self._query_nccl_version_int(lib)
        if v <= 0:
            return "unknown"
        major = v // 10000 if v >= 10000 else v // 1000
        minor = (v % 10000) // 100 if v >= 10000 else (v % 1000) // 100
        patch = v % 100
        return f"{major}.{minor}.{patch}"

    def _ensure_oop_nccl(self) -> bool:
        """Initializes raw libnccl comm for zero-copy out-of-place ncclAllReduce(sendbuf, recvbuf)."""
        if self.lib is not None and self.comm is not None:
            if not self.oop_nccl_version:
                self.oop_nccl_version = self._query_nccl_version(self.lib)
            if not self.oop_nccl_backend:
                self.oop_nccl_backend = f"libnccl_oop_{self.oop_nccl_version}"
            return True
        if self.oop_nccl_checked:
            return False
        self.oop_nccl_checked = True
        lib = self._load_nccl_lib()
        dev = torch.device("cuda", self.rank) if self.native else torch.device("cpu")
        found_t = torch.tensor([1 if lib is not None else 0], dtype=torch.int32, device=dev)
        dist.all_reduce(found_t, op=dist.ReduceOp.MIN)
        if int(found_t.item()) == 0 or lib is None:
            self.oop_nccl_version = ".".join(str(x) for x in torch.cuda.nccl.version())
            self.oop_nccl_backend = f"torch_dist_copy_inplace_{self.oop_nccl_version}"
            return False
        lib.ncclGetUniqueId.argtypes = [ctypes.POINTER(NcclUniqueId)]
        lib.ncclGetUniqueId.restype = ctypes.c_int
        lib.ncclCommInitRank.argtypes = [
            ctypes.POINTER(ctypes.c_void_p),
            ctypes.c_int,
            NcclUniqueId,
            ctypes.c_int,
        ]
        lib.ncclCommInitRank.restype = ctypes.c_int
        lib.ncclAllReduce.argtypes = [
            ctypes.c_void_p,
            ctypes.c_void_p,
            ctypes.c_size_t,
            ctypes.c_int,
            ctypes.c_int,
            ctypes.c_void_p,
            ctypes.c_void_p,
        ]
        lib.ncclAllReduce.restype = ctypes.c_int
        lib.ncclCommDestroy.argtypes = [ctypes.c_void_p]
        lib.ncclCommDestroy.restype = ctypes.c_int
        uid = NcclUniqueId()
        uid_ok = 1
        if self.rank == 0:
            if lib.ncclGetUniqueId(ctypes.byref(uid)) != 0:
                uid_ok = 0
        uid_ok_t = torch.tensor([uid_ok], dtype=torch.int32, device=dev)
        dist.all_reduce(uid_ok_t, op=dist.ReduceOp.MIN)
        if int(uid_ok_t.item()) == 0:
            self.oop_nccl_version = ".".join(str(x) for x in torch.cuda.nccl.version())
            self.oop_nccl_backend = f"torch_dist_copy_inplace_{self.oop_nccl_version}"
            return False
        uid_t = torch.tensor(list(bytes(uid)), dtype=torch.uint8, device=dev)
        dist.broadcast(uid_t, src=0)
        uid_b = NcclUniqueId.from_buffer_copy(bytes(uid_t.cpu().tolist()))
        comm = ctypes.c_void_p()
        rc = lib.ncclCommInitRank(ctypes.byref(comm), self.world, uid_b, self.rank)
        init_ok_t = torch.tensor([1 if rc == 0 else 0], dtype=torch.int32, device=dev)
        dist.all_reduce(init_ok_t, op=dist.ReduceOp.MIN)
        if int(init_ok_t.item()) == 0:
            if rc == 0 and comm.value:
                lib.ncclCommDestroy(comm)
            self.oop_nccl_version = ".".join(str(x) for x in torch.cuda.nccl.version())
            self.oop_nccl_backend = f"torch_dist_copy_inplace_{self.oop_nccl_version}"
            return False
        self.lib = lib
        self.comm = comm
        self.oop_nccl_version = self._query_nccl_version(lib)
        self.oop_nccl_backend = f"libnccl_oop_{self.oop_nccl_version}"
        return True

    def all_reduce_bf16_oop(
        self, send_t: torch.Tensor, recv_t: torch.Tensor, stream: Optional[torch.cuda.Stream] = None
    ) -> torch.Tensor:
        """Out-of-place AllReduce(send_t -> recv_t) so fixed inputs never drift across graph replays."""
        if self._ensure_oop_nccl():
            st = stream if stream is not None else torch.cuda.current_stream()
            rc = self.lib.ncclAllReduce(
                ctypes.c_void_p(send_t.data_ptr()),
                ctypes.c_void_p(recv_t.data_ptr()),
                send_t.numel(),
                NCCL_BF16,
                NCCL_SUM,
                self.comm,
                ctypes.c_void_p(st.cuda_stream),
            )
            if rc != 0:
                raise RuntimeError(f"ncclAllReduce oop failed: {rc}")
            return recv_t
        if stream is not None:
            with torch.cuda.stream(stream):
                recv_t.copy_(send_t)
        else:
            recv_t.copy_(send_t)
        return self.all_reduce_bf16(recv_t, stream=stream)

    def all_gather_bf16(
        self, out: torch.Tensor, inp: torch.Tensor, stream: Optional[torch.cuda.Stream] = None
    ) -> None:
        if self.native:
            if stream is not None:
                with torch.cuda.stream(stream):
                    dist.all_gather_into_tensor(out, inp)
            else:
                dist.all_gather_into_tensor(out, inp)
            return
        st = stream if stream is not None else torch.cuda.current_stream()
        rc = self.lib.ncclAllGather(
            ctypes.c_void_p(inp.data_ptr()),
            ctypes.c_void_p(out.data_ptr()),
            inp.numel(),
            NCCL_BF16,
            self.comm,
            ctypes.c_void_p(st.cuda_stream),
        )
        if rc != 0:
            raise RuntimeError(f"ncclAllGather failed: {rc}")

    def reduce_scatter_bf16(
        self,
        out: torch.Tensor,
        inp: torch.Tensor,
        avg: bool = False,
        stream: Optional[torch.cuda.Stream] = None,
    ) -> None:
        if self.native:
            op = dist.ReduceOp.AVG if avg else dist.ReduceOp.SUM
            if stream is not None:
                with torch.cuda.stream(stream):
                    dist.reduce_scatter_tensor(out, inp, op=op)
            else:
                dist.reduce_scatter_tensor(out, inp, op=op)
            return
        st = stream if stream is not None else torch.cuda.current_stream()
        op_code = NCCL_AVG if avg else NCCL_SUM
        rc = self.lib.ncclReduceScatter(
            ctypes.c_void_p(inp.data_ptr()),
            ctypes.c_void_p(out.data_ptr()),
            out.numel(),
            NCCL_BF16,
            op_code,
            self.comm,
            ctypes.c_void_p(st.cuda_stream),
        )
        if rc != 0:
            raise RuntimeError(f"ncclReduceScatter failed: {rc}")

    def barrier(self) -> None:
        torch.cuda.synchronize()
        dist.barrier()

    def destroy(self) -> None:
        torch.cuda.synchronize()
        if self.comm is not None and self.lib is not None:
            self.lib.ncclCommDestroy(self.comm)
            self.comm = None
        dist.destroy_process_group()


def _probe_native_nccl() -> bool:
    if os.environ.get("ALIEN_ML_PT_FORCE_DIRECT_NCCL") == "1" or os.environ.get("ALIEN_ML_NCCL_LIB"):
        return False
    if not dist.is_nccl_available():
        return False
    try:
        v = torch.cuda.nccl.version()
        return isinstance(v, tuple) and len(v) >= 2 and v[0] >= 2
    except Exception:
        return False


def _rmsnorm(x: torch.Tensor, w: torch.Tensor, eps: float = 1e-5) -> torch.Tensor:
    xf = x.float()
    rms = torch.rsqrt(xf.pow(2).mean(dim=-1, keepdim=True) + eps)
    return (xf * rms).to(x.dtype) * w


def _apply_rope(x: torch.Tensor, cos: torch.Tensor, sin: torch.Tensor) -> torch.Tensor:
    half = x.shape[-1] // 2
    x1 = x[..., :half]
    x2 = x[..., half:]
    return torch.cat((x1 * cos - x2 * sin, x2 * cos + x1 * sin), dim=-1)


def _try_compile(fn, enabled: bool):
    if not enabled:
        return fn
    try:
        return torch.compile(fn, mode="default")
    except Exception:
        return fn


def run_colls(comm: CommBackend, rank: int, world: int, out_metrics: Dict[str, Any]) -> None:
    """Workload 1: Collective microbench (AllReduce 4KB..64MB, AllGather & ReduceScatter 1/16/64MB)."""
    dev = torch.device(f"cuda:{rank}")
    ar_sizes = [
        (4096, 20, 200),
        (16384, 20, 200),
        (65536, 20, 200),
        (262144, 20, 200),
        (524288, 20, 200),
        (1048576, 10, 100),
        (16777216, 5, 40),
        (67108864, 3, 20),
    ]
    ag_rs_sizes = [
        (65536, 20, 200),
        (262144, 20, 200),
        (1048576, 10, 100),
        (16777216, 5, 40),
        (67108864, 3, 20),
    ]
    ar_rn_shapes = [
        (1, 4096, 20, 200),
        (8, 4096, 20, 200),
        (32, 4096, 20, 200),
        (16, 8192, 20, 200),
    ]

    for nbytes, warmup, iters in ar_sizes:
        # 1. PyTorch NCCL (NCCL_P2P_LEVEL=SYS)
        t = torch.full((nbytes // 2,), 0.25, dtype=torch.bfloat16, device=dev)
        for _ in range(5):
            comm.all_reduce_bf16(t)
        comm.barrier()
        g = torch.cuda.CUDAGraph()
        with torch.cuda.graph(g):
            comm.all_reduce_bf16(t)
        comm.barrier()
        for _ in range(warmup):
            g.replay()
        comm.barrier()
        t0 = time.perf_counter()
        for _ in range(iters):
            g.replay()
        comm.barrier()
        us = (time.perf_counter() - t0) * 1e6 / iters
        busbw = (nbytes / (us * 1e3)) * 2.0 * (world - 1) / world
        if rank == 0:
            out_metrics[f"allreduce_w{world}_{nbytes}"] = {"us": round(us, 4), "busbw_gbs": round(busbw, 4)}
            print(
                f"METRIC pt coll allreduce w={world} bytes={nbytes} path=nccl_sys us={us:.4f} busbw_gbs={busbw:.4f}",
                flush=True,
            )
        del g, t

        # 2. PyTorch native symm_mem one_shot_all_reduce:
        #    W=2: CUDAGraph-captured up to 256 KB;
        #    W=4: CUDAGraph-captured up to 16 KB (4-GPU PHB P2P degrades/stalls >=64 KB).
        symm_lim = 262144 if world == 2 else 16384
        if comm.symm_ok and nbytes <= symm_lim:
            sb = symm_mem.empty((nbytes // 2,), dtype=torch.bfloat16, device=dev)
            symm_mem.rendezvous(sb, group=dist.group.WORLD)
            sb.fill_(0.25)
            use_graph_s = (world == 2) or (nbytes <= 16384)
            if use_graph_s:
                cap_s = torch.cuda.Stream(device=dev)
                with torch.cuda.stream(cap_s):
                    for _ in range(5):
                        _ = torch.ops.symm_mem.one_shot_all_reduce(sb, "sum", comm.symm_group)
                comm.barrier()
                gs = torch.cuda.CUDAGraph()
                with torch.cuda.graph(gs, stream=cap_s):
                    _so = torch.ops.symm_mem.one_shot_all_reduce(sb, "sum", comm.symm_group)
                comm.barrier()
                for _ in range(warmup):
                    gs.replay()
                comm.barrier()
                t0 = time.perf_counter()
                for _ in range(iters):
                    gs.replay()
                comm.barrier()
                us_s = (time.perf_counter() - t0) * 1e6 / iters
                comm.barrier()
                del gs, _so, cap_s
            else:
                for _ in range(5):
                    _ = torch.ops.symm_mem.one_shot_all_reduce(sb, "sum", comm.symm_group)
                comm.barrier()
                e_iters = 30
                t0 = time.perf_counter()
                for _ in range(e_iters):
                    _ = torch.ops.symm_mem.one_shot_all_reduce(sb, "sum", comm.symm_group)
                comm.barrier()
                us_s = (time.perf_counter() - t0) * 1e6 / e_iters
            busbw_s = (nbytes / (us_s * 1e3)) * 2.0 * (world - 1) / world
            if rank == 0:
                out_metrics[f"allreduce_symm_w{world}_{nbytes}"] = {
                    "us": round(us_s, 4),
                    "busbw_gbs": round(busbw_s, 4),
                }
                print(
                    f"METRIC pt_symm coll allreduce w={world} bytes={nbytes} path=symm_mem us={us_s:.4f} busbw_gbs={busbw_s:.4f}",
                    flush=True,
                )
            comm.barrier()
            del sb
            comm.barrier()

    for kind in ("allgather", "reducescatter"):
        for nbytes, warmup, iters in ag_rs_sizes:
            full_n = nbytes // 2
            shard_n = full_n // world
            inp = torch.full(
                (shard_n if kind == "allgather" else full_n,), 0.25, dtype=torch.bfloat16, device=dev
            )
            out = torch.empty(
                (full_n if kind == "allgather" else shard_n,), dtype=torch.bfloat16, device=dev
            )
            for _ in range(5):
                if kind == "allgather":
                    comm.all_gather_bf16(out, inp)
                else:
                    comm.reduce_scatter_bf16(out, inp, avg=False)
            comm.barrier()
            g = torch.cuda.CUDAGraph()
            with torch.cuda.graph(g):
                if kind == "allgather":
                    comm.all_gather_bf16(out, inp)
                else:
                    comm.reduce_scatter_bf16(out, inp, avg=False)
            comm.barrier()
            for _ in range(warmup):
                g.replay()
            comm.barrier()
            t0 = time.perf_counter()
            for _ in range(iters):
                g.replay()
            comm.barrier()
            us = (time.perf_counter() - t0) * 1e6 / iters
            busbw = (nbytes / (us * 1e3)) * (world - 1) / world
            if rank == 0:
                out_metrics[f"{kind}_w{world}_{nbytes}"] = {"us": round(us, 4), "busbw_gbs": round(busbw, 4)}
                print(
                    f"METRIC pt coll {kind} w={world} bytes={nbytes} us={us:.4f} busbw_gbs={busbw:.4f}",
                    flush=True,
                )
            del g, inp, out

    for rows, cols, warmup, iters in ar_rn_shapes:
        # Honest zero-extra-copy PyTorch baseline: in-place NCCL all_reduce + in-place residual add
        # + F.rms_norm, with 10x unrolled inside ONE CUDA Graph to eliminate Python replay overhead.
        # Non-constant per-rank/per-element inputs verify parity against an FP32 reference prior to timing.
        nbytes = rows * cols * 2
        idx = torch.arange(rows * cols, device=dev, dtype=torch.float32).reshape(rows, cols)
        inp_ref = (((idx % 17.0) - 8.0) * 0.125 + float(rank) * 0.25).to(torch.bfloat16)
        res = (((idx % 11.0) - 5.0) * 0.125).to(torch.bfloat16)
        w = (0.75 + (torch.arange(cols, device=dev, dtype=torch.float32) % 7.0) * 0.125).to(torch.bfloat16)
        # Single-step non-constant parity verification against exact FP32 reference
        t_chk = inp_ref.clone()
        comm.all_reduce_bf16(t_chk)
        t_chk.add_(res)
        y_chk = F.rms_norm(t_chk, (cols,), w, 1e-5)
        ar_expected = sum((((idx % 17.0) - 8.0) * 0.125 + float(r) * 0.25).to(torch.bfloat16).float() for r in range(world)).to(torch.bfloat16)
        x_expected = (ar_expected + res).float()
        rms_expected = torch.sqrt(x_expected.pow(2).mean(dim=-1, keepdim=True) + 1e-5)
        y_expected = (x_expected / rms_expected * w.float()).to(torch.bfloat16)
        assert float((y_chk.float() - y_expected.float()).abs().max().item()) < 0.03
        # Timed CUDA Graph: 10 distinct pre-allocated (send_bufs[j], recv_bufs[j], y_outs[j]) tuples inside
        # ONE CUDA Graph using zero-copy out-of-place ncclAllReduce(send -> recv) so fixed inputs NEVER drift
        # across replays, replayed n_rep times back-to-back inside ONE continuous GPU CUDA-event window
        # (ZERO barriers and ZERO copies inside timed events -- bit-for-bit matched to Alien's CGRAPH_RUN).
        unroll = 10
        send_bufs = [inp_ref.clone() for _ in range(unroll)]
        recv_bufs = [torch.empty_like(inp_ref) for _ in range(unroll)]
        y_outs = [None] * unroll
        for j in range(unroll):
            comm.all_reduce_bf16_oop(send_bufs[j], recv_bufs[j])
            recv_bufs[j].add_(res)
            y_outs[j] = F.rms_norm(recv_bufs[j], (cols,), w, 1e-5)
        comm.barrier()
        g = torch.cuda.CUDAGraph()
        with torch.cuda.graph(g):
            for j in range(unroll):
                comm.all_reduce_bf16_oop(send_bufs[j], recv_bufs[j])
                recv_bufs[j].add_(res)
                y_outs[j] = F.rms_norm(recv_bufs[j], (cols,), w, 1e-5)
        comm.barrier()
        for _ in range(max(2, warmup // unroll)):
            g.replay()
        torch.cuda.synchronize()
        comm.barrier()
        n_rep = max(1, iters // unroll)
        s_ev = torch.cuda.Event(enable_timing=True)
        e_ev = torch.cuda.Event(enable_timing=True)
        s_ev.record()
        for _ in range(n_rep):
            g.replay()
        e_ev.record()
        e_ev.synchronize()
        total_ms = s_ev.elapsed_time(e_ev)
        comm.barrier()
        # Exact post-timing parity check on unscaled fixed inputs after all n_rep * unroll replays!
        assert float((y_outs[-1].float() - y_expected.float()).abs().max().item()) < 0.03
        us = (total_ms * 1000.0) / (n_rep * unroll)
        busbw = (nbytes / (us * 1e3)) * 2.0 * (world - 1) / world
        if rank == 0:
            out_metrics[f"ar_rmsnorm_w{world}_{rows}x{cols}"] = {
                "us": round(us, 4),
                "busbw_gbs": round(busbw, 4),
                "backend": comm.oop_nccl_backend,
                "nccl_version": comm.oop_nccl_version,
            }
            print(
                f"METRIC pt coll ar_rmsnorm w={world} shape={rows}x{cols} bytes={nbytes} path={comm.oop_nccl_backend}_10x_plus_rmsnorm us={us:.4f} busbw_gbs={busbw:.4f}",
                flush=True,
            )
        del g, inp_ref, t_chk, y_chk, send_bufs, recv_bufs, y_outs, res, w


def run_tp_8b(
    comm: CommBackend, rank: int, tp: int, use_compile: bool, out_metrics: Dict[str, Any]
) -> None:
    """Workload 2: TP2 & TP4 Llama-3-8B BF16 Decode (B=1,8,32) & Prefill (S=128,512) + CUDA Graph."""
    dev = torch.device(f"cuda:{rank}")
    nl, d, dh = 32, 4096, 128
    hq, hkv, ff = 32 // tp, 8 // tp, 14336 // tp
    qkv_w = (hq + 2 * hkv) * dh
    max_seq = 512

    layers = []
    for _ in range(nl):
        layers.append(
            (
                torch.full((d,), 1.0, dtype=torch.bfloat16, device=dev),
                torch.full((qkv_w, d), 0.01, dtype=torch.bfloat16, device=dev),
                torch.full((d, hq * dh), 0.01, dtype=torch.bfloat16, device=dev),
                torch.full((d,), 1.0, dtype=torch.bfloat16, device=dev),
                torch.full((2 * ff, d), 0.01, dtype=torch.bfloat16, device=dev),
                torch.full((d, ff), 0.01, dtype=torch.bfloat16, device=dev),
            )
        )
    rnf = torch.full((d,), 1.0, dtype=torch.bfloat16, device=dev)
    k_caches = [torch.zeros((32, hkv, max_seq, dh), dtype=torch.bfloat16, device=dev) for _ in range(nl)]
    v_caches = [torch.zeros((32, hkv, max_seq, dh), dtype=torch.bfloat16, device=dev) for _ in range(nl)]
    cos_full = torch.ones((1, 1, max_seq, dh // 2), dtype=torch.bfloat16, device=dev)
    sin_full = torch.zeros((1, 1, max_seq, dh // 2), dtype=torch.bfloat16, device=dev)

    def attn_pre(x, rn1, wqkv, wo, kc, vc, cos, sin, b, sq, is_dec):
        h = _rmsnorm(x, rn1)
        qkv = F.linear(h, wqkv)
        q = qkv[..., : hq * dh].view(b, sq, hq, dh).transpose(1, 2)
        k = qkv[..., hq * dh : (hq + hkv) * dh].view(b, sq, hkv, dh).transpose(1, 2)
        v = qkv[..., (hq + hkv) * dh :].view(b, sq, hkv, dh).transpose(1, 2)
        q = _apply_rope(q, cos, sin)
        k = _apply_rope(k, cos, sin)
        if is_dec:
            kc[:b, :, 127:128, :].copy_(k)
            vc[:b, :, 127:128, :].copy_(v)
            att = F.scaled_dot_product_attention(
                q, kc[:b, :, :128, :], vc[:b, :, :128, :], is_causal=False, enable_gqa=True
            )
        else:
            att = F.scaled_dot_product_attention(q, k, v, is_causal=True, enable_gqa=True)
        att = att.transpose(1, 2).contiguous().view(b, sq, hq * dh)
        return F.linear(att, wo)

    def mlp_block(x, t, rn2, wgu, wdown):
        x2 = x + t
        h = _rmsnorm(x2, rn2)
        gu = F.linear(h, wgu)
        g_part, u_part = gu.chunk(2, dim=-1)
        ffo = F.silu(g_part) * u_part
        return x2, F.linear(ffo, wdown)

    attn_fn = _try_compile(attn_pre, use_compile)
    mlp_fn = _try_compile(mlp_block, use_compile)

    shapes = [
        ("decode_b1", 1, 1, True, 5, 40),
        ("decode_b8", 8, 1, True, 5, 30),
        ("decode_b32", 32, 1, True, 5, 20),
        ("prefill_s128", 1, 128, False, 3, 15),
        ("prefill_s512", 1, 512, False, 2, 10),
    ]

    with torch.inference_mode():
        for tag, b, sq, is_dec, warmup, iters in shapes:
            x0 = torch.full((b, sq, d), 0.1, dtype=torch.bfloat16, device=dev)
            cos = cos_full[:, :, 127:128, :] if is_dec else cos_full[:, :, :sq, :]
            sin = sin_full[:, :, 127:128, :] if is_dec else sin_full[:, :, :sq, :]

            ar_bytes = b * sq * d * 2
            use_symm_ar = comm.symm_ok and ((tp == 2 and ar_bytes <= 262144) or (tp == 4 and ar_bytes <= 8192))
            tp_symm_buf = None
            if use_symm_ar:
                tp_symm_buf = symm_mem.empty((b * sq * d,), dtype=torch.bfloat16, device=dev)
                symm_mem.rendezvous(tp_symm_buf, group=dist.group.WORLD)

            def _tp_ar(t_in: torch.Tensor) -> torch.Tensor:
                if tp_symm_buf is not None:
                    tp_symm_buf.copy_(t_in.reshape(-1))
                    return torch.ops.symm_mem.one_shot_all_reduce(tp_symm_buf, "sum", comm.symm_group).view_as(t_in)
                return comm.all_reduce_bf16(t_in)

            def full_pass():
                x = x0
                for l_idx in range(nl):
                    rn1, wqkv, wo, rn2, wgu, wdown = layers[l_idx]
                    t = attn_fn(x, rn1, wqkv, wo, k_caches[l_idx], v_caches[l_idx], cos, sin, b, sq, is_dec)
                    t = _tp_ar(t)
                    x, t2 = mlp_fn(x, t, rn2, wgu, wdown)
                    t2 = _tp_ar(t2)
                    x = x + t2
                return _rmsnorm(x, rnf)

            cap_s = torch.cuda.Stream(device=dev)
            with torch.cuda.stream(cap_s):
                for _ in range(3):
                    _ = full_pass()
            comm.barrier()

            g = torch.cuda.CUDAGraph()
            with torch.cuda.graph(g, stream=cap_s):
                _out = full_pass()
            comm.barrier()

            for _ in range(warmup):
                g.replay()
            comm.barrier()

            t0 = time.perf_counter()
            for _ in range(iters):
                g.replay()
            comm.barrier()
            ms = (time.perf_counter() - t0) * 1e3 / iters
            tok_s = (b * sq * 1000.0) / ms
            if rank == 0:
                out_metrics[f"tp{tp}_{tag}"] = {"ms": round(ms, 4), "tok_s": round(tok_s, 4)}
                print(
                    f"METRIC pt tp_llama8b tag={tag} tp={tp} b={b} s={sq} ms={ms:.4f} tok_s={tok_s:.4f}",
                    flush=True,
                )
            comm.barrier()
            del g, _out, x0, tp_symm_buf, cap_s
            comm.barrier()

    del layers, k_caches, v_caches, cos_full, sin_full, rnf
    torch.cuda.empty_cache()


class Llama1BLayerFn(nn.Module):
    """Single Llama-3-1B Transformer layer taking direct narrow weight views (zero SliceBackward zero-fills)."""

    def __init__(self, d: int = 2048, hq: int = 32, hkv: int = 8, dh: int = 64, ff: int = 8192) -> None:
        super().__init__()
        self.d = d
        self.hq = hq
        self.hkv = hkv
        self.dh = dh
        self.ff = ff
        self.qkv_w = (hq + 2 * hkv) * dh

    def forward(
        self,
        x: torch.Tensor,
        wqkv: torch.Tensor,
        wo: torch.Tensor,
        wgu: torch.Tensor,
        wdn: torch.Tensor,
        rn_w: torch.Tensor,
        cos: torch.Tensor,
        sin: torch.Tensor,
    ) -> torch.Tensor:
        b, sq, d = x.shape
        h = _rmsnorm(x, rn_w)
        qkv = F.linear(h, wqkv)
        q = qkv[..., : self.hq * self.dh].view(b, sq, self.hq, self.dh).transpose(1, 2)
        k = qkv[..., self.hq * self.dh : (self.hq + self.hkv) * self.dh].view(b, sq, self.hkv, self.dh).transpose(1, 2)
        v = qkv[..., (self.hq + self.hkv) * self.dh :].view(b, sq, self.hkv, self.dh).transpose(1, 2)
        q = _apply_rope(q, cos, sin)
        k = _apply_rope(k, cos, sin)
        att = F.scaled_dot_product_attention(q, k, v, is_causal=True, enable_gqa=True)
        att = att.transpose(1, 2).contiguous().view(b, sq, d)
        x2 = x + F.linear(att, wo)
        h2 = _rmsnorm(x2, rn_w)
        gu = F.linear(h2, wgu)
        g_p, u_p = gu.chunk(2, dim=-1)
        ffo = F.silu(g_p) * u_p
        return x2 + F.linear(ffo, wdn)


def _fsdp_setup_state(dev: torch.device, world: int, use_compile: bool) -> Dict[str, Any]:
    """Allocates sharded FSDP/ZeRO-2 Llama-3-1B weights, ping-pong staging buffers, and streams."""
    nl, b, sq, d = 16, 2, 512, 2048
    full_n = 60817408
    shard_n = full_n // world
    w_sh = [torch.full((shard_n,), 0.01, dtype=torch.bfloat16, device=dev) for _ in range(nl)]
    p_f32 = [nn.Parameter(torch.full((shard_n,), 0.01, dtype=torch.float32, device=dev)) for _ in range(nl)]
    g_sh = [torch.empty((shard_n,), dtype=torch.bfloat16, device=dev) for _ in range(nl)]
    layer_mod = _try_compile(Llama1BLayerFn().to(dev), use_compile)
    try:
        opt = torch.optim.AdamW(p_f32, lr=1e-4, betas=(0.9, 0.95), eps=1e-8, weight_decay=0.01, fused=True)
    except Exception:
        opt = torch.optim.AdamW(p_f32, lr=1e-4, betas=(0.9, 0.95), eps=1e-8, weight_decay=0.01)
    return {
        "nl": nl,
        "b": b,
        "sq": sq,
        "d": d,
        "w_sh": w_sh,
        "p_f32": p_f32,
        "g_sh": g_sh,
        "rn_w": torch.ones((d,), dtype=torch.bfloat16, device=dev),
        "cos": torch.ones((1, 1, sq, 32), dtype=torch.bfloat16, device=dev),
        "sin": torch.zeros((1, 1, sq, 32), dtype=torch.bfloat16, device=dev),
        "ag_bufs": [torch.empty((full_n,), dtype=torch.bfloat16, device=dev) for _ in range(2)],
        "gf_bufs": [torch.empty((full_n,), dtype=torch.bfloat16, device=dev) for _ in range(2)],
        "comm_stream": torch.cuda.Stream(device=dev, priority=-1),
        "comp_stream": torch.cuda.current_stream(device=dev),
        "ev_comp": [torch.cuda.Event(enable_timing=False) for _ in range(2)],
        "ev_ag": [torch.cuda.Event(enable_timing=False) for _ in range(2)],
        "ev_rs": [torch.cuda.Event(enable_timing=False) for _ in range(2)],
        "layer_mod": layer_mod,
        "opt": opt,
        "x_in": torch.full((b, sq, d), 0.1, dtype=torch.bfloat16, device=dev),
        "dy_in": torch.full((b, sq, d), 0.01, dtype=torch.bfloat16, device=dev),
    }


def _fsdp_prefetch(comm: CommBackend, st: Dict[str, Any], l_idx: int, wait_ev: Optional[torch.cuda.Event]) -> None:
    """Enqueues non-blocking AllGather of layer l_idx weights on the dedicated comm stream."""
    slot = l_idx & 1
    if wait_ev is not None:
        st["comm_stream"].wait_event(wait_ev)
    comm.all_gather_bf16(st["ag_bufs"][slot], st["w_sh"][l_idx], stream=st["comm_stream"])
    st["ev_ag"][slot].record(st["comm_stream"])


def _fsdp_one_step(comm: CommBackend, st: Dict[str, Any], do_opt: bool = True) -> None:
    """One overlapped FSDP2 step: 1 fwd + 1 bwd with zero SliceBackward zero-fills and fused AdamW."""
    nl, d = st["nl"], st["d"]
    ag_bufs, gf_bufs = st["ag_bufs"], st["gf_bufs"]
    comp_s, comm_s = st["comp_stream"], st["comm_stream"]
    ev_comp, ev_ag, ev_rs = st["ev_comp"], st["ev_ag"], st["ev_rs"]
    ys: List[Optional[torch.Tensor]] = []
    xs: List[torch.Tensor] = []
    ws: List[Tuple[torch.Tensor, torch.Tensor, torch.Tensor, torch.Tensor]] = []
    x = st["x_in"]
    _fsdp_prefetch(comm, st, 0, None)
    for l_idx in range(nl):
        slot = l_idx & 1
        comp_s.wait_event(ev_ag[slot])
        if l_idx + 1 < nl:
            _fsdp_prefetch(comm, st, l_idx + 1, ev_comp[1 - slot] if l_idx > 0 else None)
        ag_buf = ag_bufs[slot]
        ag_base = ag_buf.data_ptr()
        ag_end = ag_base + ag_buf.numel() * ag_buf.element_size()

        def _pack(t: torch.Tensor, _b=ag_base, _e=ag_end, _s=slot):
            ptr = t.data_ptr()
            if _b <= ptr < _e:
                return ("ag", _s, (ptr - _b) // t.element_size(), t.shape, t.stride())
            return t

        def _unpack(p):
            if isinstance(p, tuple) and len(p) == 5 and p[0] == "ag":
                _, s_id, elem_off, shp, strd = p
                return ag_bufs[s_id].as_strided(shp, strd, elem_off)
            return p

        xl = x.detach().requires_grad_(True)
        wqkv = ag_buf.narrow(0, 0, 6291456).view(3072, d).detach().requires_grad_(True)
        wo = ag_buf.narrow(0, 6291456, 4194304).view(d, d).detach().requires_grad_(True)
        wgu = ag_buf.narrow(0, 10485760, 33554432).view(16384, d).detach().requires_grad_(True)
        wdn = ag_buf.narrow(0, 44040192, 16777216).view(d, 8192).detach().requires_grad_(True)
        with torch.autograd.graph.saved_tensors_hooks(_pack, _unpack):
            yl = st["layer_mod"](xl, wqkv, wo, wgu, wdn, st["rn_w"], st["cos"], st["sin"])
        xs.append(xl)
        ws.append((wqkv, wo, wgu, wdn))
        ys.append(yl)
        x = yl
        ev_comp[slot].record(comp_s)

    dy = st["dy_in"]
    _fsdp_prefetch(comm, st, nl - 1, ev_comp[(nl - 1) & 1])
    for l_idx in range(nl - 1, -1, -1):
        slot = l_idx & 1
        comp_s.wait_event(ev_ag[slot])
        if l_idx <= nl - 3:
            comp_s.wait_event(ev_rs[slot])
        if l_idx > 0:
            _fsdp_prefetch(comm, st, l_idx - 1, ev_comp[1 - slot] if l_idx < nl - 1 else None)
        wqkv, wo, wgu, wdn = ws[l_idx]
        dx, gqkv, go, ggu, gdn = torch.autograd.grad(ys[l_idx], (xs[l_idx], wqkv, wo, wgu, wdn), dy)
        gf = gf_bufs[slot]
        gf.narrow(0, 0, 6291456).copy_(gqkv.reshape(-1))
        gf.narrow(0, 6291456, 4194304).copy_(go.reshape(-1))
        gf.narrow(0, 10485760, 33554432).copy_(ggu.reshape(-1))
        gf.narrow(0, 44040192, 16777216).copy_(gdn.reshape(-1))
        dy = dx.detach()
        ys[l_idx] = None
        ev_comp[slot].record(comp_s)
        comm_s.wait_event(ev_comp[slot])
        comm.reduce_scatter_bf16(st["g_sh"][l_idx], gf, avg=True, stream=comm_s)
        ev_rs[slot].record(comm_s)

    comp_s.wait_event(ev_rs[0])
    comp_s.wait_event(ev_rs[1])
    if do_opt:
        for l_idx in range(nl):
            st["p_f32"][l_idx].grad = st["g_sh"][l_idx].float()
        st["opt"].step()
        for l_idx in range(nl):
            st["w_sh"][l_idx].copy_(st["p_f32"][l_idx].data)
            st["p_f32"][l_idx].grad = None
    torch.cuda.synchronize()


def run_fsdp_1b(
    comm: CommBackend, rank: int, world: int, use_compile: bool, out_metrics: Dict[str, Any], parity_only: bool = False
) -> None:
    """Workload 3: DP4 Overlapped FSDP/ZeRO-2 Llama-3-1B BF16 Training (4 GPUs, B=2/GPU, S=512)."""
    st = _fsdp_setup_state(torch.device(f"cuda:{rank}"), world, use_compile)
    if parity_only:
        _fsdp_one_step(comm, st, do_opt=False)
        if rank == 0:
            for tag, idx in (("l0", 0), ("l15", 15)):
                gf32 = st["g_sh"][idx].float()
                sumsq = float(torch.sum(gf32 * gf32).item())
                print(
                    f"PARITY_GRAD pt {tag} l2={math.sqrt(sumsq):.4f} sumsq={sumsq:.4f} "
                    f"gqkv0={float(gf32[0].item()):.4f} go0={float(gf32[6291456].item()):.4f} "
                    f"ggu0={float(gf32[10485760].item()):.4f}",
                    flush=True,
                )
        return

    for _ in range(2):
        _fsdp_one_step(comm, st, do_opt=True)
    comm.barrier()
    iters = 8
    t0 = time.perf_counter()
    for _ in range(iters):
        _fsdp_one_step(comm, st, do_opt=True)
    comm.barrier()
    step_ms = (time.perf_counter() - t0) * 1e3 / iters
    global_toks = world * st["b"] * st["sq"]
    tok_s = (global_toks * 1000.0) / step_ms
    if rank == 0:
        out_metrics[f"fsdp_llama1b_w{world}"] = {
            "step_ms": round(step_ms, 4),
            "tok_s": round(tok_s, 4),
            "global_toks": global_toks,
        }
        print(
            f"METRIC pt fsdp_llama1b w={world} b_per_gpu={st['b']} s={st['sq']} global_toks={global_toks} "
            f"step_ms={step_ms:.4f} tok_s={tok_s:.4f}",
            flush=True,
        )


def _worker(
    rank: int,
    world: int,
    port: int,
    mode: str,
    use_native: bool,
    use_compile: bool,
    out_file: str,
) -> None:
    comm = CommBackend(rank, world, port, use_native)
    p2p_lvl = os.environ.get("NCCL_P2P_LEVEL", "auto")
    if rank == 0:
        print(f"INFO pt w={world} nccl_p2p_level={p2p_lvl} symm={int(comm.symm_ok)}", flush=True)
    metrics: Dict[str, Any] = {
        "world": world,
        "nccl_backend": comm.backend_name,
        "symm_mem_enabled": comm.symm_ok,
        "nccl_p2p_level": p2p_lvl,
        "torch_compile": use_compile,
        "pytorch_version": torch.__version__.split("+", 1)[0],
    }
    try:
        if mode in ("all", "colls"):
            run_colls(comm, rank, world, metrics)
        if mode in ("all", "tp"):
            run_tp_8b(comm, rank, world, use_compile, metrics)
        if world == 4 and mode in ("all", "fsdp", "fsdp-parity"):
            run_fsdp_1b(comm, rank, world, use_compile, metrics, parity_only=(mode == "fsdp-parity"))
        if rank == 0 and out_file:
            with open(out_file, "w", encoding="utf-8") as f:
                json.dump(metrics, f, indent=2)
                f.write("\n")
    finally:
        comm.destroy()


def main() -> int:
    ap = argparse.ArgumentParser(description="Multi-GPU PyTorch Benchmark (TP2/TP4 + FSDP + Collectives)")
    ap.add_argument("--world", type=int, default=4, choices=[2, 4], help="Number of GPUs (2 or 4)")
    ap.add_argument("--port", type=int, default=29780, help="Bootstrap TCP port")
    ap.add_argument(
        "--mode", default="all", choices=["all", "colls", "tp", "fsdp", "fsdp-parity"], help="Benchmark slice"
    )
    ap.add_argument("--no-compile", action="store_true", help="Disable torch.compile")
    ap.add_argument("--out-json", default="", help="Optional JSON output path")
    args = ap.parse_args()

    # Identical out-of-the-box NCCL_P2P_LEVEL policy as Alien driver (MEDIUM-C):
    # W=2 -> SYS (enables PCIe P2P across PHB); W=4 -> unset/auto (avoids 4-GPU PHB collapse).
    if "NCCL_P2P_LEVEL" not in os.environ and args.world == 2:
        os.environ["NCCL_P2P_LEVEL"] = "SYS"

    use_native = _probe_native_nccl()
    use_compile = not args.no_compile
    mp.spawn(
        _worker,
        args=(args.world, args.port, args.mode, use_native, use_compile, args.out_json),
        nprocs=args.world,
        join=True,
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
