#!/usr/bin/env python3
"""PyTorch CUDA reference worker for bench/ml/recsys/bench_gpu_recsys_plan.aln.

Line protocol over an AF_UNIX socket (driven by the Alien bench, which interleaves its own
GPU PLAN_RUN rounds with this worker's rounds):

  GEN_DLRM <dir> <B> <T> <rows> <D> <seed>   write DLRM tables, CSR batch, dense x, labels, MLP params
  SETUP_DLRM <dir> <B> <T> <rows> <D>        load them on the GPU (eager, torch.compile and INT8 variants)
  GEN_HSTU <dir> <B> <S> <Dm> <H> <D> <seed> write a jagged HSTU batch and ranker params ("OK <L>")
  SETUP_HSTU <dir> <B> <S> <Dm> <H> <D>
  RAMP <ms>                                  run a GPU boost-clock ramp for <ms> milliseconds
  TIME <variant> <iters>                     mean microseconds per synchronized iteration
  DUMP <variant> <path>                      one run (train: one step) and its f32 output to <path>
  QUIT

Variants: {dlrm_fwd, dlrm_int8, dlrm_train, hstu_fwd, hstu_train}_{eager, cudagraph,
compile_default, compile_max_autotune, compile_reduce_overhead, compile_cudagraph} (plus legacy
*_compile alias for reduce-overhead). DLRM training uses pre-indexed active-row sparse Adagrad
over unique batch rows (static shape, zero nonzero() host sync, exact match to Alien's sparse
TBE_BWD_ADAGRAD) so all 6 modes run on every cell. compile_cudagraph compiles with
torch.compile(mode="max-autotune-no-cudagraphs") and captures the compiled callable in a manual
static torch.cuda.CUDAGraph. Each training mode uses isolated cloned parameter/table state so
autograd stream bindings never leak across arms, and VERIFY_ARMS validates every timed PyTorch
arm's output against PyTorch eager from identical initial weights.

The models mirror the Alien plans op for op: DLRM sums 26 tables (one concatenated EmbeddingBag,
bags in table-major CSR order), runs bottom MLP relu x3, the upper-triangular dot interaction and a
top MLP relu, relu, sigmoid; training applies BCE (mean), SGD on the MLP and sparse row-wise Adagrad
on the tables. The HSTU ranker projects jagged tokens to Q / K / V / U, runs causal SiLU attention
(norm 1 / max_S, scale 1 / sqrt(D)), gates with U, projects back with a residual (x2 layers) and
scores tokens with a sigmoid head; training uses BCE (mean) and SGD. TF32 is disabled so both
sides use IEEE f32 GEMMs.
"""

import argparse
import math
import os
import pathlib
import socket
import tempfile
import time
import types

# Initialize fresh empty per-run compiler caches if caller did not supply them.
_AUTO_CACHE_TMP = None
if not os.environ.get("TORCHINDUCTOR_CACHE_DIR"):
    _AUTO_CACHE_TMP = tempfile.TemporaryDirectory(prefix="recsys43_interleaved_cache_")
    _ind = pathlib.Path(_AUTO_CACHE_TMP.name) / "inductor"
    _ind.mkdir(parents=True, exist_ok=True)
    os.environ["TORCHINDUCTOR_CACHE_DIR"] = str(_ind)
if not os.environ.get("TRITON_CACHE_DIR"):
    if _AUTO_CACHE_TMP is None:
        _AUTO_CACHE_TMP = tempfile.TemporaryDirectory(prefix="recsys43_interleaved_cache_")
    _trt = pathlib.Path(_AUTO_CACHE_TMP.name) / "triton"
    _trt.mkdir(parents=True, exist_ok=True)
    os.environ["TRITON_CACHE_DIR"] = str(_trt)

import numpy as np
import torch
from torch._inductor.runtime import cache_dir_utils as _ind_cache_utils

torch.backends.cuda.matmul.allow_tf32 = False
torch.backends.cudnn.allow_tf32 = False
torch._dynamo.config.cache_size_limit = 512
torch._dynamo.config.recompile_limit = 512
torch._dynamo.config.accumulated_cache_size_limit = 1024
torch._dynamo.config.accumulated_recompile_limit = 1024
torch._dynamo.config.fail_on_recompile_limit_hit = True
DEV = "cuda"


def _clone_fn_unique(fn, tag: str):
    if isinstance(fn, types.MethodType):
        orig = fn
        fn = lambda: orig()
    c = fn.__code__.replace(co_name=tag)
    return types.FunctionType(c, fn.__globals__, tag, fn.__defaults__, fn.__closure__)


def wr(path, arr):
    np.ascontiguousarray(arr).tofile(path)


def rd(path, dt, shape=None):
    a = np.fromfile(path, dtype=dt)
    return a if shape is None else a.reshape(shape)


def t_f32(a):
    return torch.from_numpy(np.ascontiguousarray(a)).to(DEV)


def capture_cudagraph(fn, no_grad: bool, stream=None, warmup_iters: int = 3):
    """Captures fn on pre-allocated static buffers into an explicit torch.cuda.CUDAGraph."""
    s = stream if stream is not None else torch.cuda.Stream()
    s.wait_stream(torch.cuda.current_stream())
    with torch.cuda.stream(s):
        for _ in range(warmup_iters):
            if no_grad:
                with torch.no_grad():
                    fn()
            else:
                fn()
    torch.cuda.current_stream().wait_stream(s)
    g = torch.cuda.CUDAGraph()
    with torch.cuda.graph(g, stream=s):
        if no_grad:
            with torch.no_grad():
                out = fn()
        else:
            out = fn()
    torch.cuda.synchronize()
    return g, out


