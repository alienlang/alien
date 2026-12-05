#!/usr/bin/env python3
"""PyTorch 2.5.1 eager baseline worker for bench/ml/cpu_recsys/bench_hstu_cpu.aln.

Open-source synthetic HSTU ranker (generative-recommenders style padded composed HSTU):
item embedding -> N HSTU layers on the padded [B, S, D] batch with a dense [1, 1, S, S]
additive attention bias -> per-row linear head -> BCE-with-logits -> AdamW.

The worker regenerates every tensor from the same integer LCG spec as the Alien driver so all
variants see bit-identical inputs, then serves a line protocol on stdin/stdout:
  CHECK        -> "CHECK [loss, logit_0, ..., logit_{L-1}]" (JSON; initial params, before any update)
  INF <n>      -> "T [ms_0, ..., ms_{n-1}]" (n inference forwards)
  TRN <n>      -> "T [ms_0, ..., ms_{n-1}]" (n full train steps: fwd + bwd + AdamW)
  QUIT
"""

import json
import sys
import time

import numpy as np
import torch
import torch.nn.functional as F

CFGS = {
    "small": dict(B=16, S=32, D=64, H=4, DQ=16, DV=16, L=2, V=1000, LMIN=8, LSPAN=25),
    "large": dict(B=64, S=256, D=256, H=8, DQ=32, DV=32, L=2, V=4096, LMIN=64, LSPAN=193),
}


def lcg_ints(seed, n):
    """Integer LCG stream identical to det-ints in bench_hstu_cpu.aln."""
    out = np.empty(n, dtype=np.int64)
    s = seed
    for i in range(n):
        s = (s * 1103515245 + 12345) & 0x7FFFFFFF
        out[i] = s
    return out


def det_f32(seed, n, amp):
    """f32 values ((s >> 8) & 0xffff) / 32768 - 1 scaled by amp, rounded to f32 like num/f32-round."""
    s = lcg_ints(seed, n)
    u = ((s >> 8) & 0xFFFF).astype(np.float64) / 32768.0 - 1.0
    return (u * amp).astype(np.float32)


def build(cfg):
    """Builds data and parameters exactly as the Alien driver does."""
    B, S, D, H, DQ, DV, NL, V = (cfg[k] for k in ("B", "S", "D", "H", "DQ", "DV", "L", "V"))
    lens = [cfg["LMIN"] + int(x % cfg["LSPAN"]) for x in lcg_ints(7, B)]
    offs = np.zeros(B + 1, dtype=np.int64)
    offs[1:] = np.cumsum(lens)
    total = int(offs[-1])
    ids = (lcg_ints(11, total) % V).astype(np.int64)
    labels = (lcg_ints(13, total) % 2).astype(np.float32)
    bias = det_f32(17, S * S, 0.2).reshape(1, 1, S, S)
    p = {}
    p["emb"] = det_f32(19, V * D, 0.5).reshape(V, D)
    uvqk = H * (2 * DV + 2 * DQ)
    for li in range(NL):
        pf = "hstu.%d" % li
        base = 100 + 10 * li
        p[pf + ".norm1.w"] = np.ones(D, dtype=np.float32)
        p[pf + ".norm1.b"] = np.zeros(D, dtype=np.float32)
        p[pf + ".uvqk.w"] = det_f32(base + 1, uvqk * D, 1.0 / np.sqrt(D)).reshape(uvqk, D)
        p[pf + ".uvqk.b"] = np.zeros(uvqk, dtype=np.float32)
        p[pf + ".norm2.w"] = np.ones(H * DV, dtype=np.float32)
        p[pf + ".norm2.b"] = np.zeros(H * DV, dtype=np.float32)
        p[pf + ".out.w"] = det_f32(base + 2, D * H * DV, 1.0 / np.sqrt(H * DV)).reshape(D, H * DV)
        p[pf + ".out.b"] = np.zeros(D, dtype=np.float32)
    p["head.w"] = det_f32(23, D, 1.0 / np.sqrt(D)).reshape(1, D)
    p["head.b"] = np.zeros(1, dtype=np.float32)
    return lens, offs, ids, labels, bias, p


