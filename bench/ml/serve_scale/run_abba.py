#!/usr/bin/env python3
"""
Gate B N=5 Paired ABBA Benchmark Orchestrator & Statistics Runner for AlienServe-Scale.

Launches vLLM 0.35.0, SGLang 1.0.0, and AlienServe-Scale in strict N=5 interleaved
A-B-B-A blocks on 2x NVIDIA PG509-210, verifies idle GPUs before every launch,
invokes the compiled Pure-Alien HTTP/SSE driver (bench_scale.aln), enforces strict
equal-work gates (ignore_eos=true, 100% exact 128 completion tokens, error_rate==0%,
identical prompt token counts), computes exact paired block-difference 95% t-CIs
(df=N-1, df=4 for N=5), and saves structured JSON + bullet-list report (zero tables,
zero em dashes).
"""
import argparse
from decimal import Decimal, InvalidOperation
from fractions import Fraction
import hashlib
import json
import math
import os
import random
import re
import shutil
import signal
import socket
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request
from pathlib import Path
from typing import Optional

from transformers import AutoTokenizer

# ============================================================================
# Configurable Paths & Baseline CLI Commands (repo-relative + env overrides)
# ============================================================================
ALIEN_ROOT = os.environ.get("ALIEN_ROOT", str(Path(__file__).resolve().parents[3]))
SCALE_ROOT = os.environ.get("ALIEN_SERVE_SCALE_ROOT", str(Path(ALIEN_ROOT).parent))
ALIEN_COMPILER = os.environ.get("ALIEN_COMPILER", os.path.join(ALIEN_ROOT, "build", "alien"))
ALIEN_LIB_DIR = os.environ.get("ALIEN_LIB_DIR", os.path.join(ALIEN_ROOT, "lib"))
CUDA_HOME = os.environ.get("CUDA_HOME", "/usr/local/cuda")

VLLM_BIN = os.environ.get(
    "ALIEN_SERVE_VLLM_BIN",
    shutil.which("vllm") or os.path.join(SCALE_ROOT, "venv_vllm", "bin", "vllm"),
)
SGLANG_PYTHON = os.environ.get(
    "ALIEN_SERVE_SGLANG_PYTHON",
    os.path.join(SCALE_ROOT, "venv_sglang", "bin", "python"),
)
SGLANG_VENV_BIN = os.path.dirname(SGLANG_PYTHON)
ALIEN_SERVE_BIN = os.environ.get(
    "ALIEN_SERVE_BIN",
    os.path.join(ALIEN_ROOT, "ext", "ml", "serve", "build", "alien-serve-stripped"),
)

BENCH_ALN_SRC = os.path.join(ALIEN_ROOT, "bench", "ml", "serve_scale", "bench_scale.aln")
DEFAULT_BENCH_BIN = os.environ.get("ALIEN_SERVE_BENCH_BIN", "/tmp/alien_serve_bench_scale")
DEFAULT_MODELS_DIR = os.environ.get("ALIEN_SERVE_MODELS", os.path.join(ALIEN_ROOT, "models"))

# Exact two-tailed 95% Student's t critical values t_{0.975, df}
T_CRIT_95 = {
    1: 12.706204736432095,
    2: 4.302652729911275,
    3: 3.182446305284263,
    4: 2.7764451051977987,
    5: 2.5705818366147395,
    6: 2.4469118487916806,
    7: 2.3646242510102993,
    8: 2.3060041350333704,
    9: 2.2621571627409915,
    10: 2.2281388519649385,
    14: 2.1447866879169273,
    19: 2.093024054408263,
    29: 2.045229642132703,
}

# Direction map: True = higher is better, False = lower is better
METRIC_HIGHER_IS_BETTER = {
    "out_tok_s": True,
    "qps": True,
    "ttft_p50_ms": False,
    "ttft_p99_ms": False,
    "tpot_p50_ms": False,
    "tpot_p99_ms": False,
    "chunk_tpot_p50_ms": False,
    "chunk_tpot_p99_ms": False,
    "models_200_ms": False,
    "first_token_ms": False,
    "peak_rss_mb": False,
    "peak_pss_mb": False,
    "peak_vmhwm_mb": False,
}

ALL_WORKLOADS = ["W1", "W2_c16", "W2_c64", "W2_c128", "W3", "W4", "W5_stoch"]


def sha256_file(path):
    if not path or not os.path.isfile(path):
        return None
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for ch in iter(lambda: f.read(1 << 20), b""):
            h.update(ch)
    return h.hexdigest()


# ============================================================================
# Compile Pure-Alien Driver (bench_scale.aln)
# ============================================================================
def ensure_bench_binary(bench_bin):
    need_build = not os.path.isfile(bench_bin)
    if not need_build:
        src_mt = os.path.getmtime(BENCH_ALN_SRC)
        bin_mt = os.path.getmtime(bench_bin)
        if src_mt > bin_mt:
            need_build = True
    if need_build:
        os.makedirs(os.path.dirname(os.path.abspath(bench_bin)), exist_ok=True)
        cmd = [
            ALIEN_COMPILER,
            "--acr",
            "--lib-dir", ALIEN_LIB_DIR,
            "--file", BENCH_ALN_SRC,
            "-O2",
            "--out-elf", bench_bin,
        ]
        print(f"[build] Compiling Pure-Alien driver: {' '.join(cmd)}")
        subprocess.run(cmd, check=True)
    return bench_bin


# ============================================================================
# Deterministic Tokenized Prompt Corpus Builder (Identical Across All 3 Engines)
# ============================================================================
def build_prompt_corpus(model_dir, out_path, w4_n=256):
    tok = AutoTokenizer.from_pretrained(model_dir)
    rng = random.Random(20261218)
    topics = [
        "distributed consensus protocols and Raft state machine replication",
        "GPU memory hierarchies, HBM2e bandwidth saturation, and Tensor Core MMA pipelines",
        "BPE tokenization, Unicode normalization, and zero-copy streaming HTTP/SSE parsers",
        "continuous batching, paged KV caches, and Radix prefix trees with LRU eviction",
        "quantized W4A16 inference, group-wise FP16 scales, and zero-point dequantization",
        "Linux epoll event loops, green actors, and deterministic tail-latency scheduling",
        "transformer rotary position embeddings, grouped-query attention, and FlashDecoding",
        "CUDA graph capture, two-microbatch overlap, and peer DMA collectives",
    ]

    def make_prompt(target_tokens, seed_idx, nonce_tag):
        txt = f"[{nonce_tag} req-{seed_idx}] Analyze the systems engineering of {topics[seed_idx % len(topics)]}. "
        sentences = [
            f"Design dimension {k} examines memory traffic, L2 residency, warp occupancy, and latency variance under load #{(seed_idx * 31 + k) % 997}. "
            for k in range(220)
        ]
        tag_seed = int(hashlib.sha256(nonce_tag.encode("utf-8")).hexdigest()[:8], 16)
        rng_local = random.Random(seed_idx * 1337 + tag_seed)
        rng_local.shuffle(sentences)
        ids = tok.encode(txt)
        for s in sentences:
            if len(ids) >= target_tokens:
                break
            txt += s
            ids = tok.encode(txt)
        return tok.decode(ids[:target_tokens], skip_special_tokens=True)

    shared_prefix = make_prompt(2048, 9999, "W3-SHARED-SYS")
    corpus = {
        "W1": [make_prompt(512, i, "W1-COLD") for i in range(6)],
        "W2_c16": [make_prompt(rng.randint(256, 768), i, "W2-C16") for i in range(48)],
        "W2_c64": [make_prompt(rng.randint(256, 768), i, "W2-C64") for i in range(128)],
        "W2_c128": [make_prompt(rng.randint(256, 768), i, "W2-C128") for i in range(192)],
        "W3_prime": shared_prefix + "\nUser query: " + make_prompt(128, 4999, "W3-PRIME"),
        "W3": [shared_prefix + "\nUser query: " + make_prompt(128, 5000 + i, f"W3-Q{i}") for i in range(128)],
        "W4": [make_prompt(rng.randint(256, 768), i, "W4-POISSON") for i in range(w4_n)],
        "W5_stoch": [make_prompt(rng.randint(256, 768), i, "W5-STOCH") for i in range(64)],
    }

    expected_prompt_avg = {}
    for k in ALL_WORKLOADS:
        lens = [len(tok.encode(p)) for p in corpus[k]]
        total = int(sum(lens))
        count = int(len(lens))
        expected_prompt_avg[k] = {
            "sum_tokens": total,
            "num_reqs": count,
            "ref_avg_prompt_tokens": float(total) / float(max(1, count)),
        }

    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    with open(out_path, "w") as f:
        json.dump(corpus, f)
    corpus_sha = sha256_file(out_path)
    return out_path, corpus_sha, expected_prompt_avg


# ============================================================================
# GPU Idle Check & Engine Launch / Teardown
# ============================================================================
def query_gpu_state():
    apps_out = subprocess.check_output(
        ["nvidia-smi", "--query-compute-apps=pid,used_memory", "--format=csv,noheader"],
        text=True,
        timeout=10,
    ).strip()
    apps = [ln.strip() for ln in apps_out.splitlines() if ln.strip()]
    gpu_out = subprocess.check_output(
        ["nvidia-smi", "--query-gpu=index,name,memory.used,memory.total,utilization.gpu", "--format=csv,noheader,nounits"],
        text=True,
        timeout=10,
    ).strip()
    gpus = []
    for ln in gpu_out.splitlines():
        parts = [p.strip() for p in ln.split(",")]
        if len(parts) >= 5:
            gpus.append({
                "index": int(parts[0]),
                "name": parts[1],
                "mem_used_mb": int(parts[2]),
                "mem_total_mb": int(parts[3]),
                "util_pct": int(parts[4]),
            })
    return apps, gpus


