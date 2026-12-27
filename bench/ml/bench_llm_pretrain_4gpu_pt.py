#!/usr/bin/env python3
"""
4-GPU data-parallel LLM pretraining benchmark -- PyTorch 2.17 companion to the Alien-ML engine.

Model definitions come from standalone/llm_pretrain_ref_pt.py. Production-style AMP training:
f32 master params, torch.autocast(bf16) fwd+loss, f32 grads, fused AdamW(0.9,0.95,eps 1e-8,
wd 0.1), clip_grad_norm_(1.0, foreach), per-block torch.compile regions (+ embedding, + head),
attention = SDPA (flash), optional per-block activation checkpointing (--ckpt).

Environment note: torch.distributed's NCCL in this build is a static dummy stub, so a Gloo
process group is used only for the 128-byte ncclUniqueId broadcast, host barriers and result
gathering, while gradient all-reduce goes through the real /tmp/cuda_libs/libnccl.so.2.10.3 via
ctypes on PyTorch CUDA tensor pointers / CUDA streams.

Gradient sync (f32, ncclAvg over 4 ranks), buckets mirror the flat weight layout buffers
(head, layer_{L-1}, ..., layer_0, emb; or emb+head joint with --joint-embhead). All grads are
views into ONE flat f32 buffer (bucket = contiguous slice; params at their flat-layout offsets):
  overlap   : post-accumulate-grad hooks; when a bucket's last param fires, an event is recorded on
              the compute stream, the comm stream waits on it and launches an in-place
              ncclAllReduce(avg) of that bucket (launched in fixed bucket order on every rank).
              The compute stream waits for the comm stream before clip/optimizer.
  nooverlap : a single ncclAllReduce over the whole flat buffer after backward, compute stream.
  overlap_bf16 : as overlap, but each bucket is cast f32->bf16 into a flat bf16 buffer,
              ncclAllReduce(ncclBfloat16, avg) and cast back into the f32 bucket, all on the comm
              stream before the join (torch.distributed bf16_compress_hook semantics).
  --mode all (default) runs overlap, nooverlap, overlap_bf16; the fastest is marked "selected".
  No NCCL_* env vars are set by this script (host /etc/nccl.conf defaults; overrides recorded as
  "nccl_env" in the JSON).

Usage
  python bench_llm_pretrain_4gpu_pt.py --config gpt12l --S 1024 --B-global 32 \
      [--ckpt] [--warmup 5] [--iters 20] [--mode overlap|nooverlap|overlap_bf16|both|all] [--json OUT]
"""

import argparse
import ctypes
import datetime
import json
import os
import shutil
import socket
import statistics
import sys
import tempfile
import threading
import time
import traceback

import torch
import torch._dynamo
import torch.distributed as dist
import torch.multiprocessing as mp
import torch.nn as nn
from torch.utils.checkpoint import checkpoint

_REF_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "standalone")
if _REF_DIR not in sys.path:
    sys.path.insert(0, _REF_DIR)
import llm_pretrain_ref_pt as ref  # noqa: E402

WORLD = 4
PEAK_FLOPS_4GPU = 1248e12  # 4 x 312 TFLOP/s dense bf16 (A100)

NCCL_SUM = 0
NCCL_AVG = 4
NCCL_FLOAT32 = 7
NCCL_BFLOAT16 = 9
_NCCL_DTYPE = {torch.float32: NCCL_FLOAT32, torch.bfloat16: NCCL_BFLOAT16}

ABORT_KEY = "llm_bench_abort"

MODE_SETS = {
    "overlap": ["overlap"],
    "nooverlap": ["nooverlap"],
    "overlap_bf16": ["overlap_bf16"],
    "both": ["overlap", "nooverlap"],
    "all": ["overlap", "nooverlap", "overlap_bf16"],
}
COMM_PATTERN = {
    "overlap": "per-bucket f32 allreduce on comm stream",
    "nooverlap": "single flat f32 allreduce on compute stream",
    "overlap_bf16": "per-bucket f32->bf16 cast + bf16 allreduce(avg) + bf16->f32 cast on comm stream",
}


class AbortRequested(RuntimeError):
    pass


class PhaseFailed(RuntimeError):
    def __init__(self, phase, status, reasons):
        super().__init__(f"phase {phase} failed: {status}")
        self.phase, self.status, self.reasons = phase, status, reasons


# ---------------------------------------------------------------------------
# Real NCCL via ctypes (Gloo only bootstraps the ncclUniqueId)
# ---------------------------------------------------------------------------


class NcclUniqueId(ctypes.Structure):
    _fields_ = [("internal", ctypes.c_uint8 * 128)]


