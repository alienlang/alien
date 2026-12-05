#!/usr/bin/env python3
"""PyTorch 2.5.1 CPU baseline worker for bench_plan_opt.aln (DLRM, MMoE, DCNv2).

Protocol (line-based stdin/stdout):
  PREP <model> <mode> <B>  -> PREPPED_PT <compile_ok> <eager_sum> <compile_sum>
  STEP <iters>             -> TIME <eager_ns_per_step> <compile_ns_per_step>
  PARITY <path>            -> PARITY_OK <max_abs_diff>
  CLEANUP                  -> CLEANED
  QUIT                     -> exits 0
"""

import os
import sys
import time
import torch
import torch.nn as nn
import torch.nn.functional as F


def build_mlp(in_dim, layers, act_last=False):
    mods = []
    cur = in_dim
    for idx, out_d in enumerate(layers):
        mods.append(nn.Linear(cur, out_d))
        if idx < len(layers) - 1 or act_last:
            mods.append(nn.ReLU())
        cur = out_d
    return nn.Sequential(*mods)


class DlrmBench(nn.Module):
    def __init__(self, dense_dim=13, emb_dim=64, table_sizes=(1024, 1024, 1024, 1024),
                 dense_layers=(128, 64), over_layers=(256, 128, 1)):
        super().__init__()
        self.dense_arch = build_mlp(dense_dim, dense_layers, act_last=True)
        self.tables = nn.ModuleList([nn.EmbeddingBag(sz, emb_dim, mode="sum") for sz in table_sizes])
        n_fields = 1 + len(table_sizes)
        inter_dim = emb_dim + (n_fields * (n_fields - 1)) // 2
        self.over_arch = build_mlp(inter_dim, over_layers, act_last=False)
        triu_r, triu_c = torch.triu_indices(n_fields, n_fields, offset=1)
        self.register_buffer("triu_r", triu_r)
        self.register_buffer("triu_c", triu_c)

    def forward(self, dense_x, bag_vals, bag_offs):
        de = self.dense_arch(dense_x)
        se = [tbl(bag_vals[i], bag_offs[i]) for i, tbl in enumerate(self.tables)]
        comb = torch.stack([de] + se, dim=1)  # (B, F, D)
        dots = torch.bmm(comb, comb.transpose(1, 2))  # (B, F, F)
        triu = dots[:, self.triu_r, self.triu_c]
        inter = torch.cat([de, triu], dim=1)
        return self.over_arch(inter)


class MmoeBench(nn.Module):
    def __init__(self, in_dim=128, num_experts=4, expert_layers=(128, 64),
                 num_tasks=2, tower_layers=(64,), out_dim=1):
        super().__init__()
        self.experts = nn.ModuleList([build_mlp(in_dim, expert_layers, act_last=True) for _ in range(num_experts)])
        self.gates = nn.ModuleList([nn.Linear(in_dim, num_experts) for _ in range(num_tasks)])
        exp_out = expert_layers[-1]
        self.towers = nn.ModuleList([
            build_mlp(exp_out, list(tower_layers) + [out_dim], act_last=False)
            for _ in range(num_tasks)
        ])

    def forward(self, x):
        exp_stack = torch.stack([e(x) for e in self.experts], dim=1)  # (B, E, D)
        outs = []
        for g, t in zip(self.gates, self.towers):
            w = F.softmax(g(x), dim=-1).unsqueeze(-1)  # (B, E, 1)
            mixed = (exp_stack * w).sum(dim=1)
            outs.append(t(mixed))
        return outs


class DcnV2Bench(nn.Module):
    def __init__(self, in_dim=128, num_cross=3, deep_layers=(256, 128), out_dim=1):
        super().__init__()
        self.cross = nn.ModuleList([nn.Linear(in_dim, in_dim) for _ in range(num_cross)])
        self.deep = build_mlp(in_dim, deep_layers, act_last=True)
        self.head = nn.Linear(in_dim + deep_layers[-1], out_dim)

    def forward(self, x):
        xl = x
        for layer in self.cross:
            xl = x * layer(xl) + xl
        hd = self.deep(x)
        return self.head(torch.cat([xl, hd], dim=1))


