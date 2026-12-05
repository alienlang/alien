#!/usr/bin/env python3
"""parity_xform_pt.py -- strict per-kernel numerical parity of the XFORM fused-Transformer kernel pack
(ext/ml/rt_cuda_xform_ops.h, client lib/exp/ml/cuda_xform_ops.aln) against PyTorch f32 on CUDA.

Single command (generates inputs + PyTorch references, compiles and runs parity_xform.aln once per
kernel group under the shared GPU0 flock, then compares every output):

  export WT=/tmp/alien-swarm/wt-s2 LD_LIBRARY_PATH=/tmp/cuda_libs PATH="$WT/build:/usr/local/cuda/bin:$PATH"
  /tmp/torch_python $WT/bench/ml/xform/parity_xform_pt.py --run

Tolerances: f32 outputs max_abs_diff < 1e-5; bf16 outputs < 5e-3 vs the f32 reference rounded to bf16;
casts / index outputs / guard regions are compared exactly. Every output buffer is surrounded by sentinel
guard elements (and written at a non-zero element offset); every input buffer is padded with NaN
(or -999999 for index tensors) so out-of-bounds reads / writes show up as failures.
"""
import os
import sys

os.environ.setdefault("CUDA_VISIBLE_DEVICES", "0")
os.environ.setdefault("GLOG_minloglevel", "2")
# Snapshot before torch: torch's CUDA init rewrites LD_LIBRARY_PATH (drops /tmp/cuda_libs), which would make the
# spawned alien-ml-rt silently start without cuBLAS (XFORM_GEMM -> ERR_NO_CUBLAS).
ORIG_ENV = dict(os.environ)

import argparse
import fcntl
import json
import math
import subprocess
import time

import numpy as np
import torch
import torch.nn.functional as F

torch.backends.cuda.matmul.allow_tf32 = False
torch.backends.cudnn.allow_tf32 = False

HERE = os.path.dirname(os.path.abspath(__file__))
WT = os.environ.get("WT", "/tmp/alien-swarm/wt-s2")
DEV = "cuda"
F32, F64, BF16 = torch.float32, torch.float64, torch.bfloat16
TDT = {"f32": torch.float32, "bf16": torch.bfloat16, "i32": torch.int32, "i64": torch.int64, "f16": torch.float16}
SENT = {"f32": -768.0, "bf16": -768.0, "f16": -768.0, "i32": -7, "i64": -7}
PAD = {"f32": float("nan"), "bf16": float("nan"), "f16": float("nan"), "i32": -999999, "i64": -999999}
TOL = {"f32": 1e-5, "bf16": 5e-3, "f16": 1e-3}
GPU_LOCK = "/tmp/alien-swarm/gpu0.lock"


def raw_bytes(t):
    t = t.detach().contiguous().cpu()
    if t.dtype in (torch.bfloat16, torch.float16):
        return t.view(torch.int16).numpy().tobytes()
    return t.numpy().tobytes()


def from_raw(b, dt):
    if dt in ("bf16", "f16"):
        return torch.from_numpy(np.frombuffer(b, dtype=np.int16).copy()).view(TDT[dt])
    npdt = {"f32": np.float32, "i32": np.int32, "i64": np.int64}[dt]
    return torch.from_numpy(np.frombuffer(b, dtype=npdt).copy())


def bfr(t):
    """Round to bf16 and back to f32 (exact bf16 values used as kernel inputs)."""
    return t.to(BF16).float()


def tok(name, off):
    return "@%s" % name if off == 0 else "@%s+%d" % (name, off)


def fmt_arg(a):
    if isinstance(a, bool):
        return "1" if a else "0"
    if isinstance(a, int):
        return str(a)
    if isinstance(a, float):
        r = repr(float(a))
        if "inf" in r or "nan" in r:
            raise ValueError("non-finite scalar arg")
        return r if ("." in r or "e" in r) else r + ".0"
    if isinstance(a, str):
        return '"%s"' % a
    raise TypeError(a)


class gpu_lock:
    def __enter__(self):
        self.f = open(GPU_LOCK, "a")
        fcntl.flock(self.f, fcntl.LOCK_EX)
        return self

    def __exit__(self, *a):
        fcntl.flock(self.f, fcntl.LOCK_UN)
        self.f.close()


class Group:
    def __init__(self, suite, name, seed):
        self.suite = suite
        self.name = name
        self.dir = os.path.join(suite.data, name)
        os.makedirs(self.dir, exist_ok=True)
        self.forms, self.slots, self.calls, self.checks = ['("info")'], {}, [], []
        self.gen = torch.Generator(device=DEV)
        self.gen.manual_seed(seed)
        self.np = np.random.RandomState(seed)
        self.ncall = 0
        self.ndown = 0

    # ---- seeded inputs
    def rnd(self, *shape, scale=1.0):
        return (torch.rand(*shape, generator=self.gen, device=DEV) * 2 - 1) * scale

    def rndn(self, *shape, scale=1.0):
        return torch.randn(*shape, generator=self.gen, device=DEV) * scale

    def randint(self, lo, hi, shape):
        return torch.randint(lo, hi, shape, generator=self.gen, device=DEV)

    # ---- manifest building
    def _upload(self, name, full, dt, lead, n, tail):
        assert name not in self.slots, name
        path = os.path.join(self.dir, "in_%s.bin" % name)
        data = raw_bytes(full)
        with open(path, "wb") as f:
            f.write(data)
        es = full.element_size()
        self.forms.append('("up" "%s" "%s" %d "%s")' % (name, dt, full.numel(), path))
        self.slots[name] = dict(dt=dt, lead=lead, n=n, tail=tail, head_b=data[: lead * es],
                                tail_b=data[(lead + n) * es:], es=es)

    def inp(self, name, t, dt="f32", lead=8, tail=8):
        """Input buffer padded with NaN / -999999 guards; returns the token of its first element."""
        t = t.detach().reshape(-1).to(TDT[dt])
        full = torch.cat([torch.full((lead,), PAD[dt], dtype=TDT[dt], device=t.device), t,
                          torch.full((tail,), PAD[dt], dtype=TDT[dt], device=t.device)])
        self._upload(name, full, dt, lead, t.numel(), tail)
        return tok(name, lead)

    def out(self, name, dt, n, init=None, lead=16, tail=16):
        """Output buffer: [lead sentinels][init or sentinels][tail sentinels]; returns token of element 0."""
        body = (torch.full((n,), SENT[dt], dtype=TDT[dt], device=DEV) if init is None
                else init.detach().reshape(-1).to(TDT[dt]).to(DEV))
        assert body.numel() == n
        full = torch.cat([torch.full((lead,), SENT[dt], dtype=TDT[dt], device=DEV), body,
                          torch.full((tail,), SENT[dt], dtype=TDT[dt], device=DEV)])
        self._upload(name, full, dt, lead, n, tail)
        return tok(name, lead)

    def at(self, name, off):
        return tok(name, self.slots[name]["lead"] + off)

    def call(self, verb, case, args, expect="ok", code=None, note=""):
        self.ncall += 1
        cid = "%s.%d" % (self.name, self.ncall)
        self.forms.append('("call" "%s" "%s" (%s))' % (cid, verb, " ".join(fmt_arg(a) for a in args)))
        self.calls.append(dict(id=cid, verb=verb, case=case, expect=expect, code=code, note=note))
        return cid

    def raw(self, verb, case, strs, expect="err", code=None, note=""):
        self.ncall += 1
        cid = "%s.%d" % (self.name, self.ncall)
        self.forms.append('("raw" "%s" "%s" (%s))' % (cid, verb, " ".join('"%s"' % s for s in strs)))
        self.calls.append(dict(id=cid, verb=verb, case=case, expect=expect, code=code, note=note))
        return cid

    def check(self, kernel, case, output, name, ref32, ref64=None, exact=False, note="", sub=None, rtol=None,
              expect_fail=False):
        """Downloads slot `name` at this point of the manifest and compares its region with ref32."""
        self.ndown += 1
        key = "%s#%d" % (name, self.ndown)
        path = os.path.join(self.dir, "out_%s_%d.bin" % (name, self.ndown))
        self.forms.append('("down" "%s" "%s")' % (name, path))
        r32 = ref32.detach().reshape(-1).double().cpu() if ref32 is not None else None
        r64 = ref64.detach().reshape(-1).double().cpu() if ref64 is not None else None
        self.checks.append(dict(kernel=kernel, case=case, output=output, name=name, key=key, path=path,
                                ref32=r32, ref64=r64, exact=exact, note=note, sub=sub, rtol=rtol,
                                expect_fail=expect_fail,
                                ref_bf16=(ref32.detach().reshape(-1).float().to(BF16).double().cpu()
                                          if ref32 is not None and ref32.is_floating_point() else None)))

    # ---- evaluation
    def evaluate(self, res, downs, log):
        rows, vrows = [], []
        for c in self.calls:
            got = res.get(c["id"])
            if c["expect"] == "ok" and not c["note"]:
                if got is None:
                    rows.append(dict(kernel=c["verb"], case=c["case"], output="(call)", status="FAIL",
                                     note="no RES line (runtime died?)"))
                elif got[0] != "OK":
                    rows.append(dict(kernel=c["verb"], case=c["case"], output="(call)", status="FAIL",
                                     note="call rejected: " + got[1][:300]))
            elif c["expect"] == "ok":
                vrows.append(dict(verb=c["verb"], case=c["case"], expect="ok", got=(got or ["none", ""])[0],
                                  msg=(got or ["", ""])[1][:200],
                                  status="PASS" if got and got[0] == "OK" else "FAIL", note=c["note"]))
            else:
                ok = got is not None and got[0] == "ERR" and (c["code"] is None or c["code"] in got[1])
                vrows.append(dict(verb=c["verb"], case=c["case"], expect="err" + ("(%s)" % c["code"] if c["code"] else ""),
                                  got=(got or ["none", ""])[0], msg=(got or ["", ""])[1][:200],
                                  status="PASS" if ok else "FAIL", note=c["note"]))
        for ck in self.checks:
            row = dict(kernel=ck["kernel"], case=ck["case"], output=ck["output"], note=ck["note"])
            sl = self.slots[ck["name"]]
            if not os.path.exists(ck["path"]):
                row.update(status="FAIL", note="no download (%s)" % downs.get(ck["name"], "missing"))
                rows.append(row)
                continue
            with open(ck["path"], "rb") as f:
                data = f.read()
            os.remove(ck["path"])
            es, lead, n = sl["es"], sl["lead"], sl["n"]
            guard_ok = data[: lead * es] == sl["head_b"] and data[(lead + n) * es:] == sl["tail_b"]
            region = from_raw(data[lead * es:(lead + n) * es], sl["dt"])
            dt = sl["dt"]
            if ck["sub"] is not None:
                region = region[ck["sub"][0]:ck["sub"][1]]
            if dt in ("i32", "i64") or ck["exact"]:
                g = region.double()
                r = ck["ref32"]
                if dt == "bf16" and r is not None:
                    r = ck["ref_bf16"]
                d, rel, idx = diff(g, r)
                tol = 0.0
                d64 = None
            else:
                g = region.double()
                r = ck["ref_bf16"] if dt == "bf16" else ck["ref32"]
                d, rel, idx = diff(g, r)
                tol = TOL[dt]
                d64 = diff(g, ck["ref64"])[0] if ck["ref64"] is not None else None
            if ck["rtol"] is not None:
                tol = ck["rtol"]
                d = rel
            status = "PASS" if (d <= tol if tol == 0 else d < tol) and guard_ok else "FAIL"
            if ck["expect_fail"]:  # harness negative control: the comparison itself must detect the defect
                status = "PASS" if status == "FAIL" else "FAIL"
                extra = " (negative control: defect %s)" % ("detected" if status == "PASS" else "NOT detected")
                row.update(dt=dt, max_abs=d, max_rel=rel, vs_f64=None, tol=tol, status=status,
                           note=(row["note"] + extra + (" guard clobbered" if not guard_ok else "")).strip())
                rows.append(row)
                continue
            extra = ""
            if not guard_ok:
                extra += " GUARD-CLOBBERED(OOB write);"
            if status == "FAIL" and idx is not None and idx < g.numel():
                extra += " worst@%d got=%r exp=%r;" % (idx, float(g[idx]), float(r[idx]))
            row.update(dt=dt, max_abs=d, max_rel=rel, vs_f64=d64, tol=tol, status=status,
                       note=(row["note"] + extra).strip())
            rows.append(row)
        return rows, vrows


def diff(g, r):
    g = g.reshape(-1).double()
    r = r.reshape(-1).double()
    if g.numel() != r.numel():
        return float("inf"), float("inf"), None
    same = (g == r) | (torch.isnan(g) & torch.isnan(r))
    d = (g - r).abs()
    d = torch.where(same, torch.zeros_like(d), d)
    d = torch.where(torch.isnan(d), torch.full_like(d, float("inf")), d)
    if d.numel() == 0:
        return 0.0, 0.0, None
    rel = d / r.abs().clamp_min(1e-6)
    rel = torch.where(same, torch.zeros_like(rel), rel)
    rel = torch.where(torch.isnan(rel), torch.full_like(rel, float("inf")), rel)
    idx = int(torch.argmax(d))
    return float(d.max()), float(rel.max()), idx


def two(fn):
    """Evaluates a reference closure in f32 and f64."""
    return fn(F32), fn(F64)