class RealNcclComm:
    def __init__(self, rank, world_size, lib_path="/tmp/cuda_libs/libnccl.so.2.10.3"):
        self.rank, self.world_size = rank, world_size
        self.lib = lib = ctypes.CDLL(lib_path)
        vp, sz, ci = ctypes.c_void_p, ctypes.c_size_t, ctypes.c_int
        lib.ncclGetUniqueId.argtypes = [ctypes.POINTER(NcclUniqueId)]
        lib.ncclGetUniqueId.restype = ci
        lib.ncclCommInitRank.argtypes = [ctypes.POINTER(vp), ci, NcclUniqueId, ci]
        lib.ncclCommInitRank.restype = ci
        lib.ncclCommDestroy.argtypes = [vp]
        lib.ncclCommDestroy.restype = ci
        lib.ncclCommAbort.argtypes = [vp]
        lib.ncclCommAbort.restype = ci
        lib.ncclAllReduce.argtypes = [vp, vp, sz, ci, ci, vp, vp]
        lib.ncclAllReduce.restype = ci
        lib.ncclBroadcast.argtypes = [vp, vp, sz, ci, ci, vp, vp]
        lib.ncclBroadcast.restype = ci
        lib.ncclGetErrorString.argtypes = [ci]
        lib.ncclGetErrorString.restype = ctypes.c_char_p

        uid = NcclUniqueId()
        raw = None
        if rank == 0:
            self._check(lib.ncclGetUniqueId(ctypes.byref(uid)), "ncclGetUniqueId")
            raw = bytes(bytearray(uid.internal))
        obj = [raw]
        dist.broadcast_object_list(obj, src=0)  # gloo: 128-byte uid
        ctypes.memmove(ctypes.byref(uid), obj[0], 128)
        self.comm = ctypes.c_void_p()
        self._check(lib.ncclCommInitRank(ctypes.byref(self.comm), world_size, uid, rank), "ncclCommInitRank")
        self._lock = threading.Lock()
        self.aborted = False

    def _check(self, rc, name):
        if rc != 0:
            msg = self.lib.ncclGetErrorString(rc)
            raise RuntimeError(f"NCCL error in {name}: code={rc} ({msg.decode() if msg else ''})")

    @staticmethod
    def _sh(stream):
        s = stream if stream is not None else torch.cuda.current_stream()
        return ctypes.c_void_p(s.cuda_stream)

    def _comm(self):
        c = self.comm
        if c is None or self.aborted:
            raise AbortRequested("NCCL communicator aborted")
        return c

    def all_reduce(self, buf, op=NCCL_AVG, stream=None):
        """In-place all-reduce of a contiguous CUDA tensor on `stream` (default: current)."""
        ptr = ctypes.c_void_p(buf.data_ptr())
        self._check(self.lib.ncclAllReduce(ptr, ptr, buf.numel(), _NCCL_DTYPE[buf.dtype], op,
                                           self._comm(), self._sh(stream)), "ncclAllReduce")

    def broadcast(self, buf, root=0, stream=None):
        ptr = ctypes.c_void_p(buf.data_ptr())
        self._check(self.lib.ncclBroadcast(ptr, ptr, buf.numel(), _NCCL_DTYPE[buf.dtype], root,
                                           self._comm(), self._sh(stream)), "ncclBroadcast")

    def abort(self):
        with self._lock:
            if self.comm is not None and not self.aborted:
                self.aborted = True
                c, self.comm = self.comm, None
                self.lib.ncclCommAbort(c)

    def destroy(self):
        with self._lock:
            if self.comm is not None and not self.aborted:
                c, self.comm = self.comm, None
                self.lib.ncclCommDestroy(c)


class Watchdog(threading.Thread):
    """Polls the TCPStore for an abort flag set by any rank (OOM / error). On abort it calls
    ncclCommAbort so kernels blocked on a dead peer exit and the main thread can unwind."""

    def __init__(self, store, nccl):
        super().__init__(daemon=True)
        self.store, self.nccl = store, nccl
        self.flag = threading.Event()
        self.stop = threading.Event()

    def run(self):
        while not self.stop.is_set():
            try:
                if self.store.check([ABORT_KEY]):
                    self.flag.set()
                    self.nccl.abort()
                    return
            except Exception:
                return
            self.stop.wait(0.5)


# ---------------------------------------------------------------------------
# Gradient buckets
# ---------------------------------------------------------------------------


