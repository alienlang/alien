#!/usr/bin/env python3
"""PyTorch 2.5.1 CPU reference for the interleaved Alien BF16 benchmark.

Without arguments, read one JSON parity request and return reference values.
With --dlrm, check matched 20-step DLRM loss curves from the Alien test.
With --stream THREADS, prepare tensors once per shape, then time one sample
per dtype whenever the Alien driver requests a round. IPC is outside the
PyTorch timer; Alien timings include one PLAN_RUN RPC per sample.
"""

import json
import math
import sys
import time

import torch
import torch.nn.functional as F


def hstu_ref_fwd(q, k, v, scale, mask):
    """Dense HSTU on [B, H, S, D]: masked SiLU(Q K^T * scale) / S @ V."""
    scores = torch.matmul(q, k.transpose(-2, -1)).float() * scale
    w = (F.silu(scores) / q.shape[-2]).masked_fill(~mask, 0.0)
    return torch.matmul(w.to(q.dtype), v)


def flatten(x):
    return x.detach().float().reshape(-1).tolist()


def token_major(x):
    return x.transpose(1, 2).contiguous()


def run_parity(req):
    """Use identical inputs for the Torch and daemon results."""
    out = {}
    if "gemm" in req:
        g = req["gemm"]
        m, n, k = g["M"], g["N"], g["K"]
        a = torch.tensor(g["a"], dtype=torch.bfloat16).reshape(m, k)
        b = torch.tensor(g["b"], dtype=torch.bfloat16).reshape(k, n)
        out["gemm_out"] = flatten(torch.matmul(a, b))

    if "bmm" in req:
        g = req["bmm"]
        batch, m, n, k = g["B"], g["M"], g["N"], g["K"]
        a = torch.tensor(g["a"], dtype=torch.bfloat16).reshape(batch, m, k)
        b = torch.tensor(g["b"], dtype=torch.bfloat16).reshape(batch, k, n)
        out["bmm_out"] = flatten(torch.bmm(a, b))

    if "hstu" in req:
        h = req["hstu"]
        b, heads, s, d = h["B"], h["H"], h["S"], h["D"]

        def load(key):
            return torch.tensor(h[key], dtype=torch.bfloat16).reshape(b, s, heads, d).transpose(1, 2)

        q, k, v = (load(key).requires_grad_() for key in ("q", "k", "v"))
        mask = torch.ones((s, s), dtype=torch.bool).tril_()
        o = hstu_ref_fwd(q, k, v, h["scale"], mask)
        dq, dk, dv = torch.autograd.grad(o, (q, k, v), load("do"))
        for key, val in zip(("o", "dq", "dk", "dv"), (o, dq, dk, dv)):
            out[f"hstu_{key}"] = flatten(token_major(val))

        # Independent rounding-matched oracle: compute dot products into f32,
        # round only the W and scaled dS operands, and keep f32 gradients.
        with torch.no_grad():
            qf, kf, vf, dof = (x.float() for x in (q, k, v, load("do")))
            scale = h["scale"]
            score = (qf @ kf.transpose(-2, -1)) * scale
            w = (F.silu(score) / s).masked_fill(~mask, 0).bfloat16().float()
            sig = score.sigmoid()
            dsilu = sig * (1 + score * (1 - sig))
            dw = dof @ vf.transpose(-2, -1)
            ds = (dw / s * dsilu * scale).masked_fill(~mask, 0).bfloat16().float()
            oracle = (w @ vf, ds @ kf, ds.transpose(-2, -1) @ qf, w.transpose(-2, -1) @ dof)
        for key, val in zip(("o", "dq", "dk", "dv"), oracle):
            if key == "o":
                val = val.bfloat16()
            out[f"hstu_oracle_{key}"] = flatten(token_major(val))
    return out


def prepare_variant(op, shape, dtype):
    """Allocate the same constant-valued resident operands as the Alien driver."""
    if op in ("gemm", "bmm"):
        *batch, m, n, k = shape
        a = torch.full((*batch, m, k), 0.25, dtype=dtype)
        b = torch.full((*batch, k, n), 0.25, dtype=dtype)
        multiply = torch.bmm if batch else torch.matmul
        if not torch.all(multiply(a, b) == k / 16):
            raise AssertionError(f"{op}: constant parity failed for {shape} {dtype}")
        return lambda _pass: multiply(a, b)
    if op != "hstu":
        raise ValueError(f"unknown operation: {op}")

    b, heads, s, d = shape
    scale = 1.0 / math.sqrt(d)
    mask = torch.ones((s, s), dtype=torch.bool).tril_()

    def operand():
        return torch.full((b, s, heads, d), 0.25, dtype=dtype).transpose(1, 2)

    q, k, v = (operand().requires_grad_() for _ in range(3))
    do = operand()

    def step(pass_name):
        if pass_name == "fwd":
            with torch.no_grad():
                return token_major(hstu_ref_fwd(q, k, v, scale, mask))
        if pass_name != "fb":
            raise ValueError(f"unknown HSTU pass: {pass_name}")
        o = token_major(hstu_ref_fwd(q, k, v, scale, mask))
        grads = torch.autograd.grad(o, (q, k, v), token_major(do))
        # PyTorch autograd computes gradients in input dtype. Cast to f32
        # while packing to match the daemon's output layout and storage dtype.
        return torch.cat([token_major(g).reshape(-1).float() for g in grads])

    return step


