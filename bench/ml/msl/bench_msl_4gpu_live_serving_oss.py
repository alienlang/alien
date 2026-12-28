#!/usr/bin/env python3
"""bench/ml/msl/bench_msl_4gpu_live_serving_oss.py -- MSL-13 Live Concurrent HTTP/SSE Serving Shootout.

Ruthlessly fair, zero-sandbag live HTTP/1.1 + Server-Sent Events benchmark comparing:
  1. Alien-ML (Native ACR HTTP/SSE + 4x A100 TP4 AutoAWQ W4A16 + Radix KV Prefix Cache +
               Unified Mixed Chunked-Prefill & Decode Bucketed CUDA Graphs with mb=2 overlap,
               FlashDecoding pure-decode graphs, and 2 KiB sharded argmax)
  2. vLLM 0.34.0 (AutoAWQ Marlin, FlashAttention-2, --enable-prefix-caching,
                  --enable-chunked-prefill, --max-num-batched-tokens 2048, CUDA Graphs ON)
  3. SGLang 1.0.0 (awq_marlin, UnifiedRadixCache ON, native default attention/sampling backends,
                   chunked prefill ON, CUDA Graphs ON)

All three engines serve the EXACT SAME real Llama-3.3-70B-Instruct AutoAWQ W4A16 checkpoint
on 4x A100-80GB (PCIe-only, NCCL_SHM_DISABLE=0 on all engines) and are driven by the exact
same pure-stdlib asyncio HTTP/1.1 + SSE client with `stream_options: {include_usage: true}`
across 3 independent trials per workload:
  - http_c1_interactive  : C=1, ~512-tok prompt, max_tokens=128
  - http_c8_prefix_cache : C=8, ~512-tok shared system prompt + ~64-tok unique user question, max_tokens=128
  - http_c32_saturated   : C=32, mixed prompt lengths 128..512, max_tokens=128

Reports complete honest latency & throughput distributions for every engine:
  TTFT p50/p99, TPOT p50/p99, E2EL p50/p99, pooled ITL p50/p99/p99.9,
  per-request max ITL p50/max, aggregate tok/s, cold-start boot-to-/health-200 seconds,
  peak VRAM/GPU, and cross-engine greedy output parity across all 41 workload prompts.
"""

from __future__ import annotations

import argparse
import asyncio
import hashlib
import json
import math
import os
import re
import shutil
import signal
import subprocess
import tempfile
import time
from typing import Any, Dict, List, Optional, Tuple


def pct(xs: List[float], q: float) -> float:
    """Computes nearest-rank percentile q in [0, 100]."""
    if not xs:
        return 0.0
    ys = sorted(xs)
    idx = min(len(ys) - 1, max(0, int(math.ceil((q / 100.0) * len(ys))) - 1))
    return ys[idx]