def _time_fresh_cg(step_fn, no_grad: bool, iters: int, stream=None):
    """Captures step_fn into a fresh CUDAGraph outside the timed window, times `iters` replays, and releases it."""
    s = stream if stream is not None else torch.cuda.Stream()
    g, _out = capture_cudagraph(step_fn, no_grad, stream=s, warmup_iters=2)
    torch.cuda.synchronize()
    t0 = time.perf_counter()
    for _ in range(iters):
        g.replay()
        torch.cuda.synchronize()
    us = 1e6 * (time.perf_counter() - t0) / iters
    del g, _out
    return us


def run_mode(cache, graphs, key, fn, mode, no_grad: bool, post_fn=None):
    """Executes fn under eager, manual cudagraph, torch.compile modes, or compiled+manual cudagraph.

    When post_fn is supplied (e.g., in-place SGD weight update), post_fn runs outside the
    torch.compile callable so Dynamo does not recompile on leaf-parameter mutations, while
    manual CUDAGraph modes capture the full step (fn + post_fn).
    """
    if mode == "eager":
        if no_grad:
            with torch.no_grad():
                res = fn()
        else:
            res = fn()
        return post_fn(res) if post_fn is not None else res
    if mode == "cudagraph":
        if key not in graphs:
            step_fn = (lambda: post_fn(fn())) if post_fn is not None else fn
            graphs[key] = capture_cudagraph(step_fn, no_grad)
        g, out = graphs[key]
        g.replay()
        return out
    if mode == "compile_cudagraph":
        if key not in graphs:
            cfn = torch.compile(_clone_fn_unique(fn, f"ig_{key}_cgc"), mode="max-autotune-no-cudagraphs")
            step_fn = (lambda: post_fn(cfn())) if post_fn is not None else cfn
            s = torch.cuda.Stream()
            s.wait_stream(torch.cuda.current_stream())
            with torch.cuda.stream(s):
                if no_grad:
                    with torch.no_grad():
                        step_fn()
                else:
                    step_fn()
            torch.cuda.synchronize()
            f_mid = int(torch._dynamo.utils.counters["frames"]["total"])
            with torch.cuda.stream(s):
                if no_grad:
                    with torch.no_grad():
                        step_fn()
                else:
                    step_fn()
            torch.cuda.synchronize()
            if int(torch._dynamo.utils.counters["frames"]["total"]) > f_mid:
                raise RuntimeError("compile_cudagraph recompiled on warmup")
            graphs[key] = capture_cudagraph(step_fn, no_grad, stream=s, warmup_iters=2)
            if int(torch._dynamo.utils.counters["frames"]["total"]) > f_mid:
                raise RuntimeError("compile_cudagraph recompiled on capture")
        g, out = graphs[key]
        g.replay()
        return out
    if mode in ("compile", "compile_reduce_overhead"):
        if key not in cache:
            cache[key] = torch.compile(_clone_fn_unique(fn, f"ig_{key}_ro"), mode="reduce-overhead")
        torch.compiler.cudagraph_mark_step_begin()
        if no_grad:
            with torch.no_grad():
                res = cache[key]()
        else:
            res = cache[key]()
        return post_fn(res) if post_fn is not None else res
    if mode == "compile_default":
        if key not in cache:
            cache[key] = torch.compile(_clone_fn_unique(fn, f"ig_{key}_def"), mode="default")
        if no_grad:
            with torch.no_grad():
                res = cache[key]()
        else:
            res = cache[key]()
        return post_fn(res) if post_fn is not None else res
    if mode == "compile_max_autotune":
        if key not in cache:
            cache[key] = torch.compile(_clone_fn_unique(fn, f"ig_{key}_ma"), mode="max-autotune-no-cudagraphs")
        if no_grad:
            with torch.no_grad():
                res = cache[key]()
        else:
            res = cache[key]()
        return post_fn(res) if post_fn is not None else res
    raise ValueError(f"unsupported mode: {mode}")


