#!/usr/bin/env python3
"""Shared timing, shallow-compact JSON, safetensors, BPE, and LLaMA-3.1 helpers
for unpinned PyTorch reference benchmarks under bench/ml/."""
import argparse
import datetime
import hashlib
import json
import math
import os
import stat
import statistics
import struct
import subprocess
import sys
import tempfile
import time
from pathlib import Path


def utc_now_iso() -> str:
    """Return current UTC timestamp formatted as YYYY-MM-DDTHH:MM:SSZ."""
    return datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def short_git_sha(length: int = 9) -> str:
    """Return abbreviated git HEAD SHA (or 'unknown' if unavailable)."""
    try:
        cmd = ["git", "rev-parse", f"--short={length}" if length else "--short", "HEAD"]
        return subprocess.check_output(cmd, text=True).strip()
    except Exception:
        return "unknown"


def gpu_hw_info(round_vram: bool = False) -> dict:
    """Return {'gpu': name, 'vram_gib': GiB} for CUDA device 0."""
    import torch

    props = torch.cuda.get_device_properties(0)
    gib = props.total_memory / (1024 ** 3)
    return {
        "gpu": props.name,
        "vram_gib": round(gib) if round_vram else int(gib),
        "compute_capability": f"{props.major}.{props.minor}",
        "sm_count": int(props.multi_processor_count),
    }


def software_info(strip_plus: bool = False) -> dict:
    """Return PyTorch, CUDA, and Triton version metadata."""
    import torch

    ver = torch.__version__.split("+")[0] if strip_plus else torch.__version__
    try:
        import triton

        tr_ver = str(triton.__version__)
    except Exception:
        tr_ver = "unavailable"
    return {
        "pytorch_version": ver,
        "cuda_version": torch.version.cuda,
        "triton_version": tr_ver,
        "bench_common_sha256": hashlib.sha256(Path(__file__).resolve().read_bytes()).hexdigest(),
    }


def format_compact_json(doc, *, sort_keys: bool = False, default=None) -> str:
    """Format benchmark result JSON in shallow-compact style (one line per row/entry)."""
    def _dump_compact(obj) -> str:
        return json.dumps(obj, separators=(",", ":"), sort_keys=sort_keys, default=default)

    def _key(k) -> str:
        # Coerce non-str keys exactly like json.dumps (1 -> "1", True -> "true", None -> "null").
        if isinstance(k, str):
            return json.dumps(k)
        if k is None or isinstance(k, (int, float)):
            return json.dumps(json.dumps(k))
        raise TypeError(f"keys must be str, int, float, bool or None, not {type(k).__name__}")

    if isinstance(doc, list):
        if not doc:
            return "[]\n"
        if all(isinstance(x, (dict, list)) for x in doc):
            lines = ["["]
            for idx, row in enumerate(doc):
                comma = "," if idx + 1 < len(doc) else ""
                lines.append(f"  {_dump_compact(row)}{comma}")
            lines.append("]")
            return "\n".join(lines) + "\n"
        return _dump_compact(doc) + "\n"
    if not isinstance(doc, dict):
        return json.dumps(doc, sort_keys=sort_keys, default=default) + "\n"
    if not doc:
        return "{}\n"
    lines = ["{"]
    items = sorted(doc.items(), key=lambda kv: kv[0]) if sort_keys else list(doc.items())
    for idx, (k, v) in enumerate(items):
        comma = "," if idx + 1 < len(items) else ""
        if isinstance(v, list) and v and all(isinstance(x, (dict, list)) for x in v):
            lines.append(f"  {_key(k)}: [")
            for r_i, row in enumerate(v):
                rc = "," if r_i + 1 < len(v) else ""
                lines.append(f"    {_dump_compact(row)}{rc}")
            lines.append(f"  ]{comma}")
        elif isinstance(v, dict) and v and all(isinstance(x, (dict, list)) for x in v.values()):
            lines.append(f"  {_key(k)}: {{")
            sub_items = sorted(v.items(), key=lambda kv: kv[0]) if sort_keys else list(v.items())
            for s_i, (sk, sv) in enumerate(sub_items):
                sc = "," if s_i + 1 < len(sub_items) else ""
                lines.append(f"    {_key(sk)}: {_dump_compact(sv)}{sc}")
            lines.append(f"  }}{comma}")
        elif isinstance(v, dict):
            lines.append(f"  {_key(k)}: {_dump_compact(v)}{comma}")
        else:
            lines.append(f"  {_key(k)}: {json.dumps(v, sort_keys=sort_keys, default=default)}{comma}")
    lines.append("}")
    return "\n".join(lines) + "\n"