def wait_for_idle_gpus(timeout_s=45, max_idle_mem_mb=512):
    deadline = time.monotonic() + timeout_s
    last_state = None
    while time.monotonic() < deadline:
        apps, gpus = query_gpu_state()
        last_state = (apps, gpus)
        if not apps and all(g["mem_used_mb"] <= max_idle_mem_mb and g["util_pct"] <= 5 for g in gpus[:2]):
            return gpus
        time.sleep(1.0)
    raise RuntimeError(f"GPUs failed to become idle within {timeout_s}s: {last_state}")


def build_engine_launch(engine_name, model_dir, port, alien_bin=ALIEN_SERVE_BIN):
    env = os.environ.copy()
    if engine_name == "vllm":
        cmd = [
            VLLM_BIN, "serve", model_dir,
            "--tensor-parallel-size", "2",
            "--gpu-memory-utilization", "0.90",
            "--max-model-len", "8192",
            "--max-num-seqs", "256",
            "--enable-prefix-caching",
            "--port", str(port),
        ]
        env["NCCL_SHM_DISABLE"] = "0"
        env["NCCL_DEBUG"] = "INFO"
        # vLLM 0.35.0 quirk: vllm/_C_stable_libtorch.abi3.so references cublasHgemm
        # without a DT_NEEDED entry, and torch loads libcublas lazily. Preload the venv's own
        # cuBLAS 13 if present (discovered relative to VLLM_BIN).
        vllm_venv = Path(VLLM_BIN).resolve().parent.parent
        cublas_matches = list(vllm_venv.glob("lib/python*/site-packages/nvidia/cu13/lib/libcublas.so.13"))
        if cublas_matches and cublas_matches[0].is_file():
            env["LD_PRELOAD"] = (str(cublas_matches[0]) + " " + env.get("LD_PRELOAD", "")).strip()
        # Strongest baseline config: expose CUDA toolkit on PATH so FlashInfer kernels stay active.
        env["CUDA_HOME"] = CUDA_HOME
        env["CPATH"] = f"{CUDA_HOME}/include"
        env["LIBRARY_PATH"] = f"{CUDA_HOME}/lib64"
        env["LD_LIBRARY_PATH"] = f"{CUDA_HOME}/lib64:{env.get('LD_LIBRARY_PATH', '')}".rstrip(":")
        env["PATH"] = f"{os.path.dirname(VLLM_BIN)}:{CUDA_HOME}/bin:{env.get('PATH', '')}"
        return cmd, env, None
    if engine_name == "sglang":
        cmd = [
            SGLANG_PYTHON, "-m", "sglang.launch_server",
            "--model-path", model_dir,
            "--tp", "2",
            "--mem-fraction-static", "0.90",
            "--context-length", "8192",
            "--max-running-requests", "256",
            "--port", str(port),
        ]
        env["CUDA_HOME"] = CUDA_HOME
        env["CPATH"] = f"{CUDA_HOME}/include"
        env["LIBRARY_PATH"] = f"{CUDA_HOME}/lib64"
        env["LD_LIBRARY_PATH"] = f"{CUDA_HOME}/lib64:{env.get('LD_LIBRARY_PATH', '')}".rstrip(":")
        env["PATH"] = f"{SGLANG_VENV_BIN}:{CUDA_HOME}/bin:{env.get('PATH', '')}"
        env["NCCL_SHM_DISABLE"] = "0"
        env["NCCL_DEBUG"] = "INFO"
        env["PYTHONUNBUFFERED"] = "1"
        return cmd, env, None
    if engine_name == "alien":
        cmd = [
            alien_bin,
            "--model", model_dir,
            "--tp", "2",
            "--gpu-mem-util-milli", "900",
            "--max-model-len", "8192",
            "--max-num-seqs", "256",
            "--max-num-batched-tokens", "4096",
            "--port", str(port),
        ]
        return cmd, env, alien_bin
    raise ValueError(f"Unknown engine: {engine_name}")


def probe_first_token_sse(host, port, payload_bytes, deadline, proc=None, engine_name="engine"):
    """Wall-clock-bounded raw-socket streaming SSE probe (M4).

    Uses raw bounded sock.recv() with sock.settimeout(max(0.05, deadline - time.monotonic()))
    BEFORE every recv() and checks `if time.monotonic() > deadline: break` AFTER every recv(),
    parsing HTTP headers, optional chunked transfer framing, and SSE lines incrementally in Python
    so a slow trickle SSE line progressing every 0.5 s can never exceed the deadline.
    """
    rem = deadline - time.monotonic()
    if rem <= 0.0:
        return None, "startup probe exceeded deadline"

    req_wire = (
        f"POST /v1/completions HTTP/1.1\r\n"
        f"Host: {host}:{port}\r\n"
        f"Content-Type: application/json\r\n"
        f"Connection: close\r\n"
        f"Content-Length: {len(payload_bytes)}\r\n"
        f"\r\n"
    ).encode("ascii") + payload_bytes

    first_tok_t = None
    last_err = None
    sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    try:
        sock.settimeout(max(0.05, deadline - time.monotonic()))
        sock.connect((host, port))
        sent = 0
        while sent < len(req_wire):
            rem = deadline - time.monotonic()
            if rem <= 0.0:
                return None, "startup probe exceeded deadline"
            sock.settimeout(max(0.05, rem))
            n = sock.send(req_wire[sent:])
            if time.monotonic() > deadline:
                return None, "startup probe exceeded deadline"
            if n <= 0:
                return None, "socket closed during request write"
            sent += n

        hdr_buf = bytearray()
        headers_done = False
        is_chunked = False
        chunk_buf = bytearray()
        chunk_rem = -1  # -1 = awaiting hex size line, >= 0 = data bytes remaining, -2 = awaiting CRLF
        line_buf = bytearray()
        saw_done = False

        def process_sse_bytes(data_bytes, now_t):
            nonlocal first_tok_t, last_err, saw_done
            if not data_bytes:
                return False
            line_buf.extend(data_bytes)
            while True:
                nl = line_buf.find(b"\n")
                if nl < 0:
                    return False
                raw_line = bytes(line_buf[:nl])
                del line_buf[: nl + 1]
                line = raw_line.decode("utf-8", errors="ignore").strip()
                if not line.startswith("data:"):
                    continue
                payload_s = line[5:].strip()
                if payload_s == "[DONE]":
                    saw_done = True
                    return True
                try:
                    obj = json.loads(payload_s)
                except Exception:
                    continue
                if isinstance(obj, dict) and "error" in obj:
                    last_err = f"SSE error: {obj['error']}"
                    first_tok_t = None
                    return True
                chs = obj.get("choices", []) if isinstance(obj, dict) else []
                tok_txt = ""
                if chs and isinstance(chs[0], dict):
                    tok_txt = chs[0].get("text") or (chs[0].get("delta") or {}).get("content") or ""
                if isinstance(tok_txt, str) and len(tok_txt) > 0:
                    if first_tok_t is None:
                        first_tok_t = now_t
                    return True
            return False

        def drain_chunked(now_t):
            nonlocal chunk_rem, last_err, first_tok_t, saw_done
            while True:
                if chunk_rem == -2:
                    if len(chunk_buf) < 2:
                        return False
                    del chunk_buf[:2]
                    chunk_rem = -1
                elif chunk_rem == -1:
                    crlf = chunk_buf.find(b"\r\n")
                    if crlf < 0:
                        return False
                    sz_line = bytes(chunk_buf[:crlf]).decode("ascii", errors="ignore").split(";", 1)[0].strip()
                    del chunk_buf[: crlf + 2]
                    try:
                        sz = int(sz_line, 16)
                    except ValueError:
                        last_err = f"invalid chunk size: {sz_line!r}"
                        first_tok_t = None
                        return True
                    if sz < 0:
                        last_err = f"negative chunk size: {sz}"
                        first_tok_t = None
                        return True
                    if sz == 0:
                        saw_done = True
                        return True
                    chunk_rem = sz
                else:
                    if not chunk_buf:
                        return False
                    take = min(len(chunk_buf), chunk_rem)
                    piece = bytes(chunk_buf[:take])
                    del chunk_buf[:take]
                    chunk_rem -= take
                    if process_sse_bytes(piece, now_t):
                        return True
                    if chunk_rem == 0:
                        chunk_rem = -2

        while True:
            if proc is not None and proc.poll() is not None:
                raise RuntimeError(f"[{engine_name}] Server exited during first-token startup probe rc={proc.returncode}")
            rem = deadline - time.monotonic()
            if rem <= 0.0:
                first_tok_t = None
                last_err = "startup probe exceeded deadline"
                break
            sock.settimeout(max(0.05, rem))
            try:
                chunk = sock.recv(4096)
            except socket.timeout:
                if time.monotonic() >= deadline:
                    first_tok_t = None
                    last_err = "startup probe exceeded deadline"
                    break
                continue
            now_t = time.monotonic()
            if now_t > deadline:
                first_tok_t = None
                last_err = "startup probe exceeded deadline"
                break
            if not chunk:
                break

            if not headers_done:
                hdr_buf.extend(chunk)
                sep = hdr_buf.find(b"\r\n\r\n")
                if sep < 0:
                    if len(hdr_buf) > 65536:
                        return None, "HTTP response headers exceeded 64 KiB"
                    continue
                hdr_raw = bytes(hdr_buf[:sep]).decode("iso-8859-1", errors="ignore")
                body_rest = bytes(hdr_buf[sep + 4 :])
                headers_done = True
                status_line = hdr_raw.split("\r\n", 1)[0]
                parts = status_line.split()
                try:
                    status_code = int(parts[1]) if len(parts) >= 2 else 0
                except ValueError:
                    status_code = 0
                if status_code != 200:
                    return None, f"HTTP {status_code}"
                low_hdr = hdr_raw.lower()
                is_chunked = ("transfer-encoding:" in low_hdr and "chunked" in low_hdr)
                if body_rest:
                    if is_chunked:
                        chunk_buf.extend(body_rest)
                        if drain_chunked(now_t):
                            break
                    else:
                        if process_sse_bytes(body_rest, now_t):
                            break
            else:
                if is_chunked:
                    chunk_buf.extend(chunk)
                    if drain_chunked(now_t):
                        break
                else:
                    if process_sse_bytes(chunk, now_t):
                        break

        if first_tok_t is not None and first_tok_t <= deadline:
            return first_tok_t, None
        return None, (last_err or "empty completion stream (no non-empty token delta)")
    except RuntimeError:
        raise
    except Exception as exc:
        return None, str(exc)
    finally:
        try:
            sock.close()
        except Exception:
            pass