def sample_ns(step, pass_name, inner):
    t0 = time.perf_counter_ns()
    for _ in range(inner):
        step(pass_name)
    return time.perf_counter_ns() - t0


def stream(threads):
    torch.set_num_threads(threads)
    variants = None
    for line in sys.stdin:
        verb, *args = line.split()
        if verb == "sample":
            if variants is None:
                raise ValueError("sample before prepare")
            pass_name, dtype = args
            print(sample_ns(variants[int(dtype)], pass_name, inner), flush=True)
        else:
            *shape, inner = map(int, args)
            variants = tuple(
                prepare_variant(verb, shape, dtype) for dtype in (torch.bfloat16, torch.float32)
            )
            print("OK", flush=True)


def dlrm_loss_curves(req):
    """Repeat the Alien fixture with identical weights, bags, inputs and AdamW."""
    def tensor(spec):
        return torch.tensor(spec["values"], dtype=torch.float32).reshape(spec["shape"])

    x, labels = tensor(req["dense_x"]), tensor(req["labels"])
    triu = torch.tensor(req["triu"], dtype=torch.int64)
    lengths = torch.tensor(req["lengths"], dtype=torch.int64)
    offsets = F.pad(lengths.cumsum(0), (1, 0))
    ids = [torch.tensor(req[key], dtype=torch.int64) for key in ("u_ids", "i_ids")]

    def train(amp):
        p = {key: tensor(spec).requires_grad_() for key, spec in req["params"].items()}
        optimizer = torch.optim.AdamW(p.values(), lr=0.02, weight_decay=0.0, foreach=False)

        def mlp(value, prefix, layers, final_relu):
            for i in range(layers):
                with torch.autocast("cpu", dtype=torch.bfloat16, enabled=amp):
                    value = F.linear(value, p[f"{prefix}.{i}.w"])
                value = value.float() + p[f"{prefix}.{i}.b"]
                if i + 1 < layers or final_relu:
                    value = value.relu()
            return value

        curve = []
        for _ in range(20):
            optimizer.zero_grad()
            dense = mlp(x, "dense_arch", 2, True)
            sparse = [F.embedding_bag(ix, p[key], offsets, mode="sum", include_last_offset=True)
                      for key, ix in zip(("u", "i"), ids)]
            combined = torch.stack([dense, *sparse], dim=1)
            gram = torch.bmm(combined, combined.transpose(1, 2)).flatten(1)
            scores = mlp(torch.cat((dense, gram[:, triu]), dim=1), "over_arch", 3, False)
            loss = F.binary_cross_entropy_with_logits(scores, labels)
            loss.backward()
            optimizer.step()
            curve.append(loss.item())
        ordered = [p[key] for key in req["param_order"]]
        final = ordered + [optimizer.state[x][slot] for slot in ("exp_avg", "exp_avg_sq") for x in ordered]
        return curve, [flatten(x) for x in final]

    def max_diff(a, b):
        if len(a) != 20 or len(b) != 20 or not all(math.isfinite(v) for v in a + b):
            raise ValueError("expected two finite 20-step curves")
        return max(abs(x - y) for x, y in zip(a, b))

    def state_diff(actual, expected):
        if len(actual) != len(expected):
            raise ValueError("optimizer state tensor count mismatch")
        for a, b in zip(actual, expected):
            if len(a) != len(b) or not all(math.isfinite(v) for v in a + b):
                raise ValueError("optimizer state value count or finiteness mismatch")
        return max(abs(a - b) for x, y in zip(actual, expected) for a, b in zip(x, y))

    f32, f32_state = train(False)
    bf16, bf16_state = train(True)
    return {
        "torch_version": torch.__version__,
        "torch_f32_final": f32[-1],
        "torch_bf16_final": bf16[-1],
        "torch_amp_drift": max_diff(f32, bf16),
        "alien_pt_f32_diff": max_diff(f32, req["f32_losses"]),
        "alien_pt_bf16_diff": max_diff(bf16, req["bf16_losses"]),
        "alien_pt_f32_state_diff": state_diff(f32_state, req["f32_state"]),
        "alien_pt_bf16_state_diff": state_diff(bf16_state, req["bf16_state"]),
    }


def main():
    if torch.__version__.split("+", 1)[0] != "2.5.1":
        raise RuntimeError(f"expected PyTorch 2.5.1, got {torch.__version__}")
    if len(sys.argv) == 3 and sys.argv[1] == "--stream":
        stream(int(sys.argv[2]))
    else:
        req = json.load(sys.stdin)
        torch.set_num_threads(int(req["threads"]))
        result = dlrm_loss_curves(req) if sys.argv[1:] == ["--dlrm"] else run_parity(req)
        print(json.dumps(result, allow_nan=False))


if __name__ == "__main__":
    main()
