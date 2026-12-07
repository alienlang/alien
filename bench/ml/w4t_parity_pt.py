#!/usr/bin/env python3
"""w4t_parity_pt.py -- strict numerical parity of the S18 W4T kernels (ext/ml/rt_cuda_quant_w4_turbo.h,
verbs W4T_PACK_V2 / W4T_GEMV_V2, or W4T_PACK / W4T_GEMV with --layout l3; client
lib/exp/ml/cuda_quant_w4_turbo.aln) against an FP64 PyTorch reference.

Single command (generates inputs, compiles bench/ml/w4t_parity.aln once, runs it under the GPU lock,
compares every output):

  export LD_LIBRARY_PATH=/tmp/cuda_libs
  /tmp/torch_python bench/ml/w4t_parity_pt.py --rt build/alien-ml-rt --data /tmp/w4t_parity

Inputs: random unsigned INT4 codes [N, K] packed low nibble first into ceil(K/8) u32 words per row (the
unused high nibbles of a row's last word hold random garbage, which the kernel must ignore), FP32 scales
and zeros [N, ceil(K/group)] (or the zero handle = zero point 8), activations, bias [N] and residual [M, N]
in f32 / f16 / bf16.

Reference: w = (q - zero) * scale and y = x @ w^T + bias + residual, all in FP64 (exact products). The
error of each output is reported in units of the output dtype's ULP at the reference value, so an exactly
rounded kernel scores <= 0.5. The "f32deq" column repeats the comparison against the reference with the
dequantized weight rounded to FP32 first ((q - zero) and * scale in f32), as a common looser baseline.
"rel/max" is the largest error divided by the largest |reference| of the case.

FP32 tensor-core accumulation (as in the original fast path, and in the f16/bf16 kernels) shows up only at
outputs far below the case's output scale (heavy cancellation), where the ULP of f16 is tiny; compare runs
of two daemons with --json / --baseline (fails if any case's max_abs exceeds the baseline's).

  /tmp/torch_python bench/ml/w4t_parity_pt.py --rt <original daemon> --json /tmp/base.json
  /tmp/torch_python bench/ml/w4t_parity_pt.py --rt build/alien-ml-rt --baseline /tmp/base.json
"""
import os
import sys

ORIG_ENV = dict(os.environ)

import argparse
import json
import math
import subprocess
import time

import numpy as np
import torch

torch.backends.cuda.matmul.allow_tf32 = False
torch.backends.cudnn.allow_tf32 = False

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
NPDT = {"f32": np.float32, "f16": np.float16}
MANT = {"f32": 23, "f16": 10, "bf16": 7}
EMIN = {"f32": -126, "f16": -14, "bf16": -126}


def to_dtype_bytes(a64, dt):
    """Rounds an f64 numpy array to dt; returns (raw bytes, exact f64 values)."""
    t = torch.from_numpy(np.ascontiguousarray(a64, dtype=np.float64))
    tt = {"f32": torch.float32, "f16": torch.float16, "bf16": torch.bfloat16}[dt]
    r = t.to(tt)
    vals = r.to(torch.float64).numpy()
    if dt in ("f16", "bf16"):
        raw = r.view(torch.int16).numpy().tobytes()
    else:
        raw = r.numpy().tobytes()
    return raw, vals


def from_bytes(b, dt, n):
    if dt == "f32":
        return np.frombuffer(b, dtype=np.float32, count=n).astype(np.float64)
    i16 = torch.from_numpy(np.frombuffer(b, dtype=np.int16, count=n).copy())
    tt = torch.float16 if dt == "f16" else torch.bfloat16
    return i16.view(tt).to(torch.float64).numpy()


def ulp_of(ref, dt):
    a = np.abs(ref)
    e = np.floor(np.log2(np.where(a > 0, a, 1.0)))
    e = np.maximum(e, EMIN[dt])
    return np.exp2(e - MANT[dt])


def pack_codes(q, rng):
    n, k = q.shape
    w = (k + 7) // 8
    full = rng.randint(0, 16, size=(n, w * 8)).astype(np.uint64)  # garbage in the padding nibbles
    full[:, :k] = q
    full = full.reshape(n, w, 8)
    words = np.zeros((n, w), dtype=np.uint64)
    for p in range(8):
        words |= full[:, :, p] << np.uint64(4 * p)
    return words.astype(np.uint32)