def med3(xs: List[float]) -> float:
    """Returns median of 3 (or N) floats."""
    ys = sorted(xs)
    return ys[len(ys) // 2]


def file_sha256(path: str) -> str:
    """Computes SHA-256 hex digest of a file."""
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def query_gpu_mem_gib(gpu_ids: str = "0,1,2,3") -> float:
    """Returns max VRAM used in GiB across the target GPUs via nvidia-smi."""
    try:
        out = subprocess.check_output(
            [
                "nvidia-smi",
                "--query-gpu=memory.used",
                "--format=csv,noheader,nounits",
                "-i",
                gpu_ids,
            ],
            text=True,
            timeout=10,
        )
        vals = [float(line.strip()) for line in out.strip().splitlines() if line.strip()]
        return round(max(vals) / 1024.0, 4) if vals else 0.0
    except Exception:
        return 0.0


def wait_gpus_idle(gpu_ids: str = "0,1,2,3", timeout_s: float = 45.0) -> None:
    """Waits until GPUs 0..3 drop below 50 MiB used."""
    deadline = time.monotonic() + timeout_s
    while time.monotonic() < deadline:
        if query_gpu_mem_gib(gpu_ids) < 0.05:
            return
        time.sleep(0.5)


def make_text_block(seed_idx: int, approx_tokens: int) -> str:
    """Generates coherent English prose of approximately `approx_tokens` Llama-3 BPE tokens."""
    sentences = [
        "Distributed systems coordinate state across independent compute nodes using deterministic consensus protocols and bounded network timeouts.",
        "Modern tensor parallelism partitions attention heads and feed-forward projections evenly across accelerators while overlapping PCIe reductions.",
        "Paged key-value caches allocate fixed-size token blocks dynamically so concurrent requests never fragment device memory.",
        "Content-addressed radix trees deduplicate shared system prompts across simultaneous clients to eliminate redundant prefill computation.",
        "Static CUDA graphs capture full transformer layers including collectives to eliminate host launch overhead and stabilize tail latency.",
        "Quantizing linear weights to four-bit groups with high-precision scales preserves model quality while quadrupling effective memory bandwidth.",
        "Continuous batching interleaves prefill chunks with low-latency decode iterations so interactive streams maintain smooth token delivery.",
        "Streaming Server-Sent Events flush incremental UTF-8 tokens over non-blocking sockets immediately after each forward pass completes.",
    ]
    out: List[str] = [f"Context document {seed_idx}: "]
    n_sent = max(1, approx_tokens // 19)
    for i in range(n_sent):
        out.append(sentences[(seed_idx + i) % len(sentences)])
    return " ".join(out)


def build_workloads(trial_idx: int) -> Dict[str, List[Dict[str, Any]]]:
    """Builds deterministic prompts for all 3 workloads for a given trial."""
    w1_prompt = (
        make_text_block(100 + trial_idx, 495)
        + "\nQuestion: Summarize the core architectural principles described above in clear engineering prose.\nAnswer:"
    )
    w1 = [{"prompt": w1_prompt, "max_tokens": 128}]

    shared_sys = (
        "System Manual Edition 2026: "
        + make_text_block(200, 490)
        + "\nFollow all guidelines accurately and answer concisely.\n"
    )
    w2: List[Dict[str, Any]] = []
    for i in range(8):
        uniq_q = (
            f"User request {trial_idx}-{i}: "
            + make_text_block(300 + trial_idx * 16 + i, 50)
            + f" Specifically explain point {i + 1} in detail.\nAnswer:"
        )
        w2.append({"prompt": shared_sys + uniq_q, "max_tokens": 128})

    w3: List[Dict[str, Any]] = []
    lengths = [128, 192, 256, 320, 384, 448, 512, 256]
    for i in range(32):
        plen = lengths[i % len(lengths)]
        p = (
            f"Batch item {trial_idx}-{i}: "
            + make_text_block(500 + trial_idx * 64 + i, max(110, plen - 16))
            + f"\nTask {i}: Provide a thorough technical explanation.\nAnswer:"
        )
        w3.append({"prompt": p, "max_tokens": 128})

    return {
        "shared_sys_prime": [{"prompt": shared_sys + "Acknowledge readiness.\nAnswer:", "max_tokens": 4}],
        "http_c1_interactive": w1,
        "http_c8_prefix_cache": w2,
        "http_c32_saturated": w3,
    }


async def http_get(host: str, port: int, path: str, timeout: float = 10.0) -> Tuple[int, str]:
    """Performs a minimal HTTP/1.1 GET request."""
    reader, writer = await asyncio.wait_for(asyncio.open_connection(host, port), timeout=timeout)
    req = f"GET {path} HTTP/1.1\r\nHost: {host}:{port}\r\nConnection: close\r\n\r\n".encode("utf-8")
    writer.write(req)
    await writer.drain()
    raw = await asyncio.wait_for(reader.read(-1), timeout=timeout)
    writer.close()
    try:
        await writer.wait_closed()
    except Exception:
        pass
    sep = raw.find(b"\r\n\r\n")
    if sep < 0:
        return 0, ""
    head = raw[:sep].decode("utf-8", errors="replace")
    body = raw[sep + 4 :].decode("utf-8", errors="replace")
    parts = head.split(" ", 2)
    status = int(parts[1]) if len(parts) >= 2 and parts[1].isdigit() else 0
    return status, body


async def read_chunked_sse(reader: asyncio.StreamReader, timeout: float = 240.0):
    """Yields (timestamp_ns, data_str) for each SSE data frame over chunked HTTP/1.1."""
    buf = b""
    while True:
        size_line = await asyncio.wait_for(reader.readline(), timeout=timeout)
        if not size_line:
            break
        size_str = size_line.strip().split(b";", 1)[0]
        if not size_str:
            continue
        sz = int(size_str, 16)
        if sz == 0:
            await asyncio.wait_for(reader.readline(), timeout=timeout)
            break
        chunk = await asyncio.wait_for(reader.readexactly(sz), timeout=timeout)
        await asyncio.wait_for(reader.readexactly(2), timeout=timeout)
        now = time.perf_counter_ns()
        buf += chunk
        while b"\n\n" in buf or b"\r\n\r\n" in buf:
            idx_n = buf.find(b"\n\n")
            idx_r = buf.find(b"\r\n\r\n")
            if idx_r >= 0 and (idx_n < 0 or idx_r < idx_n):
                frame, buf = buf[:idx_r], buf[idx_r + 4 :]
            else:
                frame, buf = buf[:idx_n], buf[idx_n + 2 :]
            for ln in frame.splitlines():
                if ln.startswith(b"data: "):
                    yield now, ln[6:].decode("utf-8", errors="replace")


async def read_plain_sse(reader: asyncio.StreamReader, timeout: float = 240.0):
    """Yields (timestamp_ns, data_str) for unchunked SSE streams."""
    while True:
        ln = await asyncio.wait_for(reader.readline(), timeout=timeout)
        if not ln:
            break
        now = time.perf_counter_ns()
        if ln.startswith(b"data: "):
            yield now, ln[6:].strip().decode("utf-8", errors="replace")


async def stream_completion(
    host: str,
    port: int,
    model: str,
    prompt: str,
    max_tokens: int,
    ignore_eos: bool = True,
    timeout: float = 240.0,
) -> Dict[str, Any]:
    """Sends one streaming POST /v1/completions request (with include_usage=true) and measures exact metrics."""
    payload = {
        "model": model,
        "prompt": prompt,
        "max_tokens": max_tokens,
        "temperature": 0.0,
        "stream": True,
        "stream_options": {"include_usage": True},
        "ignore_eos": ignore_eos,
    }
    body_bytes = json.dumps(payload, separators=(",", ":")).encode("utf-8")
    req_bytes = (
        f"POST /v1/completions HTTP/1.1\r\n"
        f"Host: {host}:{port}\r\n"
        f"Content-Type: application/json\r\n"
        f"Content-Length: {len(body_bytes)}\r\n"
        f"Connection: close\r\n\r\n"
    ).encode("utf-8") + body_bytes

    t_start = time.perf_counter_ns()
    reader, writer = await asyncio.wait_for(asyncio.open_connection(host, port), timeout=30.0)
    writer.write(req_bytes)
    await writer.drain()

    status_line = await asyncio.wait_for(reader.readline(), timeout=timeout)
    sp = status_line.decode("utf-8", errors="replace").split(" ", 2)
    status = int(sp[1]) if len(sp) >= 2 and sp[1].isdigit() else 0
    headers: Dict[str, str] = {}
    while True:
        hl = await asyncio.wait_for(reader.readline(), timeout=timeout)
        if hl in (b"\r\n", b"\n", b""):
            break
        k, _, v = hl.decode("utf-8", errors="replace").partition(":")
        headers[k.strip().lower()] = v.strip()

    if status != 200:
        err = await asyncio.wait_for(reader.read(-1), timeout=30.0)
        writer.close()
        return {"ok": False, "status": status, "error": err.decode("utf-8", errors="replace")[:300]}

    t_first: Optional[int] = None
    t_prev: Optional[int] = None
    t_last_tok: Optional[int] = None
    itls_ms: List[float] = []
    chunks: List[str] = []
    token_events = 0
    usage = None

    is_chunked = "chunked" in headers.get("transfer-encoding", "").lower()
    stream_iter = read_chunked_sse(reader, timeout=timeout) if is_chunked else read_plain_sse(reader, timeout=timeout)

    async for ts, ev in stream_iter:
        if ev == "[DONE]":
            break
        try:
            obj = json.loads(ev)
        except Exception:
            continue
        if isinstance(obj.get("usage"), dict):
            usage = obj["usage"]
        choices = obj.get("choices") or []
        if choices:
            txt = choices[0].get("text") or ""
            fin = choices[0].get("finish_reason")
            if txt != "" or (fin is None and token_events > 0):
                if t_first is None:
                    t_first = ts
                else:
                    itls_ms.append((ts - t_prev) / 1e6)
                t_prev = ts
                t_last_tok = ts
                token_events += 1
                chunks.append(txt)

    t_end = time.perf_counter_ns()
    writer.close()
    try:
        await writer.wait_closed()
    except Exception:
        pass

    ttft_ms = ((t_first - t_start) / 1e6) if t_first is not None else ((t_end - t_start) / 1e6)
    e2el_ms = ((t_last_tok - t_start) / 1e6) if t_last_tok is not None else ((t_end - t_start) / 1e6)
    out_toks = token_events
    if isinstance(usage, dict) and isinstance(usage.get("completion_tokens"), int) and usage["completion_tokens"] > 0:
        out_toks = usage["completion_tokens"]
    tpot_ms = (e2el_ms - ttft_ms) / max(1, out_toks - 1)
    max_itl_ms = max(itls_ms) if itls_ms else 0.0
    return {
        "ok": True,
        "ttft_ms": ttft_ms,
        "tpot_ms": tpot_ms,
        "e2el_ms": e2el_ms,
        "max_itl_ms": max_itl_ms,
        "itls_ms": itls_ms,
        "out_tokens": out_toks,
        "text": "".join(chunks),
        "usage": usage,
    }


async def run_batch(
    host: str, port: int, model: str, reqs: List[Dict[str, Any]], ignore_eos: bool = True
) -> Dict[str, Any]:
    """Fires all requests in `reqs` concurrently over HTTP/SSE and computes full latency/throughput stats."""
    t0 = time.perf_counter_ns()
    results = await asyncio.gather(
        *[
            stream_completion(host, port, model, r["prompt"], r["max_tokens"], ignore_eos=ignore_eos)
            for r in reqs
        ]
    )
    wall_s = (time.perf_counter_ns() - t0) / 1e9
    ok_res = [r for r in results if r.get("ok")]
    if len(ok_res) != len(reqs):
        errs = [r for r in results if not r.get("ok")]
        raise RuntimeError(f"HTTP batch failed ({len(errs)}/{len(reqs)}): {errs[:2]}")

    ttfts = [r["ttft_ms"] for r in ok_res]
    tpots = [r["tpot_ms"] for r in ok_res]
    e2els = [r["e2el_ms"] for r in ok_res]
    max_itls = [r["max_itl_ms"] for r in ok_res]
    all_itls: List[float] = []
    tot_out = 0
    for r in ok_res:
        all_itls.extend(r["itls_ms"])
        tot_out += r["out_tokens"]
    agg_tok_s = tot_out / wall_s if wall_s > 0 else 0.0
    return {
        "concurrency": len(reqs),
        "total_out_tokens": tot_out,
        "wall_s": round(wall_s, 4),
        "agg_tok_per_s": round(agg_tok_s, 2),
        "ttft_p50_ms": round(pct(ttfts, 50.0), 2),
        "ttft_p99_ms": round(pct(ttfts, 99.0), 2),
        "tpot_p50_ms": round(pct(tpots, 50.0), 2),
        "tpot_p99_ms": round(pct(tpots, 99.0), 2),
        "e2el_p50_ms": round(pct(e2els, 50.0), 2),
        "e2el_p99_ms": round(pct(e2els, 99.0), 2),
        "itl_p50_ms": round(pct(all_itls, 50.0), 2),
        "itl_p99_ms": round(pct(all_itls, 99.0), 2),
        "itl_p999_ms": round(pct(all_itls, 99.9), 2),
        "req_max_itl_p50_ms": round(pct(max_itls, 50.0), 2),
        "req_max_itl_max_ms": round(max(max_itls) if max_itls else 0.0, 2),
        "texts": [r["text"] for r in ok_res],
    }


async def wait_health(host: str, port: int, proc: subprocess.Popen, timeout_s: float = 420.0) -> float:
    """Polls GET /health until HTTP 200, returning elapsed boot seconds."""
    t0 = time.perf_counter()
    deadline = t0 + timeout_s
    while time.perf_counter() < deadline:
        if proc.poll() is not None:
            raise RuntimeError(f"Server process exited prematurely with code {proc.returncode}")
        try:
            st, _ = await http_get(host, port, "/health", timeout=2.0)
            if st == 200:
                return round(time.perf_counter() - t0, 2)
        except Exception:
            pass
        await asyncio.sleep(0.25)
    raise TimeoutError(f"Server did not become healthy on {host}:{port} within {timeout_s}s")


def stop_process_group(proc: subprocess.Popen, stop_file: Optional[str] = None) -> None:
    """Gracefully stops server (via stop_file if provided) then terminates process group."""
    if stop_file:
        try:
            with open(stop_file, "w") as f:
                f.write("stop\n")
            for _ in range(100):
                if proc.poll() is not None:
                    break
                time.sleep(0.2)
        except Exception:
            pass
    if proc.poll() is None:
        try:
            os.killpg(proc.pid, signal.SIGTERM)
        except Exception:
            pass
        for _ in range(30):
            if proc.poll() is not None:
                break
            time.sleep(0.2)
    if proc.poll() is None:
        try:
            os.killpg(proc.pid, signal.SIGKILL)
        except Exception:
            pass
        try:
            proc.wait(timeout=10)
        except Exception:
            pass
    wait_gpus_idle("0,1,2,3", timeout_s=45.0)


async def benchmark_engine(
    name: str,
    cmd: List[str],
    env: Dict[str, str],
    host: str,
    port: int,
    model_id: str,
    log_path: str,
    trials: int = 3,
    stop_file: Optional[str] = None,
) -> Dict[str, Any]:
    """Boots one live HTTP engine, runs warmup + N trials across all 3 workloads, and cleans up."""
    print(f"\n=== [{name}] Starting live 4x A100 HTTP server on {host}:{port} ===", flush=True)
    log_f = open(log_path, "w")
    proc = subprocess.Popen(
        cmd,
        env=env,
        stdout=log_f,
        stderr=subprocess.STDOUT,
        start_new_session=True,
    )
    try:
        cold_start_s = await wait_health(host, port, proc, timeout_s=480.0)
        print(f"  [{name}] Healthy in {cold_start_s:.2f}s!", flush=True)

        q_prompt = "The capital of France is"
        q_res = await stream_completion(host, port, model_id, q_prompt, 24, ignore_eos=False)
        if not q_res.get("ok"):
            raise RuntimeError(f"[{name}] quality probe failed: {q_res}")
        sample_text = q_res["text"]
        print(f"  [{name}] Quality check: {q_prompt!r} -> {sample_text!r}", flush=True)

        wu = build_workloads(99)
        await run_batch(host, port, model_id, wu["http_c1_interactive"], ignore_eos=True)
        await run_batch(host, port, model_id, wu["shared_sys_prime"], ignore_eos=True)
        await run_batch(host, port, model_id, wu["http_c8_prefix_cache"], ignore_eos=True)

        peak_vram_gib = query_gpu_mem_gib("0,1,2,3")

        wl_names = ["http_c1_interactive", "http_c8_prefix_cache", "http_c32_saturated"]
        raw_trials: Dict[str, List[Dict[str, Any]]] = {w: [] for w in wl_names}
        trial0_texts: Dict[str, List[str]] = {}

        for t in range(trials):
            wls = build_workloads(t)
            await run_batch(host, port, model_id, wls["shared_sys_prime"], ignore_eos=True)
            for w in wl_names:
                res = await run_batch(host, port, model_id, wls[w], ignore_eos=True)
                peak_vram_gib = max(peak_vram_gib, query_gpu_mem_gib("0,1,2,3"))
                if t == 0:
                    trial0_texts[w] = res["texts"]
                res_slim = {k: v for k, v in res.items() if k != "texts"}
                raw_trials[w].append(res_slim)
                print(
                    f"  [{name}] trial={t + 1}/{trials} {w}: "
                    f"TTFT p50={res['ttft_p50_ms']}ms p99={res['ttft_p99_ms']}ms | "
                    f"TPOT p50={res['tpot_p50_ms']}ms | E2EL p50={res['e2el_p50_ms']}ms | "
                    f"ITL p50={res['itl_p50_ms']}ms p99={res['itl_p99_ms']}ms p99.9={res['itl_p999_ms']}ms | "
                    f"reqMaxITL p50={res['req_max_itl_p50_ms']}ms max={res['req_max_itl_max_ms']}ms | "
                    f"agg={res['agg_tok_per_s']} tok/s (wall={res['wall_s']}s)",
                    flush=True,
                )

        metrics_txt = ""
        if name == "alien_ml":
            st, body = await http_get(host, port, "/metrics", timeout=10.0)
            if st == 200:
                metrics_txt = body
        sglang_srv_args: Dict[str, Any] = {}
        if name == "sglang":
            st_si, body_si = await http_get(host, port, "/server_info", timeout=10.0)
            if st_si == 200:
                try:
                    raw_si = json.loads(body_si)
                    keep_keys = [
                        "disable_cuda_graph", "disable_decode_cuda_graph", "disable_prefill_cuda_graph",
                        "cuda_graph_backend_decode", "cuda_graph_backend_prefill",
                        "cuda_graph_max_bs_decode", "cuda_graph_max_bs_prefill",
                        "chunked_prefill_size", "disable_radix_cache",
                        "attention_backend", "prefill_attention_backend", "decode_attention_backend",
                        "sampling_backend", "quantization", "tp_size", "context_length",
                        "mem_fraction_static",
                    ]
                    sglang_srv_args = {k: raw_si[k] for k in keep_keys if k in raw_si}
                    print(f"  [sglang] Effective server_args: {sglang_srv_args}", flush=True)
                except Exception as exc:
                    print(f"  [sglang] WARN: /server_info parse failed: {exc}", flush=True)

        summary_wl: Dict[str, Any] = {}
        for w in wl_names:
            ts = raw_trials[w]
            summary_wl[w] = {
                "ttft_p50_ms": round(med3([x["ttft_p50_ms"] for x in ts]), 2),
                "ttft_p99_ms": round(med3([x["ttft_p99_ms"] for x in ts]), 2),
                "tpot_p50_ms": round(med3([x["tpot_p50_ms"] for x in ts]), 2),
                "tpot_p99_ms": round(med3([x["tpot_p99_ms"] for x in ts]), 2),
                "e2el_p50_ms": round(med3([x["e2el_p50_ms"] for x in ts]), 2),
                "e2el_p99_ms": round(med3([x["e2el_p99_ms"] for x in ts]), 2),
                "itl_p50_ms": round(med3([x["itl_p50_ms"] for x in ts]), 2),
                "itl_p99_ms": round(med3([x["itl_p99_ms"] for x in ts]), 2),
                "itl_p999_ms": round(med3([x["itl_p999_ms"] for x in ts]), 2),
                "req_max_itl_p50_ms": round(med3([x["req_max_itl_p50_ms"] for x in ts]), 2),
                "req_max_itl_max_ms": round(med3([x["req_max_itl_max_ms"] for x in ts]), 2),
                "agg_tok_per_s": round(med3([x["agg_tok_per_s"] for x in ts]), 2),
                "wall_s": round(med3([x["wall_s"] for x in ts]), 4),
                "reps_agg_tok_per_s": [x["agg_tok_per_s"] for x in ts],
                "reps_ttft_p50_ms": [x["ttft_p50_ms"] for x in ts],
                "reps_ttft_p99_ms": [x["ttft_p99_ms"] for x in ts],
                "reps_tpot_p50_ms": [x["tpot_p50_ms"] for x in ts],
                "reps_tpot_p99_ms": [x["tpot_p99_ms"] for x in ts],
                "reps_e2el_p50_ms": [x["e2el_p50_ms"] for x in ts],
                "reps_e2el_p99_ms": [x["e2el_p99_ms"] for x in ts],
                "reps_itl_p50_ms": [x["itl_p50_ms"] for x in ts],
                "reps_itl_p99_ms": [x["itl_p99_ms"] for x in ts],
                "reps_itl_p999_ms": [x["itl_p999_ms"] for x in ts],
                "reps_req_max_itl_p50_ms": [x["req_max_itl_p50_ms"] for x in ts],
                "reps_req_max_itl_max_ms": [x["req_max_itl_max_ms"] for x in ts],
            }

        return {
            "cold_start_s": cold_start_s,
            "peak_vram_gib_per_gpu": round(peak_vram_gib, 4),
            "sample_prompt": q_prompt,
            "sample_generated_text": sample_text,
            "trial0_texts": trial0_texts,
            "workloads": summary_wl,
            "metrics_snapshot": metrics_txt,
            "sglang_effective_server_args": sglang_srv_args,
        }
    finally:
        stop_process_group(proc, stop_file=stop_file)
        log_f.close()


def parse_alien_shutdown(log_path: str) -> Dict[str, Any]:
    """Parses ALIEN_TP4_SERVE_READY and ALIEN_TP4_SERVE_SHUTDOWN lines from Alien server log."""
    info: Dict[str, Any] = {"active_handles": -1, "leak_ok": False, "nccl_version": "unknown"}
    try:
        txt = open(log_path).read()
        m_nccl = re.search(r"nccl=(\S+)", txt)
        if m_nccl:
            raw = m_nccl.group(1)
            if raw.isdigit() and len(raw) == 5:
                v = int(raw)
                info["nccl_version"] = f"{v // 10000}.{(v % 10000) // 100}.{v % 100}"
            else:
                info["nccl_version"] = raw
        m_sh = re.search(r"ALIEN_TP4_SERVE_SHUTDOWN leak_ok=(\w+) active_handles=(\d+)", txt)
        if m_sh:
            info["leak_ok"] = m_sh.group(1) == "true"
            info["active_handles"] = int(m_sh.group(2))
    except Exception:
        pass
    return info


def probe_py_versions(py_bin: str, mod_name: str, extra_env: Dict[str, str]) -> Dict[str, str]:
    """Queries exact module, torch, and nccl versions from a Python venv."""
    env = os.environ.copy()
    env.update(extra_env)
    code = (
        f"import {mod_name}, torch, json; "
        f"nv = torch.cuda.nccl.version(); "
        f"print(json.dumps({{'ver': {mod_name}.__version__, 'torch': torch.__version__, "
        f"'nccl': f'{{nv[0]}}.{{nv[1]}}.{{nv[2]}}'}}))"
    )
    out = subprocess.check_output([py_bin, "-c", code], env=env, text=True, timeout=30)
    for ln in reversed(out.strip().splitlines()):
        if ln.startswith("{"):
            return json.loads(ln)
    return {"ver": "unknown", "torch": "unknown", "nccl": "unknown"}


def compare_text_lists(xs: List[str], ys: List[str]) -> Dict[str, Any]:
    """Computes exact full-text match and 64-char prefix match counts between two prompt batches."""
    n = min(len(xs), len(ys))
    exact = 0
    pfx64 = 0
    for a, b in zip(xs[:n], ys[:n]):
        if a == b:
            exact += 1
        if a[:64] == b[:64]:
            pfx64 += 1
    return {"total": n, "exact_match": exact, "prefix_64char_match": pfx64}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ckpt-dir", default="/tmp/ckpts/llama3_3_70b_awq_int4")
    parser.add_argument("--alien-bin", required=True, help="Compiled native ACR Alien TP4 server ELF")
    parser.add_argument("--rt-bin", required=True, help="Compiled alien-ml-rt CUDA daemon binary")
    parser.add_argument("--vllm-python", default="/tmp/w7_oss_baselines/vllm_venv/bin/python")
    parser.add_argument("--sglang-python", default="/tmp/w7_oss_baselines/sglang_venv/bin/python")
    parser.add_argument("--repo-root", default=".")
    parser.add_argument("--out-json", required=True)
    parser.add_argument("--trials", type=int, default=3)
    parser.add_argument("--engines", default="alien_ml,vllm,sglang")
    parser.add_argument("--base-port", type=int, default=30910)
    parser.add_argument("--alien-tmax", type=int, default=2048)
    parser.add_argument("--alien-chunk", type=int, default=2048)
    parser.add_argument("--alien-mix-budget", type=int, default=128)
    parser.add_argument("--alien-pf-mode", default="aged-srpf")
    parser.add_argument("--alien-pf-win", type=int, default=12)
    parser.add_argument("--alien-no-dense-prefill", action="store_true")
    parser.add_argument("--vllm-max-batched-tokens", type=int, default=2048)
    parser.add_argument("--sglang-chunked-prefill-size", type=int, default=2048)
    parser.add_argument("--sglang-attn-backend", default="", help="Empty = SGLang native default (flashinfer)")
    parser.add_argument("--sglang-sampling-backend", default="", help="Empty = SGLang native default")
    args = parser.parse_args()

    engines_req = [e.strip() for e in args.engines.split(",") if e.strip()]
    tmpdir = tempfile.mkdtemp(prefix="msl13_serve_")
    try:
        return _run_shootout(args, engines_req, tmpdir)
    finally:
        shutil.rmtree(tmpdir, ignore_errors=True)


def _run_shootout(args: argparse.Namespace, engines_req: List[str], tmpdir: str) -> int:
    """Runs all requested engines using tmpdir for ephemeral server logs/stop files."""

    nccl_dir = subprocess.check_output(
        ["/usr/bin/python3", "-c", "import os, nvidia.nccl; print(os.path.join(nvidia.nccl.__path__[0], 'lib'))"],
        text=True,
    ).strip()
    cublas_dir = subprocess.check_output(
        ["/usr/bin/python3", "-c", "import os, nvidia.cublas; print(os.path.join(nvidia.cublas.__path__[0], 'lib'))"],
        text=True,
    ).strip()

    vllm_cu13 = os.path.join(os.path.dirname(os.path.dirname(args.vllm_python)), "lib/python3.12/site-packages/nvidia/cu13/lib")
    sgl_cu13 = os.path.join(os.path.dirname(os.path.dirname(args.sglang_python)), "lib/python3.12/site-packages/nvidia/cu13/lib")

    vllm_ver = probe_py_versions(args.vllm_python, "vllm", {"LD_PRELOAD": f"{vllm_cu13}/libcublasLt.so.13:{vllm_cu13}/libcublas.so.13"})
    sgl_ver = probe_py_versions(args.sglang_python, "sglang", {"LD_PRELOAD": f"{sgl_cu13}/libcublasLt.so.13:{sgl_cu13}/libcublas.so.13"})

    engine_results: Dict[str, Any] = {}
    alien_shutdown: Dict[str, Any] = {}
    launch_flags: Dict[str, List[str]] = {}
    dense_prefill_on = not args.alien_no_dense_prefill

    if "alien_ml" in engines_req:
        port = args.base_port
        stop_file = os.path.join(tmpdir, "alien_stop")
        log_path = os.path.join(tmpdir, "alien.log")
        cmd = [
            args.alien_bin, "--call", "main", "--",
            "--ckpt-dir", args.ckpt_dir,
            "--rt-bin", args.rt_bin,
            "--model-name", args.ckpt_dir,
            "--port", str(port),
            "--dist-port", str(port + 100),
            "--max-seqs", "64",
            "--max-ctx", "4096",
            "--nblocks", "2048",
            "--tmax", str(args.alien_tmax),
            "--chunk", str(args.alien_chunk),
            "--mix-budget", str(args.alien_mix_budget),
            "--pf-mode", args.alien_pf_mode,
            "--pf-win", str(args.alien_pf_win),
            "--stop-file", stop_file,
        ]
        if not dense_prefill_on:
            cmd.append("--no-dense-prefill")
        bkts = ",".join(
            str(b)
            for b in [1, 2, 4, 8, 16, 32, 48, 64, 80, 96, 112, 128, 160, 192, 256, 384, 512, 544, 576, 640, 768, 1024, 1536, 2048]
            if b <= args.alien_tmax
        )
        cg_bkts = ",".join(str(b) for b in [1, 2, 4, 8, 16, 32] if b <= args.alien_tmax)
        launch_flags["alien_ml"] = [
            "--max-seqs 64", "--max-ctx 4096", "--nblocks 2048",
            f"--tmax {args.alien_tmax}", f"--chunk {args.alien_chunk}",
            f"--mix-budget {args.alien_mix_budget}",
            f"--pf-mode {args.alien_pf_mode}", f"--pf-win {args.alien_pf_win}",
            f"scheduler=decode-first-chunked-prefill-{args.alien_pf_mode}",
            "prefix-cache=on",
            f"dense_prefill_bf16_cache={'on' if dense_prefill_on else 'off'}",
            f"buckets=({bkts})",
            f"graphs=bucketed({cg_bkts})",
            "dec-graphs=bucketed(1,2,4,8,12,16)",
            "dec-shm-dma-ar=ext_multi_1rpc(T=20..32)",
            "shm-dma-ar=ext_multi_1rpc(T>=48,W4:48..64,BF16:>=80)",
            "mb=2(T>=12)", "sharded-argmax=2KiB", "oneshot=1MiB",
        ]
        env = os.environ.copy()
        env["CUDA_VISIBLE_DEVICES"] = "0,1,2,3"
        env["NCCL_SHM_DISABLE"] = "0"
        env["ALIEN_ML_SHM"] = "0"
        env["LD_LIBRARY_PATH"] = f"{nccl_dir}:{cublas_dir}:/usr/local/cuda-12.8/lib64:{env.get('LD_LIBRARY_PATH', '')}"
        engine_results["alien_ml"] = asyncio.run(
            benchmark_engine("alien_ml", cmd, env, "127.0.0.1", port, args.ckpt_dir, log_path, args.trials, stop_file=stop_file)
        )
        alien_shutdown = parse_alien_shutdown(log_path)
        print(f"  [alien_ml] Shutdown audit: {alien_shutdown}", flush=True)

    if "vllm" in engines_req:
        port = args.base_port + 1
        log_path = os.path.join(tmpdir, "vllm.log")
        flags = [
            "--model", args.ckpt_dir,
            "--tensor-parallel-size", "4",
            "--enable-prefix-caching",
            "--enable-chunked-prefill",
            "--max-model-len", "4096",
            "--max-num-seqs", "64",
            "--max-num-batched-tokens", str(args.vllm_max_batched_tokens),
            "--gpu-memory-utilization", "0.90",
            "--disable-log-requests",
            "--host", "127.0.0.1",
            "--port", str(port),
        ]
        launch_flags["vllm"] = [f for f in flags if not f.startswith("/tmp/") and f != str(port)]
        cmd = [args.vllm_python, "-m", "vllm.entrypoints.openai.api_server"] + flags
        env = os.environ.copy()
        env["CUDA_VISIBLE_DEVICES"] = "0,1,2,3"
        env["NCCL_SHM_DISABLE"] = "0"
        env["HF_HUB_OFFLINE"] = "1"
        env["TRANSFORMERS_OFFLINE"] = "1"
        env["VLLM_NO_USAGE_STATS"] = "1"
        env["DO_NOT_TRACK"] = "1"
        env["TOKENIZERS_PARALLELISM"] = "false"
        env["VLLM_CACHE_ROOT"] = "/tmp/w7_oss_baselines/vllm_cache"
        env["VLLM_USE_FLASHINFER_SAMPLER"] = "0"
        env["LD_PRELOAD"] = f"{vllm_cu13}/libcublasLt.so.13:{vllm_cu13}/libcublas.so.13"
        engine_results["vllm"] = asyncio.run(
            benchmark_engine("vllm", cmd, env, "127.0.0.1", port, args.ckpt_dir, log_path, args.trials)
        )

    if "sglang" in engines_req:
        port = args.base_port + 2
        log_path = os.path.join(tmpdir, "sglang.log")
        flags = [
            "--model-path", args.ckpt_dir,
            "--tp-size", "4",
            "--context-length", "4096",
            "--mem-fraction-static", "0.85",
            "--cuda-graph-max-bs-decode", "64",
            "--chunked-prefill-size", str(args.sglang_chunked_prefill_size),
            "--host", "127.0.0.1",
            "--port", str(port),
        ]
        if args.sglang_attn_backend:
            flags.extend(["--attention-backend", args.sglang_attn_backend])
        if args.sglang_sampling_backend:
            flags.extend(["--sampling-backend", args.sglang_sampling_backend])
        launch_flags["sglang"] = [f for f in flags if not f.startswith("/tmp/") and f != str(port)]
        cmd = [args.sglang_python, "-m", "sglang.launch_server"] + flags
        env = os.environ.copy()
        env["CUDA_VISIBLE_DEVICES"] = "0,1,2,3"
        env["NCCL_SHM_DISABLE"] = "0"
        env["HF_HUB_OFFLINE"] = "1"
        env["TRANSFORMERS_OFFLINE"] = "1"
        env["TOKENIZERS_PARALLELISM"] = "false"
        env["SGLANG_DISABLE_REQUEST_LOGGING"] = "1"
        env["CUDA_HOME"] = "/tmp/w7_oss_baselines/cu130_wheels/nvidia/cu13"
        env["PATH"] = f"/tmp/w7_oss_baselines/cu130_wheels/nvidia/cu13/bin:{env.get('PATH', '')}"
        env["LD_PRELOAD"] = f"{sgl_cu13}/libcublasLt.so.13:{sgl_cu13}/libcublas.so.13"
        engine_results["sglang"] = asyncio.run(
            benchmark_engine("sglang", cmd, env, "127.0.0.1", port, args.ckpt_dir, log_path, args.trials)
        )

    comparisons: Dict[str, Any] = {}
    wl_names = ["http_c1_interactive", "http_c8_prefix_cache", "http_c32_saturated"]
    if "alien_ml" in engine_results:
        a = engine_results["alien_ml"]
        for wl in wl_names:
            aw = a["workloads"][wl]
            row: Dict[str, Any] = {"alien_ml": aw}
            for rival in ["vllm", "sglang"]:
                if rival in engine_results:
                    rv = engine_results[rival]["workloads"][wl]
                    row[rival] = rv
                    row[f"speedup_agg_tok_s_vs_{rival}"] = round(aw["agg_tok_per_s"] / max(rv["agg_tok_per_s"], 1e-6), 2)
                    row[f"speedup_ttft_p50_vs_{rival}"] = round(rv["ttft_p50_ms"] / max(aw["ttft_p50_ms"], 1e-6), 2)
                    row[f"speedup_tpot_p50_vs_{rival}"] = round(rv["tpot_p50_ms"] / max(aw["tpot_p50_ms"], 1e-6), 2)
                    row[f"speedup_e2el_p50_vs_{rival}"] = round(rv["e2el_p50_ms"] / max(aw["e2el_p50_ms"], 1e-6), 2)
                    row[f"speedup_itl_p50_vs_{rival}"] = round(rv["itl_p50_ms"] / max(aw["itl_p50_ms"], 1e-6), 2)
                    row[f"speedup_itl_p99_vs_{rival}"] = round(rv["itl_p99_ms"] / max(aw["itl_p99_ms"], 1e-6), 2)
                    row[f"speedup_req_max_itl_p50_vs_{rival}"] = round(
                        rv["req_max_itl_p50_ms"] / max(aw["req_max_itl_p50_ms"], 1e-6), 2
                    )
            comparisons[wl] = row

    cold_cmp: Dict[str, Any] = {}
    for eng in ["alien_ml", "vllm", "sglang"]:
        if eng in engine_results:
            cold_cmp[eng] = {
                "cold_start_s": engine_results[eng]["cold_start_s"],
                "peak_vram_gib_per_gpu": engine_results[eng]["peak_vram_gib_per_gpu"],
            }
    if "alien_ml" in engine_results:
        a_cs = engine_results["alien_ml"]["cold_start_s"]
        for rival in ["vllm", "sglang"]:
            if rival in engine_results:
                cold_cmp[f"cold_start_speedup_vs_{rival}"] = round(engine_results[rival]["cold_start_s"] / max(a_cs, 0.01), 2)

    parity: Dict[str, Any] = {
        "sample_prompt": "The capital of France is",
        "alien_active_handles": alien_shutdown.get("active_handles", -1),
        "alien_leak_ok": alien_shutdown.get("leak_ok", False),
    }
    for eng in ["alien_ml", "vllm", "sglang"]:
        if eng in engine_results:
            parity[f"{eng}_sample_text"] = engine_results[eng]["sample_generated_text"]

    # Cross-engine greedy output agreement across all 41 trial-0 prompts (100% honest reporting)
    prompt_match: Dict[str, Any] = {}
    pairs = [("alien_ml", "vllm"), ("alien_ml", "sglang"), ("vllm", "sglang")]
    for e1, e2 in pairs:
        if e1 in engine_results and e2 in engine_results:
            pk = f"{e1}_vs_{e2}"
            per_wl: Dict[str, Any] = {}
            tot_n, tot_ex, tot_p64 = 0, 0, 0
            for wl in wl_names:
                c = compare_text_lists(
                    engine_results[e1]["trial0_texts"].get(wl, []),
                    engine_results[e2]["trial0_texts"].get(wl, []),
                )
                per_wl[wl] = c
                tot_n += c["total"]
                tot_ex += c["exact_match"]
                tot_p64 += c["prefix_64char_match"]
            per_wl["all_41_prompts"] = {
                "total": tot_n,
                "exact_match": tot_ex,
                "prefix_64char_match": tot_p64,
            }
            prompt_match[pk] = per_wl
    parity["workload_greedy_match"] = prompt_match

    sha: Dict[str, str] = {}
    for rel in [
        "bench/ml/msl/bench_msl_4gpu_live_serving_oss.aln",
        "bench/ml/msl/bench_msl_4gpu_live_serving_oss.py",
        "tests/ml/m15_msl_4gpu_live_serving_oss_parity_test.aln",
    ]:
        fp = os.path.join(args.repo_root, rel)
        if os.path.isfile(fp):
            sha[rel] = file_sha256(fp)

    prec_str = (
        "W4A16_AWQ_with_BF16_prefill_cache (Alien-ML: pure 4-bit AWQ across all pure decode T<=32 and "
        "W4 mixed T=48..64 + GPU-dequantized BF16 prefill weight cache at T>=80; vLLM & SGLang: "
        "AutoAWQ Marlin W4A16); BF16/FP16 activations & KV cache"
        if dense_prefill_on
        else "W4A16 g128 asymmetric AutoAWQ weights (pure 4-bit AWQ across all 3 engines), BF16/FP16 activations & KV cache"
    )

    out = {
        "meta": {
            "benchmark": "MSL-13: 4x A100-SXM4-80GB (PCIe-only) Live Concurrent HTTP/SSE Serving Shootout vs vLLM 0.34.0 & SGLang 1.0.0",
            "gpu": "NVIDIA A100-SXM4-80GB (PCIe-only, no NVLink)",
            "world": 4,
            "interconnect": "PCIe/SHM (NCCL_SHM_DISABLE=0 on all 3 engines)",
            "nccl_shm_disable": 0,
            "checkpoint": "Llama-3.3-70B-Instruct AutoAWQ W4A16 g128 (identical safetensors weights across all 3 engines)",
            "precision": prec_str,
            "alien_dense_prefill_bf16_cache": dense_prefill_on,
            "versions": {
                "alien_ml_nccl": alien_shutdown.get("nccl_version", "2.27.3"),
                "vllm": vllm_ver["ver"],
                "vllm_torch": vllm_ver["torch"],
                "vllm_nccl": vllm_ver["nccl"],
                "sglang": sgl_ver["ver"],
                "sglang_torch": sgl_ver["torch"],
                "sglang_nccl": sgl_ver["nccl"],
            },
            "launch_flags": launch_flags,
            "sglang_effective_server_args": engine_results.get("sglang", {}).get("sglang_effective_server_args", {}),
            "protocol": {
                "endpoint": "POST /v1/completions (stream=true, stream_options.include_usage=true, temperature=0, ignore_eos=true for timed workloads; ignore_eos=false for quality check)",
                "cold_start_protocol": "Full process launch to GET /health 200 (model weight load + CUDA Graph capture) with warm on-disk JIT/torch.compile caches across all engines",
                "trials": args.trials,
                "max_tokens": 128,
                "workloads": [
                    "http_c1_interactive (C=1, ~512-tok prompt, 128 output tokens)",
                    "http_c8_prefix_cache (C=8, ~512-tok shared system prompt + ~64-tok unique user question, 128 output tokens)",
                    "http_c32_saturated (C=32, mixed 128..512-tok unique prompts, 128 output tokens)",
                ],
            },
            "script_sha256": sha,
        },
        "cold_start_and_memory": cold_cmp,
        "parity": parity,
        "results": comparisons,
    }

    with open(args.out_json, "w") as f:
        json.dump(out, f, indent=2)
        f.write("\n")
    print(f"\nWrote MSL-13 results to {args.out_json}", flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
