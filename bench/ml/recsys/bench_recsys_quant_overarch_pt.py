#!/usr/bin/env python3
"""Head-to-head PyTorch 2.17 torch.compile + FBGEMM serving benchmark on GPU 1.

Matches Alien RecSys GPU Serving v3 exact architectures & batch sweep (B = 64..4096):
  1. DLRM-Large (T=26, R=2048, D=128, bot 32->256->128, dot-interact->512, overarch 512->2048->2048->2048->1024->4)
  2. Wukong-8L (D=1024, T=16, R=2048, D_emb=64, 8 FMB+LCB+RMSNorm blocks -> 4)
  3. Wukong-8L (D=2048, T=16, R=2048, D_emb=64, 8 FMB+LCB+RMSNorm blocks -> 4)
  4. HSTU-12L  (D=1024, H=8, Dh=128, S=4, FFN=2048, T=8, R=2048, D_emb=128, 12 blocks -> 4)
"""
import math
import os
import sys
import time
from pathlib import Path

import torch
import torch.nn as nn
import torch.nn.functional as F

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _bench_common import write_compact_json

HAS_FBGEMM = False
try:
    import fbgemm_gpu
    from fbgemm_gpu.split_table_batched_embeddings_ops_inference import (
        IntNBitTableBatchedEmbeddingBagsCodegen,
        EmbeddingLocation,
    )
    from fbgemm_gpu.split_embedding_configs import SparseType
    HAS_FBGEMM = True
except Exception:
    HAS_FBGEMM = False


class TBEFront(nn.Module):
    """FBGEMM Table-Batched EmbeddingBag (FP16/BF16) with nn.EmbeddingBag fallback."""

    def __init__(self, n_tables: int, rows_per_tab: int, d_emb: int, device: torch.device):
        super().__init__()
        self.n_tables = n_tables
        self.rows_per_tab = rows_per_tab
        self.d_emb = d_emb
        self.use_fbgemm = False
        if HAS_FBGEMM:
            try:
                self.tbe = IntNBitTableBatchedEmbeddingBagsCodegen(
                    embedding_specs=[
                        ("", rows_per_tab, d_emb, SparseType.FP16, EmbeddingLocation.DEVICE)
                        for _ in range(n_tables)
                    ],
                    output_dtype=SparseType.BF16,
                    device=device,
                )
                self.tbe.fill_random_weights()
                self.use_fbgemm = True
            except Exception:
                self.use_fbgemm = False
        if not self.use_fbgemm:
            self.tables = nn.ModuleList([
                nn.EmbeddingBag(rows_per_tab, d_emb, mode="mean", dtype=torch.bfloat16, device=device)
                for _ in range(n_tables)
            ])

    def forward(self, indices: torch.Tensor, offsets: torch.Tensor, b: int) -> torch.Tensor:
        if self.use_fbgemm:
            out = self.tbe(indices, offsets)
            return out.view(b, self.n_tables, self.d_emb)
        outs = []
        for t, emb in enumerate(self.tables):
            s = t * b
            off_t = offsets[s : s + b + 1] - offsets[s]
            idx_t = indices[offsets[s] : offsets[s + b]]
            outs.append(emb(idx_t, off_t[:-1]))
        return torch.stack(outs, dim=1)


class RMSNormBF16(nn.Module):
    def __init__(self, d: int, eps: float = 1e-5):
        super().__init__()
        self.weight = nn.Parameter(torch.ones(d, dtype=torch.bfloat16))
        self.eps = eps

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        xf = x.float()
        rms = torch.rsqrt(xf.pow(2).mean(dim=-1, keepdim=True) + self.eps)
        return (xf * rms).to(torch.bfloat16) * self.weight