# =============================================================================================
# 1-2. RMSNorm / residual RMSNorm / LayerNorm forward
# =============================================================================================
def grp_norm(S):
    g = S.group("norm", 101)
    V = "XFORM_RMSNORM_FWD"
    shapes = [(37, 192, 1e-5, "f32"), (8, 4096, 1e-5, "f32"), (5, 8000, 1e-6, "f32"), (64, 256, 1e-5, "f32"),
              (3, 8192, 1e-5, "f32"), (6, 1000, 1e-5, "f32"), (11, 257, 1e-5, "f32"), (1, 33, 1e-5, "f32"),
              (300, 192, 1e-5, "f32"), (128, 4096, 1e-5, "f32"), (65, 1000, 1e-5, "f32"), (100, 8000, 1e-6, "f32"),
              (37, 192, 1e-5, "bf16"), (8, 4096, 1e-6, "bf16"), (200, 256, 1e-5, "bf16")]
    for (M, D, eps, dt) in shapes:
        tag = "%dx%d_%s" % (M, D, dt)
        case = "M=%d,D=%d,eps=%g%s" % (M, D, eps, " x/y bf16, w f32" if dt == "bf16" else "")
        x = g.rnd(M, D)
        w = 1 + 0.5 * g.rnd(D) if dt == "f32" else 0.5 * (1 + 0.1 * g.rnd(D))
        if dt == "bf16":
            x = bfr(x)
        tx, tw = g.inp("x_" + tag, x, dt), g.inp("w_" + tag, w)
        ty, ti = g.out("y_" + tag, dt, M * D), g.out("inv_" + tag, "f32", M)
        g.call(V, case, [tx, tw, ty, ti, M, D, eps])

        def ref(t, x=x, w=w, eps=eps):
            xx = x.to(t)
            inv = torch.rsqrt(xx.pow(2).mean(-1, keepdim=True) + eps)
            return xx * inv * w.to(t), inv.squeeze(-1)
        (y32, i32), (y64, i64) = two(ref)
        g.check(V, case, "y", "y_" + tag, y32, y64)
        g.check(V, case, "inv_rms", "inv_" + tag, i32, i64)

    for (M, D) in ((37, 192), (37, 1000), (100, 192), (100, 1000)):
        eps = 1e-5
        x, r, rb = 0.5 * g.rnd(M, D), 0.5 * g.rnd(M, D), 0.2 * g.rnd(D)
        w, b = 1 + 0.5 * g.rnd(D), 0.2 * g.rnd(D)
        t = ["%s_%d_%d" % (k, M, D) for k in ("rx", "rr", "rrb", "rw", "rb")]
        tx, tr, trb, tw, tb = (g.inp(t[0], x), g.inp(t[1], r), g.inp(t[2], rb), g.inp(t[3], w), g.inp(t[4], b))
        case = "M=%d,D=%d r+rbias" % (M, D)
        V2 = "XFORM_RESIDUAL_RMSNORM_FWD"
        txs, ty, ti = g.out("rxs_%d" % (M * 100000 + D), "f32", M * D), g.out("ry_%d" % (M * 100000 + D), "f32", M * D), g.out("ri_%d" % (M * 100000 + D), "f32", M)
        g.call(V2, case, [tx, tr, trb, tw, txs, ty, ti, M, D, eps])

        def rref(tt, x=x, r=r, rb=rb, w=w):
            s = (x.to(tt) + r.to(tt)) + rb.to(tt)
            inv = torch.rsqrt(s.pow(2).mean(-1, keepdim=True) + eps)
            return s, s * inv * w.to(tt), inv.squeeze(-1)
        a32, a64 = two(rref)
        g.check(V2, case, "xsum", "rxs_%d" % (M * 100000 + D), a32[0], a64[0])
        g.check(V2, case, "y", "ry_%d" % (M * 100000 + D), a32[1], a64[1])
        g.check(V2, case, "inv_rms", "ri_%d" % (M * 100000 + D), a32[2], a64[2])
        V3 = "XFORM_LAYERNORM_FWD"
        lxs, ly = g.out("lxs_%d" % (M * 100000 + D), "f32", M * D), g.out("ly_%d" % (M * 100000 + D), "f32", M * D)
        g.call(V3, case, [tx, tr, trb, tw, tb, lxs, ly, M, D, eps])

        def lref(tt, x=x, r=r, rb=rb, w=w, b=b, D=D):
            s = (x.to(tt) + r.to(tt)) + rb.to(tt)
            return s, F.layer_norm(s, (D,), w.to(tt), b.to(tt), eps)
        l32, l64 = two(lref)
        g.check(V3, case, "xsum", "lxs_%d" % (M * 100000 + D), l32[0], l64[0])
        g.check(V3, case, "y", "ly_%d" % (M * 100000 + D), l32[1], l64[1])

    # extras: residual with bf16 r and no rbias; LayerNorm with only x, w (no r/rbias/b/xsum)
    M, D, eps = 37, 192, 1e-5
    x, r, w = 0.5 * g.rnd(M, D), bfr(0.5 * g.rnd(M, D)), 1 + 0.5 * g.rnd(D)
    tx, tr, tw = g.inp("ex", x), g.inp("er", r, "bf16"), g.inp("ew", w)
    txs, ty, ti = g.out("exs", "f32", M * D), g.out("ey", "f32", M * D), g.out("ei", "f32", M)
    case = "M=37,D=192 r bf16, no rbias"
    g.call("XFORM_RESIDUAL_RMSNORM_FWD", case, [tx, tr, "0", tw, txs, ty, ti, M, D, eps])

    def eref(tt):
        s = x.to(tt) + r.to(tt)
        inv = torch.rsqrt(s.pow(2).mean(-1, keepdim=True) + eps)
        return s, s * inv * w.to(tt), inv.squeeze(-1)
    e32, e64 = two(eref)
    g.check("XFORM_RESIDUAL_RMSNORM_FWD", case, "xsum", "exs", e32[0], e64[0])
    g.check("XFORM_RESIDUAL_RMSNORM_FWD", case, "y", "ey", e32[1], e64[1])
    g.check("XFORM_RESIDUAL_RMSNORM_FWD", case, "inv_rms", "ei", e32[2], e64[2])
    M, D = 8, 4096
    x, w = g.rnd(M, D), 1 + 0.5 * g.rnd(D)
    tx, tw, ty = g.inp("lx2", x), g.inp("lw2", w), g.out("ly2", "f32", M * D)
    case = "M=8,D=4096 x,w only"
    g.call("XFORM_LAYERNORM_FWD", case, [tx, "0", "0", tw, "0", "0", ty, M, D, eps])
    l32, l64 = two(lambda tt: F.layer_norm(x.to(tt), (D,), w.to(tt), None, eps))
    g.check("XFORM_LAYERNORM_FWD", case, "y", "ly2", l32, l64)
    M, D = 3, 8192
    x, w, b = 2 + g.rnd(M, D), 1 + 0.5 * g.rnd(D), 0.2 * g.rnd(D)
    case = "M=3,D=8192 (mean 2, two-pass var) +b"
    g.call("XFORM_LAYERNORM_FWD", case, [g.inp("lx3", x), "0", "0", g.inp("lw3", w), g.inp("lb3", b), "0",
                                         g.out("ly3", "f32", M * D), M, D, eps])
    l32, l64 = two(lambda tt: F.layer_norm(x.to(tt), (D,), w.to(tt), b.to(tt), eps))
    g.check("XFORM_LAYERNORM_FWD", case, "y", "ly3", l32, l64)
    return g


# =============================================================================================
# 3. RMSNorm backward
# =============================================================================================
def grp_rmsbwd(S):
    g = S.group("rmsbwd", 202)
    V = "XFORM_RMSNORM_BWD"
    for (M, D, dys) in [(37, 192, 0.2), (64, 192, 0.2), (37, 4096, 0.2), (64, 4096, 0.2), (37, 256, 0.2),
                        (64, 256, 0.2), (1000, 1024, 0.05)]:
        eps = 1e-5
        tag = "%dx%d" % (M, D)
        x, w, dy, dres = g.rnd(M, D), 1 + 0.5 * g.rnd(D), dys * g.rnd(M, D), 0.1 * g.rnd(M, D)
        inv = torch.rsqrt(x.pow(2).mean(-1) + eps)
        dw0 = g.rnd(D)

        def ref(tt, x=x, w=w, dy=dy):
            xx, ww = x.detach().to(tt).clone().requires_grad_(), w.detach().to(tt).clone().requires_grad_()
            y = xx * torch.rsqrt(xx.pow(2).mean(-1, keepdim=True) + eps) * ww
            y.backward(dy.to(tt))
            return xx.grad.detach(), ww.grad.detach()
        (dx32, dw32), (dx64, dw64) = two(ref)
        tdy, tx, tw, tinv, tdres = (g.inp("dy" + tag, dy), g.inp("x" + tag, x), g.inp("w" + tag, w),
                                    g.inp("inv" + tag, inv), g.inp("dres" + tag, dres))
        tdx, tdx2 = g.out("dx" + tag, "f32", M * D), g.out("dx2" + tag, "bf16", M * D)
        tdw = g.out("dw" + tag, "f32", D, init=torch.full((D,), 3.0, device=DEV))
        case = "M=%d,D=%d +dres, dw accum0" % (M, D)
        g.call(V, case, [tdy, tx, tw, tinv, tdres, tdx, tdx2, tdw, M, D, 0])
        g.check(V, case, "dx", "dx" + tag, dx32 + dres, dx64 + dres.double())
        g.check(V, case, "dx2(bf16)", "dx2" + tag, dx32 + dres, dx64 + dres.double())
        g.check(V, case, "dw", "dw" + tag, dw32, dw64)
        tdxb = g.out("dxb" + tag, "f32", M * D)
        tdwb = g.out("dwb" + tag, "f32", D, init=dw0)
        case = "M=%d,D=%d no dres, dw accum1" % (M, D)
        g.call(V, case, [tdy, tx, tw, tinv, "0", tdxb, "0", tdwb, M, D, 1])
        g.check(V, case, "dx", "dxb" + tag, dx32, dx64)
        g.check(V, case, "dw(+=)", "dwb" + tag, dw0 + dw32, dw0.double() + dw64)
    # documented in-place: dx = dy, and dx = dres
    M, D, eps = 37, 192, 1e-5
    x, w, dy, dres = g.rnd(M, D), 1 + 0.5 * g.rnd(D), 0.2 * g.rnd(M, D), 0.1 * g.rnd(M, D)
    inv = torch.rsqrt(x.pow(2).mean(-1) + eps)

    def ipref(tt):
        xx, ww = x.detach().to(tt).clone().requires_grad_(), w.detach().to(tt).clone().requires_grad_()
        (xx * torch.rsqrt(xx.pow(2).mean(-1, keepdim=True) + eps) * ww).backward(dy.to(tt))
        return xx.grad.detach() + dres.to(tt)
    i32_, i64_ = two(ipref)
    tx, tw, tinv = g.inp("ipx", x), g.inp("ipw", w), g.inp("ipinv", inv)
    tdy = g.inp("ipdy", dy)
    case = "in-place dx = dy (+dres)"
    g.call(V, case, [tdy, tx, tw, tinv, g.inp("ipdres", dres), tdy, "0", "0", M, D, 0])
    g.check(V, case, "dx (in dy buf)", "ipdy", i32_, i64_)
    tdr = g.inp("ipdres2", dres)
    case = "in-place dx = dres"
    g.call(V, case, [g.inp("ipdy2", dy), tx, tw, tinv, tdr, tdr, "0", "0", M, D, 0])
    g.check(V, case, "dx (in dres buf)", "ipdres2", i32_, i64_)
    # no-w variant
    M, D, eps = 37, 192, 1e-5
    x, dy = g.rnd(M, D), 0.2 * g.rnd(M, D)
    inv = torch.rsqrt(x.pow(2).mean(-1) + eps)

    def nref(tt):
        xx = x.detach().to(tt).clone().requires_grad_()
        (xx * torch.rsqrt(xx.pow(2).mean(-1, keepdim=True) + eps)).backward(dy.to(tt))
        return xx.grad.detach()
    n32, n64 = two(nref)
    tdx = g.out("dxnw", "f32", M * D)
    case = "M=37,D=192 no w/dw"
    g.call(V, case, [g.inp("dynw", dy), g.inp("xnw", x), "0", g.inp("invnw", inv), "0", tdx, "0", "0", M, D, 0])
    g.check(V, case, "dx", "dxnw", n32, n64)
    M, D = 37, 192
    x, w, dy = bfr(g.rnd(M, D)), 1 + 0.5 * g.rnd(D), bfr(0.2 * g.rnd(M, D))
    inv = torch.rsqrt(x.pow(2).mean(-1) + eps)

    def bref(tt):
        xx, ww = x.detach().to(tt).clone().requires_grad_(), w.detach().to(tt).clone().requires_grad_()
        (xx * torch.rsqrt(xx.pow(2).mean(-1, keepdim=True) + eps) * ww).backward(dy.to(tt))
        return xx.grad.detach(), ww.grad.detach()
    (d32, w32), (d64, w64) = two(bref)
    case = "M=37,D=192 x/dy bf16, dx bf16, dx2 f32"
    g.call(V, case, [g.inp("dybf", dy, "bf16"), g.inp("xbf", x, "bf16"), g.inp("wbf", w), g.inp("invbf", inv), "0",
                     g.out("dxbf", "bf16", M * D), g.out("dx2f", "f32", M * D), g.out("dwbf", "f32", D), M, D, 0])
    g.check(V, case, "dx(bf16)", "dxbf", d32, d64)
    g.check(V, case, "dx2(f32)", "dx2f", d32, d64)
    g.check(V, case, "dw", "dwbf", w32, w64)
    return g


# =============================================================================================
# 4. Softmax forward / backward
# =============================================================================================
def sm_mask(R, C, causal, Sq, L):
    j = torch.arange(C, device=DEV)[None, :]
    lim = torch.full((R, 1), L, device=DEV, dtype=torch.long)
    if causal:
        i = (torch.arange(R, device=DEV) % Sq)[:, None]
        lim = torch.minimum(lim, i + (L - Sq) + 1)
    return j >= lim.clamp_min(0)


def grp_softmax(S):
    g = S.group("softmax", 303)
    VF, VB = "XFORM_SOFTMAX_FWD", "XFORM_SOFTMAX_BWD"
    cases = [
        ("attn B=2,H=3,S=130 causal", 780, 130, 0.125, True, 130, None, 0),
        ("long R=8,C=4096", 8, 4096, 1.0, False, 1, None, 0),
        ("causal R=C=Sq=1024 scale=1/sqrt(80)", 1024, 1024, 1 / math.sqrt(80), True, 1024, None, 0),
        ("kv_len R=4,C=64,*kv_len=37,kv_add=0", 4, 64, 0.125, False, 1, 37, 0),
        ("kv_len+causal R=8,C=64,Sq=4,*kv_len=30,kv_add=7", 8, 64, 0.125, True, 4, 30, 7),
        ("causal Sq=4 < C=64 (no kv_len)", 8, 64, 0.125, True, 4, None, 0),
        ("kv_len>C clamps (*kv_len=100,C=64)", 4, 64, 0.125, False, 1, 100, 0),
    ]
    for k, (case, R, C, scale, causal, Sq, kvl, kva) in enumerate(cases):
        x, dy = 3 * g.rndn(R, C), g.rndn(R, C)
        L = C if kvl is None else max(0, min(C, kvl + kva))
        mask = sm_mask(R, C, causal, Sq, L)

        def fref(tt, x=x, mask=mask, scale=scale, dy=dy):
            xx = x.detach().to(tt).clone().requires_grad_()
            y = torch.softmax((xx * scale).masked_fill(mask, float("-inf")), -1)
            y.backward(dy.to(tt))
            return y.detach(), xx.grad.detach()
        (y32, dx32), (y64, dx64) = two(fref)
        tx, ty = g.inp("x%d" % k, x), g.out("y%d" % k, "f32", R * C)
        tkv = g.inp("kv%d" % k, torch.tensor([kvl], dtype=torch.int32), "i32", 2, 2) if kvl is not None else "0"
        g.call(VF, case, [tx, ty, R, C, scale, causal, Sq, tkv, kva])
        g.check(VF, case, "y", "y%d" % k, y32, y64)
        tdx = g.out("dx%d" % k, "f32", R * C)
        g.call(VB, case, [g.inp("yin%d" % k, y32), g.inp("dy%d" % k, dy), tdx, R, C, scale])
        g.check(VB, case, "dx", "dx%d" % k, dx32, dx64)

    # x containing -inf (additive mask) + causal
    R, C, scale = 96, 48, 0.25
    x, dy = 3 * g.rndn(R, C), g.rndn(R, C)
    x[torch.rand(R, C, generator=g.gen, device=DEV) < 0.3] = float("-inf")
    x[:, 0] = 1.0  # keep every row non-empty
    mask = sm_mask(R, C, True, C, C)

    def mref(tt):
        xx = x.detach().to(tt).clone().requires_grad_()
        y = torch.softmax((xx * scale).masked_fill(mask, float("-inf")), -1)
        y.backward(dy.to(tt))
        return y.detach(), torch.nan_to_num(xx.grad.detach())
    (y32, dx32), (y64, dx64) = two(mref)
    case = "x with -inf entries + causal R=96,C=Sq=48"
    g.call(VF, case, [g.inp("xm", x), g.out("ym", "f32", R * C), R, C, scale, True, C, "0", 0])
    g.check(VF, case, "y", "ym", y32, y64)
    g.call(VB, case, [g.inp("ymin", y32), g.inp("dym", dy), g.out("dxm", "f32", R * C), R, C, scale])
    g.check(VB, case, "dx", "dxm", dx32, dx64)

    # bf16 x/y (fwd), bf16 y/dy/dx (bwd)
    R, C, Sq, scale = 400, 200, 200, 0.125
    x, dy = bfr(3 * g.rndn(R, C)), bfr(0.5 * g.rndn(R, C))
    mask = sm_mask(R, C, True, Sq, C)
    case = "bf16 R=400,C=200 causal Sq=200"
    y32, y64 = two(lambda tt: torch.softmax((x.to(tt) * scale).masked_fill(mask, float("-inf")), -1))
    g.call(VF, case, [g.inp("xb", x, "bf16"), g.out("yb", "bf16", R * C), R, C, scale, True, Sq, "0", 0])
    g.check(VF, case, "y(bf16)", "yb", y32, y64)
    yb = bfr(y32)
    dxb32, dxb64 = two(lambda tt: scale * yb.to(tt) * (dy.to(tt) - (dy.to(tt) * yb.to(tt)).sum(-1, keepdim=True)))
    g.call(VB, case, [g.inp("ybin", yb, "bf16"), g.inp("dyb", dy, "bf16"), g.out("dxb", "bf16", R * C), R, C, scale])
    g.check(VB, case, "dx(bf16)", "dxb", dxb32, dxb64)

    # in-place: y aliases x (fwd), dx aliases dy (bwd)
    R, C, scale = 64, 100, 0.5
    x, dy = 3 * g.rndn(R, C), g.rndn(R, C)

    def iref(tt):
        xx = x.detach().to(tt).clone().requires_grad_()
        y = torch.softmax(xx * scale, -1)
        y.backward(dy.to(tt))
        return y.detach(), xx.grad.detach()
    (y32, dx32), (y64, dx64) = two(iref)
    tx = g.inp("xip", x)
    case = "in-place R=64,C=100"
    g.call(VF, case, [tx, tx, R, C, scale, False, 1, "0", 0])
    g.check(VF, case, "y (aliases x)", "xip", y32, y64)
    tdy = g.inp("dyip", dy)
    g.call(VB, case, [g.inp("yip", y32), tdy, tdy, R, C, scale])
    g.check(VB, case, "dx (aliases dy)", "dyip", dx32, dx64)

    # documented: fully masked rows (*kv_len = 0) -> zeros
    R, C = 4, 32
    x = g.rndn(R, C)
    case = "doc: *kv_len=0 -> all-masked rows = 0"
    g.call(VF, case, [g.inp("xz", x), g.out("yz", "f32", R * C), R, C, 1.0, False, 1,
                      g.inp("kvz", torch.tensor([0], dtype=torch.int32), "i32", 2, 2), 0])
    g.check(VF, case, "y", "yz", torch.zeros(R, C), torch.zeros(R, C, dtype=F64))
    return g