class GradBuckets:
    def __init__(self, model, cfg, nccl, joint_embhead=False, need_bf16=False):
        self.nccl = nccl
        params = dict(model.named_parameters())
        bl = {name: (n, ents) for name, n, ents in ref.buffer_layouts(cfg)}
        L = cfg["L"]
        groups = []  # (bucket_name, [(buf_name)], ...) in launch order
        if joint_embhead:
            groups += [(f"layer_{l}", [f"layer_{l}"]) for l in reversed(range(L))]
            groups.append(("emb+head", ["head", "emb"]))
        else:
            groups.append(("head", ["head"]))
            groups += [(f"layer_{l}", [f"layer_{l}"]) for l in reversed(range(L))]
            groups.append(("emb", ["emb"]))
        total = sum(bl[b][0] for _, bufs in groups for b in bufs)
        self.flat = torch.zeros(total, dtype=torch.float32, device="cuda")
        self.names, self.slices, self.counts = [], [], []
        self.param_bucket = {}
        self.params = []
        base = 0
        for bname, bufs in groups:
            start = base
            cnt = 0
            for b in bufs:
                n, ents = bl[b]
                for pname, off, shape in ents:
                    p = params[pname]
                    p.grad = self.flat[base + off: base + off + p.numel()].view(shape)
                    self.param_bucket[p] = len(self.names)
                    self.params.append(p)
                    cnt += 1
                base += n
            self.names.append(bname)
            self.slices.append(self.flat[start:base])
            self.counts.append(cnt)
        assert len(self.params) == len(params), "every parameter must be in a bucket"
        self.nb = len(self.names)
        # bf16 compression buffer (overlap_bf16): same bucket slicing as the f32 flat buffer
        self.flat_bf16, self.slices_bf16 = None, None
        if need_bf16:
            self.flat_bf16 = torch.zeros(total, dtype=torch.bfloat16, device="cuda")
            self.slices_bf16 = []
            for sl in self.slices:
                off = sl.storage_offset() - self.flat.storage_offset()
                self.slices_bf16.append(self.flat_bf16[off: off + sl.numel()])
        self.bf16 = False
        self.comm_stream = torch.cuda.Stream(priority=-1)
        self.ready_ev = [torch.cuda.Event(enable_timing=True) for _ in range(self.nb)]
        self.done_ev = [torch.cuda.Event(enable_timing=True) for _ in range(self.nb)]
        self.enabled = False
        self.remaining = list(self.counts)
        self.ready = [False] * self.nb
        self.next_launch = 0
        self.fire_log = []  # (bucket, host perf_counter) per launch, for diagnostics
        for p in self.params:
            p.register_post_accumulate_grad_hook(self._hook)

    def zero(self):
        self.flat.zero_()

    def begin(self, enabled, bf16=False):
        self.enabled = enabled
        self.bf16 = bf16
        self.remaining = list(self.counts)
        self.ready = [False] * self.nb
        self.next_launch = 0
        self.fire_log = []

    def _hook(self, p):
        if not self.enabled:
            return
        b = self.param_bucket[p]
        self.remaining[b] -= 1
        if self.remaining[b] == 0:
            self.ready[b] = True
            # launch strictly in bucket order so every rank issues identical NCCL sequences
            while self.next_launch < self.nb and self.ready[self.next_launch]:
                self._launch(self.next_launch)
                self.next_launch += 1

    def _launch(self, b):
        cur = torch.cuda.current_stream()
        self.ready_ev[b].record(cur)
        self.comm_stream.wait_event(self.ready_ev[b])
        if self.bf16:
            self._allreduce_bf16(b)
        else:
            self.nccl.all_reduce(self.slices[b], NCCL_AVG, stream=self.comm_stream)
        self.done_ev[b].record(self.comm_stream)
        self.fire_log.append((b, time.perf_counter()))

    def finish(self):
        """Called after backward in overlap mode. Returns # of buckets that had to be force-launched."""
        forced = 0
        while self.next_launch < self.nb:
            self._launch(self.next_launch)
            self.next_launch += 1
            forced += 1
        torch.cuda.current_stream().wait_stream(self.comm_stream)
        self.enabled = False
        return forced

    def _allreduce_bf16(self, b):
        """bf16_compress_hook semantics on the comm stream: f32 bucket -> bf16 buffer,
        ncclAllReduce(bf16, avg) in place, bf16 -> f32 bucket (all before the join)."""
        cs = self.comm_stream
        with torch.cuda.stream(cs):
            self.slices_bf16[b].copy_(self.slices[b])
            self.nccl.all_reduce(self.slices_bf16[b], NCCL_AVG, stream=cs)
            self.slices[b].copy_(self.slices_bf16[b])

    def allreduce_buckets(self, stream):
        for b in range(self.nb):
            self.nccl.all_reduce(self.slices[b], NCCL_AVG, stream=stream)

    def allreduce_buckets_bf16(self):
        for b in range(self.nb):
            self._allreduce_bf16(b)

    def allreduce_flat(self, stream=None):
        self.nccl.all_reduce(self.flat, NCCL_AVG, stream=stream)