def write_compact_json(path, doc, *, sort_keys: bool = False, default=None) -> None:
    """Write benchmark JSON in shallow-compact form (atomic 0644 for regular files)."""
    txt = format_compact_json(doc, sort_keys=sort_keys, default=default)
    dst = Path(path)
    if os.path.lexists(dst):
        st = os.lstat(dst)
        if stat.S_ISLNK(st.st_mode) or not stat.S_ISREG(st.st_mode):
            with open(dst, "w", encoding="utf-8") as f:
                f.write(txt)
                f.flush()
            return
    parent = dst.parent if str(dst.parent) else Path(".")
    tmp_path = None
    try:
        with tempfile.NamedTemporaryFile(
            mode="w",
            encoding="utf-8",
            dir=str(parent),
            prefix=f".{dst.name}.",
            suffix=".tmp",
            delete=False,
        ) as f:
            tmp_path = f.name
            f.write(txt)
            f.flush()
        os.chmod(tmp_path, 0o644)
        os.replace(tmp_path, dst)
        tmp_path = None
    finally:
        if tmp_path is not None:
            try:
                os.unlink(tmp_path)
            except OSError:
                pass


def time_eager_and_cudagraph(
    step,
    warmup: int = 20,
    iters: int = 120,
    prewarm_stream: bool = False,
    cg_warmup: int = None,
    unit_us: bool = True,
    prewarm_steps: int = 5,
):
    """Benchmark a zero-arg GPU step under both eager execution and manual CUDAGraph replay."""
    import torch

    cg_w = warmup if cg_warmup is None else cg_warmup
    scale = 1e6 if unit_us else 1e3

    for _ in range(warmup):
        _ = step()
    torch.cuda.synchronize()
    t0 = time.perf_counter()
    for _ in range(iters):
        _ = step()
    torch.cuda.synchronize()
    eager_t = (time.perf_counter() - t0) * scale / iters

    if prewarm_stream:
        s = torch.cuda.Stream()
        s.wait_stream(torch.cuda.current_stream())
        with torch.cuda.stream(s):
            for _ in range(prewarm_steps):
                _ = step()
        torch.cuda.current_stream().wait_stream(s)

    cg = torch.cuda.CUDAGraph()
    with torch.cuda.graph(cg):
        _keep = step()
    for _ in range(cg_w):
        cg.replay()
    torch.cuda.synchronize()
    t0 = time.perf_counter()
    for _ in range(iters):
        cg.replay()
    torch.cuda.synchronize()
    cg_t = (time.perf_counter() - t0) * scale / iters
    return eager_t, cg_t