def wait_engine_ready(engine_name, port, t_spawn, proc, timeout_s=420):
    models_url = f"http://127.0.0.1:{port}/v1/models"
    models_200_ms = None
    model_id = None
    deadline = t_spawn + timeout_s

    while time.monotonic() < deadline:
        if proc.poll() is not None:
            raise RuntimeError(f"[{engine_name}] Server exited early during startup with rc={proc.returncode}")
        try:
            with urllib.request.urlopen(models_url, timeout=min(2.0, max(0.05, deadline - time.monotonic()))) as resp:
                if resp.status == 200:
                    data = json.loads(resp.read().decode("utf-8"))
                    model_id = data["data"][0]["id"] if data.get("data") else "default"
                    models_200_ms = (time.monotonic() - t_spawn) * 1000.0
                    break
        except Exception:
            pass
        time.sleep(0.05)

    if models_200_ms is None:
        raise RuntimeError(f"[{engine_name}] /v1/models did not become ready within {timeout_s}s")

    # Symmetric startup timing across ALL engines: immediately probe streaming /v1/completions
    # using wall-clock-bounded raw socket reads (M4), requiring HTTP 200 with a verified
    # non-empty first completion token before the deadline.
    payload = json.dumps({
        "model": model_id,
        "prompt": "[STARTUP-FIRST-TOKEN] Hello.",
        "max_tokens": 4,
        "temperature": 0.0,
        "stream": True,
    }).encode("utf-8")
    first_token_ms = None
    last_err = None
    while time.monotonic() < deadline:
        if proc.poll() is not None:
            raise RuntimeError(f"[{engine_name}] Server exited during first-token startup probe rc={proc.returncode}")
        first_tok_t, err = probe_first_token_sse(
            "127.0.0.1", port, payload, deadline, proc=proc, engine_name=engine_name
        )
        if first_tok_t is not None and first_tok_t <= deadline:
            first_token_ms = (first_tok_t - t_spawn) * 1000.0
            break
        last_err = err or last_err
        if time.monotonic() >= deadline:
            break
        time.sleep(min(0.1, max(0.0, deadline - time.monotonic())))

    if first_token_ms is None or first_token_ms > timeout_s * 1000.0:
        raise RuntimeError(
            f"[{engine_name}] Startup probe failed to produce a verified non-empty first completion token within {timeout_s}s: {last_err}"
        )
    return round(models_200_ms, 2), round(first_token_ms, 2), model_id


def stop_engine(proc):
    if proc is None:
        return
    try:
        if proc.poll() is None:
            os.killpg(os.getpgid(proc.pid), signal.SIGTERM)
            try:
                proc.wait(timeout=15)
            except subprocess.TimeoutExpired:
                os.killpg(os.getpgid(proc.pid), signal.SIGKILL)
                proc.wait(timeout=10)
    except Exception:
        try:
            proc.kill()
        except Exception:
            pass
    time.sleep(2.0)


_VLLM_PREFIX_CACHE_HITS_RE = re.compile(
    r"^vllm:prefix_cache_hits_total(?:\{[^}]*\})?\s+(\S+)(?:\s+\S+)?$"
)
_SGLANG_TP0_RE = re.compile(r"\bTP0\b")
_SGLANG_PREFILL_CACHED_RE = re.compile(r"Prefill batch\b.*#cached-token:\s*(\d+)")
MAX_METRICS_BYTES = 2 * 1024 * 1024
_VLLM_METRICS_MAX_BYTES = MAX_METRICS_BYTES


def _parse_vllm_prefix_cache_hits_text(metrics_text: str) -> Optional[int]:
    """Parse Prometheus /metrics text and sum exact non-negative integer vllm:prefix_cache_hits_total values."""
    total = 0
    found = False
    max_hits = Decimal(10**9)
    for raw_line in metrics_text.splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#"):
            continue
        m = _VLLM_PREFIX_CACHE_HITS_RE.match(line)
        if not m:
            continue
        raw_val = m.group(1)
        if "_" in raw_val or len(raw_val) > 64:
            return None
        try:
            d = Decimal(raw_val)
        except (InvalidOperation, ValueError):
            return None
        if not d.is_finite() or d < 0 or d > max_hits or d != d.to_integral_value():
            return None
        iv = int(d)
        if iv < 0 or iv > 10**9:
            return None
        total += iv
        if total > 10**9:
            return None
        found = True
    if not found:
        return None
    return total


def query_vllm_prefix_cache_hits(port: int, timeout_s: float = 3.0) -> Optional[int]:
    """Query vLLM /metrics on loopback and return summed vllm:prefix_cache_hits_total counter.

    Rejects any payload exceeding MAX_METRICS_BYTES (never parses a truncated scrape).
    """
    url = f"http://127.0.0.1:{int(port)}/metrics"
    try:
        with urllib.request.urlopen(url, timeout=timeout_s) as resp:
            if getattr(resp, "status", 200) != 200:
                return None
            raw = resp.read(MAX_METRICS_BYTES + 1)
    except Exception:
        return None
    if len(raw) > MAX_METRICS_BYTES:
        return None
    text = raw.decode("utf-8", errors="ignore")
    return _parse_vllm_prefix_cache_hits_text(text)


def parse_sglang_log_cached_tokens(
    log_path: str,
    start_offset: int = 0,
    end_offset: Optional[int] = None,
) -> Optional[int]:
    """Stream-read an SGLang server log byte slice [start_offset, end_offset) and sum TP0 Prefill batch #cached-token counts."""
    if not log_path or not os.path.isfile(log_path):
        return None
    if not is_valid_safe_int(start_offset, 0, 10**15):
        return None
    start_b = int(start_offset)
    end_b = None
    if end_offset is not None:
        if not is_valid_safe_int(end_offset, 0, 10**15):
            return None
        end_b = int(end_offset)
        if end_b < start_b:
            return None

    total = 0

    def _consume_line(raw_line: bytes) -> bool:
        nonlocal total
        line = raw_line.decode("utf-8", errors="ignore")
        if not _SGLANG_TP0_RE.search(line):
            return True
        m = _SGLANG_PREFILL_CACHED_RE.search(line)
        if not m:
            return True
        digits = m.group(1)
        if len(digits) > 10:
            return False
        val = int(digits)
        if val < 0 or val > 10**9:
            return False
        total += val
        if total > 10**9:
            return False
        return True

    try:
        with open(log_path, "rb") as f:
            skip_partial_first = False
            if start_b > 0:
                f.seek(start_b - 1)
                prev = f.read(1)
                if not prev:
                    return 0
                if prev != b"\n":
                    skip_partial_first = True
            else:
                f.seek(0)
            rem = (end_b - start_b) if end_b is not None else None
            buf = bytearray()
            chunk_sz = 65536
            while True:
                if rem is not None:
                    if rem <= 0:
                        break
                    to_read = min(chunk_sz, rem)
                else:
                    to_read = chunk_sz
                chunk = f.read(to_read)
                if not chunk:
                    break
                if rem is not None:
                    rem -= len(chunk)
                buf.extend(chunk)
                while True:
                    nl = buf.find(b"\n")
                    if nl < 0:
                        break
                    raw_line = bytes(buf[:nl])
                    del buf[: nl + 1]
                    if skip_partial_first:
                        skip_partial_first = False
                        continue
                    if not _consume_line(raw_line):
                        return None
            if buf and end_b is None and not skip_partial_first:
                if not _consume_line(bytes(buf)):
                    return None
    except Exception:
        return None
    if 0 <= total <= 10**9:
        return total
    return None


def extract_log_audit_signals(log_path):
    """Extract collective backend, NCCL, quantization, and KV cache signals from server log."""
    signals = {
        "custom_allreduce_lines": [],
        "nccl_lines": [],
        "kv_cache_lines": [],
        "quant_lines": [],
    }
    if not log_path or not os.path.isfile(log_path):
        return signals
    try:
        with open(log_path, "r", errors="ignore") as f:
            for line in f:
                s = line.strip()
                if not s:
                    continue
                low = s.lower()
                if "customallreduce" in low or "custom_all_reduce" in low or "tp_transport" in low:
                    if len(signals["custom_allreduce_lines"]) < 5:
                        signals["custom_allreduce_lines"].append(s[:220])
                if "nccl info" in low and ("using network" in low or "via p2p" in low or "via shm" in low or "channel" in low):
                    if len(signals["nccl_lines"]) < 5:
                        signals["nccl_lines"].append(s[:220])
                if "kv_blocks" in low or "kv cache" in low or "token_to_kv_pool" in low or "# gpu blocks" in low:
                    if len(signals["kv_cache_lines"]) < 5:
                        signals["kv_cache_lines"].append(s[:220])
                if "quant" in low or "marlin" in low or "awq" in low:
                    if len(signals["quant_lines"]) < 5:
                        signals["quant_lines"].append(s[:220])
    except Exception:
        pass
    return signals