class DLRMLarge(nn.Module):
    def __init__(self, device: torch.device, rows_per_tab: int = 2048, n_tasks: int = 4):
        super().__init__()
        self.nt, self.de, self.nd = 26, 128, 32
        self.tbe = TBEFront(self.nt, rows_per_tab, self.de, device)
        self.bot0 = nn.Linear(self.nd, 256, dtype=torch.bfloat16, device=device)
        self.bot1 = nn.Linear(256, self.de, dtype=torch.bfloat16, device=device)
        self.ov0 = nn.Linear(512, 2048, dtype=torch.bfloat16, device=device)
        self.ov1 = nn.Linear(2048, 2048, dtype=torch.bfloat16, device=device)
        self.ov2 = nn.Linear(2048, 2048, dtype=torch.bfloat16, device=device)
        self.ov3 = nn.Linear(2048, 1024, dtype=torch.bfloat16, device=device)
        self.head = nn.Linear(1024, n_tasks, dtype=torch.bfloat16, device=device)
        f = self.nt + 1
        iu = torch.triu_indices(f, f, offset=1, device=device)
        self.register_buffer("pi", iu[0])
        self.register_buffer("pj", iu[1])

    def forward(self, dense: torch.Tensor, indices: torch.Tensor, offsets: torch.Tensor) -> torch.Tensor:
        b = dense.shape[0]
        sp = self.tbe(indices, offsets, b)
        dn = F.relu(self.bot1(F.relu(self.bot0(dense)))).unsqueeze(1)
        allf = torch.cat([dn, sp], dim=1)
        dots = torch.bmm(allf, allf.transpose(1, 2))[:, self.pi, self.pj]
        x = torch.cat([dn.squeeze(1), dots], dim=1)
        x = F.pad(x, (0, 512 - x.shape[1]))
        h0 = F.relu(self.ov0(x))
        h1 = F.relu(self.ov1(h0) + h0)
        h2 = F.relu(self.ov2(h1) + h1)
        h3 = F.relu(self.ov3(h2))
        return self.head(h3).float()


class WukongBlock(nn.Module):
    def __init__(self, d_model: int, f_cnt: int, kr: int, dh: int, device: torch.device):
        super().__init__()
        self.f_cnt, self.kr, self.dh = f_cnt, kr, dh
        self.scale = 1.0 / math.sqrt(dh)
        self.wy = nn.Linear(d_model, kr * dh, bias=False, dtype=torch.bfloat16, device=device)
        self.wf1 = nn.Linear(f_cnt * kr, d_model, bias=False, dtype=torch.bfloat16, device=device)
        self.wf2 = nn.Linear(d_model, d_model, bias=False, dtype=torch.bfloat16, device=device)
        self.wlcb = nn.Linear(d_model, d_model, bias=False, dtype=torch.bfloat16, device=device)
        self.norm = RMSNormBF16(d_model).to(device)

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        b = x.shape[0]
        y = self.wy(x).view(b, self.kr, self.dh)
        xm = x.view(b, self.f_cnt, self.dh)
        fm = torch.bmm(xm, y.transpose(1, 2)).reshape(b, self.f_cnt * self.kr) * self.scale
        fmb = self.wf2(F.silu(self.wf1(fm)))
        lcb = self.wlcb(x)
        return self.norm(fmb + lcb + x)