def time_eager_cg_and_compile(
    step,
    warmup: int = 20,
    iters: int = 120,
    prewarm_stream: bool = True,
    cg_warmup: int = None,
    unit_us: bool = True,
    prewarm_steps: int = 3,
    compile_modes=("default", "max-autotune-no-cudagraphs"),
    compile_warmup_runs: int = 3,
    reset_fn=None,
    return_details: bool = False,
):
    """Benchmark a zero-arg GPU step under eager, manual CUDAGraph, and torch.compile+CUDAGraph.

    Tries every mode in compile_modes (captured inside a manual CUDAGraph after warmup), logs any
    per-mode error to stderr, records graph-break counts via torch._dynamo.utils.counters, and
    optionally calls reset_fn() outside timing between arms/modes for stateful workloads.
    """
    import torch

    if not compile_modes:
        raise ValueError("compile_modes must be non-empty")

    cg_w = warmup if cg_warmup is None else cg_warmup
    scale = 1e6 if unit_us else 1e3

    if reset_fn is not None:
        reset_fn()
        torch.cuda.synchronize()
        for _ in range(warmup):
            _ = step()
        torch.cuda.synchronize()
        reset_fn()
        torch.cuda.synchronize()
        t0 = time.perf_counter()
        for _ in range(iters):
            _ = step()
        torch.cuda.synchronize()
        eager_t = (time.perf_counter() - t0) * scale / iters

        reset_fn()
        torch.cuda.synchronize()
        if prewarm_stream:
            s = torch.cuda.Stream()
            s.wait_stream(torch.cuda.current_stream())
            with torch.cuda.stream(s):
                for _ in range(prewarm_steps):
                    _ = step()
            torch.cuda.current_stream().wait_stream(s)
        cg = torch.cuda.CUDAGraph()
        with torch.cuda.graph(cg):
            _keep_cg = step()
        for _ in range(cg_w):
            cg.replay()
        torch.cuda.synchronize()
        reset_fn()
        torch.cuda.synchronize()
        t0 = time.perf_counter()
        for _ in range(iters):
            cg.replay()
        torch.cuda.synchronize()
        cg_t = (time.perf_counter() - t0) * scale / iters
        del cg, _keep_cg
    else:
        eager_t, cg_t = time_eager_and_cudagraph(
            step,
            warmup=warmup,
            iters=iters,
            prewarm_stream=prewarm_stream,
            cg_warmup=cg_warmup,
            unit_us=unit_us,
            prewarm_steps=prewarm_steps,
        )

    best_compile_t = None
    best_mode = None
    errs = []
    mode_details = {}
    for mode in compile_modes:
        try:
            if reset_fn is not None:
                reset_fn()
            torch._dynamo.reset()
            torch._dynamo.utils.counters.clear()
            cstep = torch.compile(step, mode=mode)
            for _ in range(compile_warmup_runs):
                _ = cstep()
            torch.cuda.synchronize()
            if prewarm_stream:
                s = torch.cuda.Stream()
                s.wait_stream(torch.cuda.current_stream())
                with torch.cuda.stream(s):
                    for _ in range(prewarm_steps):
                        _ = cstep()
                torch.cuda.current_stream().wait_stream(s)
            cg = torch.cuda.CUDAGraph()
            with torch.cuda.graph(cg):
                _keep = cstep()
            gb_dict = dict(torch._dynamo.utils.counters.get("graph_break", {}))
            graph_breaks = int(sum(gb_dict.values()))
            for _ in range(cg_w):
                cg.replay()
            torch.cuda.synchronize()
            if reset_fn is not None:
                reset_fn()
                torch.cuda.synchronize()
            t0 = time.perf_counter()
            for _ in range(iters):
                cg.replay()
            torch.cuda.synchronize()
            ct = (time.perf_counter() - t0) * scale / iters
            del cg, _keep
            torch.cuda.empty_cache()
            if not (math.isfinite(ct) and ct > 0.0):
                raise RuntimeError(f"non-finite compile latency {ct!r}")
            ct_r = round(ct, 3)
            mode_details[mode] = {
                "status": "ok",
                "us": ct_r,
                "graph_breaks": graph_breaks,
            }
            if best_compile_t is None or ct_r < best_compile_t:
                best_compile_t = ct_r
                best_mode = mode
        except Exception as exc:
            msg = f"{type(exc).__name__}: {exc}"
            errs.append(f"{mode}: {msg}")
            mode_details[mode] = {"status": "error", "error": msg[:240]}
            print(f"[WARN] torch.compile(mode={mode!r}) failed: {msg}", file=sys.stderr)
            try:
                torch.cuda.empty_cache()
            except Exception:
                pass
    if best_compile_t is None:
        raise RuntimeError("all torch.compile+CUDAGraph modes failed: " + "; ".join(errs))
    if return_details:
        return eager_t, cg_t, best_compile_t, best_mode, mode_details
    return eager_t, cg_t, best_compile_t, best_mode