class Dlrm:
    MLP_BOT = (512, 256)
    MLP_TOP = (512, 256)

    @staticmethod
    def dims(T, D, dense_in=13):
        inter = D + T * (T + 1) // 2
        bot = [dense_in] + list(Dlrm.MLP_BOT) + [D]
        top = [inter] + list(Dlrm.MLP_TOP) + [1]
        return list(zip(bot[:-1], bot[1:])) + list(zip(top[:-1], top[1:])), len(bot) - 1

    @staticmethod
    def gen(d, B, T, rows, D, seed):
        rng = np.random.default_rng(seed)
        os.makedirs(d, exist_ok=True)
        wr(f"{d}/W.f32", (rng.standard_normal((T * rows, D)) * 0.05).astype(np.float32))
        wr(f"{d}/ro.i64", (np.arange(T + 1) * rows).astype(np.int64))
        lens = rng.integers(1, 8, size=T * B)
        bo = np.concatenate([[0], np.cumsum(lens)]).astype(np.int64)
        wr(f"{d}/bo.i64", bo)
        wr(f"{d}/idx.i64", rng.integers(0, rows, size=int(bo[-1])).astype(np.int64))
        wr(f"{d}/x.f32", rng.standard_normal((B, 13)).astype(np.float32))
        y = (rng.random(B) < 0.3).astype(np.float32)
        wr(f"{d}/y.f32", y)
        wr(f"{d}/negy.f32", (-y / B).astype(np.float32))
        layers, _ = Dlrm.dims(T, D)
        for i, (a, b) in enumerate(layers):
            wr(f"{d}/mlp{i}_w.f32", (rng.standard_normal((a, b)) * np.sqrt(2.0 / a)).astype(np.float32))
            wr(f"{d}/mlp{i}_b.f32", (rng.standard_normal(b) * 0.01).astype(np.float32))

    def __init__(self, d, B, T, rows, D):
        self.B, self.T, self.D = B, T, D
        layers, self.nb = Dlrm.dims(T, D)
        R = T * rows
        self.W = t_f32(rd(f"{d}/W.f32", np.float32, (R, D)))
        self.acc = torch.zeros(R, device=DEV)
        self._init_W = self.W.detach().clone()
        bo = rd(f"{d}/bo.i64", np.int64)
        idx = rd(f"{d}/idx.i64", np.int64)
        lens = np.diff(bo)
        tb = np.repeat(np.arange(T * B), lens)
        t_of = tb // B
        gid = idx + t_of * rows
        order = np.argsort((tb % B) * T + t_of, kind="stable")
        self.gid = torch.from_numpy(gid[order]).to(DEV)
        self.uniq_rows, self.inv_gid = torch.unique(self.gid, return_inverse=True)
        lens_bt = lens.reshape(T, B).T.reshape(-1)
        self.off = torch.from_numpy(np.concatenate([[0], np.cumsum(lens_bt)[:-1]])).to(DEV)
        self.x = t_f32(rd(f"{d}/x.f32", np.float32, (B, 13)))
        self.y = t_f32(rd(f"{d}/y.f32", np.float32))
        self.ws = [torch.nn.Parameter(t_f32(rd(f"{d}/mlp{i}_w.f32", np.float32, (a, b))))
                   for i, (a, b) in enumerate(layers)]
        self.bs = [torch.nn.Parameter(t_f32(rd(f"{d}/mlp{i}_b.f32", np.float32))) for i in range(len(layers))]
        self._init_ws = [w.detach().clone() for w in self.ws]
        self._init_bs = [b.detach().clone() for b in self.bs]
        self.li, self.lj = torch.triu_indices(T + 1, T + 1, offset=1, device=DEV)
        self.q = None
        if os.path.exists(f"{d}/q.u8"):
            self.q = torch.from_numpy(rd(f"{d}/q.u8", np.uint8, (R, -1))).to(DEV)
            self.qp = t_f32(rd(f"{d}/qp.f32", np.float32, (R, 2)))
            self.bits = 8 if self.q.shape[1] == D else 4
            self.seg = torch.repeat_interleave(torch.arange(B * T, device=DEV),
                                               torch.from_numpy(lens_bt).to(DEV))
        self.compiled = {}
        self.graphs = {}
        self._train_states = {}
        self._cg_streams = {}

    def _fresh_train_state(self):
        ws = [torch.nn.Parameter(w.detach().clone()) for w in self._init_ws]
        bs = [torch.nn.Parameter(b.detach().clone()) for b in self._init_bs]
        W = self._init_W.detach().clone()
        acc = torch.zeros_like(self.acc)
        w_act = torch.nn.Parameter(W.index_select(0, self.uniq_rows).detach().clone())
        return (ws, bs, W, acc, w_act)

    def _get_train_state(self, mode):
        if mode == "eager":
            if not hasattr(self, "_eager_w_act"):
                self._eager_w_act = torch.nn.Parameter(self.W.index_select(0, self.uniq_rows).detach().clone())
            return (self.ws, self.bs, self.W, self.acc, self._eager_w_act)
        if mode not in self._train_states:
            self._train_states[mode] = self._fresh_train_state()
        return self._train_states[mode]

    def emb(self, w):
        return torch.nn.functional.embedding_bag(self.gid, w, self.off, mode="sum").view(self.B, self.T, self.D)

    def emb_sparse(self, w_act):
        return torch.nn.functional.embedding_bag(self.inv_gid, w_act, self.off, mode="sum").view(self.B, self.T, self.D)

    def emb_int8(self):
        rows = self.q[self.gid]
        if self.bits == 8:
            qf = rows.float()
        else:
            lo = (rows & 15).float()
            hi = (rows >> 4).float()
            qf = torch.stack([lo, hi], dim=2).reshape(rows.shape[0], -1)[:, : self.D]
        p = self.qp[self.gid]
        deq = qf * p[:, 0:1] + p[:, 1:2]
        out = torch.zeros(self.B * self.T, self.D, device=DEV).index_add_(0, self.seg, deq)
        return out.view(self.B, self.T, self.D)

    def head(self, e, ws=None, bs=None):
        ws = self.ws if ws is None else ws
        bs = self.bs if bs is None else bs
        h = self.x
        for i in range(self.nb):
            h = torch.relu(h @ ws[i] + bs[i])
        allv = torch.cat([h.unsqueeze(1), e], 1)
        z = torch.bmm(allv, allv.transpose(1, 2))[:, self.li, self.lj]
        h = torch.cat([h, z], 1)
        n = len(ws)
        for i in range(self.nb, n):
            h = h @ ws[i] + bs[i]
            h = torch.sigmoid(h) if i == n - 1 else torch.relu(h)
        return h.reshape(-1)

    def fwd(self):
        return self.head(self.emb(self.W))

    def fwd_int8(self):
        return self.head(self.emb_int8())

    def _train_fwd_loss(self, ws, bs, w_act):
        p = self.head(self.emb_sparse(w_act), ws=ws, bs=bs)
        loss = torch.nn.functional.binary_cross_entropy(p, self.y)
        return p, loss

    def _train_bwd_update(self, res, ws, bs, W, acc, w_act, lr=0.05, mlp_lr=0.01):
        p, loss = res
        params = ws + bs
        grads = torch.autograd.grad(loss, params + [w_act])
        with torch.no_grad():
            for prm, g in zip(params, grads[:-1]):
                prm.sub_(g, alpha=mlp_lr)
            g = grads[-1]
            ss = (g * g).mean(1)
            acc_u = acc.index_select(0, self.uniq_rows) + ss
            acc.index_copy_(0, self.uniq_rows, acc_u)
            w_new = W.index_select(0, self.uniq_rows) - g * (lr / (acc_u.sqrt() + 1e-8)).unsqueeze(1)
            W.index_copy_(0, self.uniq_rows, w_new)
        return p.detach()

    def _make_train_step_pair(self, state):
        ws, bs, W, acc = state
        w_act_buf = [W.index_select(0, self.uniq_rows).detach().requires_grad_(True)]

        def fwd_fn():
            w_act = W.index_select(0, self.uniq_rows).detach().requires_grad_(True)
            w_act_buf[0] = w_act
            return self._train_fwd_loss(ws, bs, w_act)

        def post_fn(res):
            return self._train_bwd_update(res, ws, bs, W, acc, w_act_buf[0])

        return fwd_fn, post_fn

    def _make_train_full_step_fn(self, state):
        ws, bs, W, acc, w_act = state
        params = ws + bs

        def full_step():
            with torch.no_grad():
                w_act.copy_(W.index_select(0, self.uniq_rows))
            p, loss = self._train_fwd_loss(ws, bs, w_act)
            grads = torch.autograd.grad(loss, params + [w_act])
            with torch.no_grad():
                for prm, g in zip(params, grads[:-1]):
                    prm.sub_(g, alpha=0.01)
                g = grads[-1]
                ss = (g * g).mean(1)
                acc_u = acc.index_select(0, self.uniq_rows) + ss
                acc.index_copy_(0, self.uniq_rows, acc_u)
                w_new = W.index_select(0, self.uniq_rows) - g * (0.05 / (acc_u.sqrt() + 1e-8)).unsqueeze(1)
                W.index_copy_(0, self.uniq_rows, w_new)
            return p.detach()

        return full_step

    def run(self, variant):
        if variant.startswith("dlrm_train_"):
            mode = variant[len("dlrm_train_"):]
            st = self._get_train_state(mode)
            if mode in ("eager", "cudagraph"):
                return run_mode(self.compiled, self.graphs, variant, self._make_train_full_step_fn(st), mode, no_grad=False)
            ws, bs, W, acc, w_act = st
            if mode == "compile_cudagraph":
                if variant not in self.graphs:
                    cfn = torch.compile(
                        _clone_fn_unique(lambda: self._train_fwd_loss(ws, bs, w_act), f"dlrm_tr_{self.B}_cgc"),
                        mode="max-autotune-no-cudagraphs",
                    )

                    def cg_step():
                        with torch.no_grad():
                            w_act.copy_(W.index_select(0, self.uniq_rows))
                        return self._train_bwd_update(cfn(), ws, bs, W, acc, w_act)

                    s = torch.cuda.Stream()
                    s.wait_stream(torch.cuda.current_stream())
                    with torch.cuda.stream(s):
                        cg_step()
                    torch.cuda.synchronize()
                    f_mid = int(torch._dynamo.utils.counters["frames"]["total"])
                    with torch.cuda.stream(s):
                        cg_step()
                    torch.cuda.synchronize()
                    if int(torch._dynamo.utils.counters["frames"]["total"]) > f_mid:
                        raise RuntimeError("dlrm compile_cudagraph recompiled on warmup")
                    self.graphs[variant] = capture_cudagraph(cg_step, False, stream=s, warmup_iters=2)
                    if int(torch._dynamo.utils.counters["frames"]["total"]) > f_mid:
                        raise RuntimeError("dlrm compile_cudagraph recompiled on capture")
                g, out = self.graphs[variant]
                g.replay()
                return out

            c_mode = {
                "compile_default": "default",
                "compile_max_autotune": "max-autotune-no-cudagraphs",
                "compile_reduce_overhead": "reduce-overhead",
                "compile": "reduce-overhead",
            }.get(mode)
            if c_mode is None:
                raise ValueError(f"unsupported dlrm_train mode: {mode}")
            if variant not in self.compiled:
                self.compiled[variant] = torch.compile(
                    _clone_fn_unique(lambda: self._train_fwd_loss(ws, bs, w_act), f"dlrm_tr_{self.B}_{mode}"),
                    mode=c_mode,
                )
            with torch.no_grad():
                w_act.copy_(W.index_select(0, self.uniq_rows))
            if c_mode == "reduce-overhead":
                torch.compiler.cudagraph_mark_step_begin()
            res = self.compiled[variant]()
            return self._train_bwd_update(res, ws, bs, W, acc, w_act)
        if variant.startswith("dlrm_fwd_"):
            mode = variant[len("dlrm_fwd_"):]
            return run_mode(self.compiled, self.graphs, variant, self.fwd, mode, no_grad=True)
        if variant.startswith("dlrm_int8_"):
            mode = variant[len("dlrm_int8_"):]
            return run_mode(self.compiled, self.graphs, variant, self.fwd_int8, mode, no_grad=True)
        raise ValueError(variant)

    def _reset_train_state(self, st):
        ws, bs, W, acc, w_act = st
        with torch.no_grad():
            for p0, pi in zip(ws, self._init_ws):
                p0.copy_(pi)
            for p0, pi in zip(bs, self._init_bs):
                p0.copy_(pi)
            W.copy_(self._init_W)
            acc.zero_()
            w_act.copy_(W.index_select(0, self.uniq_rows))

    def verify_arms(self, prefix, modes):
        tol = 1e-2 if prefix == "dlrm_int8_" else 1e-4
        if prefix in ("dlrm_fwd_", "dlrm_int8_"):
            ref = self.run(prefix + "eager").detach().float()
            torch.cuda.synchronize()
            worst = 0.0
            for m in modes:
                if m == "eager":
                    continue
                if m == "cudagraph":
                    step_fn = self.fwd if prefix == "dlrm_fwd_" else self.fwd_int8
                    gv, out_v = capture_cudagraph(step_fn, True, warmup_iters=2)
                    gv.replay()
                    torch.cuda.synchronize()
                    cand = out_v.detach().float()
                    del gv, out_v
                elif m == "compile_cudagraph":
                    step_fn, ng = self.compiled[prefix + m]
                    strm = self._cg_streams.get(prefix + m)
                    gv, out_v = capture_cudagraph(step_fn, ng, stream=strm, warmup_iters=2)
                    gv.replay()
                    torch.cuda.synchronize()
                    cand = out_v.detach().float()
                    del gv, out_v
                else:
                    cand = self.run(prefix + m).detach().float()
                    torch.cuda.synchronize()
                err = float(((cand - ref).abs() / (1.0 + ref.abs())).max().item())
                if not math.isfinite(err) or err > tol:
                    raise RuntimeError(f"arm parity fail {prefix}{m}: max_rel={err:.3e} > tol={tol}")
                worst = max(worst, err)
            return worst
        if prefix == "dlrm_train_":
            # Verify 2-step output prob + updated MLP & active embedding rows on the EXACT timed callables!
            st_ref = self._fresh_train_state()
            fn_ref = self._make_train_full_step_fn(st_ref)
            fn_ref()
            p_ref = fn_ref().detach().float()
            torch.cuda.synchronize()
            worst = 0.0
            for m in modes:
                if m == "eager":
                    continue
                st_c = self._get_train_state(m)
                ws, bs, W, acc, w_act = st_c
                self._reset_train_state(st_c)
                if m == "cudagraph":
                    strm = self._cg_streams.setdefault(prefix + m, torch.cuda.Stream())
                    fn_cg = self._make_train_full_step_fn(st_c)
                    gv = torch.cuda.CUDAGraph()
                    with torch.cuda.graph(gv, stream=strm):
                        out_v = fn_cg()
                    gv.replay(); gv.replay()
                    torch.cuda.synchronize()
                    p_c = out_v.detach().float()
                    del gv, out_v
                elif m == "compile_cudagraph":
                    step_fn, _ng = self.compiled[prefix + m]
                    strm = self._cg_streams[prefix + m]
                    gv = torch.cuda.CUDAGraph()
                    with torch.cuda.graph(gv, stream=strm):
                        out_v = step_fn()
                    gv.replay(); gv.replay()
                    torch.cuda.synchronize()
                    p_c = out_v.detach().float()
                    del gv, out_v
                else:
                    self.run(prefix + m)
                    p_c = self.run(prefix + m).detach().float()
                    torch.cuda.synchronize()
                err_p = float(((p_c - p_ref).abs() / (1.0 + p_ref.abs())).max().item())
                err_w = max(
                    float(((w1.detach().float() - w0.detach().float()).abs() / (1.0 + w0.detach().float().abs())).max().item())
                    for w1, w0 in zip(ws + bs + [W[self.uniq_rows]], st_ref[0] + st_ref[1] + [st_ref[2][self.uniq_rows]])
                )
                err = max(err_p, err_w)
                if not math.isfinite(err) or err > tol:
                    raise RuntimeError(f"arm parity fail {prefix}{m}: prob={err_p:.3e} w={err_w:.3e} > tol={tol}")
                worst = max(worst, err)
            return worst
        raise ValueError(prefix)