class CkptBlock(nn.Module):
    def __init__(self, block):
        super().__init__()
        self.block = block

    def forward(self, x, cos, sin):
        return checkpoint(self.block, x, cos, sin, use_reentrant=False)


# ---------------------------------------------------------------------------
# Benchmark worker
# ---------------------------------------------------------------------------


def _is_oom(e):
    if isinstance(e, torch.cuda.OutOfMemoryError):
        return True
    s = repr(e).lower()
    return "out of memory" in s or "outofmemory" in s


def _med(x):
    return statistics.median(x) if x else float("nan")


def _mean(x):
    return statistics.fmean(x) if x else float("nan")


class Bench:
    def __init__(self, rank, args, store, nccl, wd):
        self.rank, self.args, self.store, self.nccl, self.wd = rank, args, store, nccl, wd
        self.cfg = ref.make_cfg(args.config, args.cfg_json)
        self.S, self.Bg = args.S, args.B_global
        assert self.Bg % WORLD == 0, "B_global must be divisible by 4"
        self.Bl = self.Bg // WORLD
        self.modes = MODE_SETS[args.mode]
        self.cur_phase = None
        self.inject = None  # (phase, rank): raise a fake OOM there (tests the abort path)
        if args.inject_oom:
            ph, rk = args.inject_oom.split(":")
            self.inject = (ph, int(rk))
        self.log0(f"[rank0] cfg={json.dumps(self.cfg)} S={self.S} B_global={self.Bg} B_local={self.Bl}")

    def log0(self, *a):
        if self.rank == 0:
            print(*a, flush=True)

    # -- failure handling ---------------------------------------------------
    def signal_abort(self, reason):
        try:
            self.store.set(ABORT_KEY, f"rank{self.rank}:{reason}"[:500])
        except Exception:
            pass
        self.nccl.abort()

    def check_abort(self):
        if self.wd.flag.is_set() or self.nccl.aborted:
            raise AbortRequested("abort requested by a peer rank")

    def phase(self, name, fn):
        err, ret = None, None
        self.cur_phase = name
        try:
            ret = fn()
        except AbortRequested as e:
            err = ("peer_abort", str(e))
        except Exception as e:  # noqa: BLE001
            kind = "oom" if _is_oom(e) else "error"
            msg = str(e).strip().splitlines()[0][:300] if str(e).strip() else repr(e)
            err = (kind, msg)
            if kind == "error":
                traceback.print_exc()
            print(f"[rank{self.rank}] phase {name}: {kind}: {msg}", flush=True)
            self.signal_abort(kind)
        code = {None: 0, "peer_abort": 1, "error": 2, "oom": 3}[err[0] if err else None]
        t = torch.tensor([code], dtype=torch.int64)
        dist.all_reduce(t, op=dist.ReduceOp.MAX)
        if t.item() != 0:
            reasons = [None] * WORLD
            dist.all_gather_object(reasons, err)
            status = "oom" if any(r and r[0] == "oom" for r in reasons) else "error"
            raise PhaseFailed(name, status, reasons)
        return ret

    # -- setup --------------------------------------------------------------
    def build(self):
        a, cfg = self.args, self.cfg
        torch.backends.cuda.matmul.allow_tf32 = False
        torch.backends.cudnn.allow_tf32 = False
        dev = torch.device("cuda", self.rank)
        with torch.device(dev):
            model = ref.LM(cfg, attn_impl=a.attn)
        ref.init_weights(model, std=0.02, seed=1234)
        for p in model.parameters():  # identical replicas: broadcast rank 0's init
            self.nccl.broadcast(p.data, root=0)
        torch.cuda.synchronize()
        self.model = model
        self.buckets = GradBuckets(model, cfg, self.nccl, joint_embhead=a.joint_embhead,
                                   need_bf16="overlap_bf16" in self.modes)
        self.params = self.buckets.params
        self.opt = torch.optim.AdamW(self.params, lr=a.lr, betas=(0.9, 0.95), eps=1e-8,
                                     weight_decay=0.1, fused=True)
        g = torch.Generator(device=dev)
        g.manual_seed(1000 + self.rank)
        tok = torch.randint(0, cfg["V"], (self.Bl, self.S + 1), generator=g, device=dev)
        self.ids = tok[:, :-1].contiguous()
        self.tgt = tok[:, 1:].contiguous()
        self.cos, self.sin = model.rope(self.S, dev)
        self.tied = model.tied_wte()

        mode = a.compile_mode
        if mode == "none":
            comp = lambda m: m  # noqa: E731
        else:
            kw = {} if mode == "default" else {"mode": mode}
            comp = lambda m: torch.compile(m, dynamic=False, **kw)  # noqa: E731
        self.emb_fn = comp(model.emb)
        self.head_fn = comp(model.head)
        self.blk_fns = [comp(CkptBlock(b) if a.ckpt else b) for b in model.blocks]
        self.n_params = sum(p.numel() for p in model.parameters())
        self.log0(f"[rank0] params={self.n_params:,} buckets={self.buckets.nb} "
                  f"flat_grad_elems={self.buckets.flat.numel():,} compile_mode={mode} attn={a.attn} ckpt={a.ckpt}")

    # -- one training step --------------------------------------------------
    def step(self, comm, diag=False):
        bk = self.buckets
        bk.zero()
        bk.begin(comm in ("overlap", "overlap_bf16"), bf16=(comm == "overlap_bf16"))
        cur = torch.cuda.current_stream()
        with torch.autocast("cuda", dtype=torch.bfloat16):
            x = self.emb_fn(self.ids)
            for f in self.blk_fns:
                x = f(x, self.cos, self.sin)
            loss = self.head_fn(x, self.tgt, self.tied)
        if self.inject is not None and self.inject == (self.cur_phase, self.rank):
            raise torch.cuda.OutOfMemoryError("CUDA out of memory (injected by --inject-oom for testing)")
        if diag:
            ev_b0 = torch.cuda.Event(enable_timing=True)
            ev_b1 = torch.cuda.Event(enable_timing=True)
            ev_b0.record(cur)
            h0 = time.perf_counter()
        loss.backward()
        if diag:
            h1 = time.perf_counter()
            ev_b1.record(cur)
        forced = 0
        if comm in ("overlap", "overlap_bf16"):
            forced = bk.finish()
        elif comm == "nooverlap":
            bk.allreduce_flat(stream=cur)
        torch.nn.utils.clip_grad_norm_(self.params, 1.0, foreach=True)
        self.opt.step()
        if diag:
            torch.cuda.synchronize()
            bwd_ms = ev_b0.elapsed_time(ev_b1)
            log = list(bk.fire_log)
            ready = [ev_b0.elapsed_time(bk.ready_ev[b]) for b in range(bk.nb)]
            done = [ev_b0.elapsed_time(bk.done_ev[b]) for b in range(bk.nb)]
            host = {b: (t - h0) * 1e3 for b, t in log}
            return loss, dict(bwd_gpu_ms=bwd_ms, bwd_host_ms=(h1 - h0) * 1e3, ready_ms=ready, done_ms=done,
                              host_fire_ms=[host.get(b, float("nan")) for b in range(bk.nb)], forced=forced)
        return loss, forced

    def timed(self, fn, n):
        ts = []
        for _ in range(n):
            torch.cuda.synchronize()
            t0 = time.perf_counter()
            fn()
            torch.cuda.synchronize()
            ts.append((time.perf_counter() - t0) * 1e3)
            self.check_abort()
        return ts

    def max_over_ranks(self, vals):
        t = torch.tensor(vals, dtype=torch.float64)
        dist.all_reduce(t, op=dist.ReduceOp.MAX)
        return t.tolist()

    def resync(self):
        """Broadcast rank 0's params and AdamW state (compute-only steps use unreduced local grads,
        so replicas diverge there); afterwards synchronized steps keep replicas bitwise identical."""
        with torch.no_grad():
            for p in self.params:
                self.nccl.broadcast(p.data, root=0)
                st = self.opt.state.get(p, {})
                for k in ("exp_avg", "exp_avg_sq"):
                    if k in st:
                        self.nccl.broadcast(st[k], root=0)
        torch.cuda.synchronize()

    def params_in_sync(self):
        with torch.no_grad():
            sums = torch.stack([p.detach().double().sum() for p in self.params]).cpu()
        allv = [None] * WORLD
        dist.all_gather_object(allv, sums)
        return max(float((v - allv[0]).abs().max()) for v in allv)

    # -- phases -------------------------------------------------------------
    def run(self):
        a, cfg, S, Bg = self.args, self.cfg, self.S, self.Bg
        n_total, n_mm = ref.param_counts(cfg)
        fpt = ref.flops_per_token(cfg, S)
        modes = self.modes
        base = dict(config=(a.config + "+custom") if a.cfg_json else a.config, S=S, B_global=Bg, ckpt=bool(a.ckpt),
                    compile_mode=a.compile_mode, n_params=n_total, n_matmul_params=n_mm,
                    attn=a.attn, joint_embhead=bool(a.joint_embhead), compile_cache=a.compile_cache_desc,
                    torch=torch.__version__, nccl="libnccl.so.2.10.3 (ctypes)",
                    nccl_env={k: v for k, v in sorted(os.environ.items()) if k.startswith("NCCL_")})
        results = []
        try:
            self.phase("build", self.build)
            base["n_buckets"] = self.buckets.nb

            # compile + warmup (compute-only, no NCCL so an OOM here cannot hang peers)
            def compile_warm():
                t0 = time.perf_counter()
                loss, _ = self.step("none")
                torch.cuda.synchronize()
                c = time.perf_counter() - t0
                self.check_abort()
                l0 = loss.item()
                for _ in range(max(0, a.warmup - 1)):
                    self.step("none")
                    torch.cuda.synchronize()
                    self.check_abort()
                return c, l0
            compile_s, loss0 = self.phase("compile", compile_warm)
            compile_s = max(self.max_over_ranks([compile_s]))
            base["compile_s"] = round(compile_s, 2)
            self.log0(f"[rank0] compile + first step: {compile_s:.1f}s (loss0={loss0:.4f}); "
                      f"dynamo unique graphs={torch._dynamo.utils.counters['stats'].get('unique_graphs', 0)}")

            t_comp = self.phase("compute", lambda: self.timed(lambda: self.step("none"), a.iters))
            t_comp_max = self.max_over_ranks(t_comp)

            cs = self.buckets.comm_stream

            def comm_b():
                self.buckets.allreduce_buckets(cs)
                torch.cuda.current_stream().wait_stream(cs)

            def comm_flat():
                self.buckets.allreduce_flat()

            def comm_b16():
                self.buckets.allreduce_buckets_bf16()
                torch.cuda.current_stream().wait_stream(cs)

            def comm_phase():
                self.timed(comm_b, 3)
                tb = self.timed(comm_b, a.iters)
                self.timed(comm_flat, 2)
                tf = self.timed(comm_flat, a.iters)
                t16 = [0.0] * a.iters
                if "overlap_bf16" in modes:
                    self.timed(comm_b16, 2)
                    t16 = self.timed(comm_b16, a.iters)
                return tb, tf, t16
            tb, tf, t16 = self.phase("comm", comm_phase)
            tb_max, tf_max, t16_max = self.max_over_ranks(tb), self.max_over_ranks(tf), self.max_over_ranks(t16)
            T_compute = _med(t_comp_max)
            T_comm = {"overlap": _med(tb_max), "nooverlap": _med(tf_max), "overlap_bf16": _med(t16_max)}
            flat_gb = self.buckets.flat.numel() * 4 / 1e9
            self.log0(f"[rank0] T_compute={T_compute:.2f} ms  T_comm(per-bucket)={T_comm['overlap']:.2f} ms  "
                      f"T_comm(single flat)={T_comm['nooverlap']:.2f} ms  "
                      f"(grad bytes {flat_gb:.3f} GB -> algbw {flat_gb / (T_comm['nooverlap'] / 1e3):.2f} GB/s, "
                      f"busbw {flat_gb * 1.5 / (T_comm['nooverlap'] / 1e3):.2f} GB/s)"
                      + (f"  T_comm(per-bucket bf16 incl. casts)={T_comm['overlap_bf16']:.2f} ms"
                         if "overlap_bf16" in modes else ""))

            for mode in modes:
                def run_mode():
                    self.resync()
                    torch.cuda.empty_cache()
                    torch.cuda.reset_peak_memory_stats()
                    diag = None
                    for _ in range(a.warmup):
                        self.step(mode)
                        torch.cuda.synchronize()
                        self.check_abort()
                    if mode in ("overlap", "overlap_bf16"):
                        _, diag = self.step(mode, diag=True)
                        self.check_abort()
                    losses = []

                    def one():
                        loss, forced = self.step(mode)
                        losses.append((loss, forced))
                    ts = self.timed(one, a.iters)
                    torch.cuda.synchronize()
                    lv = [l.item() for l, _ in losses]
                    forced = sum(f for _, f in losses)
                    mem = [torch.cuda.max_memory_allocated() / 2**30, torch.cuda.max_memory_reserved() / 2**30]
                    return ts, lv, forced, mem, diag
                ts, lv, forced, mem, diag = self.phase(mode, run_mode)
                ts_max = self.max_over_ranks(ts)
                mem_max = self.max_over_ranks(mem)
                drift = self.params_in_sync()
                step_med = _med(ts_max)
                tok_s = Bg * S / (step_med / 1e3)
                ovl = 100.0 * min(1.0, max(0.0, (T_compute + T_comm[mode] - step_med) / T_comm[mode]))
                r = dict(base)
                r.update(mode=mode, status="ok",
                         step_ms_median=round(step_med, 3), step_ms_mean=round(_mean(ts_max), 3),
                         step_ms_median_rank0=round(_med(ts), 3), step_ms_mean_rank0=round(_mean(ts), 3),
                         step_ms_min=round(min(ts_max), 3), step_ms_max=round(max(ts_max), 3),
                         tok_s=round(tok_s, 1), mfu_pct=round(100.0 * fpt * tok_s / PEAK_FLOPS_4GPU, 2),
                         overlap_pct=round(ovl, 1), t_compute_ms=round(T_compute, 3),
                         t_comm_ms=round(T_comm[mode], 3),
                         t_comm_pattern=COMM_PATTERN[mode], grad_comm_dtype="bf16" if mode == "overlap_bf16" else "f32",
                         peak_alloc_gib=round(mem_max[0], 3), peak_reserved_gib=round(mem_max[1], 3),
                         flops_per_token=fpt, loss_first=round(lv[0], 4), loss_last=round(lv[-1], 4),
                         params_max_rank_drift=drift, forced_bucket_launches=forced,
                         warmup=a.warmup, iters=a.iters)
                if diag is not None:
                    ready = diag["ready_ms"]
                    bwd = diag["bwd_gpu_ms"]
                    names = self.buckets.names
                    blk_idx = [i for i, n in enumerate(names) if n.startswith("layer_")]
                    first_blk = ready[blk_idx[0]]
                    mono = all(ready[i] <= ready[i + 1] + 1e-3 for i in range(len(ready) - 1))
                    per_block = bool(mono and first_blk < 0.6 * bwd and diag["forced"] == 0)
                    exposed = max(diag["done_ms"]) - bwd
                    r.update(hooks_per_block=per_block, bwd_gpu_ms=round(bwd, 3),
                             bucket_ready_ms={names[i]: round(ready[i], 2) for i in range(len(names))},
                             comm_tail_after_bwd_ms=round(exposed, 3))
                    self.log0(f"[rank0] overlap diag: backward GPU {bwd:.2f} ms (host {diag['bwd_host_ms']:.2f} ms); "
                              f"bucket ready (GPU ms since bwd start): "
                              + ", ".join(f"{names[i]}={ready[i]:.1f}" for i in range(len(names)))
                              + f"; last comm done at {max(diag['done_ms']):.1f} ms (tail {exposed:.2f} ms after bwd)")
                    self.log0(f"[rank0] hooks fire per block during backward: {per_block} "
                              f"(first block bucket ready at {first_blk:.1f}/{bwd:.1f} ms, monotone={mono}, "
                              f"forced={diag['forced']})")
                self.log0(f"[rank0] {mode}: losses {lv[0]:.4f} -> {lv[-1]:.4f}; param drift across ranks {drift:.3g}")
                results.append(r)
        except PhaseFailed as e:
            self.log0(f"[rank0] FAILED in phase {e.phase}: {e.status}; per-rank: {e.reasons}")
            for mode in modes[len(results):]:
                r = dict(base)
                r.update(mode=mode, status=e.status, failed_phase=e.phase,
                         error=str([x for x in e.reasons if x])[:600])
                for k in ("step_ms_median", "step_ms_mean", "tok_s", "mfu_pct", "overlap_pct", "t_compute_ms",
                          "t_comm_ms", "peak_alloc_gib", "peak_reserved_gib"):
                    r.setdefault(k, None)
                results.append(r)
        return results