REQUIRED_STARTUP_METRICS = ("models_200_ms", "first_token_ms")
POSITIVE_TRIAL_METRICS = (
    "models_200_ms",
    "first_token_ms",
    "final_rss_mb",
    "final_pss_mb",
    "final_vmhwm_mb",
    "peak_rss_mb",
    "peak_pss_mb",
    "peak_vmhwm_mb",
)
REQUIRED_WORKLOAD_METRICS = (
    "wall_s",
    "out_tok_s",
    "ttft_p50_ms",
    "ttft_p99_ms",
    "tpot_p50_ms",
    "tpot_p99_ms",
    "peak_rss_mb",
    "peak_pss_mb",
    "peak_vmhwm_mb",
)
ALL_CHECKED_WORKLOAD_METRICS = (
    "wall_s",
    "qps",
    "exact_span_s",
    "offered_qps",
    "peak_vmhwm_mb",
    "final_rss_mb",
    "final_pss_mb",
    "final_vmhwm_mb",
    "peak_rss_mb",
    "peak_pss_mb",
    "out_tok_s",
    "ttft_p50_ms",
    "ttft_p99_ms",
    "tpot_p50_ms",
    "tpot_p99_ms",
    "chunk_tpot_p50_ms",
    "chunk_tpot_p99_ms",
    "models_200_ms",
    "first_token_ms",
)
PROMPT_PARITY_TOL = 1.0


def _safe_repr(val):
    if isinstance(val, int) and not isinstance(val, bool) and abs(val) > 10**18:
        return "<int out of safe finite range>"
    return repr(val)


def is_valid_finite_num(val):
    if isinstance(val, bool):
        return False
    if isinstance(val, int):
        return abs(val) <= 10**18
    if isinstance(val, float):
        return math.isfinite(val)
    return False


def is_valid_pos_finite(val):
    return is_valid_finite_num(val) and val > 0.0


def is_valid_safe_int(val, min_val=0, max_val=10**9):
    """Validate an integer counter within an explicit safe bound BEFORE int() or multiplication (H4)."""
    if not is_valid_finite_num(val):
        return False
    if val < min_val or val > max_val:
        return False
    if isinstance(val, float) and not val.is_integer():
        return False
    iv = int(val)
    return min_val <= iv <= max_val and iv == val


def _parse_ref_prompt_fraction(exp_raw) -> Optional[Fraction]:
    """Parse an exact corpus reference prompt-token mean as a positive Fraction.

    Accepts Fraction, {"sum_tokens": total, "num_reqs": count}, (sum_tokens, num_reqs) tuple/list,
    or a positive finite numeric fallback.
    """
    if isinstance(exp_raw, Fraction):
        return exp_raw if exp_raw > 0 else None
    if isinstance(exp_raw, dict):
        if "sum_tokens" in exp_raw or "num_reqs" in exp_raw:
            s_raw = exp_raw.get("sum_tokens")
            c_raw = exp_raw.get("num_reqs")
            if is_valid_safe_int(s_raw, 1, 10**12) and is_valid_safe_int(c_raw, 1, 10**9):
                return Fraction(int(s_raw), int(c_raw))
            return None
        avg_raw = exp_raw.get("ref_avg_prompt_tokens", exp_raw.get("avg"))
        if is_valid_pos_finite(avg_raw):
            return Fraction(float(avg_raw))
        return None
    if isinstance(exp_raw, (tuple, list)) and len(exp_raw) == 2:
        s_raw, c_raw = exp_raw
        if is_valid_safe_int(s_raw, 1, 10**12) and is_valid_safe_int(c_raw, 1, 10**9):
            return Fraction(int(s_raw), int(c_raw))
        return None
    if is_valid_pos_finite(exp_raw):
        return Fraction(float(exp_raw))
    return None


def extract_exact_prompt_mean(wdata):
    """Compute exact trial prompt-token mean as a Fraction (H5).

    Uses Fraction(int(total_prompt_tokens), int(total_reqs)) whenever both exact integer
    counters are present (zero float rounding drift), falling back to
    Fraction(float(avg_prompt_tokens)) only when total_prompt_tokens is absent.
    """
    if "total_prompt_tokens" in wdata:
        if "total_reqs" not in wdata:
            return None
        tpt_raw = wdata.get("total_prompt_tokens")
        tr_raw = wdata.get("total_reqs")
        if not is_valid_safe_int(tpt_raw, 1, 10**12) or not is_valid_safe_int(tr_raw, 1, 10**9):
            return None
        return Fraction(int(tpt_raw), int(tr_raw))
    avg_pt = wdata.get("avg_prompt_tokens")
    if not is_valid_pos_finite(avg_pt):
        return None
    return Fraction(float(avg_pt))


def _scan_non_finite(obj, path, reasons):
    if isinstance(obj, bool) or obj is None:
        return
    if isinstance(obj, int):
        if abs(obj) > 10**18:
            reasons.append(f"{path}: integer out of safe finite range")
        return
    if isinstance(obj, float):
        if not math.isfinite(obj):
            reasons.append(f"{path}={obj!r} is non-finite (NaN/Inf)")
        return
    if isinstance(obj, dict):
        for k, v in obj.items():
            sub = f"{path}.{k}" if path else str(k)
            _scan_non_finite(v, sub, reasons)
    elif isinstance(obj, (list, tuple)):
        for i, v in enumerate(obj):
            _scan_non_finite(v, f"{path}[{i}]", reasons)