# =============================================================================================
# 5. Cross-entropy forward + backward
# =============================================================================================
def grp_xent(S):
    g = S.group("xent", 404)
    V = "XFORM_XENT_FWD_BWD"

    def ce_ref(lg, t, gs):
        def f(tt):
            l = lg.detach().to(tt).clone().requires_grad_()
            loss = F.cross_entropy(l, t.long(), ignore_index=-100)
            (loss * gs).backward()
            return loss.detach().reshape(1), l.grad.detach()
        return two(f)

    N, Vv = 37, 1000
    logits = 2 * g.rndn(N, Vv)
    t = g.randint(0, Vv, (N,))
    ign = g.np.choice(N, 9, replace=False)
    t[torch.as_tensor(ign, device=DEV)] = -100
    tlg = g.inp("lg", logits)
    t64, t32 = g.inp("t64", t, "i64"), g.inp("t32", t, "i32")
    for (case, tt, gs, nm) in [("N=37,V=1000 25%% ign, i64 tgt, gs=1", t64, 1.0, "a"),
                               ("N=37,V=1000 25%% ign, i32 tgt, gs=1", t32, 1.0, "b"),
                               ("N=37,V=1000 25%% ign, i64 tgt, gs=0.5", t64, 0.5, "c")]:
        case = case.replace("%%", "%")
        (l32, d32), (l64, d64) = ce_ref(logits, t, gs)
        g.call(V, case, [tlg, tt, g.out("loss_" + nm, "f32", 1), g.out("dl_" + nm, "f32", N * Vv), N, Vv, -100, gs])
        g.check(V, case, "loss", "loss_" + nm, l32, l64)
        g.check(V, case, "dlogits", "dl_" + nm, d32, d64)
    # in-place dlogits == logits
    case = "in-place dlogits==logits, i32 tgt, gs=1"
    (l32, d32), (l64, d64) = ce_ref(logits, t, 1.0)
    tip = g.inp("lg_ip", logits)
    g.call(V, case, [tip, t32, g.out("loss_ip", "f32", 1), tip, N, Vv, -100, 1.0])
    g.check(V, case, "loss", "loss_ip", l32, l64)
    g.check(V, case, "dlogits (in logits buf)", "lg_ip", d32, d64)
    # bf16 logits -> bf16 dlogits and -> f32 dlogits
    lb = bfr(logits)
    (l32, d32), (l64, d64) = ce_ref(lb, t, 1.0)
    tlb = g.inp("lgb", lb, "bf16")
    case = "bf16 logits -> bf16 dlogits"
    g.call(V, case, [tlb, t64, g.out("loss_bb", "f32", 1), g.out("dl_bb", "bf16", N * Vv), N, Vv, -100, 1.0])
    g.check(V, case, "loss", "loss_bb", l32, l64)
    g.check(V, case, "dlogits(bf16)", "dl_bb", d32, d64)
    case = "bf16 logits -> f32 dlogits"
    g.call(V, case, [tlb, t64, g.out("loss_bf", "f32", 1), g.out("dl_bf", "f32", N * Vv), N, Vv, -100, 1.0])
    g.check(V, case, "loss", "loss_bf", l32, l64)
    g.check(V, case, "dlogits", "dl_bf", d32, d64)
    case = "bf16 logits in-place bf16 dlogits"
    tlb2 = g.inp("lgb_ip", lb, "bf16")
    g.call(V, case, [tlb2, t64, g.out("loss_bip", "f32", 1), tlb2, N, Vv, -100, 1.0])
    g.check(V, case, "loss", "loss_bip", l32, l64)
    g.check(V, case, "dlogits(bf16, in logits buf)", "lgb_ip", d32, d64)
    # all ignored
    ta = torch.full((N,), -100, device=DEV, dtype=torch.long)
    (l32, d32), (l64, d64) = ce_ref(logits, ta, 1.0)
    case = "all targets ignored"
    g.call(V, case, [tlg, g.inp("tall", ta, "i64"), g.out("loss_all", "f32", 1), g.out("dl_all", "f32", N * Vv),
                     N, Vv, -100, 1.0])
    g.check(V, case, "loss (NaN)", "loss_all", torch.tensor([float("nan")]), torch.tensor([float("nan")]))
    g.check(V, case, "dlogits (0)", "dl_all", torch.zeros(N * Vv), torch.zeros(N * Vv))
    assert torch.isnan(l32).all() and (d32 == 0).all()
    # forward only
    (l32, _), (l64, _) = ce_ref(logits, t, 1.0)
    case = "dlogits absent (fwd only)"
    g.call(V, case, [tlg, t64, g.out("loss_fo", "f32", 1), "0", N, Vv, -100, 1.0])
    g.check(V, case, "loss", "loss_fo", l32, l64)
    # persistent-block path (N > 4*SMs)
    N2, V2 = 600, 512
    lg2 = 2 * g.rndn(N2, V2)
    t2 = g.randint(0, V2, (N2,))
    t2[torch.as_tensor(g.np.choice(N2, 100, replace=False), device=DEV)] = -100
    (l32, d32), (l64, d64) = ce_ref(lg2, t2, 1.0)
    case = "N=600,V=512 (grid-stride rows)"
    g.call(V, case, [g.inp("lg2", lg2), g.inp("t2", t2, "i64"), g.out("loss_2", "f32", 1), g.out("dl_2", "f32", N2 * V2),
                     N2, V2, -100, 1.0])
    g.check(V, case, "loss", "loss_2", l32, l64)
    g.check(V, case, "dlogits", "dl_2", d32, d64)
    # tiny V (most threads see no columns), -inf logits (masked vocab), ignore_index=-1 with i32 targets
    for (case, N3, V3, ninf, ign_v) in (("N=7,V=5 tiny vocab", 7, 5, 0, -100),
                                        ("N=37,V=1000 30% -inf logits", 37, 1000, 300, -100),
                                        ("N=37,V=1000 ignore_index=-1 i32", 37, 1000, 0, -1)):
        lg3 = 2 * g.rndn(N3, V3)
        t3 = g.randint(0, V3, (N3,))
        if ninf:
            cols = torch.as_tensor(g.np.choice(V3, ninf, replace=False), device=DEV)
            keep = torch.ones(V3, dtype=torch.bool, device=DEV)
            keep[cols] = False
            lg3[:, cols] = float("-inf")
            ok_cols = torch.nonzero(keep).reshape(-1)
            t3 = ok_cols[g.randint(0, ok_cols.numel(), (N3,))]
        t3[:3] = ign_v
        tg = t3.clone()
        tg[tg == ign_v] = -100
        (l32, d32), (l64, d64) = ce_ref(lg3, tg, 1.0)
        nm = "x%d" % N3 + ("i" if ninf else "") + ("m" if ign_v == -1 else "")
        g.call(V, case, [g.inp("lg" + nm, lg3), g.inp("t" + nm, t3, "i32"), g.out("loss" + nm, "f32", 1),
                         g.out("dl" + nm, "f32", N3 * V3), N3, V3, ign_v, 1.0])
        g.check(V, case, "loss", "loss" + nm, l32, l64)
        g.check(V, case, "dlogits", "dl" + nm, d32, d64)
    # documented: out-of-range target poisons the loss with NaN
    tb = t.clone()
    tb[int(np.setdiff1d(np.arange(N), ign)[0])] = Vv
    case = "doc: target==V -> loss NaN"
    g.call(V, case, [tlg, g.inp("tbad", tb, "i64"), g.out("loss_bad", "f32", 1), "0", N, Vv, -100, 1.0])
    g.check(V, case, "loss (NaN)", "loss_bad", torch.tensor([float("nan")]), None)
    return g


# =============================================================================================
# 6. GELU / bias-act / act bwd
# =============================================================================================
def grp_act(S):
    g = S.group("act", 505)
    M, N = 37, 1000
    x, b, dy, res = 1.5 * g.rndn(M, N), 0.5 * g.rnd(N), g.rnd(M, N), 0.5 * g.rnd(M, N)
    tx, tb, tdy, tres = g.inp("x", x), g.inp("b", b), g.inp("dy", dy), g.inp("res", res)
    db0 = g.rnd(N)
    for approx, an in ((0, "none"), (1, "tanh")):
        case = "M=37,N=1000 approx=%s +bias" % an

        def ref(tt, an=an):
            xx, bb = x.detach().to(tt).clone().requires_grad_(), b.detach().to(tt).clone().requires_grad_()
            y = F.gelu(xx + bb, approximate=an)
            y.backward(dy.to(tt))
            return y.detach(), xx.grad.detach(), bb.grad.detach()
        r32, r64 = two(ref)
        g.call("XFORM_GELU_FWD", case, [tx, tb, g.out("gy%d" % approx, "f32", M * N), M, N, approx])
        g.check("XFORM_GELU_FWD", case, "y", "gy%d" % approx, r32[0], r64[0])
        g.call("XFORM_GELU_BWD", case + " accum0", [tx, tb, tdy, g.out("gdx%d" % approx, "f32", M * N),
                                                   g.out("gdb%d" % approx, "f32", N, init=torch.full((N,), 3.0)),
                                                   M, N, approx, 0])
        g.check("XFORM_GELU_BWD", case + " accum0", "dx", "gdx%d" % approx, r32[1], r64[1])
        g.check("XFORM_GELU_BWD", case + " accum0", "dbias", "gdb%d" % approx, r32[2], r64[2])
        g.call("XFORM_GELU_BWD", case + " accum1 no dx", [tx, tb, tdy, "0", g.out("gdba%d" % approx, "f32", N, init=db0),
                                                         M, N, approx, 1])
        g.check("XFORM_GELU_BWD", case + " accum1 no dx", "dbias(+=)", "gdba%d" % approx, db0 + r32[2],
                db0.double() + r64[2])
    # bias_act + act_bwd
    acts = {0: lambda v: v, 1: lambda v: F.gelu(v), 2: lambda v: F.gelu(v, approximate="tanh"), 3: F.silu, 4: F.relu}
    for act, use_b, use_res in ((3, True, True), (4, True, False), (0, True, True), (1, False, True), (2, True, False)):
        case = "act=%d%s%s" % (act, " +bias" if use_b else " no bias", " +res" if use_res else "")

        def ref(tt, act=act, use_b=use_b, use_res=use_res):
            xx, bb = x.detach().to(tt).clone().requires_grad_(), b.detach().to(tt).clone().requires_grad_()
            v = xx + bb if use_b else xx
            y = acts[act](v)
            y.backward(dy.to(tt))
            yo = y.detach() + (res.to(tt) if use_res else 0)
            return yo, xx.grad.detach(), (bb.grad.detach() if use_b else None)
        r32, r64 = two(ref)
        nm = "ba%d" % act
        g.call("XFORM_BIAS_ACT", case, [tx, tb if use_b else "0", tres if use_res else "0", g.out(nm, "f32", M * N),
                                        M, N, act])
        g.check("XFORM_BIAS_ACT", case, "y", nm, r32[0], r64[0])
        if act in (0, 3, 4):
            g.call("XFORM_ACT_BWD", case, [tx, tb if use_b else "0", tdy, g.out("ab_dx%d" % act, "f32", M * N),
                                           g.out("ab_db%d" % act, "f32", N), M, N, act, 0])
            g.check("XFORM_ACT_BWD", case, "dx", "ab_dx%d" % act, r32[1], r64[1])
            g.check("XFORM_ACT_BWD", case, "dbias", "ab_db%d" % act, r32[2], r64[2])
    # documented in-place: ACT_BWD dx = dy
    for act in (1, 3):
        def ipref(tt, act=act):
            xx, bb = x.detach().to(tt).clone().requires_grad_(), b.detach().to(tt).clone().requires_grad_()
            acts[act](xx + bb).backward(dy.to(tt))
            return xx.grad.detach(), bb.grad.detach()
        r32, r64 = two(ipref)
        case = "in-place dx = dy act=%d" % act
        tdyi = g.inp("ipdy%d" % act, dy)
        g.call("XFORM_ACT_BWD", case, [tx, tb, tdyi, tdyi, g.out("ipdb%d" % act, "f32", N), M, N, act, 0])
        g.check("XFORM_ACT_BWD", case, "dx (in dy buf)", "ipdy%d" % act, r32[0], r64[0])
        g.check("XFORM_ACT_BWD", case, "dbias", "ipdb%d" % act, r32[1], r64[1])
    # bf16 GELU fwd
    xb = bfr(0.8 * g.rnd(M, N))
    case = "bf16 x/y, f32 bias, exact"
    y32, y64 = two(lambda tt: F.gelu(xb.to(tt) + 0.1 * b.to(tt)))
    tb01 = g.inp("b01", 0.1 * b)
    g.call("XFORM_GELU_FWD", case, [g.inp("xb", xb, "bf16"), tb01, g.out("gyb", "bf16", M * N), M, N, 0])
    g.check("XFORM_GELU_FWD", case, "y(bf16)", "gyb", y32, y64)
    # large: grid-stride rows (M > grid.y)
    M2, N2 = 300, 4096
    x2, b2, dy2 = 1.5 * g.rndn(M2, N2), 0.5 * g.rnd(N2), 0.1 * g.rnd(M2, N2)

    def ref2(tt):
        xx, bb = x2.detach().to(tt).clone().requires_grad_(), b2.detach().to(tt).clone().requires_grad_()
        F.gelu(xx + bb, approximate="tanh").backward(dy2.to(tt))
        return xx.grad.detach(), bb.grad.detach()
    r32, r64 = two(ref2)
    case = "M=300,N=4096 tanh (grid-stride rows)"
    g.call("XFORM_GELU_BWD", case, [g.inp("x2", x2), g.inp("b2", b2), g.inp("dy2", dy2), g.out("gdx2", "f32", M2 * N2),
                                    g.out("gdb2", "f32", N2), M2, N2, 1, 0])
    g.check("XFORM_GELU_BWD", case, "dx", "gdx2", r32[0], r64[0])
    g.check("XFORM_GELU_BWD", case, "dbias", "gdb2", r32[1], r64[1])
    return g


