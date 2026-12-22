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

Variants: {dlrm_fwd, dlrm_int8, hstu_fwd, hstu_train}_{eager, cudagraph, compile_default,
compile_max_autotune, compile_reduce_overhead, compile_cudagraph} (plus legacy *_compile alias for
reduce-overhead), and dlrm_train_eager (sparse row-wise Adagrad uses nonzero(), which cannot be
graph-captured). compile_cudagraph compiles with torch.compile(mode="max-autotune-no-cudagraphs")
and captures the compiled callable in a manual static torch.cuda.CUDAGraph.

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
import socket
import time

import numpy as np
import torch

torch.backends.cuda.matmul.allow_tf32 = False
torch.backends.cudnn.allow_tf32 = False
torch._dynamo.config.recompile_limit = 64
torch._dynamo.config.accumulated_recompile_limit = 512
DEV = "cuda"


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
            cfn = torch.compile(fn, mode="max-autotune-no-cudagraphs")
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
            cache[key] = torch.compile(fn, mode="reduce-overhead")
        torch.compiler.cudagraph_mark_step_begin()
        if no_grad:
            with torch.no_grad():
                res = cache[key]()
        else:
            res = cache[key]()
        return post_fn(res) if post_fn is not None else res
    if mode == "compile_default":
        if key not in cache:
            cache[key] = torch.compile(fn, mode="default")
        if no_grad:
            with torch.no_grad():
                res = cache[key]()
        else:
            res = cache[key]()
        return post_fn(res) if post_fn is not None else res
    if mode == "compile_max_autotune":
        if key not in cache:
            cache[key] = torch.compile(fn, mode="max-autotune-no-cudagraphs")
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
        bo = rd(f"{d}/bo.i64", np.int64)
        idx = rd(f"{d}/idx.i64", np.int64)
        lens = np.diff(bo)
        tb = np.repeat(np.arange(T * B), lens)
        t_of = tb // B
        gid = idx + t_of * rows
        order = np.argsort((tb % B) * T + t_of, kind="stable")
        self.gid = torch.from_numpy(gid[order]).to(DEV)
        lens_bt = lens.reshape(T, B).T.reshape(-1)
        self.off = torch.from_numpy(np.concatenate([[0], np.cumsum(lens_bt)[:-1]])).to(DEV)
        self.x = t_f32(rd(f"{d}/x.f32", np.float32, (B, 13)))
        self.y = t_f32(rd(f"{d}/y.f32", np.float32))
        self.ws = [torch.nn.Parameter(t_f32(rd(f"{d}/mlp{i}_w.f32", np.float32, (a, b))))
                   for i, (a, b) in enumerate(layers)]
        self.bs = [torch.nn.Parameter(t_f32(rd(f"{d}/mlp{i}_b.f32", np.float32))) for i in range(len(layers))]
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

    def emb(self, w):
        return torch.nn.functional.embedding_bag(self.gid, w, self.off, mode="sum").view(self.B, self.T, self.D)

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

    def head(self, e):
        h = self.x
        for i in range(self.nb):
            h = torch.relu(h @ self.ws[i] + self.bs[i])
        allv = torch.cat([h.unsqueeze(1), e], 1)
        z = torch.bmm(allv, allv.transpose(1, 2))[:, self.li, self.lj]
        h = torch.cat([h, z], 1)
        n = len(self.ws)
        for i in range(self.nb, n):
            h = h @ self.ws[i] + self.bs[i]
            h = torch.sigmoid(h) if i == n - 1 else torch.relu(h)
        return h.reshape(-1)

    def fwd(self):
        return self.head(self.emb(self.W))

    def fwd_int8(self):
        return self.head(self.emb_int8())

    def train_step(self, lr=0.05, mlp_lr=0.01):
        Wl = self.W.detach().requires_grad_(True)
        p = self.head(self.emb(Wl))
        loss = torch.nn.functional.binary_cross_entropy(p, self.y)
        params = self.ws + self.bs
        grads = torch.autograd.grad(loss, params + [Wl])
        with torch.no_grad():
            for prm, g in zip(params, grads[:-1]):
                prm -= mlp_lr * g
            gw = grads[-1]
            rows = torch.nonzero(gw.abs().sum(1) > 0).squeeze(1)
            g = gw[rows]
            ss = (g * g).mean(1)
            self.acc[rows] += ss
            self.W[rows] -= g * (lr / (self.acc[rows].sqrt() + 1e-8)).unsqueeze(1)
        return p.detach()

    def run(self, variant):
        if variant == "dlrm_train_eager":
            return self.train_step()
        if variant.startswith("dlrm_fwd_"):
            mode = variant[len("dlrm_fwd_"):]
            return run_mode(self.compiled, self.graphs, variant, self.fwd, mode, no_grad=True)
        if variant.startswith("dlrm_int8_"):
            mode = variant[len("dlrm_int8_"):]
            return run_mode(self.compiled, self.graphs, variant, self.fwd_int8, mode, no_grad=True)
        raise ValueError(variant)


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
        self.compiled = {}
        self.graphs = {}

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
            if mode == "compile_cudagraph":
                # Fresh cloned parameters avoid stale stream-0 autograd state from prior modes.
                if not hasattr(self, "_cg_train_params"):
                    self._cg_train_params = [torch.nn.Parameter(p.detach().clone()) for p in self.params]
                cg_params = self._cg_train_params
                return run_mode(
                    self.compiled,
                    self.graphs,
                    variant,
                    lambda: self.train_fwd_loss(cg_params),
                    mode,
                    no_grad=False,
                    post_fn=lambda res: self._bwd_and_sgd(res, cg_params),
                )
            return run_mode(
                self.compiled,
                self.graphs,
                variant,
                self.train_fwd_loss,
                mode,
                no_grad=False,
                post_fn=self._bwd_and_sgd,
            )
        raise ValueError(variant)


def serve(sock_path):
    if os.path.exists(sock_path):
        os.unlink(sock_path)
    srv = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    srv.bind(sock_path)
    srv.listen(1)
    print(f"READY {sock_path} torch={torch.__version__} gpu={torch.cuda.get_device_name(0)}", flush=True)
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
            elif cmd == "DUMP":
                variant, path = tok[1], tok[2]
                m = model["dlrm" if variant.startswith("dlrm") else "hstu"]
                out = m.run(variant)
                torch.cuda.synchronize()
                wr(path, out.float().cpu().numpy())
                reply("OK")
            else:
                reply(f"ERR unknown command {cmd}")
        except Exception as ex:  # report and keep serving
            reply(f"ERR {type(ex).__name__}: {str(ex)[:200]}")
    conn.close()
    srv.close()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--worker", required=True, help="AF_UNIX socket path to serve")
    args = ap.parse_args()
    serve(args.worker)


if __name__ == "__main__":
    main()