def validate_trial_metrics_and_gates(trial, workloads_run=None, expected_prompt_avg=None, max_tokens=None):
    """Strict per-trial validation BEFORE averaging or assigning any verdict (H4 + H5)."""
    reasons = []
    # Recursive NaN/Inf/huge-int scan across EVERY numeric field in the entire trial dict
    _scan_non_finite(trial, "trial", reasons)

    req_max_tok_ok = False
    req_max_tok_int = None
    if max_tokens is not None:
        if not is_valid_safe_int(max_tokens, 1, 10**6):
            reasons.append(f"trial.max_tokens={_safe_repr(max_tokens)} is not a safe integer in [1, 10^6]")
        else:
            req_max_tok_ok = True
            req_max_tok_int = int(max_tokens)

    trial_max_tok_ok = False
    trial_max_tok_int = None
    if "max_tokens" in trial:
        tmt = trial.get("max_tokens")
        if not is_valid_safe_int(tmt, 1, 10**6):
            reasons.append(f"trial.max_tokens={_safe_repr(tmt)} is not a safe integer in [1, 10^6]")
        else:
            trial_max_tok_ok = True
            trial_max_tok_int = int(tmt)
            if req_max_tok_ok and trial_max_tok_int != req_max_tok_int:
                reasons.append(f"driver max_tokens={trial_max_tok_int} != requested {req_max_tok_int}")

    eff_max_tok_int = req_max_tok_int if req_max_tok_ok else (trial_max_tok_int if trial_max_tok_ok else None)

    for m in REQUIRED_STARTUP_METRICS:
        if not is_valid_pos_finite(trial.get(m)):
            reasons.append(f"startup.{m}={_safe_repr(trial.get(m))} is not finite > 0")
    for m in POSITIVE_TRIAL_METRICS:
        if m in trial and m not in REQUIRED_STARTUP_METRICS:
            if not is_valid_pos_finite(trial.get(m)):
                reasons.append(f"trial.{m}={_safe_repr(trial.get(m))} is not finite > 0")

    wmap = trial.get("workloads", {})
    if not isinstance(wmap, dict) or not wmap:
        reasons.append("no workloads recorded")
        return reasons

    check_wls = []
    if workloads_run is not None:
        check_wls.extend(workloads_run)
    for k in wmap.keys():
        if k not in check_wls:
            check_wls.append(k)

    for wname in check_wls:
        if wname not in wmap or not isinstance(wmap[wname], dict):
            reasons.append(f"{wname}: missing workload data")
            continue
        wdata = wmap[wname]
        req_fields = list(REQUIRED_WORKLOAD_METRICS)
        if wname == "W4":
            req_fields.extend(("qps", "chunk_tpot_p50_ms", "chunk_tpot_p99_ms"))
        for m in req_fields:
            if not is_valid_pos_finite(wdata.get(m)):
                reasons.append(f"{wname}.{m}={_safe_repr(wdata.get(m))} is not finite > 0")
        for m in ALL_CHECKED_WORKLOAD_METRICS:
            if m in wdata and m not in req_fields:
                if not is_valid_pos_finite(wdata.get(m)):
                    reasons.append(f"{wname}.{m}={_safe_repr(wdata.get(m))} is not finite > 0")

        # Validate total_reqs & max_tokens as safe bounded ints FIRST before ANY arithmetic
        check_counters = (
            "total_reqs" in wdata
            or "total_output_tokens" in wdata
            or "exact_max_tok_reqs" in wdata
            or "max_tokens" in wdata
            or max_tokens is not None
            or wname == "W3"
        )
        t_reqs_ok = False
        t_reqs_int = 0
        if check_counters:
            t_reqs = wdata.get("total_reqs")
            if not is_valid_safe_int(t_reqs, 1, 10**9):
                reasons.append(f"{wname}: total_reqs={_safe_repr(t_reqs)} is not a safe integer in [1, 10^9]")
            else:
                t_reqs_ok = True
                t_reqs_int = int(t_reqs)

        if "error_rate" in wdata:
            er = wdata.get("error_rate")
            if not is_valid_finite_num(er) or er != 0.0:
                reasons.append(f"{wname}: error_rate={_safe_repr(er)} err={wdata.get('sample_err')}")
        if "error_reqs" in wdata:
            ereqs = wdata.get("error_reqs")
            if not is_valid_safe_int(ereqs, 0, 0):
                reasons.append(f"{wname}: error_reqs={_safe_repr(ereqs)} err={wdata.get('sample_err')}")

        if "exact_max_tok_reqs" in wdata:
            emr = wdata.get("exact_max_tok_reqs")
            if not is_valid_safe_int(emr, 1, 10**9):
                reasons.append(f"{wname}: exact_max_tok_reqs={_safe_repr(emr)} is not a safe integer in [1, 10^9]")
            elif t_reqs_ok and int(emr) != t_reqs_int:
                reasons.append(f"{wname}: exact_max_tok_reqs={int(emr)}/{t_reqs_int}")

        wl_max_tok_int = eff_max_tok_int
        if "max_tokens" in wdata:
            wmt = wdata.get("max_tokens")
            if not is_valid_safe_int(wmt, 1, 10**6):
                reasons.append(f"{wname}: max_tokens={_safe_repr(wmt)} is not a safe integer in [1, 10^6]")
                wl_max_tok_int = None
            else:
                wl_max_tok_int = int(wmt)

        if "total_output_tokens" in wdata or (max_tokens is not None and wl_max_tok_int is not None):
            tot_out = wdata.get("total_output_tokens")
            if not is_valid_safe_int(tot_out, 1, 10**15):
                reasons.append(
                    f"{wname}: total_output_tokens={_safe_repr(tot_out)} is not a safe integer in [1, 10^15]"
                )
            elif t_reqs_ok and wl_max_tok_int is not None:
                expected_out = t_reqs_int * wl_max_tok_int
                if int(tot_out) != expected_out:
                    reasons.append(f"{wname}: total_output_tokens={int(tot_out)} != {expected_out}")

        exact_pt = extract_exact_prompt_mean(wdata)
        if "avg_prompt_tokens" in wdata and not is_valid_pos_finite(wdata.get("avg_prompt_tokens")):
            reasons.append(f"{wname}.avg_prompt_tokens={_safe_repr(wdata.get('avg_prompt_tokens'))} is not finite > 0")
        if exact_pt is None:
            if "total_prompt_tokens" in wdata:
                reasons.append(
                    f"{wname}: invalid total_prompt_tokens={_safe_repr(wdata.get('total_prompt_tokens'))} "
                    f"or total_reqs={_safe_repr(wdata.get('total_reqs'))}"
                )
            elif "avg_prompt_tokens" not in wdata:
                reasons.append(f"{wname}.avg_prompt_tokens=None is not finite > 0")
        elif expected_prompt_avg and wname in expected_prompt_avg:
            exp_raw = expected_prompt_avg[wname]
            exp_frac = _parse_ref_prompt_fraction(exp_raw)
            if exp_frac is None:
                reasons.append(f"{wname}: expected_prompt_avg={_safe_repr(exp_raw)} is not finite > 0")
            else:
                if abs(exact_pt - exp_frac) > Fraction(PROMPT_PARITY_TOL):
                    reasons.append(
                        f"{wname}: avg_prompt_tokens={float(exact_pt):.4f} deviates from reference corpus {float(exp_frac):.4f} by > 1.0"
                    )
        if wname == "W3":
            if wdata.get("prime_ok") is not True:
                reasons.append(f"W3: prime request failed ({wdata.get('prime_err', 'prime_ok!=True')})")
            pct_raw = wdata.get("prime_completion_tokens", 0)
            if not is_valid_safe_int(pct_raw, 1, 10**9):
                reasons.append(
                    f"W3: prime_completion_tokens={_safe_repr(pct_raw)} is not a safe integer in [1, 10^9]"
                )
            tot_cached_raw = wdata.get("total_cached_tokens", 0)
            tot_cached_ok = is_valid_safe_int(tot_cached_raw, 0, 10**9)
            if not tot_cached_ok:
                reasons.append(
                    f"W3: total_cached_tokens={_safe_repr(tot_cached_raw)} is not a safe integer in [0, 10^9]"
                )
                tot_cached = 0
            else:
                tot_cached = int(tot_cached_raw)
            srv_cached_ok = True
            srv_cached = 0
            if "server_cached_tokens" in wdata:
                srv_cached_raw = wdata.get("server_cached_tokens")
                if not is_valid_safe_int(srv_cached_raw, 0, 10**9):
                    reasons.append(
                        f"W3: server_cached_tokens={_safe_repr(srv_cached_raw)} is not a safe integer in [0, 10^9]"
                    )
                    srv_cached_ok = False
                else:
                    srv_cached = int(srv_cached_raw)
            if t_reqs_ok and tot_cached_ok and srv_cached_ok:
                min_cached = math.ceil(0.8 * 2048 * t_reqs_int)
                engine_name = trial.get("engine")
                if engine_name in ("vllm", "sglang"):
                    effective_cached = max(tot_cached, srv_cached)
                else:
                    effective_cached = tot_cached
                if effective_cached < min_cached:
                    reasons.append(
                        f"W3: insufficient prefix cache hits (effective_cached={effective_cached} "
                        f"[total_cached_tokens={tot_cached}, server_cached_tokens={srv_cached}] < {min_cached})"
                    )
    return reasons


def validate_all_trial_metrics(trials, workloads_run=None, expected_prompt_avg=None, max_tokens=None):
    """Pre-verdict validation across ALL trials and ALL numeric metrics (H4).

    Marks trial['disqualified'] = True and appends exact reasons BEFORE any scorecard row is
    computed, so no earlier row can ever earn WIN_NO1 and the CLI exit code always sees it.
    """
    any_disqualified = False
    for tr in trials:
        reasons = validate_trial_metrics_and_gates(
            tr,
            workloads_run=workloads_run,
            expected_prompt_avg=expected_prompt_avg,
            max_tokens=max_tokens,
        )
        if reasons:
            tr.setdefault("disqualified_reasons", [])
            for r in reasons:
                if r not in tr["disqualified_reasons"]:
                    tr["disqualified_reasons"].append(r)
            tr["disqualified"] = True
        if tr.get("disqualified", False):
            any_disqualified = True
    return any_disqualified