def make_workload(model_name, mode, batch_size):
    torch.manual_seed(42)
    if model_name == "dlrm":
        model = DlrmBench()
        dense_x = torch.randn(batch_size, 13, dtype=torch.float32)
        bag_len = 4
        bag_vals = [torch.randint(0, 1024, (batch_size * bag_len,), dtype=torch.long) for _ in range(4)]
        bag_offs = [torch.arange(0, batch_size * bag_len, bag_len, dtype=torch.long) for _ in range(4)]
        targets = torch.randint(0, 2, (batch_size, 1), dtype=torch.float32)

        def fwd_fn(m):
            return m(dense_x, bag_vals, bag_offs)

        def train_fn(m):
            logits = m(dense_x, bag_vals, bag_offs)
            loss = F.binary_cross_entropy_with_logits(logits, targets)
            loss.backward()
            with torch.no_grad():
                for p in m.parameters():
                    if p.grad is not None:
                        p.sub_(0.01 * p.grad)
                        p.grad = None
            return loss

        return model, fwd_fn if mode == "infer" else train_fn

    if model_name == "mmoe":
        model = MmoeBench()
        x = torch.randn(batch_size, 128, dtype=torch.float32)
        t0 = torch.randint(0, 2, (batch_size, 1), dtype=torch.float32)
        t1 = torch.randint(0, 2, (batch_size, 1), dtype=torch.float32)

        def fwd_fn(m):
            outs = m(x)
            return outs[0] + outs[1]

        def train_fn(m):
            outs = m(x)
            loss = 0.5 * F.binary_cross_entropy_with_logits(outs[0], t0) + \
                   0.5 * F.binary_cross_entropy_with_logits(outs[1], t1)
            loss.backward()
            with torch.no_grad():
                for p in m.parameters():
                    if p.grad is not None:
                        p.sub_(0.01 * p.grad)
                        p.grad = None
            return loss

        return model, fwd_fn if mode == "infer" else train_fn

    if model_name == "dcnv2":
        model = DcnV2Bench()
        x = torch.randn(batch_size, 128, dtype=torch.float32)
        targets = torch.randint(0, 2, (batch_size, 1), dtype=torch.float32)

        def fwd_fn(m):
            return m(x)

        def train_fn(m):
            logits = m(x)
            loss = F.binary_cross_entropy_with_logits(logits, targets)
            loss.backward()
            with torch.no_grad():
                for p in m.parameters():
                    if p.grad is not None:
                        p.sub_(0.01 * p.grad)
                        p.grad = None
            return loss

        return model, fwd_fn if mode == "infer" else train_fn

    raise ValueError(f"unknown model {model_name}")


def run_step(fn, model, mode):
    if mode == "infer":
        with torch.no_grad():
            out = fn(model)
    else:
        out = fn(model)
    return out


def main():
    nthreads = int(os.environ.get("ALIEN_ML_THREADS", "4"))
    torch.set_num_threads(nthreads)
    try:
        torch.set_num_interop_threads(1)
    except RuntimeError:
        pass

    cur = None
    print("READY", flush=True)
    for raw in sys.stdin:
        line = raw.strip()
        if not line:
            continue
        toks = line.split()
        cmd = toks[0]
        if cmd == "QUIT":
            break
        elif cmd == "CLEANUP":
            cur = None
            print("CLEANED", flush=True)
        elif cmd == "PREP":
            model_name, mode, b_str = toks[1], toks[2], toks[3]
            B = int(b_str)
            m_eager, fn = make_workload(model_name, mode, B)
            # Warmup eager
            out_e = None
            for _ in range(3):
                out_e = run_step(fn, m_eager, mode)
            e_sum = float(out_e.detach().float().mean().item())

            # Try torch.compile on a fresh identical model
            m_comp, fn_comp = make_workload(model_name, mode, B)
            compile_ok = 0
            c_sum = 0.0
            m_compiled = None
            try:
                m_compiled = torch.compile(m_comp)
                out_c = None
                for _ in range(3):
                    out_c = run_step(fn_comp, m_compiled, mode)
                c_sum = float(out_c.detach().float().mean().item())
                compile_ok = 1
            except Exception:
                m_compiled = None
                compile_ok = 0

            cur = (mode, m_eager, fn, m_compiled, fn_comp, compile_ok)
            print(f"PREPPED_PT {compile_ok} {e_sum:.6f} {c_sum:.6f}", flush=True)
        elif cmd == "STEP":
            iters = int(toks[1])
            mode, m_eager, fn, m_compiled, fn_comp, compile_ok = cur
            t0 = time.perf_counter_ns()
            for _ in range(iters):
                run_step(fn, m_eager, mode)
            t1 = time.perf_counter_ns()
            eager_ns = (t1 - t0) // iters

            if compile_ok and m_compiled is not None:
                t2 = time.perf_counter_ns()
                for _ in range(iters):
                    run_step(fn_comp, m_compiled, mode)
                t3 = time.perf_counter_ns()
                comp_ns = (t3 - t2) // iters
            else:
                comp_ns = -1
            print(f"TIME {eager_ns} {comp_ns}", flush=True)
        else:
            print(f"ERR unknown_cmd {cmd}", flush=True)


if __name__ == "__main__":
    main()