def print_table(results):
    hdr = (f"{'config':16s} {'S':>5s} {'Bg':>4s} {'mode':12s} {'ckpt':4s} {'step med':>9s} {'mean':>9s} "
           f"{'tok/s':>10s} {'MFU%':>6s} {'ovl%':>6s} {'Tcomp':>8s} {'Tcomm':>8s} {'alloc':>6s} {'resv':>6s} "
           f"{'compile':>7s} status")
    print("\n" + hdr)
    print("-" * len(hdr))
    for r in results:
        def f(k, fmt):
            v = r.get(k)
            if isinstance(v, (int, float)) and not isinstance(v, bool):
                return format(v, fmt)
            return "-".rjust(int(fmt.split(".")[0]))
        print(f"{r['config']:16s} {r['S']:5d} {r['B_global']:4d} {r['mode']:12s} {str(r['ckpt'])[0]:4s} "
              f"{f('step_ms_median', '9.2f')} {f('step_ms_mean', '9.2f')} {f('tok_s', '10.0f')} "
              f"{f('mfu_pct', '6.2f')} {f('overlap_pct', '6.1f')} {f('t_compute_ms', '8.2f')} "
              f"{f('t_comm_ms', '8.2f')} {f('peak_alloc_gib', '6.2f')} {f('peak_reserved_gib', '6.2f')} "
              f"{f('compile_s', '7.1f')} {r['status']}{'  <== PyTorch result' if r.get('selected') else ''}")
    print(flush=True)