# ============================================================================
# Single Engine Run (Idle Check -> Launch -> Startup -> bench_scale -> Verify)
# ============================================================================
def run_one_engine_trial(
    engine_name,
    block_idx,
    slot_idx,
    model_dir,
    port,
    bench_bin,
    prompts_path,
    workloads_arg,
    poisson_qps,
    max_tokens,
    log_dir,
    alien_bin,
    expected_prompt_avg=None,
):
    wait_for_idle_gpus(timeout_s=45)
    cmd, env, bin_path = build_engine_launch(engine_name, model_dir, port, alien_bin=alien_bin)
    log_path = os.path.join(log_dir, f"b{block_idx}_s{slot_idx}_{engine_name}.log")
    bench_json = os.path.join(log_dir, f"b{block_idx}_s{slot_idx}_{engine_name}_bench.json")

    if workloads_arg == "all":
        workloads_seq = list(ALL_WORKLOADS)
    elif isinstance(workloads_arg, (list, tuple)):
        workloads_seq = list(workloads_arg)
    else:
        workloads_seq = [w.strip() for w in str(workloads_arg).split(",") if w.strip()]

    bench_data = {"workloads": {}}
    print(f"\n[Block {block_idx + 1} Slot {slot_idx + 1}] Launching {engine_name} on port {port} ...")
    with open(log_path, "w") as log_f:
        t_spawn = time.monotonic()
        proc = subprocess.Popen(
            cmd,
            stdout=log_f,
            stderr=subprocess.STDOUT,
            env=env,
            preexec_fn=os.setsid,
        )
        try:
            models_ms, first_tok_ms, model_id = wait_engine_ready(engine_name, port, t_spawn, proc)
            print(f"  [{engine_name}] ready: /v1/models={models_ms:.1f} ms | first_token={first_tok_ms:.1f} ms | model_id={model_id}")

            bench_data["server_pid"] = proc.pid
            bench_data["model_id"] = model_id

            def _build_bcmd(wl_name, wl_warmup, out_path):
                return [
                    bench_bin, "--",
                    "--host", "127.0.0.1",
                    "--port", str(port),
                    "--model-id", model_id,
                    "--workload", wl_name,
                    "--prompts-file", prompts_path,
                    "--max-tokens", str(max_tokens),
                    "--poisson-qps", str(poisson_qps),
                    "--poisson-seed", "42",
                    "--warmup", str(wl_warmup),
                    "--server-pid", str(proc.pid),
                    "--out-json", out_path,
                ]

            # If the very first workload is W3 (e.g. single-workload --workload W3),
            # run the 4 warmup requests BEFORE bracketing W3 so warmup hits/log lines
            # never contaminate W3's isolated delta measurement.
            warmup_done = False
            if workloads_seq and workloads_seq[0] == "W3":
                warmup_json = os.path.join(
                    log_dir, f"b{block_idx}_s{slot_idx}_{engine_name}_warmup_bench.json"
                )
                subprocess.run(_build_bcmd("warmup_only", 4, warmup_json), check=True)
                warmup_done = True

            for wl_idx, wname in enumerate(workloads_seq):
                wl_warmup = 0 if (warmup_done or wl_idx > 0) else 4
                wl_json = os.path.join(
                    log_dir, f"b{block_idx}_s{slot_idx}_{engine_name}_{wname}_bench.json"
                )

                hits_before = None
                pos_before = None
                if wname == "W3":
                    if engine_name == "vllm":
                        hits_before = query_vllm_prefix_cache_hits(port)
                    elif engine_name == "sglang":
                        time.sleep(0.15)
                        log_f.flush()
                        pos_before = os.path.getsize(log_path)

                subprocess.run(_build_bcmd(wname, wl_warmup, wl_json), check=True)
                with open(wl_json, "r") as jf:
                    wl_data = json.load(jf)

                wl_workloads = wl_data.get("workloads", {})
                if wname == "W3" and isinstance(wl_workloads, dict) and isinstance(wl_workloads.get("W3"), dict):
                    wl_workloads["W3"].pop("server_cached_tokens", None)
                    if engine_name == "vllm":
                        hits_after = query_vllm_prefix_cache_hits(port)
                        if hits_before is not None and hits_after is not None:
                            delta = hits_after - hits_before
                            if 0 <= delta <= 10**9:
                                wl_workloads["W3"]["server_cached_tokens"] = delta
                    elif engine_name == "sglang":
                        time.sleep(0.15)
                        log_f.flush()
                        pos_after = os.path.getsize(log_path)
                        if pos_before is not None and pos_after >= pos_before:
                            sglang_hits = parse_sglang_log_cached_tokens(
                                log_path, start_offset=pos_before, end_offset=pos_after
                            )
                            if sglang_hits is not None:
                                wl_workloads["W3"]["server_cached_tokens"] = sglang_hits
                    # Never set server_cached_tokens for "alien"

                # Merge top-level metadata and per-workload metrics into bench_data
                for meta_k in ("driver", "host", "port", "model_id", "poisson_seed", "poisson_qps", "server_pid"):
                    if meta_k in wl_data:
                        bench_data[meta_k] = wl_data[meta_k]
                if "max_tokens" not in bench_data or wl_data.get("max_tokens") != max_tokens:
                    bench_data["max_tokens"] = wl_data.get("max_tokens")
                for mem_k in ("final_rss_mb", "final_pss_mb", "final_vmhwm_mb"):
                    if mem_k in wl_data:
                        bench_data[mem_k] = wl_data[mem_k]
                if isinstance(wl_workloads, dict):
                    bench_data["workloads"].update(wl_workloads)

            with open(bench_json, "w") as jf:
                json.dump(bench_data, jf, indent=2)
        finally:
            stop_engine(proc)
            log_f.flush()

    # Equal-work gate verification on EVERY workload (safe-int checked before arithmetic)
    disqualified_reasons = []
    if not is_valid_safe_int(max_tokens, 1, 10**6):
        disqualified_reasons.append(f"requested max_tokens={_safe_repr(max_tokens)} is not a safe integer in [1, 10^6]")
    elif bench_data.get("max_tokens") != max_tokens:
        disqualified_reasons.append(
            f"driver max_tokens={_safe_repr(bench_data.get('max_tokens'))} != requested {max_tokens}"
        )
    workloads_map = bench_data.get("workloads", {})
    if not isinstance(workloads_map, dict) or not workloads_map:
        disqualified_reasons.append("no workloads recorded")
    else:
        for wname, wdata in workloads_map.items():
            if not isinstance(wdata, dict):
                disqualified_reasons.append(f"{wname}: invalid workload payload")
                continue
            tot_r = wdata.get("total_reqs")
            tot_r_ok = is_valid_safe_int(tot_r, 1, 10**9)
            if not tot_r_ok:
                disqualified_reasons.append(f"{wname}: total_reqs={_safe_repr(tot_r)} is not a safe integer in [1, 10^9]")
            er = wdata.get("error_rate", 1.0)
            ereqs = wdata.get("error_reqs", 1)
            if not is_valid_finite_num(er) or er != 0.0 or not is_valid_safe_int(ereqs, 0, 0):
                disqualified_reasons.append(f"{wname}: error_rate={_safe_repr(er)} err={wdata.get('sample_err')}")
            if tot_r_ok:
                tot_r_int = int(tot_r)
                emr = wdata.get("exact_max_tok_reqs", -1)
                if not is_valid_safe_int(emr, 1, 10**9) or int(emr) != tot_r_int:
                    disqualified_reasons.append(
                        f"{wname}: exact_{max_tokens}={_safe_repr(emr)}/{tot_r_int}"
                    )
                if is_valid_safe_int(max_tokens, 1, 10**6):
                    expected_out_toks = tot_r_int * int(max_tokens)
                    tot_out = wdata.get("total_output_tokens", -1)
                    if not is_valid_safe_int(tot_out, 1, 10**15) or int(tot_out) != expected_out_toks:
                        disqualified_reasons.append(
                            f"{wname}: total_output_tokens={_safe_repr(tot_out)} != {expected_out_toks}"
                        )

    trial = {
        "engine": engine_name,
        "block": block_idx,
        "slot": slot_idx,
        "cmd": cmd,
        "binary_sha256": sha256_file(bin_path),
        "server_pid": bench_data.get("server_pid"),
        "max_tokens": bench_data.get("max_tokens"),
        "models_200_ms": models_ms,
        "first_token_ms": first_tok_ms,
        "final_rss_mb": bench_data.get("final_rss_mb", 0.0),
        "final_pss_mb": bench_data.get("final_pss_mb", 0.0),
        "final_vmhwm_mb": bench_data.get("final_vmhwm_mb", 0.0),
        "workloads": bench_data.get("workloads", {}),
        "disqualified": False,
        "disqualified_reasons": disqualified_reasons,
        "log_path": log_path,
        "log_audit": extract_log_audit_signals(log_path),
    }
    wls_expected = list(workloads_seq)
    for r in validate_trial_metrics_and_gates(
        trial,
        workloads_run=wls_expected,
        expected_prompt_avg=expected_prompt_avg,
        max_tokens=max_tokens,
    ):
        if r not in disqualified_reasons:
            disqualified_reasons.append(r)
    trial["disqualified"] = len(disqualified_reasons) > 0
    if trial["disqualified"]:
        print(f"  [DISQUALIFIED] {engine_name} block={block_idx} slot={slot_idx}: {disqualified_reasons}")
    return trial


# ============================================================================
# Exact Paired Block-Difference Statistics (df = N - 1, 95% Student's t-CI)
# ============================================================================
def get_t_crit_95(df):
    if df in T_CRIT_95:
        return T_CRIT_95[df]
    if df > 29:
        return 1.959963984540054 + (2.372 / df)
    # Linear interpolation for intermediate small df if needed
    keys = sorted(T_CRIT_95.keys())
    for i in range(len(keys) - 1):
        if keys[i] < df < keys[i + 1]:
            lo, hi = keys[i], keys[i + 1]
            frac = (df - lo) / (hi - lo)
            return T_CRIT_95[lo] + frac * (T_CRIT_95[hi] - T_CRIT_95[lo])
    return 1.96


def _disqualified_ci(n=0):
    return {
        "n": n,
        "df": max(0, n - 1),
        "mean_pct": None,
        "sd_pct": None,
        "ci_low_pct": None,
        "ci_high_pct": None,
        "block_diffs_pct": [],
        "non_finite": True,
        "status": "DISQUALIFIED",
    }


def compute_paired_ci(block_diffs_pct, mean_a=None, mean_r=None, ratio=None):
    n = len(block_diffs_pct)
    for extra in (mean_a, mean_r, ratio):
        if extra is not None and not is_valid_finite_num(extra):
            return _disqualified_ci(n)
    if n == 0:
        return {
            "n": 0, "df": 0, "mean_pct": 0.0, "sd_pct": 0.0,
            "ci_low_pct": 0.0, "ci_high_pct": 0.0, "block_diffs_pct": [],
            "non_finite": False, "status": "OK",
        }
    clean_diffs = []
    for d in block_diffs_pct:
        if not is_valid_finite_num(d):
            return _disqualified_ci(n)
        clean_diffs.append(float(d))
    mean_diff = sum(clean_diffs) / n
    if not math.isfinite(mean_diff):
        return _disqualified_ci(n)
    if n == 1:
        mean_r_val = round(mean_diff, 3)
        if not math.isfinite(mean_r_val):
            return _disqualified_ci(n)
        return {
            "n": 1, "df": 0, "mean_pct": mean_r_val, "sd_pct": 0.0,
            "ci_low_pct": mean_r_val, "ci_high_pct": mean_r_val,
            "block_diffs_pct": [round(x, 3) for x in clean_diffs],
            "non_finite": False, "status": "OK",
        }
    try:
        sq_sum = 0.0
        for x in clean_diffs:
            delta = x - mean_diff
            sq = delta * delta
            if not math.isfinite(sq):
                return _disqualified_ci(n)
            sq_sum += sq
            if not math.isfinite(sq_sum):
                return _disqualified_ci(n)
        var = sq_sum / (n - 1)
        if not math.isfinite(var) or var < 0.0:
            return _disqualified_ci(n)
        std_diff = math.sqrt(var)
        t_crit = get_t_crit_95(n - 1)
        half = t_crit * (std_diff / math.sqrt(n))
        ci_lo = mean_diff - half
        ci_hi = mean_diff + half
    except (OverflowError, ValueError):
        return _disqualified_ci(n)
    if not (
        math.isfinite(mean_diff)
        and math.isfinite(std_diff)
        and math.isfinite(t_crit)
        and math.isfinite(half)
        and math.isfinite(ci_lo)
        and math.isfinite(ci_hi)
    ):
        return _disqualified_ci(n)
    mean_rd = round(mean_diff, 3)
    sd_rd = round(std_diff, 3)
    ci_lo_rd = round(ci_lo, 3)
    ci_hi_rd = round(ci_hi, 3)
    diffs_rd = [round(x, 3) for x in clean_diffs]
    if not (
        math.isfinite(mean_rd)
        and math.isfinite(sd_rd)
        and math.isfinite(ci_lo_rd)
        and math.isfinite(ci_hi_rd)
        and all(math.isfinite(x) for x in diffs_rd)
    ):
        return _disqualified_ci(n)
    return {
        "n": n,
        "df": n - 1,
        "t_crit_95": round(t_crit, 6),
        "mean_pct": mean_rd,
        "sd_pct": sd_rd,
        "ci_low_pct": ci_lo_rd,
        "ci_high_pct": ci_hi_rd,
        "block_diffs_pct": diffs_rd,
        "non_finite": False,
        "status": "OK",
    }