# =============================================================================================
# 7. SwiGLU
# =============================================================================================
def grp_swiglu(S):
    g = S.group("swiglu", 606)
    M, Fd = 37, 192
    gt, up, dy = 2 * g.rndn(M, Fd), g.rndn(M, Fd), g.rndn(M, Fd)

    def ref(tt):
        a, u = gt.detach().to(tt).clone().requires_grad_(), up.detach().to(tt).clone().requires_grad_()
        y = F.silu(a) * u
        y.backward(dy.to(tt))
        return y.detach(), a.grad.detach(), u.grad.detach()
    r32, r64 = two(ref)
    tg, tu, tdy = g.inp("g", gt), g.inp("u", up), g.inp("dy", dy)
    case = "separate gate/up M=37,F=192 ld=F"
    g.call("XFORM_SWIGLU_FWD", case, [tg, tu, g.out("y", "f32", M * Fd), M, Fd, Fd])
    g.check("XFORM_SWIGLU_FWD", case, "y", "y", r32[0], r64[0])
    g.call("XFORM_SWIGLU_BWD", case, [tg, tu, tdy, g.out("dg", "f32", M * Fd), g.out("du", "f32", M * Fd), M, Fd, Fd, Fd])
    g.check("XFORM_SWIGLU_BWD", case, "dgate", "dg", r32[1], r64[1])
    g.check("XFORM_SWIGLU_BWD", case, "dup", "du", r32[2], r64[2])
    # fused [M, 2F]
    h = torch.cat([gt, up], 1)
    g.inp("h", h)
    case = "fused h[M,2F]: gate=h, up=h+F, ld_in=ld_out=2F"
    g.call("XFORM_SWIGLU_FWD", case, [g.at("h", 0), g.at("h", Fd), g.out("yf", "f32", M * Fd), M, Fd, 2 * Fd])
    g.check("XFORM_SWIGLU_FWD", case, "y", "yf", r32[0], r64[0])
    g.out("dh", "f32", M * 2 * Fd)
    g.call("XFORM_SWIGLU_BWD", case, [g.at("h", 0), g.at("h", Fd), tdy, g.at("dh", 0), g.at("dh", Fd), M, Fd, 2 * Fd, 2 * Fd])
    g.check("XFORM_SWIGLU_BWD", case, "dh=[dgate|dup]", "dh", torch.cat([r32[1], r32[2]], 1),
            torch.cat([r64[1], r64[2]], 1))
    case = "fused in (ld_in=2F) -> separate out (ld_out=F)"
    g.call("XFORM_SWIGLU_BWD", case, [g.at("h", 0), g.at("h", Fd), tdy, g.out("dg2", "f32", M * Fd),
                                      g.out("du2", "f32", M * Fd), M, Fd, 2 * Fd, Fd])
    g.check("XFORM_SWIGLU_BWD", case, "dgate", "dg2", r32[1], r64[1])
    g.check("XFORM_SWIGLU_BWD", case, "dup", "du2", r32[2], r64[2])
    # documented in-place: SWIGLU_FWD y = gate / y = up (ld_in == F); SWIGLU_BWD dgate = gate, dup = up
    for which in ("gate", "up"):
        tgi, tui = g.inp("ipg_" + which, gt), g.inp("ipu_" + which, up)
        case = "in-place y = %s (ld_in == F)" % which
        g.call("XFORM_SWIGLU_FWD", case, [tgi, tui, tgi if which == "gate" else tui, M, Fd, Fd])
        g.check("XFORM_SWIGLU_FWD", case, "y (in %s buf)" % which, ("ipg_" if which == "gate" else "ipu_") + which,
                r32[0], r64[0])
    tgi, tui = g.inp("ipg_b", gt), g.inp("ipu_b", up)
    case = "in-place dgate = gate, dup = up"
    g.call("XFORM_SWIGLU_BWD", case, [tgi, tui, tdy, tgi, tui, M, Fd, Fd, Fd])
    g.check("XFORM_SWIGLU_BWD", case, "dgate (in gate buf)", "ipg_b", r32[1], r64[1])
    g.check("XFORM_SWIGLU_BWD", case, "dup (in up buf)", "ipu_b", r32[2], r64[2])
    g.out("hf2", "f32", M * 2 * Fd, init=h)
    g.call("XFORM_SWIGLU_FWD", "fused h: y = gate with ld_in = 2F", [g.at("hf2", 0), g.at("hf2", Fd), g.at("hf2", 0),
                                                                    M, Fd, 2 * Fd], "err", "ERR_INVALID_ARG",
           note="overlap with different layout rejected")
    gb, ub, dyb = bfr(g.rnd(M, Fd)), bfr(g.rnd(M, Fd)), bfr(g.rnd(M, Fd))

    def bref(tt):
        a, u = gb.detach().to(tt).clone().requires_grad_(), ub.detach().to(tt).clone().requires_grad_()
        y = F.silu(a) * u
        y.backward(dyb.to(tt))
        return y.detach(), a.grad.detach(), u.grad.detach()
    b32, b64 = two(bref)
    case = "bf16 gate/up/dy -> bf16 y/dgate/dup"
    tgb, tub = g.inp("gb", gb, "bf16"), g.inp("ub", ub, "bf16")
    g.call("XFORM_SWIGLU_FWD", case, [tgb, tub, g.out("yb", "bf16", M * Fd), M, Fd, Fd])
    g.check("XFORM_SWIGLU_FWD", case, "y(bf16)", "yb", b32[0], b64[0])
    g.call("XFORM_SWIGLU_BWD", case, [tgb, tub, g.inp("dyb", dyb, "bf16"), g.out("dgb", "bf16", M * Fd),
                                      g.out("dub", "bf16", M * Fd), M, Fd, Fd, Fd])
    g.check("XFORM_SWIGLU_BWD", case, "dgate(bf16)", "dgb", b32[1], b64[1])
    g.check("XFORM_SWIGLU_BWD", case, "dup(bf16)", "dub", b32[2], b64[2])
    return g


# =============================================================================================
# 8. RoPE fwd / bwd with head-layout permutes
# =============================================================================================
def rope_tables(P, Dh, base=10000.0):
    half = Dh // 2
    inv_freq = 1.0 / (base ** (torch.arange(half, device=DEV) / half))
    freqs = torch.outer(torch.arange(P, device=DEV, dtype=F32), inv_freq)
    return freqs.cos(), freqs.sin()


def rope_apply(t, c, s):
    half = t.shape[-1] // 2
    t1, t2 = t[..., :half], t[..., half:]
    return torch.cat([t1 * c - t2 * s, t1 * s + t2 * c], -1)


def rope_ref(qkv, cos, sin, pos0, B, S_, H, Dh, n_rot, tt):
    x = qkv.to(tt).view(B, S_, 3, H, Dh)
    c, s = cos[pos0:pos0 + S_].to(tt)[None, None], sin[pos0:pos0 + S_].to(tt)[None, None]
    outs = []
    for gi in range(3):
        t = x[:, :, gi].permute(0, 2, 1, 3)
        outs.append(rope_apply(t, c, s) if gi < n_rot else t)
    return outs


def grp_rope(S):
    g = S.group("rope", 707)
    P = 48
    for (B, S_, H, Dh) in ((2, 33, 3, 64), (1, 7, 2, 16)):
        HD = H * Dh
        tag = "%d_%d_%d_%d" % (B, S_, H, Dh)
        cos, sin = rope_tables(P, Dh)
        tc, ts = g.inp("cos" + tag, cos, lead=0, tail=0), g.inp("sin" + tag, sin, lead=0, tail=0)
        qkv = g.rndn(B, S_, 3 * HD)
        g.inp("qkv" + tag, qkv)
        ins = [g.at("qkv" + tag, 0), g.at("qkv" + tag, HD), g.at("qkv" + tag, 2 * HD)]
        tpos3 = g.inp("pos3" + tag, torch.tensor([3], dtype=torch.int32), "i32", 2, 2)
        variants = [("pos_off=0", "0", 0, 0), ("pos_off=5", "0", 5, 5), ("*pos_ptr=3", tpos3, 0, 3)]
        if B == 2:
            variants.append(("*pos_ptr=3,pos_off=5", tpos3, 5, 8))
        for vi, (vn, tp, poff, pos0) in enumerate(variants):
            case = "B=%d,S=%d,H=%d,Dh=%d %s" % (B, S_, H, Dh, vn)
            o32, o64 = two(lambda tt: rope_ref(qkv, cos, sin, pos0, B, S_, H, Dh, 2, tt))
            outs = [g.out("%s%s_%d" % (q, tag, vi), "f32", B * S_ * HD) for q in ("q", "k", "v")]
            g.call("XFORM_ROPE_FWD", case, ins + outs + [tc, ts, B, S_, H, Dh, 2, 0, 3 * HD, 1, 0, tp, poff])
            for qi, q in enumerate(("q", "k", "v")):
                g.check("XFORM_ROPE_FWD", case, q + ("" if qi < 2 else " (no rot)"), "%s%s_%d" % (q, tag, vi),
                        o32[qi], o64[qi])
            # backward from dq,dk,dv (BHSD) into dqkv (BSHD, ld=3*H*Dh)
            dq, dk, dv = g.rndn(B, H, S_, Dh), g.rndn(B, H, S_, Dh), g.rndn(B, H, S_, Dh)

            def bref(tt):
                xx = qkv.detach().to(tt).clone().requires_grad_()
                outs_ = rope_ref(xx, cos, sin, pos0, B, S_, H, Dh, 2, tt)
                torch.autograd.backward(outs_, [dq.to(tt), dk.to(tt), dv.to(tt)])
                return xx.grad.detach()
            b32, b64 = two(bref)
            dn = "dqkv%s_%d" % (tag, vi)
            g.out(dn, "f32", B * S_ * 3 * HD)
            bins = [g.inp("d%s%s_%d" % (q, tag, vi), t) for q, t in (("q", dq), ("k", dk), ("v", dv))]
            g.call("XFORM_ROPE_BWD", case, bins + [g.at(dn, 0), g.at(dn, HD), g.at(dn, 2 * HD), tc, ts,
                                                  B, S_, H, Dh, 2, 1, 0, 0, 3 * HD, tp, poff])
            g.check("XFORM_ROPE_BWD", case, "dqkv", dn, b32, b64)
    # extras on the small shape
    B, S_, H, Dh = 1, 7, 2, 16
    HD, tag = H * Dh, "1_7_2_16"
    cos, sin = rope_tables(P, Dh)
    qkv = g.rndn(B, S_, 3 * HD)
    g.inp("qkvx", qkv)
    ins = [g.at("qkvx", 0), g.at("qkvx", HD), g.at("qkvx", 2 * HD)]
    tc, ts = "@cos" + tag, "@sin" + tag
    # n_rot=0 pure permute, cos/sin absent
    case = "n_rot=0 permute only, cos/sin absent"
    o32, o64 = two(lambda tt: rope_ref(qkv, cos, sin, 0, B, S_, H, Dh, 0, tt))
    outs = [g.out("p%s" % q, "f32", B * S_ * HD) for q in "qkv"]
    g.call("XFORM_ROPE_FWD", case, ins + outs + ["0", "0", B, S_, H, Dh, 0, 0, 3 * HD, 1, 0, "0", 0])
    for qi, q in enumerate("qkv"):
        g.check("XFORM_ROPE_FWD", case, q, "p" + q, o32[qi], o64[qi])
    # n_rot=3 rotates v too
    case = "n_rot=3 pos_off=2"
    o32, o64 = two(lambda tt: rope_ref(qkv, cos, sin, 2, B, S_, H, Dh, 3, tt))
    outs = [g.out("r3%s" % q, "f32", B * S_ * HD) for q in "qkv"]
    g.call("XFORM_ROPE_FWD", case, ins + outs + [tc, ts, B, S_, H, Dh, 3, 0, 3 * HD, 1, 0, "0", 2])
    for qi, q in enumerate("qkv"):
        g.check("XFORM_ROPE_FWD", case, q, "r3" + q, o32[qi], o64[qi])
    # f32 in -> bf16 out
    case = "f32 in -> bf16 out, pos_off=1"
    qs = 0.4 * qkv
    g.inp("qkvs", qs)
    insb = [g.at("qkvs", 0), g.at("qkvs", HD), g.at("qkvs", 2 * HD)]
    o32, o64 = two(lambda tt: rope_ref(qs, cos, sin, 1, B, S_, H, Dh, 2, tt))
    outs = [g.out("b%s" % q, "bf16", B * S_ * HD) for q in "qkv"]
    g.call("XFORM_ROPE_FWD", case, insb + outs + [tc, ts, B, S_, H, Dh, 2, 0, 3 * HD, 1, 0, "0", 1])
    for qi, q in enumerate("qkv"):
        g.check("XFORM_ROPE_FWD", case, q + "(bf16)", "b" + q, o32[qi], o64[qi])
    # layout 0 -> layout 0 (token-major out, out_ld = H*Dh + 4 padded; pad columns untouched)
    case = "BSHD in -> BSHD out (out_ld=H*Dh+4) pos_off=3"
    o32, o64 = two(lambda tt: rope_ref(qkv, cos, sin, 3, B, S_, H, Dh, 2, tt))
    oldd = HD + 4

    def tok_major(t):  # [B,H,S,Dh] -> [B*S, oldd] with sentinel padding
        full = torch.full((B * S_, oldd), SENT["f32"], dtype=t.dtype, device=t.device)
        full[:, :HD] = t.permute(0, 2, 1, 3).reshape(B * S_, HD)
        return full
    outs = [g.out("t%s" % q, "f32", B * S_ * oldd) for q in "qkv"]
    g.call("XFORM_ROPE_FWD", case, ins + outs + [tc, ts, B, S_, H, Dh, 2, 0, 3 * HD, 0, oldd, "0", 3])
    for qi, q in enumerate("qkv"):
        g.check("XFORM_ROPE_FWD", case, q + " (+ld pad untouched)", "t" + q, tok_major(o32[qi]), tok_major(o64[qi]))
    # documented in-place: out_g = in_g with the same layout/stride (BHSD -> BHSD, BSHD -> BSHD)
    o32, o64 = two(lambda tt: rope_ref(qkv, cos, sin, 2, B, S_, H, Dh, 2, tt))
    qb = qkv.view(B, S_, 3, H, Dh)[:, :, 0].permute(0, 2, 1, 3).contiguous()
    kb = qkv.view(B, S_, 3, H, Dh)[:, :, 1].permute(0, 2, 1, 3).contiguous()
    tqi, tki = g.inp("ipq", qb), g.inp("ipk", kb)
    case = "in-place BHSD->BHSD (out = in) pos_off=2"
    g.call("XFORM_ROPE_FWD", case, [tqi, tki, "0", tqi, tki, "0", tc, ts, B, S_, H, Dh, 2, 1, 0, 1, 0, "0", 2])
    g.check("XFORM_ROPE_FWD", case, "q (in place)", "ipq", o32[0], o64[0])
    g.check("XFORM_ROPE_FWD", case, "k (in place)", "ipk", o32[1], o64[1])
    g.inp("ipqkv", qkv)
    iq = [g.at("ipqkv", 0), g.at("ipqkv", HD), g.at("ipqkv", 2 * HD)]
    case = "in-place BSHD->BSHD (out = in, ld=3*H*Dh) pos_off=2"
    g.call("XFORM_ROPE_FWD", case, iq + iq + [tc, ts, B, S_, H, Dh, 2, 0, 3 * HD, 0, 3 * HD, "0", 2])
    tokm = lambda o: torch.stack([t.permute(0, 2, 1, 3).reshape(B, S_, HD) for t in o], 2).reshape(-1)
    g.check("XFORM_ROPE_FWD", case, "qkv (in place)", "ipqkv", tokm(o32), tokm(o64))
    g.call("XFORM_ROPE_FWD", "re-layout BSHD->BHSD with out0 = in0", [ins[0], "0", "0", ins[0], "0", "0", tc, ts,
                                                                     B, S_, H, Dh, 2, 0, 3 * HD, 1, 0, "0", 0],
           "err", "ERR_INVALID_ARG", note="overlap rejected")
    # bwd with only q,k groups: v columns of dqkv must stay untouched
    case = "bwd 2 groups (dv absent): v cols untouched"
    dq, dk = g.rndn(B, H, S_, Dh), g.rndn(B, H, S_, Dh)

    def b2ref(tt):
        xx = qkv.detach().to(tt).clone().requires_grad_()
        o = rope_ref(xx, cos, sin, 0, B, S_, H, Dh, 2, tt)
        torch.autograd.backward(o[:2], [dq.to(tt), dk.to(tt)])
        gr = xx.grad.detach().clone().view(B, S_, 3, HD)
        gr[:, :, 2] = SENT["f32"]
        return gr
    b32, b64 = two(b2ref)
    g.out("dqkv2", "f32", B * S_ * 3 * HD)
    g.call("XFORM_ROPE_BWD", case, [g.inp("dq2", dq), g.inp("dk2", dk), "0", g.at("dqkv2", 0), g.at("dqkv2", HD), "0",
                                    tc, ts, B, S_, H, Dh, 2, 1, 0, 0, 3 * HD, "0", 0])
    g.check("XFORM_ROPE_BWD", case, "dqkv", "dqkv2", b32, b64)
    return g


