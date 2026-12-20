import math, random, statistics, unittest
import torch

class TorchRivalBench(unittest.TestCase):
    def _time_fn(self, fn, flush_buf, iters=15):
        s, e = torch.cuda.Event(enable_timing=True), torch.cuda.Event(enable_timing=True)
        for _ in range(10):
            fn()
        torch.cuda.synchronize()
        ms = []
        for _ in range(iters):
            flush_buf.zero_()
            s.record()
            fn()
            e.record()
            e.synchronize()
            ms.append(s.elapsed_time(e))
        return statistics.median(ms)

    def test_pytorch_rivals(self):
        dev = torch.device("cuda")
        name = torch.cuda.get_device_name(0)
        cap = torch.cuda.get_device_capability(0)
        print(f"TORCH_RIVAL_GPU: {name} (sm_{cap[0]}{cap[1]}), torch={torch.__version__}", flush=True)
        flush_buf = torch.empty(64 * 1024 * 1024, dtype=torch.int32, device=dev)

        # R1: Filter 100M int32 (50% selectivity)
        x = (torch.arange(100_000_000, dtype=torch.int64, device=dev) * 2654435761 % 100).to(torch.int32)
        r1_ms = self._time_fn(lambda: torch.nonzero((x >= 0) & (x <= 49), as_tuple=False), flush_buf)
        print(f"TORCH_ROW | R1_Filter_100M_50pct       | PyTorch={r1_ms:7.3f} ms", flush=True)
        del x

        # R4: GroupBy 100M x 16 groups (scatter_add_)
        k = (torch.arange(100_000_000, dtype=torch.int64, device=dev) * 2654435761) & 15
        v = torch.ones(100_000_000, dtype=torch.float64, device=dev)
        out = torch.zeros(16, dtype=torch.float64, device=dev)
        def r4_fn():
            out.zero_()
            out.scatter_add_(0, k, v)
        r4_ms = self._time_fn(r4_fn, flush_buf)
        print(f"TORCH_ROW | R4_GroupBy_100M_16g        | PyTorch={r4_ms:7.3f} ms", flush=True)
        del k, v, out

        # R5: TPC-H Q6 60M rows
        sd = (torch.arange(60_000_000, dtype=torch.int32, device=dev) % 2500) + 8000
        disc = torch.full((60_000_000,), 0.06, dtype=torch.float64, device=dev)
        qty = torch.full((60_000_000,), 10.0, dtype=torch.float64, device=dev)
        ext = torch.full((60_000_000,), 100.0, dtype=torch.float64, device=dev)
        def q6_fn():
            m = (sd >= 8766) & (sd < 9131) & (disc >= 0.05) & (disc <= 0.07) & (qty < 24.0)
            return torch.sum(torch.where(m, ext * disc, 0.0))
        q6_ms = self._time_fn(q6_fn, flush_buf)
        print(f"TORCH_ROW | R5_TPCH_Q6_60M             | PyTorch={q6_ms:7.3f} ms", flush=True)
        del sd, disc, qty, ext

        # V1: Exact FP32 1M x 128, Q = 1, K = 10 (seeded uniform [-1, 1] matching Alien/FAISS)
        torch.manual_seed(42)
        base = torch.empty(1_000_000, 128, dtype=torch.float32, device=dev).uniform_(-1.0, 1.0)
        q1 = torch.empty(1, 128, dtype=torch.float32, device=dev).uniform_(-1.0, 1.0)
        def v1_q1_fn():
            d = torch.cdist(q1, base, p=2.0)
            return torch.topk(d, 10, dim=1, largest=False)
        v1_q1_ms = self._time_fn(v1_q1_fn, flush_buf)
        print(f"TORCH_ROW | V1_Exact_FP32_1Mx128_Q1    | PyTorch={v1_q1_ms:7.3f} ms", flush=True)

        # V1: Exact FP16 1M x 128, Q = 1024, K = 10 (matched rounded FP16 operands)
        b16 = base.half()
        q16 = torch.empty(1024, 128, dtype=torch.float32, device=dev).uniform_(-1.0, 1.0).half()
        bn2 = (b16.float() ** 2).sum(dim=1)
        qn2 = (q16.float() ** 2).sum(dim=1, keepdim=True)
        def v1_q1024_fn():
            dot = torch.mm(q16, b16.t()).float()
            d = qn2 + bn2 - 2.0 * dot
            return torch.topk(d, 10, dim=1, largest=False)
        v1_q1024_ms = self._time_fn(v1_q1024_fn, flush_buf)
        print(f"TORCH_ROW | V1_Exact_FP16_1Mx128_Q1024 | PyTorch={v1_q1024_ms:7.3f} ms", flush=True)
        print("TORCH_RIVAL_BENCH_COMPLETE", flush=True)