class Hstu:
    NL = 2

    @staticmethod
    def gen(d, B, S, Dm, H, D, seed):
        rng = np.random.default_rng(seed)
        os.makedirs(d, exist_ok=True)
        lens = rng.integers(max(1, S // 2), S + 1, size=B)
        offs = np.concatenate([[0], np.cumsum(lens)]).astype(np.int64)
        L = int(offs[-1])
        wr(f"{d}/offs.i64", offs)
        wr(f"{d}/xp.f32", (rng.standard_normal((B, S, Dm)) * 0.5).astype(np.float32))
        y = (rng.random(L) < 0.3).astype(np.float32)
        wr(f"{d}/y.f32", y)
        wr(f"{d}/negy.f32", (-y / L).astype(np.float32))
        HD = H * D
        k = 0
        for _ in range(Hstu.NL):
            for _ in range(4):
                wr(f"{d}/w{k}.f32", (rng.standard_normal((Dm, HD)) / np.sqrt(Dm)).astype(np.float32)); k += 1
            wr(f"{d}/w{k}.f32", (rng.standard_normal((HD, Dm)) / np.sqrt(HD)).astype(np.float32)); k += 1
        wr(f"{d}/w{k}.f32", (rng.standard_normal((Dm, 1)) / np.sqrt(Dm)).astype(np.float32)); k += 1
        wr(f"{d}/w{k}.f32", np.zeros(1, np.float32))
        return L

    def __init__(self, d, B, S, Dm, H, D):
        self.B, self.S, self.Dm, self.H, self.D = B, S, Dm, H, D
        offs = rd(f"{d}/offs.i64", np.int64)
        lens = np.diff(offs)
        self.L = int(offs[-1])
        self.xp = t_f32(rd(f"{d}/xp.f32", np.float32, (B, S, Dm)))
        self.y = t_f32(rd(f"{d}/y.f32", np.float32))
        bidx = np.repeat(np.arange(B), lens)
        pos = np.concatenate([np.arange(n) for n in lens]) if B else np.zeros(0, np.int64)
        self.flat = torch.from_numpy(bidx * S + pos).to(DEV)
        valid = torch.zeros(B, S, dtype=torch.bool, device=DEV)
        valid.view(-1)[self.flat] = True
        causal = torch.tril(torch.ones(S, S, dtype=torch.bool, device=DEV))
        self.mask = valid[:, None, :, None] & valid[:, None, None, :] & causal
        HD = H * D
        shapes = []
        for _ in range(Hstu.NL):
            shapes += [(Dm, HD)] * 4 + [(HD, Dm)]
        shapes += [(Dm, 1), (1,)]
        self.params = [torch.nn.Parameter(t_f32(rd(f"{d}/w{i}.f32", np.float32, shp))) for i, shp in enumerate(shapes)]
        self._init_params = [p.detach().clone() for p in self.params]
        self.compiled = {}
        self.graphs = {}
        self._train_params_by_mode = {}
        self._cg_streams = {}

    def _fresh_params(self):
        return [torch.nn.Parameter(p.detach().clone()) for p in self._init_params]

    def _get_train_params(self, mode):
        if mode == "eager":
            return self.params
        if mode not in self._train_params_by_mode:
            self._train_params_by_mode[mode] = self._fresh_params()
        return self._train_params_by_mode[mode]

    def fwd(self, params=None):
        params = self.params if params is None else params
        B, S, H, D = self.B, self.S, self.H, self.D
        HD = H * D
        x = self.xp.view(B * S, self.Dm)[self.flat]
        scale = 1.0 / D ** 0.5
        for l in range(Hstu.NL):
            wq, wk, wv, wu, wo = params[5 * l: 5 * l + 5]
            q, k, v, u = x @ wq, x @ wk, x @ wv, x @ wu

            def pad(t):
                o = torch.zeros(B * S, HD, device=DEV, dtype=t.dtype)
                o[self.flat] = t
                return o.view(B, S, H, D).transpose(1, 2)

            s = torch.matmul(pad(q), pad(k).transpose(-1, -2)) * scale
            w = (torch.nn.functional.silu(s) * (1.0 / S)).masked_fill(~self.mask, 0.0)
            a = torch.matmul(w, pad(v)).transpose(1, 2).reshape(B * S, HD)[self.flat]
            x = (a * u) @ wo + x
        wout, bout = params[-2], params[-1]
        return torch.sigmoid(x @ wout + bout).reshape(-1)

    def train_fwd_loss(self, params=None):
        p = self.fwd(params=params)
        loss = torch.nn.functional.binary_cross_entropy(p, self.y)
        return p, loss

    def _bwd_and_sgd(self, res, params=None, lr=0.01):
        params = self.params if params is None else params
        p, loss = res
        grads = torch.autograd.grad(loss, params)
        with torch.no_grad():
            for prm, g in zip(params, grads):
                prm.sub_(g, alpha=lr)
        return p.detach()

    def train_step(self, lr=0.01):
        return self._bwd_and_sgd(self.train_fwd_loss(), lr=lr)

    def run(self, variant):
        if variant.startswith("hstu_fwd_"):
            mode = variant[len("hstu_fwd_"):]
            return run_mode(self.compiled, self.graphs, variant, self.fwd, mode, no_grad=True)
        if variant.startswith("hstu_train_"):
            mode = variant[len("hstu_train_"):]
            mp = self._get_train_params(mode)
            return run_mode(
                self.compiled,
                self.graphs,
                variant,
                lambda _p=mp: self.train_fwd_loss(_p),
                mode,
                no_grad=False,
                post_fn=lambda res, _p=mp: self._bwd_and_sgd(res, _p),
            )
        raise ValueError(variant)

    def _reset_params(self, mp):
        with torch.no_grad():
            for p0, pi in zip(mp, self._init_params):
                p0.copy_(pi)

    def verify_arms(self, prefix, modes):
        tol = 1e-4
        if prefix == "hstu_fwd_":
            ref = self.run("hstu_fwd_eager").detach().float()
            torch.cuda.synchronize()
            worst = 0.0
            for m in modes:
                if m == "eager":
                    continue
                if m == "cudagraph":
                    gv, out_v = capture_cudagraph(self.fwd, True, warmup_iters=2)
                    gv.replay()
                    torch.cuda.synchronize()
                    cand = out_v.detach().float()
                    del gv, out_v
                elif m == "compile_cudagraph":
                    step_fn, ng = self.compiled[prefix + m]
                    strm = self._cg_streams.get(prefix + m)
                    gv, out_v = capture_cudagraph(step_fn, ng, stream=strm, warmup_iters=2)
                    gv.replay()
                    torch.cuda.synchronize()
                    cand = out_v.detach().float()
                    del gv, out_v
                else:
                    cand = self.run(prefix + m).detach().float()
                    torch.cuda.synchronize()
                err = float(((cand - ref).abs() / (1.0 + ref.abs())).max().item())
                if not math.isfinite(err) or err > tol:
                    raise RuntimeError(f"arm parity fail {prefix}{m}: max_rel={err:.3e} > tol={tol}")
                worst = max(worst, err)
            return worst
        if prefix == "hstu_train_":
            p_ref_params = self._fresh_params()
            self._bwd_and_sgd(self.train_fwd_loss(p_ref_params), p_ref_params)
            p_ref = self._bwd_and_sgd(self.train_fwd_loss(p_ref_params), p_ref_params).detach().float()
            torch.cuda.synchronize()
            worst = 0.0
            for m in modes:
                if m == "eager":
                    continue
                mp = self._get_train_params(m)
                self._reset_params(mp)
                if m == "cudagraph":
                    strm = self._cg_streams.setdefault(prefix + m, torch.cuda.Stream())
                    gv = torch.cuda.CUDAGraph()
                    with torch.cuda.graph(gv, stream=strm):
                        out_v = self._bwd_and_sgd(self.train_fwd_loss(mp), mp)
                    gv.replay(); gv.replay()
                    torch.cuda.synchronize()
                    p_c = out_v.detach().float()
                    del gv, out_v
                elif m == "compile_cudagraph":
                    step_fn, _ng = self.compiled[prefix + m]
                    strm = self._cg_streams[prefix + m]
                    gv = torch.cuda.CUDAGraph()
                    with torch.cuda.graph(gv, stream=strm):
                        out_v = step_fn()
                    gv.replay(); gv.replay()
                    torch.cuda.synchronize()
                    p_c = out_v.detach().float()
                    del gv, out_v
                else:
                    self.run(prefix + m)
                    p_c = self.run(prefix + m).detach().float()
                    torch.cuda.synchronize()
                err_p = float(((p_c - p_ref).abs() / (1.0 + p_ref.abs())).max().item())
                err_w = max(
                    float(((w1.detach().float() - w0.detach().float()).abs() / (1.0 + w0.detach().float().abs())).max().item())
                    for w1, w0 in zip(mp, p_ref_params)
                )
                err = max(err_p, err_w)
                if not math.isfinite(err) or err > tol:
                    raise RuntimeError(f"arm parity fail {prefix}{m}: prob={err_p:.3e} w={err_w:.3e} > tol={tol}")
                worst = max(worst, err)
            return worst
        raise ValueError(prefix)


def serve(sock_path):
    if os.path.exists(sock_path):
        os.unlink(sock_path)
    srv = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    srv.bind(sock_path)
    srv.listen(1)
    _ind_dir = pathlib.Path(_ind_cache_utils.cache_dir()).resolve()
    _exp_ind = pathlib.Path(os.environ["TORCHINDUCTOR_CACHE_DIR"]).resolve()
    _ind_active = (_ind_dir == _exp_ind)
    _ind_empty = _ind_dir.is_dir() and not any(_ind_dir.iterdir())
    _trt_dir = pathlib.Path(os.environ["TRITON_CACHE_DIR"]).resolve()
    _trt_empty = _trt_dir.is_dir() and not any(_trt_dir.iterdir())
    if not (_ind_active and _ind_empty and _trt_empty):
        raise RuntimeError(
            f"Fresh cache check failed: ind={_ind_dir} exp={_exp_ind} "
            f"ind_active={_ind_active} ind_empty={_ind_empty} trt_empty={_trt_empty}"
        )
    print(
        f"READY {sock_path} torch={torch.__version__} gpu={torch.cuda.get_device_name(0)} "
        f"inductor_active={_ind_active} inductor_empty={_ind_empty} triton_empty={_trt_empty}",
        flush=True,
    )
    conn, _ = srv.accept()
    rf = conn.makefile("r", encoding="utf-8")
    wf = conn.makefile("w", encoding="utf-8")
    model = {}
    warmed = set()
    invalid = set()
    eager_us = {}

    def variant_base(v):
        for pfx in ("dlrm_fwd_", "dlrm_int8_", "dlrm_train_", "hstu_fwd_", "hstu_train_"):
            if v.startswith(pfx):
                return pfx
        return v

    def dynamo_frames():
        return int(torch._dynamo.utils.counters["frames"]["total"])

    def reply(s):
        wf.write(s + "\n")
        wf.flush()

    for line in rf:
        tok = line.split()
        if not tok:
            continue
        try:
            cmd = tok[0]
            if cmd == "QUIT":
                reply("OK")
                break
            if cmd == "GEN_DLRM":
                Dlrm.gen(tok[1], int(tok[2]), int(tok[3]), int(tok[4]), int(tok[5]), int(tok[6]))
                reply("OK")
            elif cmd == "SETUP_DLRM":
                model["dlrm"] = Dlrm(tok[1], int(tok[2]), int(tok[3]), int(tok[4]), int(tok[5]))
                warmed = {v for v in warmed if not v.startswith("dlrm_")}
                invalid = {v for v in invalid if not v.startswith("dlrm_")}
                eager_us = {k: v for k, v in eager_us.items() if not k.startswith("dlrm_")}
                reply("OK")
            elif cmd == "GEN_HSTU":
                L = Hstu.gen(tok[1], int(tok[2]), int(tok[3]), int(tok[4]), int(tok[5]), int(tok[6]), int(tok[7]))
                reply(f"OK {L}")
            elif cmd == "SETUP_HSTU":
                model["hstu"] = Hstu(tok[1], int(tok[2]), int(tok[3]), int(tok[4]), int(tok[5]), int(tok[6]))
                warmed = {v for v in warmed if not v.startswith("hstu_")}
                invalid = {v for v in invalid if not v.startswith("hstu_")}
                eager_us = {k: v for k, v in eager_us.items() if not k.startswith("hstu_")}
                reply("OK")
            elif cmd == "RAMP":
                ms = float(tok[1]) if len(tok) > 1 else 250.0
                if not math.isfinite(ms) or ms < 0.0 or ms > 10000.0:
                    reply("ERR invalid_ramp_ms")
                    continue
                a = torch.randn((1024, 1024), device=DEV, dtype=torch.float32)
                b = torch.randn((1024, 1024), device=DEV, dtype=torch.float32)
                torch.cuda.synchronize()
                t_end = time.perf_counter() + ms / 1000.0
                while time.perf_counter() < t_end:
                    _ = a @ b
                torch.cuda.synchronize()
                reply("OK")
            elif cmd == "TIME":
                variant, iters = tok[1], int(tok[2])
                if variant in invalid:
                    reply("ERR invalid_compile_mode")
                    continue
                m = model["dlrm" if variant.startswith("dlrm") else "hstu"]
                is_compile = ("compile" in variant) and not variant.endswith("compile_cudagraph")
                base = variant_base(variant)
                if variant.endswith("_cudagraph") and not variant.endswith("compile_cudagraph"):
                    # Plain manual CUDAGraph: fresh capture per TIME call (outside timed window) so
                    # later Inductor autotuning in other cells cannot invalidate cuBLAS workspace pointers.
                    if variant.startswith("dlrm_fwd_"):
                        step_fn, ng, strm = m.fwd, True, None
                    elif variant.startswith("dlrm_int8_"):
                        step_fn, ng, strm = m.fwd_int8, True, None
                    elif variant.startswith("dlrm_train_"):
                        step_fn, ng = m._make_train_full_step_fn(m._get_train_state("cudagraph")), False
                        strm = m._cg_streams.setdefault(variant, torch.cuda.Stream())
                    elif variant.startswith("hstu_fwd_"):
                        step_fn, ng, strm = m.fwd, True, None
                    elif variant.startswith("hstu_train_"):
                        mp = m._get_train_params("cudagraph")
                        step_fn = lambda _p=mp: m._bwd_and_sgd(m.train_fwd_loss(_p), _p)
                        ng = False
                        strm = m._cg_streams.setdefault(variant, torch.cuda.Stream())
                    else:
                        raise ValueError(variant)
                    us = _time_fresh_cg(step_fn, ng, iters, stream=strm)
                    warmed.add(variant)
                    reply(f"OK {us:.3f}")
                    continue
                if variant.endswith("compile_cudagraph"):
                    # Compiled max-autotune + manual CUDAGraph: compile once on dedicated stream,
                    # then capture fresh CUDAGraph per TIME call (outside timed window) with zero-recompile check.
                    strm = m._cg_streams.setdefault(variant, torch.cuda.Stream())
                    if variant not in m.compiled:
                        if variant.startswith("dlrm_fwd_"):
                            cfn = torch.compile(_clone_fn_unique(m.fwd, f"ig_{variant}"), mode="max-autotune-no-cudagraphs")
                            step_fn, ng = cfn, True
                        elif variant.startswith("dlrm_int8_"):
                            cfn = torch.compile(_clone_fn_unique(m.fwd_int8, f"ig_{variant}"), mode="max-autotune-no-cudagraphs")
                            step_fn, ng = cfn, True
                        elif variant.startswith("dlrm_train_"):
                            ws, bs, W, acc, w_act = m._get_train_state("compile_cudagraph")
                            cfn = torch.compile(
                                _clone_fn_unique(lambda _ws=ws, _bs=bs, _wa=w_act: m._train_fwd_loss(_ws, _bs, _wa),
                                                 f"ig_{variant}_{m.B}"),
                                mode="max-autotune-no-cudagraphs",
                            )
                            def step_fn(_c=cfn, _ws=ws, _bs=bs, _W=W, _acc=acc, _wa=w_act):
                                with torch.no_grad():
                                    _wa.copy_(_W.index_select(0, m.uniq_rows))
                                return m._train_bwd_update(_c(), _ws, _bs, _W, _acc, _wa)
                            ng = False
                        elif variant.startswith("hstu_fwd_"):
                            cfn = torch.compile(_clone_fn_unique(m.fwd, f"ig_{variant}"), mode="max-autotune-no-cudagraphs")
                            step_fn, ng = cfn, True
                        elif variant.startswith("hstu_train_"):
                            mp = m._get_train_params("compile_cudagraph")
                            cfn = torch.compile(
                                _clone_fn_unique(lambda _p=mp: m.train_fwd_loss(_p), f"ig_{variant}_{m.B}"),
                                mode="max-autotune-no-cudagraphs",
                            )
                            step_fn = lambda _c=cfn, _p=mp: m._bwd_and_sgd(_c(), _p)
                            ng = False
                        else:
                            raise ValueError(variant)
                        with torch.cuda.stream(strm):
                            if ng:
                                with torch.no_grad():
                                    step_fn()
                            else:
                                step_fn()
                        torch.cuda.synchronize()
                        m.compiled[variant] = (step_fn, ng)
                    step_fn, ng = m.compiled[variant]
                    f_before = dynamo_frames()
                    us = _time_fresh_cg(step_fn, ng, iters, stream=strm)
                    f_after = dynamo_frames()
                    if f_after > f_before:
                        invalid.add(variant)
                        reply(f"ERR compile_cudagraph_recompiled frames_delta={f_after - f_before}")
                        continue
                    warmed.add(variant)
                    reply(f"OK {us:.3f}")
                    continue
                if is_compile and variant not in warmed:
                    # First TIME call is warmup: compile on call 0 (and capture reduce-overhead
                    # CUDAGraph on call 1), then verify subsequent calls do not recompile.
                    m.run(variant)
                    torch.cuda.synchronize()
                    f_mid = dynamo_frames()
                    if variant.endswith("compile_reduce_overhead") or variant.endswith("_compile"):
                        m.run(variant)
                        torch.cuda.synchronize()
                    t0 = time.perf_counter()
                    rem = max(iters - 1, 1)
                    for _ in range(rem):
                        m.run(variant)
                        torch.cuda.synchronize()
                    us = 1e6 * (time.perf_counter() - t0) / rem
                    f_end = dynamo_frames()
                    if f_end > f_mid:
                        invalid.add(variant)
                        reply(f"ERR recompile_limit frames_delta={f_end - f_mid} us={us:.1f}")
                        continue
                    warmed.add(variant)
                    reply(f"OK {us:.3f}")
                    continue
                f_before = dynamo_frames() if is_compile else 0
                torch.cuda.synchronize()
                t0 = time.perf_counter()
                for _ in range(iters):
                    m.run(variant)
                    torch.cuda.synchronize()
                us = 1e6 * (time.perf_counter() - t0) / iters
                if is_compile:
                    f_after = dynamo_frames()
                    if f_after > f_before or (base in eager_us and us > 5.0 * eager_us[base]):
                        invalid.add(variant)
                        reply(f"ERR recompile_limit_or_spike frames_delta={f_after - f_before} us={us:.1f}")
                        continue
                elif variant.endswith("_eager"):
                    eager_us[base] = us
                warmed.add(variant)
                reply(f"OK {us:.3f}")
            elif cmd == "VERIFY_ARMS":
                prefix = tok[1]
                modes = tok[2:]
                m = model["dlrm" if prefix.startswith("dlrm") else "hstu"]
                worst = m.verify_arms(prefix, modes)
                reply(f"OK {worst:.3e}")
            elif cmd == "DUMP":
                variant, path = tok[1], tok[2]
                m = model["dlrm" if variant.startswith("dlrm") else "hstu"]
                out = m.run(variant)
                torch.cuda.synchronize()
                wr(path, out.float().cpu().numpy())
                reply("OK")
            else:
                reply(f"ERR unknown command {cmd}")
        except Exception as ex:  # report single-line error and keep serving
            msg = str(ex).replace("\r", " ").replace("\n", " ")[:200]
            reply(f"ERR {type(ex).__name__}: {msg}")
    conn.close()
    srv.close()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--worker", required=True, help="AF_UNIX socket path to serve")
    args = ap.parse_args()
    serve(args.worker)


if __name__ == "__main__":
    main()