def extract_trial_metric(trial, scope, metric):
    if scope == "startup":
        val = trial.get(metric)
        return float(val) if is_valid_pos_finite(val) else None
    if scope == "memory":
        # Strict per-workload validation: ANY missing/NaN/Inf/<=0 workload RSS/PSS invalidates the trial!
        wmap = trial.get("workloads", {})
        if not wmap:
            val = trial.get(metric.replace("peak_", "final_"))
            return float(val) if is_valid_pos_finite(val) else None
        vals = []
        for w in wmap.values():
            v = w.get(metric)
            if not is_valid_pos_finite(v):
                return None
            vals.append(float(v))
        return max(vals) if vals else None
    w = trial.get("workloads", {}).get(scope, {})
    val = w.get(metric)
    return float(val) if is_valid_pos_finite(val) else None


def analyze_abba_blocks(trials, rivals, workloads_run, expected_prompt_avg=None, max_tokens=None):
    # Pre-verdict validation across ALL trials and ALL numeric metrics BEFORE assigning any row (H4 + H5)
    any_disqualified = validate_all_trial_metrics(
        trials,
        workloads_run=workloads_run,
        expected_prompt_avg=expected_prompt_avg,
        max_tokens=max_tokens,
    )

    # Group by (block, engine) -> average the 2 symmetric A-B-B-A occurrences in each block
    by_be = {}
    for tr in trials:
        key = (tr["block"], tr["engine"])
        by_be.setdefault(key, []).append(tr)

    blocks = sorted({tr["block"] for tr in trials})
    engines = ["alien"] + list(rivals)

    # Prompt-token parity with strict <= 1.0 token corpus tolerance (H5):
    # (a) every trial satisfies abs(avg_prompt_tokens - ref_avg_prompt_tokens) <= 1.0 (when ref given)
    # AND (b) across ALL engines (Alien + every rival), max(engine_means) - min(engine_means) <= 1.0.
    prompt_token_check = {}
    prompt_parity_ok = True
    tol_frac = Fraction(PROMPT_PARITY_TOL)
    for w in workloads_run:
        per_eng = {}
        exact_means = {}
        all_trial_pts = []
        max_ref_err = Fraction(0)
        exp_ref = None
        exp_ref_frac = None
        if expected_prompt_avg and w in expected_prompt_avg:
            exp_raw = expected_prompt_avg[w]
            exp_ref_frac = _parse_ref_prompt_fraction(exp_raw)
            if exp_ref_frac is not None:
                exp_ref = float(exp_ref_frac)
            else:
                prompt_parity_ok = False
        for e in engines:
            pts = []
            for t in trials:
                if t["engine"] == e and w in t.get("workloads", {}):
                    fpt = extract_exact_prompt_mean(t["workloads"][w])
                    if fpt is None:
                        prompt_parity_ok = False
                    else:
                        pts.append(fpt)
                        all_trial_pts.append(fpt)
                        if exp_ref_frac is not None:
                            err = abs(fpt - exp_ref_frac)
                            if err > max_ref_err:
                                max_ref_err = err
                            if err > tol_frac:
                                prompt_parity_ok = False
            mean_e = (sum(pts, Fraction(0)) / len(pts)) if pts else Fraction(0)
            exact_means[e] = mean_e
            per_eng[e] = round(float(mean_e), 4)
        vals = list(exact_means.values())
        exact_spread = (max(vals) - min(vals)) if vals else Fraction(0)
        max_delta = round(float(exact_spread), 4)
        max_trial_delta = round(float(max(all_trial_pts) - min(all_trial_pts)), 4) if all_trial_pts else 0.0
        if not vals or any(v <= 0 for v in vals):
            prompt_parity_ok = False
        elif exact_spread > tol_frac:
            prompt_parity_ok = False
        prompt_token_check[w] = {
            "avg_prompt_tokens_by_engine": per_eng,
            "expected_reference": exp_ref,
            "max_ref_delta": round(float(max_ref_err), 4),
            "max_trial_delta": max_trial_delta,
            "max_delta": max_delta,
        }

    metric_specs = [
        ("startup", "models_200_ms"),
        ("startup", "first_token_ms"),
        ("memory", "peak_rss_mb"),
        ("memory", "peak_pss_mb"),
    ]
    for w in workloads_run:
        metric_specs.extend([
            (w, "out_tok_s"),
            (w, "ttft_p50_ms"),
            (w, "ttft_p99_ms"),
            (w, "tpot_p50_ms"),
            (w, "tpot_p99_ms"),
        ])
        if w == "W4":
            metric_specs.extend([
                (w, "chunk_tpot_p50_ms"),
                (w, "chunk_tpot_p99_ms"),
            ])

    summary = {}
    any_non_finite_stat = False
    for scope, metric in metric_specs:
        key_name = f"{scope}.{metric}"
        higher_better = METRIC_HIGHER_IS_BETTER[metric]
        engine_means = {}
        engine_means_raw = {}
        non_finite_stat = False
        # Pair strictly by block_id: map block_id -> mean metric value per engine
        block_map = {e: {} for e in engines}
        block_disq = {e: {} for e in engines}

        for b in blocks:
            for e in engines:
                trs = by_be.get((b, e), [])
                if trs:
                    vals = [extract_trial_metric(t, scope, metric) for t in trs]
                    metric_bad = any(not is_valid_pos_finite(v) for v in vals)
                    mean_b = (sum(vals) / len(vals)) if not metric_bad else None
                    if not metric_bad and not math.isfinite(mean_b):
                        metric_bad = True
                        non_finite_stat = True
                    if metric_bad:
                        any_disqualified = True
                    block_disq[e][b] = metric_bad or any(t.get("disqualified", False) for t in trs)
                    if not metric_bad:
                        block_map[e][b] = mean_b

        for e in engines:
            vs = [block_map[e][b] for b in blocks if b in block_map[e]]
            if vs:
                mean_e = sum(vs) / len(vs)
                if not math.isfinite(mean_e):
                    non_finite_stat = True
                    engine_means_raw[e] = float("nan")
                    engine_means[e] = None
                else:
                    engine_means_raw[e] = mean_e
                    engine_means[e] = round(mean_e, 3)
            else:
                engine_means_raw[e] = 0.0
                engine_means[e] = 0.0

        contrasts = {}
        win_all = True
        trailing_any = False
        invalid_any = (len(blocks) < 2) or (len(rivals) == 0)
        for rv in rivals:
            diffs = []
            contrast_invalid = False
            contrast_non_finite = False
            mean_a = engine_means_raw.get("alien")
            mean_r = engine_means_raw.get(rv)
            if not is_valid_finite_num(mean_a) or not is_valid_finite_num(mean_r):
                contrast_non_finite = True
            overall_ratio = None
            if is_valid_pos_finite(mean_a) and is_valid_pos_finite(mean_r):
                overall_ratio = mean_a / mean_r
                if not math.isfinite(overall_ratio):
                    contrast_non_finite = True
            for b in blocks:
                if b not in block_map["alien"] or b not in block_map[rv]:
                    contrast_invalid = True
                    continue
                if block_disq["alien"].get(b, False) or block_disq[rv].get(b, False):
                    contrast_invalid = True
                    continue
                a_val = block_map["alien"][b]
                r_val = block_map[rv][b]
                if not is_valid_pos_finite(a_val) or not is_valid_pos_finite(r_val):
                    contrast_invalid = True
                    contrast_non_finite = True
                    continue
                block_ratio = a_val / r_val
                if not math.isfinite(block_ratio):
                    contrast_invalid = True
                    contrast_non_finite = True
                    continue
                if higher_better:
                    d = 100.0 * (a_val - r_val) / r_val
                else:
                    d = 100.0 * (r_val - a_val) / r_val
                if not math.isfinite(d):
                    contrast_invalid = True
                    contrast_non_finite = True
                    continue
                diffs.append(d)
            if contrast_non_finite:
                ci = _disqualified_ci(len(diffs))
            else:
                ci = compute_paired_ci(diffs, mean_a=mean_a, mean_r=mean_r, ratio=overall_ratio)
            contrasts[f"alien_vs_{rv}"] = ci
            ci_lo = ci.get("ci_low_pct")
            ci_hi = ci.get("ci_high_pct")
            ci_mean = ci.get("mean_pct")
            ci_sd = ci.get("sd_pct")
            ci_finite_ok = (
                not ci.get("non_finite", False)
                and ci.get("status") != "DISQUALIFIED"
                and is_valid_finite_num(ci_lo)
                and is_valid_finite_num(ci_hi)
                and is_valid_finite_num(ci_mean)
                and is_valid_finite_num(ci_sd)
                and math.isfinite(ci_lo)
                and math.isfinite(ci_hi)
            )
            if contrast_non_finite or not ci_finite_ok:
                non_finite_stat = True
                win_all = False
            elif contrast_invalid or ci["n"] < 2 or ci["n"] != len(blocks):
                invalid_any = True
                win_all = False
            else:
                if not (math.isfinite(ci_lo) and math.isfinite(ci_hi)) or ci_lo <= 0.0:
                    win_all = False
                if math.isfinite(ci_hi) and ci_hi < 0.0:
                    trailing_any = True

        if non_finite_stat:
            any_non_finite_stat = True

        # NEVER award WIN_NO1 when any trial is disqualified, prompt parity failed, any derived stat is non-finite, blocks < 2, or rival data invalid!
        if any_disqualified or not prompt_parity_ok or non_finite_stat:
            verdict = "DISQUALIFIED"
        elif invalid_any:
            verdict = "INVALID"
        elif win_all:
            verdict = "WIN_NO1"
        elif trailing_any:
            verdict = "TRAILING"
        else:
            verdict = "TIE_OR_EQUIV"

        summary[key_name] = {
            "scope": scope,
            "metric": metric,
            "higher_is_better": higher_better,
            "means": engine_means,
            "contrasts": contrasts,
            "verdict": verdict,
        }

    # Global disqualification: if ANY metric hit a non-finite statistic or bad value, ZERO rows may retain WIN_NO1!
    if any_disqualified or not prompt_parity_ok or any_non_finite_stat:
        for entry in summary.values():
            entry["verdict"] = "DISQUALIFIED"

    return summary, prompt_token_check, prompt_parity_ok