def time_cuda_events(fn, warmup: int = 1, iters: int = 5):
    """Time a CUDA callable using CUDA events; return (median_ms, samples_ms)."""
    import torch

    for _ in range(warmup):
        fn()
    torch.cuda.synchronize()
    samples = []
    for _ in range(iters):
        e0 = torch.cuda.Event(enable_timing=True)
        e1 = torch.cuda.Event(enable_timing=True)
        e0.record()
        fn()
        e1.record()
        torch.cuda.synchronize()
        samples.append(e0.elapsed_time(e1))
    return statistics.median(samples), samples


def run_a100_merge_cli(
    suite: str,
    reproduce_alien: str,
    reproduce_merge: str,
    bench_row_fn,
    *,
    tag: str = "MERGED",
    disable_tf32: bool = False,
    with_git_flag: bool = False,
    with_git_sha: bool = True,
    git_sha_len: int = 9,
    round_pt: int = 3,
    round_vram: bool = False,
    strip_plus: bool = False,
    print_doc: bool = False,
):
    """Standard --alien/--out merger CLI for A100 PyTorch vs Alien benchmarks."""
    import torch

    ap = argparse.ArgumentParser()
    ap.add_argument("--alien", required=True)
    ap.add_argument("--out", required=True)
    if with_git_flag:
        ap.add_argument("--git-commit", default="unknown")
    args = ap.parse_args()

    if disable_tf32:
        torch.backends.cuda.matmul.allow_tf32 = False
        torch.backends.cudnn.allow_tf32 = False

    with open(args.alien, encoding="utf-8") as f:
        raw = json.load(f)
    in_rows = raw["rows"] if isinstance(raw, dict) else raw
    out_rows = []
    for idx, r in enumerate(in_rows):
        eu, cu = bench_row_fn(r)
        au = r["alien_us"]
        rr = dict(r)
        rr["pt_eager_us"] = round(eu, round_pt) if round_pt is not None else eu
        rr["pt_cudagraph_us"] = round(cu, round_pt) if round_pt is not None else cu
        rr["speedup_vs_pt_eager"] = round(eu / au, 3)
        rr["speedup_vs_pt_cudagraph"] = round(cu / au, 3)
        out_rows.append(rr)
        if not print_doc:
            label = str(r.get("cell", r.get("kind", f"row_{idx}")))
            print(
                f"{tag} {label:34s} alien={au:7.1f}us pt_e={eu:7.1f}us "
                f"({eu / au:.2f}x) pt_cg={cu:7.1f}us ({cu / au:.2f}x)"
            )

    prov = {
        "date_utc": utc_now_iso(),
        "reproduce_alien": reproduce_alien,
        "reproduce_merge": reproduce_merge,
    }
    if with_git_flag:
        prov["git_commit"] = args.git_commit
    elif with_git_sha:
        prov["git_commit"] = short_git_sha(git_sha_len)

    doc = {
        "schema_version": 1,
        "suite": suite,
        "provenance": prov,
        "hardware": gpu_hw_info(round_vram=round_vram),
        "software": software_info(strip_plus=strip_plus),
        "rows": out_rows,
    }
    write_compact_json(args.out, doc)
    if print_doc:
        print(format_compact_json(doc), end="")
    else:
        print("WROTE", args.out)


def bytes_to_unicode() -> dict:
    """GPT-2 / Qwen / Whisper byte-level BPE reversible byte -> unicode table."""
    bs = list(range(ord("!"), ord("~") + 1)) + list(range(ord("\xa1"), ord("\xac") + 1)) + list(
        range(ord("\xae"), ord("\xff") + 1)
    )
    cs = list(bs)
    n = 0
    for b in range(256):
        if b not in bs:
            bs.append(b)
            cs.append(256 + n)
            n += 1
    return dict(zip(bs, [chr(c) for c in cs]))


def st_header(path: str):
    """Read safetensors JSON header and return (header_dict, data_base_offset)."""
    with open(path, "rb") as f:
        n = struct.unpack("<Q", f.read(8))[0]
        return json.loads(f.read(n)), 8 + n