class Wukong8L(nn.Module):
    def __init__(self, d_model: int, device: torch.device, rows_per_tab: int = 2048, n_tasks: int = 4):
        super().__init__()
        self.nt, self.de, self.nd = 16, 64, 32
        self.tbe = TBEFront(self.nt, rows_per_tab, self.de, device)
        self.in_proj = nn.Linear(self.nt * self.de + self.nd, d_model, dtype=torch.bfloat16, device=device)
        self.blocks = nn.ModuleList([WukongBlock(d_model, d_model // 64, 16, 64, device) for _ in range(8)])
        self.head = nn.Linear(d_model, n_tasks, dtype=torch.bfloat16, device=device)

    def forward(self, dense: torch.Tensor, indices: torch.Tensor, offsets: torch.Tensor) -> torch.Tensor:
        b = dense.shape[0]
        sp = self.tbe(indices, offsets, b).reshape(b, self.nt * self.de)
        x = F.silu(self.in_proj(torch.cat([sp, dense], dim=1)))
        for blk in self.blocks:
            x = blk(x)
        return self.head(x).float()


class HSTUBlock(nn.Module):
    def __init__(self, d_model: int, h: int, dh: int, ffn: int, s: int, device: torch.device):
        super().__init__()
        self.h, self.dh, self.s = h, dh, s
        self.qk_scale = 1.0 / math.sqrt(dh)
        self.inv_s = 1.0 / float(s)
        self.n1 = RMSNormBF16(d_model).to(device)
        self.wq = nn.Linear(d_model, d_model, bias=False, dtype=torch.bfloat16, device=device)
        self.wk = nn.Linear(d_model, d_model, bias=False, dtype=torch.bfloat16, device=device)
        self.wv = nn.Linear(d_model, d_model, bias=False, dtype=torch.bfloat16, device=device)
        self.wo = nn.Linear(d_model, d_model, bias=False, dtype=torch.bfloat16, device=device)
        self.n2 = RMSNormBF16(d_model).to(device)
        self.wf1 = nn.Linear(d_model, ffn, bias=False, dtype=torch.bfloat16, device=device)
        self.wf2 = nn.Linear(ffn, d_model, bias=False, dtype=torch.bfloat16, device=device)
        mask = torch.tril(torch.ones(s, s, dtype=torch.bool, device=device))
        self.register_buffer("cmask", mask)

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        b, s, d = x.shape
        xn = self.n1(x)
        q = self.wq(xn).view(b, s, self.h, self.dh).transpose(1, 2)
        k = self.wk(xn).view(b, s, self.h, self.dh).transpose(1, 2)
        v = self.wv(xn).view(b, s, self.h, self.dh).transpose(1, 2)
        sc = torch.matmul(q, k.transpose(-2, -1)) * self.qk_scale
        w = F.silu(sc) * self.inv_s
        w = w.masked_fill(~self.cmask, 0.0)
        ao = torch.matmul(w, v).transpose(1, 2).reshape(b, s, d)
        h0 = self.wo(ao) + x
        h1 = self.wf2(F.silu(self.wf1(self.n2(h0)))) + h0
        return h1


class HSTU12L(nn.Module):
    def __init__(self, device: torch.device, seq_len: int = 4, rows_per_tab: int = 2048, n_tasks: int = 4):
        super().__init__()
        self.nt, self.de, self.nd, self.sl = 8, 128, 32, seq_len
        self.tbe = TBEFront(self.nt, rows_per_tab, self.de, device)
        self.in_proj = nn.Linear(self.nt * self.de + self.nd, 1024, dtype=torch.bfloat16, device=device)
        self.blocks = nn.ModuleList([HSTUBlock(1024, 8, 128, 2048, seq_len, device) for _ in range(12)])
        self.head = nn.Linear(1024, n_tasks, dtype=torch.bfloat16, device=device)

    def forward(self, dense: torch.Tensor, indices: torch.Tensor, offsets: torch.Tensor) -> torch.Tensor:
        m = dense.shape[0]
        b = m // self.sl
        sp = self.tbe(indices, offsets, m).reshape(m, self.nt * self.de)
        x = F.silu(self.in_proj(torch.cat([sp, dense], dim=1))).view(b, self.sl, 1024)
        for blk in self.blocks:
            x = blk(x)
        return self.head(x[:, -1, :]).float()


def bench_model(name: str, mdl: nn.Module, nt: int, rpt: int, ipb: int, nd: int, sl: int,
                buckets: list, device: torch.device, warmup: int = 10, iters: int = 40):
    mdl.eval()
    tbe_mode = "FBGEMM_TBE" if mdl.tbe.use_fbgemm else "nn.EmbeddingBag"
    results = {}
    print(f"\n### PyTorch 2.17 ({tbe_mode} + torch.compile) :: {name}")
    print("| B | Eager p50 (ms) | Eager QPS | Compiled+CGraph p50/p99 (ms) | Compiled QPS |")
    print("|---:|---:|---:|---:|---:|")
    with torch.no_grad():
        for b in buckets:
            m = b * sl
            dense = torch.randn(m, nd, dtype=torch.bfloat16, device=device)
            nbags = nt * m
            indices = torch.randint(0, rpt, (nbags * ipb,), dtype=torch.int32, device=device)
            offsets = torch.arange(0, (nbags + 1) * ipb, ipb, dtype=torch.int32, device=device)

            # Eager baseline
            for _ in range(5):
                _ = mdl(dense, indices, offsets)
            torch.cuda.synchronize()
            e_times = []
            for _ in range(iters):
                s_ev = torch.cuda.Event(enable_timing=True)
                e_ev = torch.cuda.Event(enable_timing=True)
                s_ev.record()
                _ = mdl(dense, indices, offsets)
                e_ev.record()
                torch.cuda.synchronize()
                e_times.append(s_ev.elapsed_time(e_ev))
            e_times.sort()
            e_p50 = e_times[len(e_times) // 2]
            e_qps = b * 1000.0 / e_p50

            # torch.compile(mode="reduce-overhead") (or CUDA Graph fallback if FBGEMM custom op breaks Inductor)
            try:
                compiled = torch.compile(mdl, mode="reduce-overhead")
                for _ in range(warmup):
                    _ = compiled(dense, indices, offsets)
                torch.cuda.synchronize()
                c_times = []
                for _ in range(iters):
                    s_ev = torch.cuda.Event(enable_timing=True)
                    e_ev = torch.cuda.Event(enable_timing=True)
                    s_ev.record()
                    _ = compiled(dense, indices, offsets)
                    e_ev.record()
                    torch.cuda.synchronize()
                    c_times.append(s_ev.elapsed_time(e_ev))
                c_times.sort()
                c_p50 = c_times[len(c_times) // 2]
                c_p99 = c_times[min(len(c_times) - 1, int(len(c_times) * 0.99))]
                c_qps = b * 1000.0 / c_p50
                mode_tag = "compile"
            except Exception as ex:
                # Fallback: explicit PyTorch CUDA Graph capture
                g = torch.cuda.CUDAGraph()
                for _ in range(3):
                    _ = mdl(dense, indices, offsets)
                torch.cuda.synchronize()
                with torch.cuda.graph(g):
                    _out = mdl(dense, indices, offsets)
                torch.cuda.synchronize()
                c_times = []
                for _ in range(iters):
                    s_ev = torch.cuda.Event(enable_timing=True)
                    e_ev = torch.cuda.Event(enable_timing=True)
                    s_ev.record()
                    g.replay()
                    e_ev.record()
                    torch.cuda.synchronize()
                    c_times.append(s_ev.elapsed_time(e_ev))
                c_times.sort()
                c_p50 = c_times[len(c_times) // 2]
                c_p99 = c_times[min(len(c_times) - 1, int(len(c_times) * 0.99))]
                c_qps = b * 1000.0 / c_p50
                mode_tag = f"cudagraph({type(ex).__name__})"

            results[str(b)] = {
                "eager_p50_ms": e_p50,
                "eager_qps": e_qps,
                "compiled_p50_ms": c_p50,
                "compiled_p99_ms": c_p99,
                "compiled_qps": c_qps,
                "mode": mode_tag,
            }
            print(f"| {b} | {e_p50:.3f} | {int(e_qps)} | {c_p50:.3f} / {c_p99:.3f} | {int(c_qps)} ({mode_tag}) |")
    return {"tbe": tbe_mode, "buckets": results}


def main():
    device = torch.device("cuda:0")
    print(f"PyTorch {torch.__version__} | CUDA {torch.version.cuda} | GPU {torch.cuda.get_device_name(0)} | FBGEMM={HAS_FBGEMM}")
    buckets = [64, 256, 512, 1024, 2048, 4096]
    out = {
        "torch_version": torch.__version__,
        "gpu": torch.cuda.get_device_name(0),
        "has_fbgemm": HAS_FBGEMM,
        "models": {},
    }
    m1 = DLRMLarge(device)
    out["models"]["DLRM-Large"] = bench_model("DLRM-Large", m1, 26, 2048, 4, 32, 1, buckets, device)
    del m1; torch.cuda.empty_cache()

    m2 = Wukong8L(1024, device)
    out["models"]["Wukong-8L (D=1024)"] = bench_model("Wukong-8L (D=1024)", m2, 16, 2048, 4, 32, 1, buckets, device)
    del m2; torch.cuda.empty_cache()

    m3 = Wukong8L(2048, device)
    out["models"]["Wukong-8L (D=2048)"] = bench_model("Wukong-8L (D=2048)", m3, 16, 2048, 4, 32, 1, buckets, device)
    del m3; torch.cuda.empty_cache()

    m4 = HSTU12L(device, seq_len=4)
    out["models"]["HSTU-12L (D=1024, S=4)"] = bench_model("HSTU-12L (D=1024, S=4)", m4, 8, 2048, 2, 32, 4, buckets, device)
    del m4; torch.cuda.empty_cache()

    out_path = os.environ.get("PT_BENCH_JSON", "/tmp/alien-w7-r2/pt_bench.json")
    write_compact_json(out_path, out)
    print(f"\nWrote {out_path}")


if __name__ == "__main__":
    main()