# ============================================================================
# Bullet-List Report Formatter (STRICTLY ZERO Em Dashes & ZERO Markdown Tables)
# ============================================================================
def format_bullet_report(report):
    lines = []
    lines.append("# AlienServe-Scale Gate B Paired ABBA Benchmark Report")
    lines.append("")
    lines.append("## Run Configuration & Controls")
    lines.append(f"- Timestamp UTC: {report['timestamp_utc']}")
    lines.append(f"- Model directory: {report['model_dir']}")
    lines.append(f"- Paired ABBA blocks: N={report['blocks']} (df={max(0, report['blocks'] - 1)}, 95% Student-t CI)")
    lines.append(f"- Engines compared: {', '.join(['alien'] + report['rivals'])}")
    lines.append(f"- Workloads executed: {', '.join(report['workloads'])}")
    lines.append(f"- Max completion tokens: {report['max_tokens']} (ignore_eos=true, strict 100% exact requirement)")
    lines.append(f"- W4 Poisson rate: {report['poisson_qps']} QPS (seed=42, N=256)")
    lines.append(f"- Prompts SHA-256: {report['prompts_sha256']}")
    lines.append(f"- AlienServe-Scale binary SHA-256: {report['alien_binary_sha256']}")
    lines.append(f"- Disqualified trials: {report['disqualified_trials']} / {len(report['trials'])}")
    lines.append("")

    lines.append("## Equal-Work Prompt Token Parity")
    for w, info in report["prompt_token_parity"].items():
        per_e = ", ".join(f"{e}={v}" for e, v in info["avg_prompt_tokens_by_engine"].items())
        lines.append(f"- {w}: {per_e} (max_delta={info['max_delta']})")
    lines.append("")

    lines.append("## Paired Block-Difference Results (Positive % = Alien Wins)")
    for k, entry in report["summary"].items():
        means_str = ", ".join(f"{e}={v}" for e, v in entry["means"].items())
        lines.append(f"- {k} [{entry['verdict']}]:")
        lines.append(f"  - Means: {means_str}")
        for cname, ci in entry["contrasts"].items():
            if ci.get("non_finite") or ci.get("mean_pct") is None or ci.get("ci_low_pct") is None or ci.get("ci_high_pct") is None:
                lines.append(
                    f"  - {cname}: DISQUALIFIED (non-finite statistic, df={ci.get('df', 0)})"
                )
            else:
                lines.append(
                    f"  - {cname}: mean={ci['mean_pct']:+.2f}%, 95% t-CI=[{ci['ci_low_pct']:+.2f}%, {ci['ci_high_pct']:+.2f}%] "
                    f"(df={ci['df']}, blocks={ci['block_diffs_pct']})"
                )
    lines.append("")
    return "\n".join(lines)


# ============================================================================
# CLI Main
# ============================================================================
def main():
    ap = argparse.ArgumentParser(description="Gate B N=5 Paired ABBA Benchmark Orchestrator")
    ap.add_argument("--model", required=True, help="Model directory path (e.g. /path/to/Qwen3-32B)")
    ap.add_argument("--blocks", type=int, default=5, help="Number of paired ABBA blocks (default: 5, df=4)")
    ap.add_argument("--rivals", default="vllm,sglang", help="Comma-separated rivals: vllm, sglang, or vllm,sglang")
    ap.add_argument("--workload", default="all", help="Workload: all or one of W1,W2_c16,W2_c64,W2_c128,W3,W4,W5_stoch")
    ap.add_argument("--poisson-qps", type=float, default=12.0, help="W4 pinned Poisson arrival rate (QPS)")
    ap.add_argument("--max-tokens", type=int, default=128)
    ap.add_argument("--port", type=int, default=18200)
    ap.add_argument("--bench-bin", default=DEFAULT_BENCH_BIN)
    ap.add_argument("--alien-bin", default=ALIEN_SERVE_BIN)
    ap.add_argument("--out-json", required=True)
    ap.add_argument("--out-report", default="")
    ap.add_argument("--log-dir", default="")
    args = ap.parse_args()
    if args.max_tokens < 1:
        ap.error("--max-tokens must be >= 1")
    if args.blocks < 1:
        ap.error("--blocks must be >= 1")

    rivals = [r.strip() for r in args.rivals.split(",") if r.strip()]
    for r in rivals:
        if r not in ("vllm", "sglang"):
            raise ValueError(f"Unsupported rival '{r}'. Must be 'vllm' or 'sglang'.")
    workloads_run = ALL_WORKLOADS if args.workload == "all" else [args.workload]

    bench_bin = ensure_bench_binary(args.bench_bin)
    log_dir = args.log_dir or os.path.join(os.path.dirname(os.path.abspath(args.out_json)), "abba_logs")
    os.makedirs(log_dir, exist_ok=True)
    prompts_path = os.path.join(log_dir, "prompts_corpus.json")
    prompts_path, prompts_sha, expected_pt = build_prompt_corpus(args.model, prompts_path, w4_n=256)

    # Mirrored ABBA schedule per block:
    # 1 rival:  [alien, rival, rival, alien]
    # 2 rivals: [alien, vllm, sglang, sglang, vllm, alien] (every contrast is strict A-B-B-A!)
    half = ["alien"] + rivals
    block_order = half + list(reversed(half))

    gpus_initial = wait_for_idle_gpus(timeout_s=45)
    trials = []
    for b in range(args.blocks):
        for s_idx, eng in enumerate(block_order):
            tr = run_one_engine_trial(
                engine_name=eng,
                block_idx=b,
                slot_idx=s_idx,
                model_dir=args.model,
                port=args.port,
                bench_bin=bench_bin,
                prompts_path=prompts_path,
                workloads_arg=args.workload,
                poisson_qps=args.poisson_qps,
                max_tokens=args.max_tokens,
                log_dir=log_dir,
                alien_bin=args.alien_bin,
                expected_prompt_avg=expected_pt,
            )
            trials.append(tr)

    validate_all_trial_metrics(
        trials,
        workloads_run=workloads_run,
        expected_prompt_avg=expected_pt,
        max_tokens=args.max_tokens,
    )
    summary, prompt_token_parity, prompt_parity_ok = analyze_abba_blocks(
        trials,
        rivals,
        workloads_run,
        expected_prompt_avg=expected_pt,
        max_tokens=args.max_tokens,
    )
    disq_count = sum(1 for t in trials if t["disqualified"])

    report = {
        "timestamp_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "model_dir": args.model,
        "blocks": args.blocks,
        "block_order": block_order,
        "rivals": rivals,
        "workloads": workloads_run,
        "max_tokens": args.max_tokens,
        "poisson_qps": args.poisson_qps,
        "prompts_sha256": prompts_sha,
        "expected_prompt_avg_tokens": {
            k: v["ref_avg_prompt_tokens"] for k, v in expected_pt.items()
        },
        "ref_prompt_totals": {
            k: {"sum_tokens": v["sum_tokens"], "num_reqs": v["num_reqs"]} for k, v in expected_pt.items()
        },
        "alien_binary": args.alien_bin,
        "alien_binary_sha256": sha256_file(args.alien_bin),
        "bench_driver_bin": bench_bin,
        "gpus": gpus_initial,
        "disqualified_trials": disq_count,
        "prompt_parity_ok": prompt_parity_ok,
        "prompt_token_parity": prompt_token_parity,
        "summary": summary,
        "trials": trials,
    }

    os.makedirs(os.path.dirname(os.path.abspath(args.out_json)), exist_ok=True)
    with open(args.out_json, "w") as f:
        json.dump(report, f, indent=2)

    bullet_txt = format_bullet_report(report)
    out_report = args.out_report or os.path.splitext(args.out_json)[0] + "_report.md"
    with open(out_report, "w") as f:
        f.write(bullet_txt)

    print(bullet_txt)
    print(f"Saved structured JSON: {args.out_json}")
    print(f"Saved bullet report:   {out_report}")
    any_row_disq = any(e.get("verdict") == "DISQUALIFIED" for e in summary.values())
    if disq_count > 0 or not prompt_parity_ok or any_row_disq:
        sys.exit(2)


if __name__ == "__main__":
    main()
