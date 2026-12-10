#!/usr/bin/env python3
"""PyTorch 2.17 reference for tests/ml/m11_dcn_prod_test.aln (fused DCNv2 / DIN / multi-task kernels).

Usage: $PYTHON3 tests/ml/m11_dcn_prod_ref.py <manifest.json> <out.json>

The Alien test writes a manifest of cases; every input tensor is regenerated here with the same
integer hash as the Alien side (values are exact in f32, and in bf16 when bits=8), so no tensor
data crosses the process boundary. Math runs on CUDA in f32 with TF32 disabled; bf16 cases use
bf16-exact inputs, f32 math, and outputs rounded to bf16 where the kernel stores bf16.
"""
import json
import math
import sys

import torch
import torch.nn.functional as F

torch.backends.cuda.matmul.allow_tf32 = False
torch.backends.cudnn.allow_tf32 = False
DEV = torch.device("cuda:0" if torch.cuda.is_available() else "cpu")


def gen(n, seed, scale=1.0, bits=24):
    """Shared deterministic generator (mirrors gen-vals in m11_dcn_prod_test.aln)."""
    i = torch.arange(n, dtype=torch.int64)
    h = (i * 2654435761 + seed * 97531 + 12345) % 4294967296
    h2 = (h * 739982445 + 7) % 4294967296
    k = h2 >> (32 - bits)
    v = (k.to(torch.float64) / float(2 ** (bits - 1)) - 1.0) * scale
    return v.to(torch.float32).to(DEV)


def bits_of(c):
    return 8 if c["dtype"] == "bf16" else 24


def rnd(c, t):
    """Rounds a stored output to the case dtype (bf16 outputs are bf16-rounded)."""
    return t.to(torch.bfloat16).to(torch.float32) if c["dtype"] == "bf16" else t


def lst(t):
    return [float(x) for x in t.detach().reshape(-1).cpu().tolist()]


def case_cross_fwd(c):
    B, Dx, s, b = c["B"], c["Dx"], c["seed"], bits_of(c)
    x0, xl, h = gen(B * Dx, s, 1.0, b), gen(B * Dx, s + 1, 1.0, b), gen(B * Dx, s + 2, 1.0, b)
    bias = gen(Dx, s + 3, 0.5, b)
    out = x0.view(B, Dx) * (h.view(B, Dx) + bias) + xl.view(B, Dx)
    return {"out": lst(rnd(c, out))}


def case_cross_bwd(c):
    B, Dx, s, b = c["B"], c["Dx"], c["seed"], bits_of(c)
    n = B * Dx
    gres = gen(n, s, 1.0, b).view(B, Dx)
    g = gres + gen(n, s + 1, 1.0, b).view(B, Dx) if c["gp"] else gres
    x0, h = gen(n, s + 2, 1.0, b).view(B, Dx), gen(n, s + 3, 1.0, b).view(B, Dx)
    bias = gen(Dx, s + 4, 0.5, b)
    dx0 = gen(n, s + 5, 1.0, 24).view(B, Dx) if c["accum"] else torch.zeros_like(x0)
    dh = g * x0
    dx0 = dx0 + g * (h + bias)
    return {"gout": lst(rnd(c, g)), "dh": lst(rnd(c, dh)), "dx0": lst(dx0), "db": lst(dh.sum(0))}


def case_add3(c):
    n, s, b = c["n"], c["seed"], bits_of(c)
    a = gen(n, s, 1.0, 24 if c["af32"] else b)
    out = a + gen(n, s + 1, 1.0, b)
    if c["has_c"]:
        out = out + gen(n, s + 2, 1.0, b)
    return {"out": lst(rnd(c, out))}


def task_params(K, s):
    """Per-task (weight, pos_weight, gamma, alpha): mixes plain BCE, pos_weight and focal tasks."""
    rows = []
    for k in range(K):
        w = 0.25 + 0.25 * (k % 4)
        pw = 1.0 if k % 3 else 3.0
        gam = [0.0, 0.0, 2.0, 1.5][k % 4]
        alpha = [-1.0, 0.25, 0.25, -1.0][k % 4]
        rows.append([w, pw, gam, alpha])
    return rows


def case_mt_bce(c):
    B, K, s, b = c["B"], c["K"], c["seed"], bits_of(c)
    z = gen(B * K, s, 4.0, b).view(B, K).clone().requires_grad_(True)
    lab = (gen(B * K, s + 1, 1.0, 24).view(B, K) > 0).to(torch.float32)
    lab[:, K - 1] = (gen(B, s + 2, 0.5, 24) + 0.5)  # soft labels on the last task
    m = (gen(B * K, s + 3, 1.0, 24).view(B, K) > -0.4).to(torch.float32) if c["mask"] else torch.ones(B, K, device=DEV)
    P = torch.tensor(task_params(K, s), dtype=torch.float32, device=DEV)
    w, pw, gam, alpha = P[:, 0], P[:, 1], P[:, 2], P[:, 3]
    cpos = torch.where(alpha >= 0, alpha, torch.ones_like(alpha)) * pw
    cneg = torch.where(alpha >= 0, 1.0 - alpha, torch.ones_like(alpha))
    logp, log1mp = F.logsigmoid(z), F.logsigmoid(-z)
    fpos = torch.exp(gam * log1mp)  # (1 - p)^gamma
    fneg = torch.exp(gam * logp)    # p^gamma
    l = -(cpos * lab * fpos * logp + cneg * (1.0 - lab) * fneg * log1mp)
    per = (l * m).sum(0) / m.sum(0).clamp(min=1.0)
    tot = (w * per).sum()
    tot.backward()
    return {"loss": lst(torch.cat([per, tot.view(1)])), "dlogits": lst(rnd(c, z.grad)), "params": lst(P)}