def worker(rank, args, port):
    os.environ.setdefault("TORCHINDUCTOR_COMPILE_THREADS", str(args.compile_threads))
    torch.cuda.set_device(rank)
    torch._dynamo.config.cache_size_limit = 64
    torch._dynamo.config.accumulated_cache_size_limit = 512
    timeout = datetime.timedelta(seconds=args.timeout)
    store = dist.TCPStore("127.0.0.1", port, WORLD, rank == 0, timeout=timeout)
    dist.init_process_group(backend="gloo", store=store, rank=rank, world_size=WORLD, timeout=timeout)
    nccl = RealNcclComm(rank, WORLD)
    wd = Watchdog(store, nccl)
    wd.start()
    bench = Bench(rank, args, store, nccl, wd)
    results = bench.run()
    if rank == 0:
        ok = [r for r in results if r["status"] == "ok"]
        if ok:
            best = min(ok, key=lambda r: r["step_ms_median"])
            for r in results:
                r["selected"] = r is best
        print_table(results)
        for r in results:
            line = json.dumps(r, sort_keys=False)
            print("JSON: " + line, flush=True)
            if args.json:
                with open(args.json, "a") as fh:
                    fh.write(line + "\n")
    dist.barrier()
    wd.stop.set()
    if nccl.aborted:
        pass
    else:
        nccl.destroy()
    dist.destroy_process_group()


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--config", choices=sorted(ref.CONFIGS), default="gpt12l")
    p.add_argument("--cfg-json", default=None, help="override/define config dims (tiny smoke tests)")
    p.add_argument("--S", type=int, default=1024)
    p.add_argument("--B-global", dest="B_global", type=int, default=32)
    p.add_argument("--ckpt", action="store_true", help="activation checkpointing per block")
    p.add_argument("--warmup", type=int, default=5)
    p.add_argument("--iters", type=int, default=20)
    p.add_argument("--mode", choices=sorted(MODE_SETS), default="all",
                   help="all = overlap, nooverlap, overlap_bf16; both = overlap, nooverlap")
    p.add_argument("--json", default=None, help="append JSON lines to this file")
    p.add_argument("--compile-mode", default="default", choices=["default", "max-autotune-no-cudagraphs", "none"])
    p.add_argument("--attn", default="sdpa_gqa", choices=["sdpa_gqa", "sdpa"],
                   help="sdpa_gqa: SDPA enable_gqa=True; sdpa: repeat_interleave kv heads then SDPA")
    p.add_argument("--joint-embhead", action="store_true", help="put emb and head params in a single bucket")
    p.add_argument("--lr", type=float, default=3e-4)
    p.add_argument("--warm-cache", action="store_true",
                   help="reuse the default inductor/triton caches (default: fresh per-run cache = cold compile)")
    p.add_argument("--compile-threads", type=int, default=16)
    p.add_argument("--timeout", type=int, default=3600)
    p.add_argument("--port", type=int, default=0)
    p.add_argument("--inject-oom", default=None, metavar="PHASE:RANK",
                   help="testing only: raise a fake CUDA OOM on RANK during PHASE (e.g. overlap:2)")
    args = p.parse_args()

    tmp_cache = None
    if args.warm_cache or args.compile_mode == "none":
        args.compile_cache_desc = "warm" if args.compile_mode != "none" else "n/a"
    else:
        tmp_cache = tempfile.mkdtemp(prefix="pt_llm_inductor_")
        os.environ["TORCHINDUCTOR_CACHE_DIR"] = os.path.join(tmp_cache, "inductor")
        os.environ["TRITON_CACHE_DIR"] = os.path.join(tmp_cache, "triton")
        for k in ("TORCHINDUCTOR_FX_GRAPH_REMOTE_CACHE", "TORCHINDUCTOR_AUTOGRAD_REMOTE_CACHE",
                  "TORCHINDUCTOR_AUTOTUNE_REMOTE_CACHE", "TORCHINDUCTOR_BUNDLED_AUTOTUNE_REMOTE_CACHE"):
            os.environ[k] = "0"  # some PyTorch builds enable remote caches by default
        args.compile_cache_desc = "cold"
    port = args.port
    if port == 0:
        with socket.socket() as s:
            s.bind(("127.0.0.1", 0))
            port = s.getsockname()[1]
    print(f"=== PyTorch {torch.__version__} 4-GPU LLM pretrain bench: {args.config} S={args.S} "
          f"B_global={args.B_global} ckpt={args.ckpt} mode={args.mode} compile={args.compile_mode} ===", flush=True)
    try:
        mp.spawn(worker, args=(args, port), nprocs=WORLD, join=True)
    finally:
        if tmp_cache:
            shutil.rmtree(tmp_cache, ignore_errors=True)


if __name__ == "__main__":
    main()