# =============================================================================================
# 9. KV-cache append + fused decode/prefill attention
# =============================================================================================
def kv_case(g, tag, B, H, Hkv, Dh, max_seq, rope, use_bias, ld_pad, cdt="f32", S_pre=5, pos0=0, full_cache=False,
            decode=True, pos_absent=False):
    cols = (H + 2 * Hkv) * Dh
    ld = cols + ld_pad
    scale = 1.0 / math.sqrt(Dh)
    cos, sin = rope_tables(max_seq, Dh)
    bias = 0.1 * g.rnd(cols) if use_bias else None
    tcos = g.inp("cos" + tag, cos, lead=0, tail=0) if rope else "0"
    tsin = g.inp("sin" + tag, sin, lead=0, tail=0) if rope else "0"
    tbias = g.inp("bias" + tag, bias) if use_bias else "0"
    tpos = "0" if pos_absent else g.inp("pos" + tag, torch.tensor([99], dtype=torch.int32), "i32", 2, 2)
    shape = (B, Hkv, max_seq, Dh)
    if full_cache:  # pre-populated cache (positions < pos0 hold earlier tokens)
        kc0, vc0 = 0.5 * g.rnd(*shape), 0.5 * g.rnd(*shape)
        if cdt == "bf16":
            kc0, vc0 = bfr(kc0), bfr(vc0)
    else:  # NaN-filled cache: any read of an unwritten position poisons the attention output
        kc0 = torch.full(shape, float("nan"), device=DEV)
        vc0 = torch.full(shape, float("nan"), device=DEV)
    tkc, tvc = g.out("kc" + tag, cdt, kc0.numel(), init=kc0), g.out("vc" + tag, cdt, vc0.numel(), init=vc0)
    kref, vref = kc0.clone(), vc0.clone()
    rnd_c = (lambda t: bfr(t)) if cdt == "bf16" else (lambda t: t)
    desc = "B=%d,H=%d,Hkv=%d,Dh=%d,max_seq=%d rope=%d bias=%d ld=%d%s%s" % (
        B, H, Hkv, Dh, max_seq, rope, int(use_bias), ld, " cache/q/out bf16" if cdt == "bf16" else "",
        (" full cache" if full_cache else "") + (" pos_ptr absent" if pos_absent else ""))

    def kv_ref(qkv, S_, p0, tt):
        x = qkv.to(tt)[..., :cols]
        if bias is not None:
            x = x + bias.to(tt)
        x = x.view(B, S_, H + 2 * Hkv, Dh)
        if rope:
            p = p0 + torch.arange(S_, device=DEV)
            c, s = cos[p].to(tt)[None, :, None, :], sin[p].to(tt)[None, :, None, :]
            x = torch.cat([rope_apply(x[:, :, :H + Hkv], c, s), x[:, :, H + Hkv:]], 2)
        return x[:, :, :H], x[:, :, H:H + Hkv].permute(0, 2, 1, 3), x[:, :, H + Hkv:].permute(0, 2, 1, 3)

    def attn_ref(q, kc, vc, p0, tt):
        S_ = q.shape[1]
        Lmax = min(p0 + S_, max_seq)
        rep = H // Hkv
        kk = kc[:, :, :Lmax].to(tt).repeat_interleave(rep, dim=1)
        vv = vc[:, :, :Lmax].to(tt).repeat_interleave(rep, dim=1)
        qq = q.to(tt).permute(0, 2, 1, 3)
        sc = (qq @ kk.transpose(-1, -2)) * scale
        pabs = p0 + torch.arange(S_, device=DEV)
        mask = torch.arange(Lmax, device=DEV)[None, :] > pabs[:, None]
        pr = torch.softmax(sc.masked_fill(mask, float("-inf")), -1)
        return (pr @ vv).permute(0, 2, 1, 3)

    def step(S_, p0, sname):
        nonlocal kref, vref
        qkv = 0.5 * g.rnd(B, S_, ld)
        tq = g.out("q%s%s" % (sname, tag), cdt, B * S_ * H * Dh)
        to = g.out("o%s%s" % (sname, tag), cdt, B * S_ * H * Dh)
        case = "%s %s S=%d *pos=%d" % (desc, sname, S_, p0)
        g.call("XFORM_KV_APPEND", case, [g.inp("qkv%s%s" % (sname, tag), qkv), tbias, tq, tkc, tvc, tcos, tsin, tpos,
                                         B, S_, H, Hkv, Dh, max_seq, ld, rope])
        (q32, k32, v32), (q64, k64, v64) = two(lambda tt: kv_ref(qkv, S_, p0, tt))
        g.check("XFORM_KV_APPEND", case, "q_out", "q%s%s" % (sname, tag), q32, q64)
        k64c, v64c = kref.double().clone(), vref.double().clone()
        for s in range(S_):
            p = p0 + s
            if p < max_seq:
                kref[:, :, p], vref[:, :, p] = rnd_c(k32[:, :, s]), rnd_c(v32[:, :, s])
                k64c[:, :, p], v64c[:, :, p] = k64[:, :, s], v64[:, :, s]
        g.check("XFORM_KV_APPEND", case, "kcache", "kc" + tag, kref.clone(), k64c)
        g.check("XFORM_KV_APPEND", case, "vcache", "vc" + tag, vref.clone(), v64c)
        g.call("XFORM_DECODE_ATTN", case, [tq, tkc, tvc, to, tpos, B, S_, H, Hkv, Dh, max_seq, scale])
        o32 = attn_ref(rnd_c(q32), kref, vref, p0, F32)
        o64 = attn_ref(q64, k64c, v64c, p0, F64)
        g.check("XFORM_DECODE_ATTN", case, "out", "o%s%s" % (sname, tag), o32, o64)

    if not pos_absent:
        g.call("XFORM_POS_SET", desc, [tpos, pos0])
    step(S_pre, pos0, "prefill")
    if decode and not pos_absent:
        g.call("XFORM_POS_ADVANCE", desc, [tpos, S_pre])
        step(1, pos0 + S_pre, "decode")
        g.check("XFORM_POS_SET/ADVANCE", desc, "*pos", "pos" + tag, torch.tensor([pos0 + S_pre]), None)


def grp_kv(S):
    g = S.group("kv", 808)
    kv_case(g, "a", 2, 4, 2, 32, 64, 0, False, 0)
    kv_case(g, "b", 2, 4, 2, 32, 64, 1, True, 8)
    kv_case(g, "c", 2, 4, 2, 32, 64, 1, False, 0)
    kv_case(g, "d", 2, 4, 4, 16, 64, 1, True, 0)
    kv_case(g, "e", 2, 4, 2, 128, 64, 1, True, 0)
    kv_case(g, "f", 2, 8, 1, 64, 64, 1, False, 4)
    kv_case(g, "g", 2, 4, 2, 64, 64, 1, True, 0, cdt="bf16")
    kv_case(g, "h", 2, 4, 2, 32, 64, 0, True, 0, S_pre=4, pos0=62, full_cache=True, decode=False)  # p >= max_seq
    kv_case(g, "i", 1, 8, 2, 64, 2048, 1, True, 0, S_pre=16, pos0=1000, full_cache=True)  # long context
    kv_case(g, "j", 2, 2, 1, 256, 64, 1, True, 0)  # Dh = 256 (max)
    kv_case(g, "k", 2, 4, 2, 96, 64, 1, False, 0)  # Dh = 96 (not pow2)
    kv_case(g, "l", 2, 4, 2, 8, 64, 1, True, 0)  # Dh = 8 (TPK = 8)
    kv_case(g, "m", 2, 4, 2, 32, 64, 1, True, 0, S_pre=6, decode=False, pos_absent=True)
    kv_case(g, "n", 1, 4, 2, 64, 4096, 0, False, 0, S_pre=3, pos0=4000, full_cache=True, cdt="bf16")
    return g


# =============================================================================================
# 10. Embedding fwd / bwd
# =============================================================================================
def grp_embed(S):
    g = S.group("embed", 909)
    Vv, D = 100, 192
    table, ptab = g.rnd(Vv, D), 0.5 * g.rnd(64, D)
    tt_, tp = g.inp("table", table, lead=0, tail=0), g.inp("ptab", ptab, lead=0, tail=0)
    VF, VB = "XFORM_EMBED_FWD", "XFORM_EMBED_BWD"
    ids = g.randint(0, 20, (37,))
    tids = g.inp("ids", ids, "i64")
    case = "V=100,D=192,N=S=37 repeated ids, +pos_table"
    g.call(VF, case, [tt_, tids, tp, g.out("oa", "f32", 37 * D), 37, D, 37, 37, "0"])
    r = F.embedding(ids, table) + ptab[:37]
    g.check(VF, case, "out", "oa", r, F.embedding(ids, table.double()) + ptab[:37].double())
    ids2 = g.randint(0, Vv, (2, 20))
    tids2 = g.inp("ids2", ids2, "i32")
    case = "B=2,S=18,ids_ld=20 i32 ids, no pos_table"
    g.call(VF, case, [tt_, tids2, "0", g.out("ob", "f32", 36 * D), 36, D, 18, 20, "0"])
    r = F.embedding(ids2[:, :18].reshape(-1).long(), table)
    g.check(VF, case, "out", "ob", r, r.double())
    ids3 = g.randint(0, Vv, (2, 20))
    tids3 = g.inp("ids3", ids3, "i64")
    for (pv, S_) in ((5, 3), (7, 1)):
        case = "B=2,S=%d,ids_ld=20 *pos_ptr=%d +pos_table" % (S_, pv)
        tpos = g.inp("pos%d" % pv, torch.tensor([pv], dtype=torch.int32), "i32", 2, 2)
        g.call(VF, case, [tt_, tids3, tp, g.out("oc%d" % pv, "f32", 2 * S_ * D), 2 * S_, D, S_, 20, tpos])
        tok_ = ids3[:, pv:pv + S_].reshape(-1)
        r = F.embedding(tok_, table) + ptab[pv:pv + S_].repeat(2, 1)
        g.check(VF, case, "out", "oc%d" % pv, r, F.embedding(tok_, table.double()) + ptab[pv:pv + S_].double().repeat(2, 1))
    # documented: out-of-range ids -> NaN rows
    idsb = ids.clone()
    idsb[3], idsb[5] = Vv, -1
    case = "doc: id==V / id<0 -> NaN row"
    g.call(VF, case, [tt_, g.inp("idsb", idsb, "i64"), "0", g.out("od", "f32", 37 * D), 37, D, 37, 37, "0"])
    r = F.embedding(idsb.clamp(0, Vv - 1), table)
    r[3], r[5] = float("nan"), float("nan")
    g.check(VF, case, "out", "od", r, None)
    # N = 70000 > 65535 grid.y rows
    Nb, Db = 70000, 16
    tabb = g.rnd(Vv, Db)
    idsb2 = g.randint(0, Vv, (Nb,))
    case = "N=S=70000 (> 65535 grid.y), D=16"
    tidsb2 = g.inp("idsbig", idsb2, "i64")
    g.call(VF, case, [g.inp("tabbig", tabb, lead=0, tail=0), tidsb2, "0", g.out("obig", "f32", Nb * Db), Nb, Db, Nb, Nb, "0"])
    r = F.embedding(idsb2, tabb)
    g.check(VF, case, "out", "obig", r, r.double())
    doutb = 0.1 * g.rndn(Nb, Db)
    rb32, rb64 = two(lambda tt: torch.zeros(Vv, Db, dtype=tt, device=DEV).index_add_(0, idsb2, doutb.to(tt)))
    g.call(VB, case + " explicit V=100", [g.inp("doutbig", doutb), tidsb2, g.out("dtbig", "f32", Vv * Db), Nb, Db, Nb, Nb, 0, Vv])
    g.check(VB, case + " explicit V=100", "dtable", "dtbig", rb32, rb64, note="~700 atomics/row")
    # flat-buffer hazard: [table V*D | neighbour D] in one slot
    nb_ = torch.full((Db,), 5.0, device=DEV)
    ids_oob = torch.tensor([3, 100, 7, 3], device=DEV)  # 100 == V (out of range for the logical table)
    dd = torch.ones(4, Db, device=DEV)
    ref_ok = torch.zeros(Vv, Db, device=DEV).index_add_(0, ids_oob.clamp(max=Vv - 1), dd)
    ref_ok[Vv - 1] -= dd[1]  # id 100 must be dropped, not clamped
    tdd, tio = g.inp("dd", dd), g.inp("ids_oob", ids_oob, "i64")
    g.out("flatv", "f32", Vv * Db + Db, init=torch.cat([torch.full((Vv * Db,), 3.0, device=DEV), nb_]))
    case = "flat [dtable|neighbour] slot, explicit V=100, ids incl. 100"
    g.call(VB, case, [tdd, tio, g.at("flatv", 0), 4, Db, 4, 4, 0, Vv])
    g.check(VB, case, "dtable + neighbour untouched", "flatv", torch.cat([ref_ok.reshape(-1), nb_]), None)
    g.out("flatl", "f32", Vv * Db + Db, init=torch.cat([torch.full((Vv * Db,), 3.0, device=DEV), nb_]), tail=0)
    case = "legacy: no V arg -> V inferred from slot (=101) [hazard]"
    ref_leg = torch.zeros(Vv + 1, Db, device=DEV).index_add_(0, ids_oob, dd)
    g.call(VB, case, [tdd, tio, g.at("flatl", 0), 4, Db, 4, 4, 0])
    g.check(VB, case, "neighbour zeroed + id 100 scattered (documented)", "flatl", ref_leg.reshape(-1), None,
            note="documents the hazard: remainder of slot zeroed / written")
    tabn = g.rnd(Vv, Db)
    g.inp("flatt", torch.cat([tabn.reshape(-1), torch.full((Db,), 7.0, device=DEV)]), lead=0, tail=0)
    case = "flat [table|neighbour] slot, explicit V=100 P=0, ids incl. 100"
    g.call(VF, case, ["@flatt", tio, "0", g.out("ofv", "f32", 4 * Db), 4, Db, 4, 4, "0", Vv, 0])
    rf = F.embedding(ids_oob.clamp(max=Vv - 1), tabn)
    rf[1] = float("nan")
    g.check(VF, case, "out (id 100 -> NaN)", "ofv", rf, None)
    # table and out in one slot: legal only with explicit V (inferred V makes the table cover out)
    g.out("tabout", "f32", Vv * Db + 4 * Db, init=torch.cat([tabn.reshape(-1), torch.zeros(4 * Db, device=DEV)]))
    case = "table|out in one slot"
    g.call(VF, case + " (no V: inferred table overlaps out)", [g.at("tabout", 0), tio, "0", g.at("tabout", Vv * Db), 4, Db, 4, 4, "0"],
           "err", "ERR_INVALID_ARG", note="overlap rejected")
    g.call(VF, case + " explicit V=100", [g.at("tabout", 0), tio, "0", g.at("tabout", Vv * Db), 4, Db, 4, 4, "0", Vv, 0])
    g.check(VF, case + " explicit V=100", "table + out", "tabout", torch.cat([tabn.reshape(-1), rf.reshape(-1)]), None)
    # backward
    dout = g.rndn(37, D)
    dt0 = g.rnd(Vv, D)

    def bref(tt, ids=ids, dout=dout):
        tab = table.detach().to(tt).clone().requires_grad_()
        F.embedding(ids, tab).backward(dout.to(tt))
        return tab.grad.detach()
    b32, b64 = two(bref)
    tdo = g.inp("dout", dout)
    case = "N=37 repeated ids, accum0"
    g.call(VB, case, [tdo, tids, g.out("dta", "f32", Vv * D, init=torch.full((Vv * D,), 3.0)), 37, D, 37, 37, 0])
    g.check(VB, case, "dtable", "dta", b32, b64)
    case = "N=37 repeated ids, accum1"
    g.call(VB, case, [tdo, tids, g.out("dtb", "f32", Vv * D, init=dt0), 37, D, 37, 37, 1])
    g.check(VB, case, "dtable(+=)", "dtb", dt0 + b32, dt0.double() + b64)
    dout2 = g.rndn(36, D)
    b32, b64 = two(lambda tt: bref(tt, ids2[:, :18].reshape(-1).long(), dout2))
    case = "B=2,S=18,ids_ld=20 i32 ids"
    g.call(VB, case, [g.inp("dout2", dout2), tids2, g.out("dtc", "f32", Vv * D), 36, D, 18, 20, 0])
    g.check(VB, case, "dtable", "dtc", b32, b64)
    return g