class Model:
    """Padded composed HSTU ranker (same math as the composed path of rec/hstu-layer-fwd)."""

    def __init__(self, cfg):
        self.cfg = cfg
        lens, offs, ids, labels, bias, p = build(cfg)
        B, S = cfg["B"], cfg["S"]
        self.ids = torch.from_numpy(ids)
        self.labels = torch.from_numpy(labels)
        self.bias = torch.from_numpy(bias)
        self.params = {k: torch.from_numpy(v.copy()).requires_grad_(True) for k, v in p.items()}
        self.names = sorted(self.params.keys())
        rows = []
        for b in range(B):
            for i in range(lens[b]):
                rows.append(b * S + i)
        self.valid = torch.tensor(rows, dtype=torch.int64)
        self.causal = torch.tril(torch.ones(S, S, dtype=torch.float32))
        self.opt = torch.optim.AdamW([self.params[k] for k in self.names], lr=1e-3,
                                     betas=(0.9, 0.999), eps=1e-8, weight_decay=0.01)

    def forward(self):
        c, p = self.cfg, self.params
        B, S, D, H, DQ, DV = c["B"], c["S"], c["D"], c["H"], c["DQ"], c["DV"]
        x_j = F.embedding(self.ids, p["emb"])
        x = x_j.new_zeros(B * S, D).index_copy(0, self.valid, x_j).view(B, S, D)
        for li in range(c["L"]):
            pf = "hstu.%d" % li
            xn = F.layer_norm(x, (D,), p[pf + ".norm1.w"], p[pf + ".norm1.b"], 1e-5)
            uvqk = F.silu(F.linear(xn, p[pf + ".uvqk.w"], p[pf + ".uvqk.b"]))
            u, v, q, k = torch.split(uvqk, [H * DV, H * DV, H * DQ, H * DQ], dim=-1)
            v = v.reshape(B, S, H, DV).transpose(1, 2)
            q = q.reshape(B, S, H, DQ).transpose(1, 2)
            k = k.reshape(B, S, H, DQ).transpose(1, 2)
            attn = F.silu(torch.matmul(q, k.transpose(-2, -1)) + self.bias) / float(S)
            attn = attn * self.causal
            av = torch.matmul(attn, v).transpose(1, 2).reshape(B, S, H * DV)
            avn = F.layer_norm(av, (H * DV,), p[pf + ".norm2.w"], p[pf + ".norm2.b"], 1e-5)
            x = x + F.linear(avn * u, p[pf + ".out.w"], p[pf + ".out.b"])
        y = x.reshape(B * S, D).index_select(0, self.valid)
        return F.linear(y, p["head.w"], p["head.b"]).reshape(-1)

    def loss(self):
        return F.binary_cross_entropy_with_logits(self.forward(), self.labels)

    def train_step(self):
        self.opt.zero_grad(set_to_none=True)
        lv = self.loss()
        lv.backward()
        self.opt.step()
        return lv


def main():
    cfg_name = sys.argv[1]
    threads = int(sys.argv[2])
    torch.set_num_threads(threads)
    try:
        torch.set_num_interop_threads(1)
    except RuntimeError:
        pass
    m = Model(CFGS[cfg_name])
    print("READY torch=%s threads=%d" % (torch.__version__, torch.get_num_threads()), flush=True)
    for line in sys.stdin:
        parts = line.split()
        if not parts:
            continue
        if parts[0] == "QUIT":
            break
        if parts[0] == "CHECK":
            with torch.no_grad():
                logits = m.forward()
                lv = F.binary_cross_entropy_with_logits(logits, m.labels)
            vals = [float(lv)] + [float(z) for z in logits.tolist()]
            print("CHECK " + json.dumps(vals), flush=True)
            continue
        n = int(parts[1])
        ts = []
        for _ in range(n):
            t0 = time.perf_counter_ns()
            if parts[0] == "INF":
                with torch.no_grad():
                    m.forward()
            else:
                m.train_step()
            ts.append((time.perf_counter_ns() - t0) / 1.0e6)
        print("T " + json.dumps(ts), flush=True)


if __name__ == "__main__":
    main()