def st_load(path: str, device: str = "cuda", prefix: str = None, dtype=None) -> dict:
    """Load tensors from one safetensors file onto device with optional prefix/dtype filter."""
    import numpy as np
    import torch

    st_dt = {
        "BF16": (torch.bfloat16, np.int16),
        "F16": (torch.float16, np.float16),
        "F32": (torch.float32, np.float32),
        "I32": (torch.int32, np.int32),
        "I64": (torch.int64, np.int64),
        "U8": (torch.uint8, np.uint8),
    }
    hdr, base = st_header(path)
    hdr.pop("__metadata__", None)
    mm = np.memmap(path, dtype=np.uint8, mode="r")
    out = {}
    for name, info in hdr.items():
        if prefix and not name.startswith(prefix):
            continue
        tdt, ndt = st_dt[info["dtype"]]
        b, e = info["data_offsets"]
        arr = np.frombuffer(mm[base + b : base + e], dtype=ndt).copy()
        t = torch.from_numpy(arr)
        if tdt == torch.bfloat16:
            t = t.view(torch.bfloat16)
        t = t.reshape(info["shape"]).to(device)
        out[name] = t.to(dtype) if dtype is not None and t.is_floating_point() else t
    return out


def st_load_dir(d: str, device: str = "cuda", prefix: str = None, dtype=None) -> dict:
    """Load all safetensors shards from directory d."""
    idx = [f for f in os.listdir(d) if f.endswith(".safetensors.index.json")]
    if idx:
        files = sorted(set(json.load(open(os.path.join(d, idx[0])))["weight_map"].values()))
    else:
        files = sorted(f for f in os.listdir(d) if f.endswith(".safetensors"))
    out = {}
    for f in files:
        out.update(st_load(os.path.join(d, f), device, prefix, dtype))
    return out


def st_save(path, tensors: dict) -> None:
    """Atomically write a dict of torch tensors to a safetensors file."""
    import torch

    path = str(path)

    st_name = {
        torch.bfloat16: "BF16",
        torch.float16: "F16",
        torch.float32: "F32",
        torch.int32: "I32",
        torch.int64: "I64",
        torch.uint8: "U8",
    }
    meta, blobs, off = {}, [], 0
    for name, t in tensors.items():
        t = t.detach().contiguous().cpu()
        raw = (t.view(torch.int16) if t.dtype == torch.bfloat16 else t).numpy().tobytes()
        meta[name] = {"dtype": st_name[t.dtype], "shape": list(t.shape), "data_offsets": [off, off + len(raw)]}
        blobs.append(raw)
        off += len(raw)
    hdr = json.dumps(meta, separators=(",", ":")).encode()
    hdr += b" " * ((8 - len(hdr) % 8) % 8)
    tmp = path + ".tmp"
    with open(tmp, "wb") as f:
        f.write(struct.pack("<Q", len(hdr)))
        f.write(hdr)
        for raw in blobs:
            f.write(raw)
    os.replace(tmp, path)


def load_safetensors_raw(path: Path, skip_unsupported: bool = False) -> dict:
    """Minimal safetensors CPU reader supporting F32 and BF16."""
    import numpy as np
    import torch

    data = Path(path).read_bytes()
    hlen = struct.unpack("<Q", data[:8])[0]
    header = json.loads(data[8 : 8 + hlen].decode("utf-8"))
    base = 8 + hlen
    out = {}
    for name, info in header.items():
        if name == "__metadata__":
            continue
        dt = info["dtype"]
        shape = tuple(info["shape"])
        s0, s1 = info["data_offsets"]
        raw = data[base + s0 : base + s1]
        if dt == "F32":
            out[name] = torch.from_numpy(np.frombuffer(raw, dtype=np.float32).copy()).view(shape)
        elif dt == "BF16":
            out[name] = torch.from_numpy(np.frombuffer(raw, dtype=np.uint16).copy()).view(torch.bfloat16).view(shape)
        elif not skip_unsupported:
            raise ValueError(f"unsupported dtype {dt} for {name}")
    return out