def case_preproc(c):
    B, Fd, s = c["B"], c["F"], c["seed"]
    x = gen(B * Fd, s, 8.0, 8 if c["in"] == "bf16" else 24).view(B, Fd)
    y = x
    if c["log"]:
        y = torch.sign(y) * torch.log1p(y.abs())
    if c["clamp"]:
        y = y.clamp(c["lo"], c["hi"])
    if c["scale"]:
        y = y * gen(Fd, s + 1, 2.0, 24)
    if c["shift"]:
        y = y + gen(Fd, s + 2, 1.0, 24)
    if c["out"] == "bf16":
        y = y.to(torch.bfloat16).to(torch.float32)
    return {"out": lst(y)}


def seq_lengths(B, s):
    pat = [0, 1, 33, 70, 5, 32, 64, 2, 31, 17, 0, 96]
    return [pat[(i + s) % len(pat)] for i in range(B)]


def case_seq_attn(c):
    B, D, s, b = c["B"], c["D"], c["seed"], bits_of(c)
    qld, qoff, old, ooff = c["q_ld"], c["q_off"], c["out_ld"], c["out_off"]
    lens = seq_lengths(B, s)
    N = sum(lens)
    scale = 1.0 / math.sqrt(D)
    qbuf = gen(B * qld, s, 1.0, b).view(B, qld)
    q = qbuf[:, qoff:qoff + D].clone().requires_grad_(True)
    k = gen(N * D, s + 1, 1.0, b).view(N, D).clone().requires_grad_(True)
    v = k if c["shared_kv"] else gen(N * D, s + 2, 1.0, b).view(N, D).clone().requires_grad_(True)
    outs, lses = [], []
    st = 0
    for i, L in enumerate(lens):
        if L == 0:
            outs.append(torch.zeros(D, device=DEV))
            lses.append(torch.zeros((), device=DEV))
        else:
            sc = (k[st:st + L] @ q[i]) * scale
            outs.append(torch.softmax(sc, 0) @ v[st:st + L])
            lses.append(torch.logsumexp(sc, 0))
        st += L
    out = torch.stack(outs)
    lse = torch.stack(lses)
    dout_buf = gen(B * old, s + 3, 1.0, b).view(B, old)
    dout = dout_buf[:, ooff:ooff + D]
    out_r = rnd(c, out)
    # Backward through the f32 graph with the stored (rounded) output as the softmax-delta input is
    # what the kernel does; the f32 analytic gradient differs from it only by output rounding.
    grads = torch.autograd.grad(out, [q, k] + ([] if c["shared_kv"] else [v]), dout)
    dq = grads[0] * 1.0
    if c["shared"]:
        # q/out share one slot and dq accumulates into the dout slot at the q window (DIN-in-X0 layout).
        dq = dq + dout_buf[:, qoff:qoff + D]
    elif c["accum"]:
        dq = dq + gen(B * D, s + 4, 1.0, b).view(B, D)
    res = {"out": lst(out_r), "lse": lst(lse), "dq": lst(rnd(c, dq)), "dk": lst(rnd(c, grads[1])), "N": N}
    if not c["shared_kv"]:
        res["dv"] = lst(rnd(c, grads[2]))
    return res


def case_dcn_chain(c):
    """Two low-rank DCNv2 layers: x1 = x0*((x0 V0) U0 + b0) + x0; x2 = x0*((x1 V1) U1 + b1) + x1."""
    B, Dx, r, s = c["B"], c["Dx"], c["r"], c["seed"]
    x0 = gen(B * Dx, s, 1.0).view(B, Dx).clone().requires_grad_(True)
    ps = []
    for l in range(2):
        V = gen(Dx * r, s + 10 * l + 1, 0.125).view(Dx, r).clone().requires_grad_(True)
        U = gen(r * Dx, s + 10 * l + 2, 0.125).view(r, Dx).clone().requires_grad_(True)
        bb = gen(Dx, s + 10 * l + 3, 0.25).clone().requires_grad_(True)
        ps.append((V, U, bb))
    xl = x0
    for V, U, bb in ps:
        xl = x0 * ((xl @ V) @ U + bb) + xl
    g = gen(B * Dx, s + 50, 1.0).view(B, Dx)
    flat = [x0] + [t for p in ps for t in p]
    grads = torch.autograd.grad(xl, flat, g)
    res = {"x2": lst(xl), "dx0": lst(grads[0])}
    for l in range(2):
        res["dV%d" % l] = lst(grads[1 + 3 * l])
        res["dU%d" % l] = lst(grads[2 + 3 * l])
        res["db%d" % l] = lst(grads[3 + 3 * l])
    return res


CASES = {
    "cross_fwd": case_cross_fwd, "cross_bwd": case_cross_bwd, "add3": case_add3, "mt_bce": case_mt_bce,
    "preproc": case_preproc, "seq_attn": case_seq_attn, "dcn_chain": case_dcn_chain,
}


def main():
    man = json.load(open(sys.argv[1]))
    out = {"torch": torch.__version__, "device": torch.cuda.get_device_name(0) if torch.cuda.is_available() else "cpu",
           "tf32": bool(torch.backends.cuda.matmul.allow_tf32), "cases": {}}
    for c in man["cases"]:
        out["cases"][c["name"]] = CASES[c["op"]](c)
    with open(sys.argv[2], "w") as f:
        json.dump(out, f)


if __name__ == "__main__":
    main()