# =============================================================================================
# 11. Optimizer: OPT_BEGIN + GRAD_SUMSQ + ADAMW (clip_grad_norm_)
# =============================================================================================
def grp_opt(S):
    g = S.group("opt", 1010)
    lr, b1, b2, eps, wd = 1e-3, 0.9, 0.999, 1e-8, 0.01
    n1, n2 = 1000, 37
    p1, p2 = 0.5 * g.rnd(n1), 0.5 * g.rnd(n2)
    g1, g2 = 2 * g.rndn(3, n1), 2 * g.rndn(3, n2)

    def ref(tt, clip):
        P1, P2 = p1.detach().to(tt).clone().requires_grad_(), p2.detach().to(tt).clone().requires_grad_()
        opt = torch.optim.AdamW([P1, P2], lr=lr, betas=(b1, b2), eps=eps, weight_decay=wd)
        hist = []
        norms = []
        for k in range(3):
            P1.grad, P2.grad = g1[k].to(tt).clone(), g2[k].to(tt).clone()
            if clip:
                norms.append(float(torch.nn.utils.clip_grad_norm_([P1, P2], 1.0)))
            opt.step()
            s1, s2 = opt.state[P1], opt.state[P2]
            hist.append([t.detach().clone() for t in (P1, s1["exp_avg"], s1["exp_avg_sq"], P2, s2["exp_avg"],
                                                       s2["exp_avg_sq"])])
        return hist, norms
    (h32, norms), (h64, _) = ref(F32, True), ref(F64, True)
    assert min(norms) > 5.0, norms  # clipping is active
    tst = g.out("st", "f32", 8, init=torch.zeros(8))
    tp1, tm1, tv1 = g.out("p1", "f32", n1, init=p1), g.out("m1", "f32", n1, init=torch.zeros(n1)), g.out("v1", "f32", n1, init=torch.zeros(n1))
    tsh = g.out("sh1", "bf16", n1)
    tp2, tm2, tv2 = g.out("p2", "f32", n2, init=p2), g.out("m2", "f32", n2, init=torch.zeros(n2)), g.out("v2", "f32", n2, init=torch.zeros(n2))
    g.inp("g1", g1)
    g.inp("g2", g2)
    desc = "2 params (n=1000,37) clip max_norm=1 (||g||~%.0f)" % norms[0]
    for k in range(3):
        case = desc + " step %d" % (k + 1)
        g.call("XFORM_OPT_BEGIN", case, [tst, lr, b1, b2])
        g.call("XFORM_GRAD_SUMSQ", case, [g.at("g1", k * n1), n1, tst])
        g.call("XFORM_GRAD_SUMSQ", case, [g.at("g2", k * n2), n2, tst])
        g.call("XFORM_ADAMW", case, [tp1, g.at("g1", k * n1), tm1, tv1, tsh, n1, tst, lr, b1, b2, eps, wd, 1.0])
        g.call("XFORM_ADAMW", case, [tp2, g.at("g2", k * n2), tm2, tv2, "0", n2, tst, lr, b1, b2, eps, wd, 1.0])
        g.check("XFORM_ADAMW", case, "param1", "p1", h32[k][0], h64[k][0])
        if k == 2:
            g.check("XFORM_ADAMW", case, "exp_avg1", "m1", h32[k][1], h64[k][1])
            g.check("XFORM_ADAMW", case, "exp_avg_sq1", "v1", h32[k][2], h64[k][2])
            g.check("XFORM_ADAMW", case, "bf16 shadow1", "sh1", h32[k][0], h64[k][0])
            g.check("XFORM_ADAMW", case, "param2", "p2", h32[k][3], h64[k][3])
            g.check("XFORM_ADAMW", case, "exp_avg2", "m2", h32[k][4], h64[k][4])
            g.check("XFORM_ADAMW", case, "exp_avg_sq2", "v2", h32[k][5], h64[k][5])
            sumsq = float(g1[2].double().pow(2).sum() + g2[2].double().pow(2).sum())
            g.check("XFORM_OPT_BEGIN", case, "state[0]=t", "st", torch.tensor([3.0]), None, exact=True, sub=(0, 1))
            g.check("XFORM_GRAD_SUMSQ", case, "state[1]=sumsq (rtol 1e-5)", "st", torch.tensor([sumsq]), None,
                    sub=(1, 2), rtol=1e-5)
    # max_norm = 0 (no clipping)
    p3, g3 = 0.5 * g.rnd(n1), 0.5 * g.rndn(3, n1)

    def ref3(tt):
        P = p3.detach().to(tt).clone().requires_grad_()
        opt = torch.optim.AdamW([P], lr=lr, betas=(b1, b2), eps=eps, weight_decay=wd)
        for k in range(3):
            P.grad = g3[k].to(tt).clone()
            opt.step()
        s = opt.state[P]
        return P.detach(), s["exp_avg"].detach(), s["exp_avg_sq"].detach()
    r32, r64 = two(ref3)
    tst3 = g.out("st3", "f32", 8, init=torch.zeros(8))
    tp3, tm3, tv3 = g.out("p3", "f32", n1, init=p3), g.out("m3", "f32", n1, init=torch.zeros(n1)), g.out("v3", "f32", n1, init=torch.zeros(n1))
    g.inp("g3", g3)
    case = "n=1000 max_norm=0 (no clip) 3 steps"
    for k in range(3):
        g.call("XFORM_OPT_BEGIN", case, [tst3, lr, b1, b2])
        g.call("XFORM_ADAMW", case, [tp3, g.at("g3", k * n1), tm3, tv3, "0", n1, tst3, lr, b1, b2, eps, wd, 0.0])
    g.check("XFORM_ADAMW", case, "param", "p3", r32[0], r64[0])
    g.check("XFORM_ADAMW", case, "exp_avg", "m3", r32[1], r64[1])
    g.check("XFORM_ADAMW", case, "exp_avg_sq", "v3", r32[2], r64[2])
    for (n5, plead, nm) in ((1003, 16, "tail"), (1001, 17, "misal")):
        p5, g5 = 0.5 * g.rnd(n5), 0.5 * g.rndn(2, n5)

        def ref5(tt, p5=p5, g5=g5):
            P = p5.detach().to(tt).clone().requires_grad_()
            opt = torch.optim.AdamW([P], lr=lr, betas=(b1, b2), eps=eps, weight_decay=wd)
            for k in range(2):
                P.grad = g5[k].to(tt).clone()
                opt.step()
            st_ = opt.state[P]
            return P.detach(), st_["exp_avg"].detach(), st_["exp_avg_sq"].detach()
        r32, r64 = two(ref5)
        ts5 = g.out("st" + nm, "f32", 8, init=torch.zeros(8))
        tp5 = g.out("p" + nm, "f32", n5, init=p5, lead=plead)
        tm5 = g.out("m" + nm, "f32", n5, init=torch.zeros(n5))
        tv5 = g.out("v" + nm, "f32", n5, init=torch.zeros(n5))
        tsh5 = g.out("sh" + nm, "bf16", n5)
        g.inp("g" + nm, g5)
        case = "n=%d param elem offset %d (%s), shadow, no clip, 2 steps" % (
            n5, plead, "float4 body + scalar tail" if nm == "tail" else "misaligned -> scalar path")
        for k in range(2):
            g.call("XFORM_OPT_BEGIN", case, [ts5, lr, b1, b2])
            g.call("XFORM_ADAMW", case, [tp5, g.at("g" + nm, k * n5), tm5, tv5, tsh5, n5, ts5, lr, b1, b2, eps, wd, 0.0])
        g.check("XFORM_ADAMW", case, "param", "p" + nm, r32[0], r64[0])
        g.check("XFORM_ADAMW", case, "exp_avg", "m" + nm, r32[1], r64[1])
        g.check("XFORM_ADAMW", case, "exp_avg_sq", "v" + nm, r32[2], r64[2])
        g.check("XFORM_ADAMW", case, "bf16 shadow", "sh" + nm, r32[0], r64[0])
    nb = 300000
    p4, g4 = 0.5 * g.rnd(nb), 0.05 * g.rndn(2, nb)

    def ref4(tt):
        P = p4.detach().to(tt).clone().requires_grad_()
        opt = torch.optim.AdamW([P], lr=lr, betas=(b1, b2), eps=eps, weight_decay=wd)
        nrm = []
        for k in range(2):
            P.grad = g4[k].to(tt).clone()
            nrm.append(float(torch.nn.utils.clip_grad_norm_([P], 1.0)))
            opt.step()
        s = opt.state[P]
        return (P.detach(), s["exp_avg"].detach(), s["exp_avg_sq"].detach()), nrm
    (r32, nrm), (r64, _) = ref4(F32), ref4(F64)
    assert min(nrm) > 5, nrm
    tst4 = g.out("st4", "f32", 8, init=torch.zeros(8))
    tp4, tm4, tv4 = g.out("p4", "f32", nb, init=p4), g.out("m4", "f32", nb, init=torch.zeros(nb)), g.out("v4", "f32", nb, init=torch.zeros(nb))
    tsh4 = g.out("sh4", "bf16", nb)
    g.inp("g4", g4)
    case = "n=300000 (grid-stride) clip max_norm=1 (||g||~%.0f) 2 steps" % nrm[0]
    for k in range(2):
        g.call("XFORM_OPT_BEGIN", case, [tst4, lr, b1, b2])
        g.call("XFORM_GRAD_SUMSQ", case, [g.at("g4", k * nb), nb, tst4])
        g.call("XFORM_ADAMW", case, [tp4, g.at("g4", k * nb), tm4, tv4, tsh4, nb, tst4, lr, b1, b2, eps, wd, 1.0])
    g.check("XFORM_ADAMW", case, "param", "p4", r32[0], r64[0])
    g.check("XFORM_ADAMW", case, "exp_avg", "m4", r32[1], r64[1])
    g.check("XFORM_ADAMW", case, "exp_avg_sq", "v4", r32[2], r64[2])
    g.check("XFORM_ADAMW", case, "bf16 shadow", "sh4", r32[0], r64[0])
    return g


# =============================================================================================
# 12. GEMM
# =============================================================================================
def grp_gemm(S):
    g = S.group("gemm", 1111)
    V = "XFORM_GEMM"
    M, N, K = 37, 1000, 192

    def mm(a, b, ta, tb, tt):
        a, b = a.to(tt), b.to(tt)
        return (a.transpose(-1, -2) if ta else a) @ (b.transpose(-1, -2) if tb else b)
    for ta in (0, 1):
        for tb in (0, 1):
            A = 0.25 * g.rnd(*((K, M) if ta else (M, K)))
            B = 0.25 * g.rnd(*((N, K) if tb else (K, N)))
            case = "f32 M=37,N=1000,K=192 ta=%d tb=%d" % (ta, tb)
            nm = "c%d%d" % (ta, tb)
            g.call(V, case, [g.inp("a" + nm, A), g.inp("b" + nm, B), g.out(nm, "f32", M * N), 1, M, N, K, ta, tb,
                             -1, -1, -1, -1, -1, -1, 1.0, 0.0])
            r32, r64 = two(lambda tt: mm(A, B, ta, tb, tt))
            g.check(V, case, "C", nm, r32, r64)
    # batched strided with padded strides; C padding must stay untouched
    Bt, M2, N2, K2 = 6, 37, 64, 48
    sA, sB, sC = M2 * K2 + 13, K2 * N2 + 7, M2 * N2 + 5
    A = 0.25 * g.rnd(Bt, sA)
    Bm = 0.25 * g.rnd(Bt, sB)
    Av, Bv = A[:, :M2 * K2].reshape(Bt, M2, K2), Bm[:, :K2 * N2].reshape(Bt, K2, N2)
    r32, r64 = two(lambda tt: mm(Av, Bv, 0, 0, tt))

    def padC(r):
        full = torch.full((Bt, sC), SENT["f32"], dtype=r.dtype, device=r.device)
        full[:, :M2 * N2] = r.reshape(Bt, -1)
        return full
    case = "f32 batch=6 M=37,N=64,K=48 strides sA=%d sB=%d sC=%d" % (sA, sB, sC)
    g.call(V, case, [g.inp("ab", A), g.inp("bb", Bm), g.out("cb", "f32", Bt * sC), Bt, M2, N2, K2, 0, 0, -1, -1, -1,
                     sA, sB, sC, 1.0, 0.0])
    g.check(V, case, "C (+stride pad untouched)", "cb", padC(r32), padC(r64))
    A2, B2 = 0.25 * g.rnd(Bt, K2, M2), 0.25 * g.rnd(Bt, N2, K2)
    r32, r64 = two(lambda tt: mm(A2, B2, 1, 1, tt))
    case = "f32 batch=6 ta=1 tb=1 packed strides"
    g.call(V, case, [g.inp("ab2", A2), g.inp("bb2", B2), g.out("cb2", "f32", Bt * M2 * N2), Bt, M2, N2, K2, 1, 1,
                     -1, -1, -1, -1, -1, -1, 1.0, 0.0])
    g.check(V, case, "C", "cb2", r32, r64)
    # broadcast A (sA = 0)
    A3, B3 = 0.25 * g.rnd(M2, K2), 0.25 * g.rnd(3, K2, N2)
    r32, r64 = two(lambda tt: mm(A3, B3, 0, 0, tt))
    case = "f32 batch=3 sA=0 (broadcast A)"
    g.call(V, case, [g.inp("ab3", A3), g.inp("bb3", B3), g.out("cb3", "f32", 3 * M2 * N2), 3, M2, N2, K2, 0, 0,
                     -1, -1, -1, 0, -1, -1, 1.0, 0.0])
    g.check(V, case, "C", "cb3", r32, r64)
    # alpha / beta accumulate
    A, B, C0 = 0.25 * g.rnd(M, K), 0.25 * g.rnd(N, K), 0.5 * g.rnd(M, N)
    r32, r64 = two(lambda tt: 0.5 * mm(A, B, 0, 1, tt) + C0.to(tt))
    case = "f32 alpha=0.5 beta=1 (C += ) tb=1"
    g.call(V, case, [g.inp("aab", A), g.inp("bab", B), g.out("cab", "f32", M * N, init=C0), 1, M, N, K, 0, 1,
                     -1, -1, -1, -1, -1, -1, 0.5, 1.0])
    g.check(V, case, "C", "cab", r32, r64)
    # odd element offsets + padded leading dims (lda=K+2, ldb=N+3, ldc=N+5)
    Af = 0.25 * g.rnd(M, K + 2)
    Af[:, K:] = float("nan")
    Bf = 0.25 * g.rnd(K, N + 3)
    Bf[:, N:] = float("nan")
    r32, r64 = two(lambda tt: mm(Af[:, :K], Bf[:, :N], 0, 0, tt))

    def padL(r):
        full = torch.full((M, N + 5), SENT["f32"], dtype=r.dtype, device=r.device)
        full[:, :N] = r
        return full
    case = "f32 offsets A+3,B+5,C+7 lda=K+2 ldb=N+3 ldc=N+5"
    g.call(V, case, [g.inp("aof", Af, lead=3), g.inp("bof", Bf, lead=5), g.out("cof", "f32", M * (N + 5), lead=7),
                     1, M, N, K, 0, 0, K + 2, N + 3, N + 5, -1, -1, -1, 1.0, 0.0])
    g.check(V, case, "C (+ld pad untouched)", "cof", padL(r32), padL(r64))
    # bf16 x bf16 -> f32 / bf16
    Ab, Bb = bfr(0.25 * g.rnd(M, K)), bfr(0.25 * g.rnd(K, N))
    r32, r64 = two(lambda tt: mm(Ab, Bb, 0, 0, tt))
    tab, tbb = g.inp("abf", Ab, "bf16"), g.inp("bbf", Bb, "bf16")
    case = "bf16 x bf16 -> f32 M=37,N=1000,K=192"
    g.call(V, case, [tab, tbb, g.out("cbf32", "f32", M * N), 1, M, N, K, 0, 0, -1, -1, -1, -1, -1, -1, 1.0, 0.0])
    g.check(V, case, "C", "cbf32", r32, r64)
    case = "bf16 x bf16 -> bf16 M=37,N=1000,K=192"
    g.call(V, case, [tab, tbb, g.out("cbf16", "bf16", M * N), 1, M, N, K, 0, 0, -1, -1, -1, -1, -1, -1, 1.0, 0.0])
    g.check(V, case, "C(bf16)", "cbf16", r32, r64)
    A4, B4 = bfr(0.25 * g.rnd(Bt, K2, M2)), bfr(0.25 * g.rnd(Bt, K2, N2))
    r32, r64 = two(lambda tt: mm(A4, B4, 1, 0, tt))
    case = "bf16 batch=6 ta=1 -> f32"
    g.call(V, case, [g.inp("ab4", A4, "bf16"), g.inp("bb4", B4, "bf16"), g.out("cb4", "f32", Bt * M2 * N2), Bt, M2, N2,
                     K2, 1, 0, -1, -1, -1, -1, -1, -1, 1.0, 0.0])
    g.check(V, case, "C", "cb4", r32, r64)
    Af = bfr(0.25 * g.rnd(M, K + 6))
    Bf = bfr(0.25 * g.rnd(N, K))
    C0 = 0.25 * g.rnd(M, N)
    r32, r64 = two(lambda tt: 2.0 * mm(Af[:, :K], Bf, 0, 1, tt) - 0.5 * C0.to(tt))
    case = "bf16 lda=K+6 offset A+1, tb=1, alpha=2 beta=-0.5 -> f32"
    g.call(V, case, [g.inp("ab5", Af, "bf16", lead=1), g.inp("bb5", Bf, "bf16"), g.out("cb5", "f32", M * N, init=C0),
                     1, M, N, K, 0, 1, K + 6, -1, -1, -1, -1, -1, 2.0, -0.5])
    g.check(V, case, "C", "cb5", r32, r64)
    return g