def packed_numel(n, k):
    return 256 * ((n + 15) // 16) * ((k + 127) // 128)


class Case:
    def __init__(self, cid, m, n, k, g, dt, zmode, bias, res, xmode="normal", smode="normal"):
        self.cid, self.m, self.n, self.k, self.g, self.dt = cid, m, n, k, g, dt
        self.zmode, self.bias, self.res, self.xmode, self.smode = zmode, bias, res, xmode, smode

    @property
    def tag(self):
        t = "M%d_N%d_K%d_g%d_%s_z%s%s%s" % (self.m, self.n, self.k, self.g, self.dt, self.zmode,
                                           "_b" if self.bias else "", "_r" if self.res else "")
        if self.xmode != "normal":
            t += "_x" + self.xmode
        return t


def build_cases(which):
    cases = []
    small = [(264, 1032), (136, 520), (40, 4104), (200, 1000), (17, 333), (48, 128), (9, 127), (33, 8)]
    i = 0
    for dt in ("f32", "f16", "bf16"):
        for g in (32, 64, 128):
            for zmode in ("none", "rand"):
                for m in range(1, 9):
                    n, k = small[i % len(small)]
                    cases.append(Case(len(cases), m, n, k, g, dt, zmode, (i % 2) == 0, (i % 3) == 0,
                                      "pos" if (i % 5) == 0 else "normal"))
                    i += 1
    big = [
        (1, 4096, 4096, 128, "bf16", "rand", False, False),
        (2, 4096, 4096, 128, "bf16", "rand", False, False),
        (4, 4096, 4096, 128, "bf16", "rand", True, True),
        (8, 4096, 4096, 128, "bf16", "rand", False, False),
        (8, 4096, 4096, 128, "bf16", "none", True, False),
        (8, 4100, 4104, 32, "bf16", "rand", True, True),
        (3, 4100, 4104, 64, "f16", "none", False, True),
        (5, 4100, 4104, 128, "f32", "rand", True, False),
        (1, 11008, 4096, 128, "bf16", "none", False, False),
        (8, 11008, 4096, 128, "f16", "rand", True, True),
        (2, 4096, 11008, 32, "bf16", "rand", False, False),
        (7, 4096, 11008, 128, "f32", "none", True, True),
        (6, 4096, 4096, 64, "f16", "rand", False, False),
        (8, 1, 1, 32, "bf16", "rand", True, True),
        (4, 3, 7, 64, "f16", "none", False, False),
        (8, 23, 129, 128, "bf16", "rand", True, True),
        (6, 9, 127, 32, "f32", "rand", False, True),
        (8, 31, 255, 64, "f32", "none", True, True),
        (1, 4097, 129, 32, "f16", "rand", True, False),
        # Shapes the original kernel ran on its FP32 tensor-core fast path (zero point 8, group 128).
        (8, 4096, 4096, 128, "f16", "none", False, False),
        (4, 11008, 4096, 128, "f16", "none", True, True),
    ]
    if which == "full":
        for (m, n, k, g, dt, z, b, r) in big:
            cases.append(Case(len(cases), m, n, k, g, dt, z, b, r))
        # FP32 accumulation overflow: finite exact result, huge bf16 activations.
        cases.append(Case(len(cases), 4, 64, 256, 128, "bf16", "rand", True, False, "huge", "tiny"))
        cases.append(Case(len(cases), 2, 64, 256, 32, "bf16", "none", False, False, "huge", "tiny"))
    return cases


def gen_case(c, d, rng):
    n, k, m, g = c.n, c.k, c.m, c.g
    groups = (k + g - 1) // g
    q = rng.randint(0, 16, size=(n, k)).astype(np.int64)
    src = pack_codes(q, rng)
    if c.smode == "tiny":
        sc = (rng.uniform(0.5, 1.0, size=(n, groups)) * 1e-30).astype(np.float32)
    else:
        sc = (np.exp2(rng.uniform(-9.0, -4.0, size=(n, groups))) *
              np.where(rng.uniform(size=(n, groups)) < 0.1, -1.0, 1.0)).astype(np.float32)
    zp = rng.uniform(0.0, 15.0, size=(n, groups)).astype(np.float32) if c.zmode == "rand" else None
    if c.xmode == "pos":
        x64 = rng.uniform(0.0, 1.0, size=(m, k))
    elif c.xmode == "huge":
        x64 = rng.normal(0.0, 1.0, size=(m, k)) * 1e37
    else:
        x64 = rng.normal(0.0, 1.0, size=(m, k))
    xraw, xv = to_dtype_bytes(x64, c.dt)
    files = {}

    def wr(name, raw):
        p = os.path.join(d, "c%d_%s.bin" % (c.cid, name))
        with open(p, "wb") as f:
            f.write(raw)
        files[name] = p

    wr("src", src.tobytes())
    wr("sc", sc.tobytes())
    if zp is not None:
        wr("zp", zp.tobytes())
    wr("x", xraw)
    bv = rv = None
    if c.bias:
        braw, bv = to_dtype_bytes(rng.normal(0.0, 0.5, size=(n,)), c.dt)
        wr("bias", braw)
    if c.res:
        rraw, rv = to_dtype_bytes(rng.normal(0.0, 1.0, size=(m, n)), c.dt)
        wr("res", rraw)

    # FP64 reference (exact dequantization) and the FP32-dequantized variant.
    gi = np.arange(k) // g
    s64 = sc.astype(np.float64)[:, gi]
    z64 = zp.astype(np.float64)[:, gi] if zp is not None else np.full((n, k), 8.0)
    w64 = (q.astype(np.float64) - z64) * s64
    w32 = ((q.astype(np.float32) - z64.astype(np.float32)) * s64.astype(np.float32)).astype(np.float64)
    tx = torch.from_numpy(xv)
    ref = (tx @ torch.from_numpy(w64).T).numpy()
    ref32 = (tx @ torch.from_numpy(w32).T).numpy()
    extra = np.zeros((m, n))
    if bv is not None:
        extra = extra + bv[None, :]
    if rv is not None:
        extra = extra + rv
    return files, ref + extra, ref32 + extra


def manifest_for(c, files, outp, sfx):
    dt = c.dt
    n, k, m, g = c.n, c.k, c.m, c.g
    groups = (k + g - 1) // g
    p = "c%d_" % c.cid
    forms = [
        '("up" "%ssrc" "u32" %d "%s")' % (p, n * ((k + 7) // 8), files["src"]),
        '("alloc" "%spk" "u32" %d)' % (p, packed_numel(n, k)),
        '("rpc" "1%05d1" "W4T_PACK%s @%ssrc @%spk %d %d")' % (c.cid, sfx, p, p, n, k),
        '("up" "%ssc" "f32" %d "%s")' % (p, n * groups, files["sc"]),
        '("up" "%sx" "%s" %d "%s")' % (p, dt, m * k, files["x"]),
        '("alloc" "%sout" "%s" %d)' % (p, dt, m * n),
    ]
    if "zp" in files:
        forms.append('("up" "%szp" "f32" %d "%s")' % (p, n * groups, files["zp"]))
    if "bias" in files:
        forms.append('("up" "%sbias" "%s" %d "%s")' % (p, dt, n, files["bias"]))
    if "res" in files:
        forms.append('("up" "%sres" "%s" %d "%s")' % (p, dt, m * n, files["res"]))
    zt = "@%szp" % p if "zp" in files else "0"
    bt = "@%sbias" % p if "bias" in files else "0"
    rt = "@%sres" % p if "res" in files else "0"
    forms.append('("rpc" "1%05d2" "W4T_GEMV%s @%sx @%spk @%ssc %s %s %s @%sout %d %d %d %d")' %
                 (c.cid, sfx, p, p, p, zt, bt, rt, p, m, n, k, g))
    forms.append('("down" "%sout" "%s")' % (p, outp))
    for nm in ("src", "pk", "sc", "x", "out", "zp", "bias", "res"):
        if nm in ("src", "pk", "sc", "x", "out") or nm in files:
            forms.append('("free" "%s%s")' % (p, nm))
    return forms


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--rt", default=os.path.join(REPO, "build", "alien-ml-rt"))
    ap.add_argument("--alien", default=os.path.join(REPO, "build", "alien"))
    ap.add_argument("--bin", default=None, help="prebuilt w4t_parity runner (default: compile into --data)")
    ap.add_argument("--data", default="/tmp/w4t_parity")
    ap.add_argument("--set", default="full", choices=("quick", "full"))
    ap.add_argument("--layout", default="v2", choices=("v2", "l3"),
                    help="v2: W4T_PACK_V2 / W4T_GEMV_V2 (default); l3: W4T_PACK / W4T_GEMV (Llama-3 layout)")
    ap.add_argument("--lock", default="/tmp/alien-swarm/gpu1.lock")
    ap.add_argument("--gpu", default="1")
    ap.add_argument("--json", default=None)
    ap.add_argument("--seed", type=int, default=1234)
    ap.add_argument("--verbose", action="store_true", help="print the worst element of cases above 0.5 ULP")
    ap.add_argument("--baseline", default=None, help="JSON of a reference run; fail if any max_abs exceeds it")
    a = ap.parse_args()
    os.makedirs(a.data, exist_ok=True)
    rng = np.random.RandomState(a.seed)
    cases = build_cases(a.set)
    forms, refs = [], {}
    for c in cases:
        outp = os.path.join(a.data, "c%d_out.bin" % c.cid)
        if os.path.exists(outp):
            os.remove(outp)
        files, ref, ref32 = gen_case(c, a.data, rng)
        refs[c.cid] = (ref, ref32, outp)
        forms += manifest_for(c, files, outp, "_V2" if a.layout == "v2" else "")
    mpath = os.path.join(a.data, "manifest.sexp")
    with open(mpath, "w") as f:
        f.write("\n".join(forms) + "\n")
    binp = a.bin
    if binp is None:
        binp = os.path.join(a.data, "w4t_parity_runner")
        subprocess.run([a.alien, "--file", os.path.join(HERE, "w4t_parity.aln"), "--lib-dir",
                        os.path.join(REPO, "lib"), "--bin", binp, "-O2"], check=True, env=ORIG_ENV)
    env = dict(ORIG_ENV)
    env.update(W4T_MANIFEST=mpath, W4T_RT_BIN=os.path.abspath(a.rt), CUDA_VISIBLE_DEVICES=a.gpu)
    t0 = time.time()
    p = subprocess.run(["flock", "-o", a.lock, binp, "--call", "main"], env=env, capture_output=True,
                       text=True, timeout=3600)
    if p.returncode != 0 or "DONE" not in p.stdout:
        print(p.stdout[-4000:])
        print(p.stderr[-4000:])
        sys.exit("runner failed rc=%d" % p.returncode)
    errs = [ln for ln in p.stdout.splitlines() if " ERR" in ln]
    print("runner %.1fs, %d cases, %d rpc errors" % (time.time() - t0, len(cases), len(errs)))
    for ln in errs[:20]:
        print("  " + ln)
    rows, worst = [], {}
    fail = 0
    for c in cases:
        ref, ref32, outp = refs[c.cid]
        if not os.path.exists(outp):
            print("MISSING output for case %d %s" % (c.cid, c.tag))
            fail += 1
            continue
        with open(outp, "rb") as f:
            got = from_bytes(f.read(), c.dt, c.m * c.n).reshape(c.m, c.n)
        fin = np.isfinite(got)
        if not fin.all():
            print("NONFINITE output for case %d %s (%d values)" % (c.cid, c.tag, int((~fin).sum())))
            fail += 1
            continue
        err = np.abs(got - ref)
        u = ulp_of(ref, c.dt)
        ulp = float((err / u).max())
        ulp32 = float((np.abs(got - ref32) / ulp_of(ref32, c.dt)).max())
        rel = float(err.max() / max(np.abs(ref).max(), 1e-300))
        if a.verbose and ulp > 0.5:
            iw = np.unravel_index(int(np.argmax(err / u)), err.shape)
            print("  worst %s: ref=%.9g got=%.9g err=%.3g ulp=%.3g max|ref|=%.3g" %
                  (iw, ref[iw], got[iw], err[iw], (err / u)[iw], np.abs(ref).max()))
        rows.append(dict(id=c.cid, tag=c.tag, dt=c.dt, max_abs=float(err.max()), max_ulp=ulp, max_ulp_f32deq=ulp32,
                         rel_to_max=rel))
        key = c.dt
        if key not in worst or ulp > worst[key]["max_ulp"]:
            worst[key] = rows[-1]
    print("%-4s %-44s %12s %9s %9s %10s" % ("id", "case", "max_abs", "ulp", "ulp32deq", "rel/max"))
    for r in rows:
        print("%-4d %-44s %12.4e %9.3f %9.3f %10.3e" % (r["id"], r["tag"], r["max_abs"], r["max_ulp"],
                                                        r["max_ulp_f32deq"], r["rel_to_max"]))
    print("worst per dtype:")
    for k2, r in sorted(worst.items()):
        print("  %-5s max_ulp=%.3f (case %d %s) max_abs=%.3e" % (k2, r["max_ulp"], r["id"], r["tag"], r["max_abs"]))
    if a.json:
        with open(a.json, "w") as f:
            json.dump(dict(rows=rows, rpc_errors=errs, fail=fail), f, indent=1)
    if a.baseline:
        with open(a.baseline) as f:
            base = {r["tag"]: r for r in json.load(f)["rows"]}
        worse = [r for r in rows if r["tag"] in base and r["max_abs"] > base[r["tag"]]["max_abs"] * (1 + 1e-6) + 1e-30]
        for r in worse:
            print("ABOVE BASELINE %s: max_abs %.4e > %.4e" % (r["tag"], r["max_abs"], base[r["tag"]]["max_abs"]))
        print("baseline comparison: %d of %d cases above the baseline max_abs" %
              (len(worse), sum(1 for r in rows if r["tag"] in base)))
        fail += len(worse)
    if fail or errs:
        sys.exit("FAIL: %d missing/nonfinite, %d rpc errors" % (fail, len(errs)))


if __name__ == "__main__":
    main()