class ShardedCkpt:
    """Lazy single-shard-cached reader for model.safetensors.index.json."""

    def __init__(self, ckpt_dir: Path, skip_unsupported: bool = False):
        self.ckpt_dir = Path(ckpt_dir)
        self.skip_unsupported = skip_unsupported
        idx = json.loads((self.ckpt_dir / "model.safetensors.index.json").read_text())
        self.wmap = idx["weight_map"]
        self.cache = {}

    def get(self, name: str):
        shard = self.wmap[name]
        if shard not in self.cache:
            self.cache.clear()
            self.cache[shard] = load_safetensors_raw(
                self.ckpt_dir / shard, skip_unsupported=self.skip_unsupported
            )
        return self.cache[shard][name]


def llama31_rope_tables(max_pos: int, cfg: dict):
    """Compute Llama-3.1 RoPE (cos, sin) float32 tables of shape [max_pos, dh // 2]."""
    import numpy as np
    import torch

    dh = cfg["hidden_size"] // cfg["num_attention_heads"]
    half = dh // 2
    theta = float(cfg["rope_theta"])
    rs = cfg.get("rope_scaling")
    idx = np.arange(0, half, dtype=np.float64)
    base_f = theta ** (-2.0 * idx / dh)
    if rs and rs.get("rope_type") == "llama3":
        factor = float(rs["factor"])
        low_f = float(rs["low_freq_factor"])
        high_f = float(rs["high_freq_factor"])
        orig = float(rs["original_max_position_embeddings"])
        wl = 2.0 * math.pi / base_f
        inv_f = np.empty_like(base_f)
        for j in range(half):
            if wl[j] > orig / low_f:
                inv_f[j] = base_f[j] / factor
            elif wl[j] < orig / high_f:
                inv_f[j] = base_f[j]
            else:
                sm = (orig / wl[j] - low_f) / (high_f - low_f)
                inv_f[j] = (1.0 - sm) * (base_f[j] / factor) + sm * base_f[j]
    else:
        inv_f = base_f
    angles = np.arange(max_pos, dtype=np.float64)[:, None] * inv_f[None, :]
    return torch.from_numpy(np.cos(angles).astype(np.float32)), torch.from_numpy(np.sin(angles).astype(np.float32))


def quant_w4_sym_gpu(w_bf16, group: int = 128):
    """Symmetric W4 quantization matching Alien st_quant_w4: code = clamp(rint(w/scale), -8, 7) + 8."""
    import torch

    w = w_bf16.cuda().float()
    n, k = w.shape
    wg = w.view(n, k // group, group)
    scales = wg.abs().amax(dim=-1) / 7.0
    inv_s = torch.where(scales > 0, 1.0 / scales, torch.zeros_like(scales))
    q = torch.round(wg * inv_s.unsqueeze(-1)).clamp_(-8.0, 7.0).to(torch.int32) + 8
    shifts = torch.arange(0, 32, 4, device="cuda", dtype=torch.int32)
    packed = (q.view(n, k // 8, 8) << shifts).sum(dim=-1, dtype=torch.int32)
    return packed.contiguous(), scales.contiguous()


def dequant_w4(packed, scales, shifts, dtype, group: int = 128):
    """Dequantize packed int32 W4 tensor [n, k//8] back to [n, k] in dtype."""
    n, words = packed.shape
    k = words * 8
    codes = packed[..., None].bitwise_right_shift(shifts).bitwise_and(15).sub(8).view(n, k)
    scale_k = scales.repeat_interleave(group, dim=1)[:, :k]
    return (codes.float() * scale_k).to(dtype)


def rms_norm(x, w, eps: float = 1e-5):
    """Apply float32-accumulated RMSNorm and cast back to x.dtype."""
    f = x.float()
    return (f * (f.square().mean(dim=-1, keepdim=True) + eps).rsqrt() * w.float()).to(x.dtype)


def apply_rope(x, cos, sin):
    """Apply half-split RoPE rotation in float32 and cast back to x.dtype."""
    import torch

    a, b = x.float().chunk(2, dim=-1)
    return torch.cat((a * cos - b * sin, a * sin + b * cos), dim=-1).to(x.dtype)