# =============================================================================================
# 13. ARGMAX / CAST / ZERO
# =============================================================================================
def grp_misc(S):
    g = S.group("misc", 1212)
    N, Vv = 6, 1000
    lg = g.rndn(N, Vv)
    lg[0, 17] = lg[0, 503] = 10.0
    lg[1, 999] = 10.0
    lg[2] = 0.0
    lg[3] = float("-inf")
    lg[4, 0] = lg[4, 1] = 10.0
    lg[5, 700] = lg[5, 40] = lg[5, 296] = lg[5, 801] = 10.0

    def first_argmax(t):
        return torch.from_numpy(np.argmax(t.double().cpu().numpy(), axis=1)).long()
    am = first_argmax(lg)
    assert am.tolist() == [17, 999, 0, 0, 0, 40], am
    tlg = g.inp("lg", lg)
    tpos = g.inp("pos", torch.tensor([3], dtype=torch.int32), "i32", 2, 2)
    ids0 = torch.full((N, 10), -7, dtype=torch.long)
    exp_ids = ids0.clone()
    exp_ids[:, 4] = am
    case = "N=6,V=1000 ties, i64 ids[6,10] *pos=3 wr_off=1"
    g.call("XFORM_ARGMAX", case, [tlg, g.out("ida", "i64", N * 10, init=ids0), N, Vv, 10, tpos, 1])
    g.check("XFORM_ARGMAX", case, "ids", "ida", exp_ids, None)
    case = "N=6,V=1000 ties, i32 ids ld=1"
    g.call("XFORM_ARGMAX", case, [tlg, g.out("idb", "i32", N), N, Vv, 1, "0", 0])
    g.check("XFORM_ARGMAX", case, "ids", "idb", am, None)
    lb = bfr(g.rndn(N, Vv))
    lb[0, 5] = lb[0, 6] = 4.0
    lb[3, 999] = lb[3, 998] = 4.0
    amb = first_argmax(lb)
    case = "bf16 logits ties"
    g.call("XFORM_ARGMAX", case, [g.inp("lgb", lb, "bf16"), g.out("idc", "i64", N), N, Vv, 1, "0", 0])
    g.check("XFORM_ARGMAX", case, "ids", "idc", amb, None)
    lw = g.rndn(2, 50000)
    lw[0, 49999] = lw[0, 12345] = 9.0
    lw[1, 31] = lw[1, 32] = 9.0
    amw = first_argmax(lw)
    case = "N=2,V=50000 ties far apart"
    g.call("XFORM_ARGMAX", case, [g.inp("lgw", lw), g.out("idw", "i64", 2), 2, 50000, 1, "0", 0])
    g.check("XFORM_ARGMAX", case, "ids", "idw", amw, None)
    ln_ = g.rndn(4, 1000)
    ln_[0, 50] = ln_[0, 700] = float("nan")
    ln_[0, 10] = 10.0
    ln_[1, 999] = float("nan")
    ln_[2, 0] = float("nan")
    ln_[3, 300] = float("inf")
    amn = torch.argmax(ln_.cpu(), 1)
    assert amn.tolist() == [50, 999, 0, 300], amn
    case = "NaN-first (torch.argmax semantics), +inf row"
    g.call("XFORM_ARGMAX", case, [g.inp("lgn", ln_), g.out("idn", "i64", 4), 4, 1000, 1, "0", 0])
    g.check("XFORM_ARGMAX", case, "ids", "idn", amn, None)
    case = "doc: *pos+wr_off >= ids_ld -> no write"
    g.call("XFORM_ARGMAX", case, [tlg, g.out("idd", "i64", N * 10, init=ids0), N, Vv, 10, tpos, 7])
    g.check("XFORM_ARGMAX", case, "ids (unchanged)", "idd", ids0, None)
    # CAST
    special = torch.tensor([0.0, -0.0, 1.0, 1 + 2 ** -8, 1 + 3 * 2 ** -8, 1 - 2 ** -9, float("inf"), float("-inf"),
                            float("nan"), 1e-40, -1e-40, 3.39e38, 3.4e38, 65504.0, 1e-30, -2.5, 255.5, 257.0],
                           dtype=F32, device=DEV)
    src = torch.cat([special, 100 * g.rndn(1000)])
    n = src.numel()
    ts = g.inp("cs", src)
    case = "f32->bf16 (RNE, specials) n=%d" % n
    g.call("XFORM_CAST", case, [ts, g.out("cb", "bf16", n), n])
    g.check("XFORM_CAST", case, "dst (exact)", "cb", src.to(BF16).float(), None, exact=True)
    sb = src.to(BF16)
    tsb = g.inp("csb", sb.float(), "bf16")
    case = "bf16->f32 n=%d" % n
    g.call("XFORM_CAST", case, [tsb, g.out("cf", "f32", n), n])
    g.check("XFORM_CAST", case, "dst (exact)", "cf", sb.float(), None, exact=True)
    case = "f32->f32 copy"
    g.call("XFORM_CAST", case, [ts, g.out("cff", "f32", n), n])
    g.check("XFORM_CAST", case, "dst (exact)", "cff", src, None, exact=True)
    case = "bf16->bf16 copy"
    g.call("XFORM_CAST", case, [tsb, g.out("cbb", "bf16", n), n])
    g.check("XFORM_CAST", case, "dst (exact)", "cbb", sb.float(), None, exact=True)
    big = 100 * g.rndn(300000)
    case = "f32->bf16 n=300000 (grid-stride)"
    g.call("XFORM_CAST", case, [g.inp("cbig", big), g.out("cbigo", "bf16", 300000), 300000])
    g.check("XFORM_CAST", case, "dst (exact)", "cbigo", big.to(BF16).float(), None, exact=True)
    case = "n=0 no-op"
    g.call("XFORM_CAST", case, [ts, g.out("c0", "f32", 4), 0])
    g.check("XFORM_CAST", case, "dst (untouched)", "c0", torch.full((4,), SENT["f32"]), None, exact=True)
    # ZERO
    for dt in ("f32", "bf16", "i64", "i32"):
        z0 = (g.rnd(100) if dt in ("f32", "bf16") else g.randint(1, 50, (100,)))
        if dt == "bf16":
            z0 = bfr(z0)
        exp = z0.clone().double()
        exp[10:50] = 0
        case = "%s zero 40 elems at +10" % dt
        g.out("z" + dt, dt, 100, init=z0)
        g.call("XFORM_ZERO", case, [g.at("z" + dt, 10), 40])
        g.check("XFORM_ZERO", case, "dst", "z" + dt, exp, None, exact=True)
    return g


# =============================================================================================
# Wrapper validation probes
# =============================================================================================
def grp_valid(S):
    g = S.group("valid", 1313)
    E_INV, E_PAR, E_DT = "ERR_INVALID_ARG", "ERR_PARSE", "ERR_DTYPE"
    x = g.inp("x", g.rnd(32), lead=0, tail=0)
    w = g.inp("w", 1 + g.rnd(8), lead=0, tail=0)
    wb = g.inp("wb", 1 + g.rnd(8), "bf16", lead=0, tail=0)
    y = g.out("y", "f32", 32, lead=0, tail=0)
    ys = g.out("ys", "f32", 31, lead=0, tail=0)
    inv = g.out("inv", "f32", 4, lead=0, tail=0)
    V = "XFORM_RMSNORM_FWD"
    g.call(V, "exact-size buffers (avail == need)", [x, w, y, inv, 4, 8, 1e-5], note="legal")
    # harness negative controls (must be reported as detected)
    xr = g.rnd(32)
    wr = 1 + g.rnd(8)
    yref = (xr.view(4, 8) * torch.rsqrt(xr.view(4, 8).pow(2).mean(-1, keepdim=True) + 1e-5) * wr)
    tyn = g.out("yneg", "f32", 16)  # region = 2 rows, call writes 3 rows -> last row lands in the tail guard
    txr, twr = g.inp("xneg", xr), g.inp("wneg", wr)
    g.call(V, "harness control: 3 rows into a 2-row region", [txr, twr, tyn, "0", 3, 8, 1e-5])
    g.check("HARNESS", "control: OOB write into tail guard", "guard", "yneg", yref[:2], None, expect_fail=True)
    tyo = g.out("yok", "f32", 32)
    g.call(V, "harness control: perturbed reference", [txr, twr, tyo, "0", 4, 8, 1e-5])
    g.check("HARNESS", "control: ref perturbed by 2e-5 (> tol)", "y", "yok", yref + 2e-5, None, expect_fail=True)
    g.check("HARNESS", "control: same output, exact ref", "y", "yok", yref, yref.double())
    g.call(V, "y one element short", [x, w, ys, inv, 4, 8, 1e-5], "err", E_INV)
    g.call(V, "D=8193 > 8192", [x, w, y, inv, 1, 8193, 1e-5], "err", E_INV)
    g.call(V, "eps < 0", [x, w, y, inv, 4, 8, -1e-5], "err", E_PAR)
    g.raw(V, "eps = nan", [x, w, y, inv, "4", "8", "nan"], "err", E_PAR)
    g.call(V, "w bf16 (doc: float tensors may be f32 or bf16 independently)", [x, wb, y, inv, 4, 8, 1e-5],
           note="legal per header doc")
    g.call(V, "x offset beyond numel (@x+33)", ["@x+33", w, y, inv, 1, 1, 1e-5], "err", E_INV)
    g.call(V, "x offset == numel, needs 1", ["@x+32", w, y, inv, 1, 1, 1e-5], "err", E_INV)
    g.raw(V, "negative offset (@x+-1)", ["@x+-1", w, y, inv, "1", "8", "1e-5"], "err", E_PAR)
    g.raw(V, "unknown handle", ["987654321", w, y, inv, "4", "8", "1e-5"], "err", E_INV)
    g.raw(V, "wrong arity (6 args)", [x, w, y, inv, "4", "8"], "err", E_PAR)
    g.raw("XFORM_NOPE", "unknown XFORM verb", [x], "err", None)
    dyb = g.inp("dyb", g.rnd(32), lead=0, tail=0)
    g.call("XFORM_RMSNORM_BWD", "dw without w", [dyb, x, "0", inv, "0", y, "0", w, 4, 8, 0], "err", E_INV)
    lg = g.inp("lg", g.rnd(40), lead=0, tail=0)
    tf = g.inp("tf", torch.zeros(4), lead=0, tail=0)
    ti = g.inp("ti", torch.zeros(4, dtype=torch.long), "i64", lead=0, tail=0)
    ti32 = g.inp("ti32", torch.zeros(4, dtype=torch.int32), "i32", lead=0, tail=0)
    loss = g.out("loss", "f32", 1, lead=0, tail=0)
    g.call("XFORM_XENT_FWD_BWD", "targets f32", [lg, tf, loss, "0", 4, 10, -100, 1.0], "err", E_DT)
    g.call("XFORM_XENT_FWD_BWD", "N*V > logits", [lg, ti, loss, "0", 4, 11, -100, 1.0], "err", E_INV)
    g.call("XFORM_XENT_FWD_BWD", "dlogits i32", [lg, ti, loss, ti32, 1, 4, -100, 1.0], "err", E_DT)
    g.call("XFORM_SOFTMAX_FWD", "kv_len i64", [lg, lg, 4, 10, 1.0, 0, 1, ti, 0], "err", E_DT)
    g.call("XFORM_SOFTMAX_FWD", "Sq=0", [lg, lg, 4, 10, 1.0, 1, 0, "0", 0], "err", E_PAR)
    g.call("XFORM_SWIGLU_FWD", "ld_in < F", [lg, lg, y, 2, 10, 9], "err", E_PAR)
    big = g.inp("big", g.rnd(4096), lead=0, tail=0)
    g.call("XFORM_KV_APPEND", "H % Hkv != 0", [big, "0", "@big+512", "@big+1024", "@big+2048", "0", "0", "0", 1, 1, 3, 2, 8, 4, 56, 0],
           "err", E_PAR)
    g.call("XFORM_KV_APPEND", "ld < (H+2Hkv)*Dh", [big, "0", "@big+512", "@big+1024", "@big+2048", "0", "0", "0", 1, 1, 2, 1, 8, 4, 31, 0],
           "err", E_INV)
    g.call("XFORM_KV_APPEND", "rope=1 without cos/sin", [big, "0", "@big+512", "@big+1024", "@big+2048", "0", "0", "0", 1, 1, 2, 1, 8, 4, 32, 1],
           "err", E_INV)
    g.call("XFORM_KV_APPEND", "q_out overlaps qkv", [big, "0", big, "@big+2048", "@big+3072", "0", "0", "0",
                                                     1, 1, 2, 1, 8, 4, 32, 0], "err", E_INV)
    g.call("XFORM_KV_APPEND", "kcache overlaps vcache", [big, "0", "@big+64", "@big+2048", "@big+2050", "0", "0", "0",
                                                         1, 1, 2, 1, 8, 4, 32, 0], "err", E_INV)
    g.call("XFORM_SOFTMAX_FWD", "C = 2^30 + 1 (cap 2^30)", [lg, lg, 1, 1073741825, 1.0, 0, 1, "0", 0], "err", E_PAR)
    g.call("XFORM_SOFTMAX_FWD", "C = 2^30 (parses; buffer too small)", [lg, lg, 1, 1073741824, 1.0, 0, 1, "0", 0],
           "err", E_INV)
    g.call("XFORM_EMBED_BWD", "explicit V > dtable slot", [x, ti, "@big+1024", 4, 4, 2, 2, 0, 2000], "err", E_INV)
    g.call("XFORM_EMBED_BWD", "dtable overlaps dout", ["@big", ti, "@big+8", 4, 4, 2, 2, 0, 4], "err", E_INV)
    g.call("XFORM_DECODE_ATTN", "Dh=257", [big, "@big+512", "@big+1024", "@big+2048", "0", 1, 1, 1, 1, 257, 1, 1.0], "err", E_PAR)
    g.call("XFORM_DECODE_ATTN", "max_seq=8193", [big, "@big+512", "@big+1024", "@big+2048", "0", 1, 1, 1, 1, 8, 8193, 1.0], "err", E_PAR)
    g.call("XFORM_DECODE_ATTN", "H % Hkv != 0", [big, "@big+512", "@big+1024", "@big+2048", "0", 1, 1, 3, 2, 8, 8, 1.0], "err", E_PAR)
    g.call("XFORM_DECODE_ATTN", "q i32", [ti32, big, big, big, "0", 1, 1, 1, 1, 2, 2, 1.0], "err", E_DT)
    cs = g.inp("cs", torch.ones(10, 4), lead=0, tail=0)  # P=10 rows for Dh=8
    o = g.out("o", "f32", 4096, lead=0, tail=0)
    ropebase = lambda Dh, S_, poff, ins=(big, "0", "0"), outs=(o, "0", "0"), cos=cs, nrot=1: \
        list(ins) + list(outs) + [cos, cos, 1, S_, 1, Dh, nrot, 1, 0, 1, 0, "0", poff]
    g.call("XFORM_ROPE_FWD", "odd Dh=15", ropebase(15, 2, 0), "err", E_PAR)
    g.call("XFORM_ROPE_FWD", "pos_off+S > P (10)", ropebase(8, 6, 5), "err", E_INV)
    g.call("XFORM_ROPE_FWD", "pos_off+S == P (exact fit)", ropebase(8, 5, 5), note="legal")
    g.call("XFORM_ROPE_FWD", "in1 without out1", ropebase(8, 2, 0, ins=(big, big, "0")), "err", E_INV)
    g.call("XFORM_ROPE_FWD", "n_rot=0, cos/sin absent", ropebase(8, 2, 0, cos="0", nrot=0), note="legal")
    g.call("XFORM_ROPE_FWD", "n_rot=1, cos/sin absent", ropebase(8, 2, 0, cos="0", nrot=1), "err", E_INV)
    ab = g.inp("ab", g.rnd(64), "bf16", lead=0, tail=0)
    af16 = g.inp("af16", g.rnd(64), "f16", lead=0, tail=0)
    cg = g.out("cg", "f32", 64, lead=0, tail=0)
    cgb = g.out("cgb", "bf16", 64, lead=0, tail=0)
    gm = lambda A, B, C, batch=1, M=4, N=4, K=4, lda=-1, sC=-1: [A, B, C, batch, M, N, K, 0, 0, lda, -1, -1, -1, -1, sC, 1.0, 0.0]
    g.call("XFORM_GEMM", "f32 x bf16", gm(big, ab, cg), "err", E_DT)
    g.call("XFORM_GEMM", "f32 x f32 -> bf16", gm(big, big, cgb), "err", E_DT)
    g.call("XFORM_GEMM", "batch=2, C stride overlaps (sC=15 < 16)", gm(big, big, cg, batch=2, sC=15), "err", E_INV)
    g.call("XFORM_GEMM", "lda < K", gm(big, big, cg, lda=3), "err", E_INV)
    g.call("XFORM_GEMM", "M=0", gm(big, big, cg, M=0), "err", E_INV)
    g.call("XFORM_GEMM", "C too small (M=17)", gm(big, big, cg, M=17), "err", E_INV)
    g.call("XFORM_GEMM", "f16 x f16 -> f32 (documented unsupported: f32 or bf16 only)", gm(af16, af16, cg),
           "err", E_DT)
    st = g.out("st", "f32", 10, init=torch.zeros(10), lead=0, tail=0)
    g.call("XFORM_OPT_BEGIN", "state at odd offset (misaligned)", ["@st+1", 1e-3, 0.9, 0.999], "err", E_INV)
    g.call("XFORM_OPT_BEGIN", "b1=1.0", [st, 1e-3, 1.0, 0.999], "err", E_PAR)
    g.call("XFORM_OPT_BEGIN", "state 7 elements", ["@st+3", 1e-3, 0.9, 0.999], "err", E_INV)
    g.call("XFORM_ADAMW", "shadow f32", [x, x, x, x, y, 32, st, 1e-3, 0.9, 0.999, 1e-8, 0.0, 0.0], "err", E_DT)
    g.call("XFORM_GRAD_SUMSQ", "grad bf16", [ab, 8, st], "err", E_DT)
    tab = g.inp("tab", g.rnd(40), lead=0, tail=0)
    g.call("XFORM_EMBED_FWD", "N % S != 0", [tab, ti, "0", o, 5, 4, 2, 2, "0"], "err", E_PAR)
    g.call("XFORM_EMBED_FWD", "table smaller than D", [tab, ti, "0", o, 2, 41, 2, 2, "0"], "err", E_INV)
    g.call("XFORM_EMBED_BWD", "ids_ld < S", [x, ti, o, 4, 4, 2, 1, 0], "err", E_PAR)
    g.call("XFORM_ARGMAX", "ids too small (N*ids_ld)", [lg, ti, 4, 10, 2, "0", 0], "err", E_INV)
    g.call("XFORM_CAST", "src i32", [ti32, y, 4], "err", E_DT)
    pos = g.out("pos", "i32", 1, init=torch.zeros(1, dtype=torch.int32), lead=0, tail=0)
    g.call("XFORM_POS_SET", "negative value", [pos, -1], "err", E_PAR)
    g.call("XFORM_POS_SET", "pos f32", [y, 1], "err", E_DT)
    return g


# =============================================================================================
# 14. Fused training attention (head_dim 32): XFORM_ATTN_FWD / XFORM_ATTN_BWD
# =============================================================================================
def attn_ref(q, k, v, dO, causal, scale, tt, o_round=None):
    B, H, S_, Dh = q.shape
    qq, kk, vv = (t.detach().to(tt).clone().requires_grad_() for t in (q, k, v))
    o = F.scaled_dot_product_attention(qq, kk, vv, is_causal=bool(causal), scale=scale)
    o_tok = o.permute(0, 2, 1, 3).reshape(B, S_, H * Dh)
    o_tok.backward(dO.to(tt))
    with torch.no_grad():
        sc = (qq @ kk.transpose(-1, -2)) * scale
        if causal:
            sc = sc.masked_fill(torch.ones(S_, S_, dtype=torch.bool, device=DEV).triu(1), float("-inf"))
        lse = torch.logsumexp(sc, -1).reshape(-1)
        o_used = o.detach() if o_round is None else o_round(o.detach().float()).to(tt)
        dsum = (dO.to(tt).view(B, S_, H, Dh).permute(0, 2, 1, 3) * o_used).sum(-1).reshape(-1)
    return o_tok.detach(), lse, qq.grad.detach(), kk.grad.detach(), vv.grad.detach(), dsum


def grp_attn(S):
    g = S.group("attn", 1414)
    Dh = 32
    scale = 1.0 / math.sqrt(Dh)
    cases = [(2, 3, 130, 1, "f32"), (2, 3, 130, 0, "f32"), (1, 2, 31, 1, "f32"), (1, 2, 31, 0, "f32"),
             (8, 8, 128, 1, "f32"), (2, 2, 97, 1, "f32"), (2, 2, 97, 0, "f32"), (1, 1, 1, 1, "f32"),
             (1, 2, 64, 1, "f32"), (2, 1, 257, 1, "f32"), (2, 3, 130, 1, "bf16"), (2, 2, 97, 0, "bf16")]
    for ci, (B, H, S_, causal, dt) in enumerate(cases):
        n = B * H * S_ * Dh
        q, k = g.rndn(B, H, S_, Dh), g.rndn(B, H, S_, Dh)
        v = 0.9 * g.rnd(B, H, S_, Dh)
        dO = (0.5 * g.rndn(B, S_, H * Dh)) if dt == "f32" else (0.1 * g.rnd(B, S_, H * Dh))
        if dt == "bf16":
            q, k, v, dO = bfr(q), bfr(k), bfr(v), bfr(dO)
        case = "B=%d,H=%d,S=%d %s%s" % (B, H, S_, "causal" if causal else "non-causal",
                                        " bf16 in/out" if dt == "bf16" else "")
        tag = "%d" % ci
        tq, tk, tv = g.inp("q" + tag, q, dt), g.inp("k" + tag, k, dt), g.inp("v" + tag, v, dt)
        to, tl = g.out("o" + tag, dt, n), g.out("lse" + tag, "f32", B * H * S_)
        g.call("XFORM_ATTN_FWD", case, [tq, tk, tv, to, tl, B, H, S_, Dh, scale, causal])
        orr = bfr if dt == "bf16" else None  # kernel's D = rowsum(do * o) uses the stored (bf16) o
        r32 = attn_ref(q, k, v, dO, causal, scale, F32, orr)
        r64 = attn_ref(q, k, v, dO, causal, scale, F64, orr)
        g.check("XFORM_ATTN_FWD", case, "o (token-major)", "o" + tag, r32[0], r64[0])
        g.check("XFORM_ATTN_FWD", case, "lse", "lse" + tag, r32[1], r64[1])
        tdo = g.inp("do" + tag, dO, dt)
        # bf16: feed the exact bf16 o the reference used (kernel's own o may differ by 1 bf16 ulp), so the
        # f32 dsum workspace = rowsum(do * o) can be checked at the f32 tolerance
        tob = g.inp("oin" + tag, r32[0], "bf16") if dt == "bf16" else to
        tds = g.out("dsum" + tag, "f32", B * H * S_)
        tdq, tdk, tdv = g.out("dq" + tag, dt, n), g.out("dk" + tag, dt, n), g.out("dv" + tag, dt, n)
        g.call("XFORM_ATTN_BWD", case, [tq, tk, tv, tob, tdo, tl, tds, tdq, tdk, tdv, B, H, S_, Dh, scale, causal])
        g.check("XFORM_ATTN_BWD", case, "dq", "dq" + tag, r32[2], r64[2])
        g.check("XFORM_ATTN_BWD", case, "dk", "dk" + tag, r32[3], r64[3])
        g.check("XFORM_ATTN_BWD", case, "dv", "dv" + tag, r32[4], r64[4])
        g.check("XFORM_ATTN_BWD", case, "dsum workspace = rowsum(do*o)", "dsum" + tag, r32[5], r64[5])
    # validation probes
    q = g.inp("vq", g.rndn(4 * 32), lead=0, tail=0)
    vo = g.out("vo", "f32", 4 * 32, lead=0, tail=0)
    l4 = g.out("vl", "f32", 4, lead=0, tail=0)
    lb = g.out("vlb", "bf16", 4, lead=0, tail=0)
    g.call("XFORM_ATTN_FWD", "Dh=64", [q, q, q, vo, l4, 1, 1, 2, 64, 0.125, 1], "err", "ERR_INVALID_ARG")
    g.call("XFORM_ATTN_FWD", "B*H > 65535", [q, q, q, vo, l4, 256, 257, 1, 32, 0.125, 1], "err", "ERR_INVALID_ARG")
    g.call("XFORM_ATTN_FWD", "lse bf16", [q, q, q, vo, lb, 1, 1, 4, 32, 0.125, 1], "err", "ERR_DTYPE")
    g.call("XFORM_ATTN_FWD", "S=5 > buffers (4 rows)", [q, q, q, vo, l4, 1, 1, 5, 32, 0.125, 1], "err", "ERR_INVALID_ARG")
    g.call("XFORM_ATTN_FWD", "exact-size buffers S=4", [q, q, q, vo, l4, 1, 1, 4, 32, 0.125, 1], note="legal")
    g.call("XFORM_ATTN_BWD", "dsum missing", [q, q, q, q, q, l4, "0", q, q, q, 1, 1, 4, 32, 0.125, 1], "err",
           "ERR_INVALID_ARG")
    big = g.inp("vbig", g.rndn(64 * 32), lead=0, tail=0)
    g.call("XFORM_ATTN_FWD", "o overlaps q", [big, q, q, "@vbig+32", l4, 1, 1, 4, 32, 0.125, 1], "err", "ERR_INVALID_ARG")
    g.call("XFORM_ATTN_BWD", "dq overlaps dk", [q, q, q, q, q, l4, g.out("vds", "f32", 4, lead=0, tail=0),
                                                "@vbig", "@vbig+64", "@vbig+1024", 1, 1, 4, 32, 0.125, 1], "err",
           "ERR_INVALID_ARG")
    g.raw("XFORM_ATTN_BWD", "wrong arity (15)", [q, q, q, q, q, l4, l4, q, q, q, "1", "1", "4", "32", "0.125"], "err",
          "ERR_PARSE")
    return g


GROUPS = [("norm", grp_norm), ("rmsbwd", grp_rmsbwd), ("softmax", grp_softmax), ("xent", grp_xent),
          ("act", grp_act), ("swiglu", grp_swiglu), ("rope", grp_rope), ("kv", grp_kv), ("embed", grp_embed),
          ("opt", grp_opt), ("gemm", grp_gemm), ("misc", grp_misc), ("attn", grp_attn), ("valid", grp_valid)]


class Suite:
    def __init__(self, data, binp):
        self.data = data
        self.bin = binp
        os.makedirs(data, exist_ok=True)

    def group(self, name, seed):
        return Group(self, name, seed)


def compile_alien(binp):
    cmd = [os.path.join(WT, "build", "alien"), "--file", os.path.join(HERE, "parity_xform.aln"),
           "--lib-dir", os.path.join(WT, "lib"), "--bin", binp, "-O2"]
    print("[compile]", " ".join(cmd), flush=True)
    subprocess.run(cmd, check=True)


def run_group(S, g, timeout):
    mpath = os.path.join(g.dir, "manifest.sexp")
    with open(mpath, "w") as f:
        f.write("\n".join(g.forms) + "\n")
    env = dict(ORIG_ENV)
    env.update(XF_MANIFEST=mpath, CUDA_VISIBLE_DEVICES="0")
    env.setdefault("LD_LIBRARY_PATH", "/tmp/cuda_libs")
    t0 = time.time()
    with gpu_lock():
        try:
            p = subprocess.run([S.bin, "--call", "main"], env=env, capture_output=True, text=True, timeout=timeout)
            out, err, rc = p.stdout, p.stderr, p.returncode
        except subprocess.TimeoutExpired as e:
            out, err, rc = (e.stdout or b"").decode() if isinstance(e.stdout, bytes) else (e.stdout or ""), "TIMEOUT", -9
    dt = time.time() - t0
    with open(os.path.join(g.dir, "run.log"), "w") as f:
        f.write(out + "\n--- stderr ---\n" + err + "\nrc=%d\n" % rc)
    res, downs = {}, {}
    for line in out.splitlines():
        if line.startswith("RES "):
            parts = line.split(" ", 3)
            res[parts[1]] = [parts[2], parts[3] if len(parts) > 3 else ""]
        elif line.startswith("INFO ") and "cublas=1" not in line:
            print("[warn] runtime started without cuBLAS: " + line[:200], flush=True)
        elif line.startswith("DOWN "):
            parts = line.split(" ", 3)
            downs[parts[1]] = " ".join(parts[2:])
    return res, downs, rc, dt, err


def fmt_e(v):
    if v is None:
        return "-"
    if v == float("inf"):
        return "inf"
    return "%.2e" % v


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--run", action="store_true", help="generate, compile + run Alien, compare")
    ap.add_argument("--groups", default="", help="comma list of groups (default all)")
    ap.add_argument("--data", default="/tmp/s2par_xform_data")
    ap.add_argument("--bin", default="/tmp/out_bin_s2_par_xform")
    ap.add_argument("--no-compile", action="store_true")
    ap.add_argument("--timeout", type=int, default=600)
    a = ap.parse_args()
    if not a.run:
        ap.print_help()
        return 2
    sel = [s for s in a.groups.split(",") if s]
    S = Suite(a.data, a.bin)
    if not a.no_compile:
        compile_alien(a.bin)
    all_rows, all_v, runinfo = [], [], []
    for name, fn in GROUPS:
        if sel and name not in sel:
            continue
        with gpu_lock():
            g = fn(S)
            torch.cuda.synchronize()
        res, downs, rc, dt, err = run_group(S, g, a.timeout)
        rows, vrows = g.evaluate(res, downs, None)
        for r in rows:
            r["group"] = name
        all_rows += rows
        all_v += vrows
        nf = sum(r["status"] != "PASS" for r in rows) + sum(r["status"] != "PASS" for r in vrows)
        runinfo.append((name, rc, dt, len(g.calls), len(g.checks), nf))
        print("[group %-8s] rc=%d %.1fs calls=%d checks=%d fails=%d%s" % (
            name, rc, dt, len(g.calls), len(g.checks), nf, ("  stderr: " + err.strip()[-300:]) if rc else ""), flush=True)
    # table
    print("\n%-28s | %-62s | %-26s | %-4s | %-8s | %-8s | %-8s | %s" % (
        "kernel", "case", "output", "dt", "max_abs", "max_rel", "vs_f64", "result"))
    print("-" * 170)
    for r in all_rows:
        print("%-28s | %-62s | %-26s | %-4s | %-8s | %-8s | %-8s | %s%s" % (
            r["kernel"], r["case"][:62], r["output"][:26], r.get("dt", ""), fmt_e(r.get("max_abs")),
            fmt_e(r.get("max_rel")), fmt_e(r.get("vs_f64")), r["status"], ("  " + r["note"]) if r.get("note") else ""))
    print("\nWrapper validation probes:")
    for v in all_v:
        print("  %-4s %-22s %-70s expect=%-22s got=%-3s %s" % (v["status"], v["verb"], v["case"][:70], v["expect"],
                                                              v["got"], v["msg"][:110]))
    npass = sum(r["status"] == "PASS" for r in all_rows)
    vpass = sum(v["status"] == "PASS" for v in all_v)
    print("\nNUMERIC: %d/%d PASS   VALIDATION: %d/%d PASS" % (npass, len(all_rows), vpass, len(all_v)))
    with open(os.path.join(a.data, "results.json"), "w") as f:
        json.dump(dict(rows=all_rows, validation=all_v, runs=runinfo), f, indent=1, default=str)
    return 0 if npass == len(all_rows) and vpass == len(all_v) else 1


if __name__ == "__main__":
    sys.exit(main())
