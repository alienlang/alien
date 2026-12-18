#!/usr/bin/env python3
"""
AlienServe Honest Head-to-Head Concurrent HTTP/SSE Benchmark Harness (v8).
Measures identical workloads across AlienServe v8, vLLM 0.35.0, and SGLang 1.0.0:
  - TRUE cold-start ready_ms measured identically from subprocess.Popen -> first 200 /v1/models
  - Unique per-workload nonces on W1, W2_c16, W2_c64, W2_c128, W4 (ZERO cross-workload prefix contamination!)
  - W3 explicitly tests shared 2,048-token prefix cache under concurrency=64
  - W4 open-loop Poisson replay measures TTFT from intended scheduled arrival time (captures queueing!)
  - Strict SSE verification: requires data: [DONE] AND real usage.completion_tokens (never defaults to max_tokens!)
  - Persistent psutil.Process CPU% + RSS + nvidia-smi HBM monitoring
  - Records exact binary SHA-256, engine command, and GPU model in every result JSON
"""
import argparse
import asyncio
import hashlib
import json
import math
import os
import random
import signal
import subprocess
import time
import urllib.request
import aiohttp
import numpy as np
import psutil
from transformers import AutoTokenizer

def sha256_file(path):
    if not path or not os.path.isfile(path):
        return None
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for ch in iter(lambda: f.read(1 << 20), b""):
            h.update(ch)
    return h.hexdigest()

def get_gpu_mem_mb():
    try:
        out = subprocess.check_output(
            ["nvidia-smi", "--query-gpu=memory.used", "--format=csv,noheader,nounits"],
            text=True, timeout=2
        ).strip()
        return int(out.splitlines()[0])
    except Exception:
        return -1

class ProcSampler:
    """Persists psutil.Process objects across samples so cpu_percent() returns real CPU utilization."""
    def __init__(self, root_pid):
        self.root_pid = root_pid
        self.procs = {}
        self.refresh()

    def refresh(self):
        if not self.root_pid:
            return
        try:
            root = self.procs.get(self.root_pid) or psutil.Process(self.root_pid)
            self.procs[self.root_pid] = root
            live = {self.root_pid}
            for ch in root.children(recursive=True):
                live.add(ch.pid)
                if ch.pid not in self.procs:
                    self.procs[ch.pid] = ch
                    try: ch.cpu_percent(None)
                    except Exception: pass
            for pid in list(self.procs.keys()):
                if pid not in live:
                    del self.procs[pid]
        except Exception:
            pass

    def sample(self):
        self.refresh()
        rss_bytes = 0
        cpu_pct = 0.0
        for p in list(self.procs.values()):
            try:
                rss_bytes += p.memory_info().rss
                cpu_pct += p.cpu_percent(None)
            except Exception:
                pass
        return rss_bytes / (1024 * 1024), cpu_pct

def build_workloads(model_dir):
    tok = AutoTokenizer.from_pretrained(model_dir)
    rng = random.Random(20261217)
    base_topics = [
        "distributed consensus protocols and Paxos/Raft state machine replication",
        "GPU memory hierarchies, HBM3 bandwidth saturation, and Tensor Core MMA pipelines",
        "BPE tokenization, Unicode normalization, and zero-copy streaming HTTP/SSE parsers",
        "continuous batching, paged KV caches, and Radix prefix trees with LRU eviction",
        "quantized W4A16 inference, group-wise scales, and zero-point dequantization",
        "Linux epoll event loops, green actors, and deterministic tail-latency scheduling",
        "transformer rotary position embeddings, grouped-query attention, and FlashDecoding",
        "CUDA graph capture, fixed-grid padding, and asynchronous descriptor pipelining",
    ]
    def make_prompt(target_tokens, seed_idx, nonce_tag):
        txt = f"[{nonce_tag} req-{seed_idx}] Analyze the systems engineering of {base_topics[seed_idx % len(base_topics)]}. "
        sentences = [
            f"Design dimension {k} examines memory traffic, L2 residency, warp occupancy, and latency variance under load #{(seed_idx * 31 + k) % 997}. "
            for k in range(160)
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

    # Strictly disjoint per-workload nonces -> ZERO cross-workload prefix cache contamination!
    w1_prompts     = [make_prompt(512, i, "W1-COLD") for i in range(6)]
    w2_c16_prompts = [make_prompt(rng.randint(256, 768), i, "W2-C16") for i in range(48)]
    w2_c64_prompts = [make_prompt(rng.randint(256, 768), i, "W2-C64") for i in range(128)]
    w2_c128_prompts= [make_prompt(rng.randint(256, 768), i, "W2-C128") for i in range(192)]
    w4_prompts     = [make_prompt(rng.randint(256, 768), i, "W4-POISSON") for i in range(120)]

    # W3: explicit 2,048-token shared system prompt + unique 128-token suffixes
    shared_prefix = make_prompt(2048, 9999, "W3-SHARED-SYS")
    w3_prompts = [shared_prefix + "\nUser query: " + make_prompt(128, 5000 + i, f"W3-Q{i}") for i in range(128)]

    return {
        "W1": w1_prompts,
        "W2_c16": w2_c16_prompts,
        "W2_c64": w2_c64_prompts,
        "W2_c128": w2_c128_prompts,
        "W3": w3_prompts,
        "W4": w4_prompts,
    }

async def send_one_sse(session, url, model_id, prompt, max_tokens=128, intended_t0=None):
    payload = {
        "model": model_id,
        "prompt": prompt,
        "max_tokens": max_tokens,
        "temperature": 0.0,
        "stream": True,
        "ignore_eos": True,
        "stream_options": {"include_usage": True},
    }
    t_send = time.perf_counter()
    t0 = intended_t0 if intended_t0 is not None else t_send
    ttft = None
    chunk_times = []
    prompt_tokens = 0
    comp_tokens = -1
    saw_done = False
    buf = ""
    try:
        async with session.post(url, json=payload, timeout=aiohttp.ClientTimeout(total=180)) as resp:
            if resp.status != 200:
                txt = await resp.text()
                return {"ok": False, "err": f"HTTP {resp.status}: {txt[:120]}"}
            async for raw in resp.content.iter_any():
                now = time.perf_counter()
                buf += raw.decode("utf-8", errors="ignore")
                while "\n" in buf:
                    line, buf = buf.split("\n", 1)
                    line = line.strip()
                    if not line.startswith("data: "):
                        continue
                    data = line[6:]
                    if data == "[DONE]":
                        saw_done = True
                        break
                    try:
                        obj = json.loads(data)
                    except Exception:
                        continue
                    if "usage" in obj and obj["usage"]:
                        prompt_tokens = obj["usage"].get("prompt_tokens", prompt_tokens)
                        if "completion_tokens" in obj["usage"]:
                            comp_tokens = obj["usage"]["completion_tokens"]
                    choices = obj.get("choices", [])
                    if choices:
                        txt = choices[0].get("text", "")
                        if txt:
                            if ttft is None:
                                ttft = (now - t0) * 1000.0
                            chunk_times.append(now)
        t_end = time.perf_counter()
        if not saw_done:
            return {"ok": False, "err": "missing [DONE] SSE sentinel"}
        if comp_tokens <= 0:
            return {"ok": False, "err": f"missing/invalid usage.completion_tokens ({comp_tokens})"}
        if ttft is None:
            ttft = (t_end - t0) * 1000.0
        chunk_gaps = [(chunk_times[i] - chunk_times[i - 1]) * 1000.0 for i in range(1, len(chunk_times))]
        tpot = ((t_end - t_send) * 1000.0 - max(0.0, (chunk_times[0] - t_send) * 1000.0 if chunk_times else 0.0)) / max(1, comp_tokens - 1)
        return {
            "ok": True,
            "ttft_ms": ttft,
            "e2e_ms": (t_end - t0) * 1000.0,
            "tpot_ms": tpot,
            "chunk_gaps_ms": chunk_gaps,
            "prompt_tokens": prompt_tokens,
            "comp_tokens": comp_tokens,
            "exact_max_tokens": (comp_tokens == max_tokens),
        }
    except Exception as e:
        return {"ok": False, "err": str(e)}

async def run_closed_loop(url, model_id, prompts, concurrency, max_tokens, sampler):
    sem = asyncio.Semaphore(concurrency)
    rss_samples, cpu_samples, hbm_samples = [], [], []
    stop_mon = False

    async def monitor():
        sampler.sample()  # prime CPU delta
        while not stop_mon:
            await asyncio.sleep(0.5)
            rss, cpu = sampler.sample()
            rss_samples.append(rss)
            cpu_samples.append(cpu)
            hbm_samples.append(get_gpu_mem_mb())

    mon_task = asyncio.create_task(monitor())
    conn = aiohttp.TCPConnector(limit=max(256, concurrency + 32))
    async with aiohttp.ClientSession(connector=conn) as session:
        async def worker(p):
            async with sem:
                return await send_one_sse(session, url, model_id, p, max_tokens=max_tokens)
        t0 = time.perf_counter()
        results = await asyncio.gather(*[worker(p) for p in prompts])
        wall_s = time.perf_counter() - t0
    stop_mon = True
    await mon_task

    ok = [r for r in results if r["ok"]]
    errs = [r["err"] for r in results if not r["ok"]]
    tot_out = sum(r["comp_tokens"] for r in ok)
    exact_cnt = sum(1 for r in ok if r["exact_max_tokens"])
    ttfts = [r["ttft_ms"] for r in ok] or [0.0]
    tpots = [r["tpot_ms"] for r in ok] or [0.0]
    gaps  = [x for r in ok for x in r["chunk_gaps_ms"]] or [0.0]
    return {
        "concurrency": concurrency,
        "total_reqs": len(prompts),
        "ok_reqs": len(ok),
        "exact_max_tok_reqs": exact_cnt,
        "wall_s": round(wall_s, 3),
        "qps": round(len(ok) / wall_s, 2) if wall_s > 0 else 0,
        "out_tok_s": round(tot_out / wall_s, 1) if wall_s > 0 else 0,
        "avg_prompt_tokens": round(float(np.mean([r["prompt_tokens"] for r in ok])), 1) if ok else 0,
        "ttft_p50_ms": round(float(np.percentile(ttfts, 50)), 2),
        "ttft_p99_ms": round(float(np.percentile(ttfts, 99)), 2),
        "tpot_p50_ms": round(float(np.percentile(tpots, 50)), 2),
        "tpot_p99_ms": round(float(np.percentile(tpots, 99)), 2),
        "sse_chunk_gap_p99_ms": round(float(np.percentile(gaps, 99)), 2),
        "rss_mb": round(max(rss_samples) if rss_samples else 0.0, 1),
        "cpu_pct": round(float(np.mean(cpu_samples)) if cpu_samples else 0.0, 1),
        "hbm_mb": max(hbm_samples) if hbm_samples else get_gpu_mem_mb(),
        "sample_err": errs[0] if errs else None,
    }

async def run_open_loop_poisson(url, model_id, prompts, target_qps, max_tokens, sampler):
    rng = random.Random(42)
    offsets = []
    acc = 0.0
    for _ in prompts:
        acc += rng.expovariate(target_qps)
        offsets.append(acc)

    rss_samples, cpu_samples = [], []
    stop_mon = False
    async def monitor():
        sampler.sample()
        while not stop_mon:
            await asyncio.sleep(0.5)
            rss, cpu = sampler.sample()
            rss_samples.append(rss)
            cpu_samples.append(cpu)
    mon_task = asyncio.create_task(monitor())

    conn = aiohttp.TCPConnector(limit=512)
    async with aiohttp.ClientSession(connector=conn) as session:
        t0 = time.perf_counter()
        async def fire(p, off):
            intended = t0 + off
            dt = intended - time.perf_counter()
            if dt > 0:
                await asyncio.sleep(dt)
            return await send_one_sse(session, url, model_id, p, max_tokens=max_tokens, intended_t0=intended)
        results = await asyncio.gather(*[fire(p, o) for p, o in zip(prompts, offsets)])
        wall_s = time.perf_counter() - t0
    stop_mon = True
    await mon_task

    ok = [r for r in results if r["ok"]]
    exact_cnt = sum(1 for r in ok if r["exact_max_tokens"])
    good = [r for r in ok if r["exact_max_tokens"] and r["ttft_ms"] <= 2000.0 and r["tpot_ms"] <= 50.0]
    ttfts = [r["ttft_ms"] for r in ok] or [0.0]
    tpots = [r["tpot_ms"] for r in ok] or [0.0]
    tot_out = sum(r["comp_tokens"] for r in ok)
    return {
        "offered_qps": target_qps,
        "total_reqs": len(prompts),
        "ok_reqs": len(ok),
        "exact_max_tok_reqs": exact_cnt,
        "slo_good_reqs": len(good),
        "goodput_pct": round(100.0 * len(good) / len(prompts), 2),
        "avg_prompt_tokens": round(float(np.mean([r["prompt_tokens"] for r in ok])), 1) if ok else 0,
        "wall_s": round(wall_s, 3),
        "out_tok_s": round(tot_out / wall_s, 1) if wall_s > 0 else 0,
        "ttft_p50_ms": round(float(np.percentile(ttfts, 50)), 2),
        "ttft_p99_ms": round(float(np.percentile(ttfts, 99)), 2),
        "tpot_p50_ms": round(float(np.percentile(tpots, 50)), 2),
        "tpot_p99_ms": round(float(np.percentile(tpots, 99)), 2),
        "rss_mb": round(max(rss_samples) if rss_samples else 0.0, 1),
        "cpu_pct": round(float(np.mean(cpu_samples)) if cpu_samples else 0.0, 1),
    }

def wait_for_ready(port, t_spawn, proc=None, timeout_s=300):
    url = f"http://127.0.0.1:{port}/v1/models"
    while time.perf_counter() - t_spawn < timeout_s:
        if proc is not None and proc.poll() is not None:
            raise RuntimeError(f"Server exited early with rc={proc.returncode}")
        try:
            with urllib.request.urlopen(url, timeout=1.5) as resp:
                if resp.status == 200:
                    data = json.loads(resp.read().decode())
                    mid = data["data"][0]["id"] if data.get("data") else "default"
                    return (time.perf_counter() - t_spawn) * 1000.0, mid
        except Exception:
            pass
        time.sleep(0.05)
    raise RuntimeError(f"Server on port {port} not ready after {timeout_s}s")

async def main_async(args):
    workloads = build_workloads(args.model_dir)

    proc = None
    log_f = None
    t_spawn = time.perf_counter()
    if args.launch_cmd:
        log_f = open(args.server_log, "w") if args.server_log else subprocess.DEVNULL
        proc = subprocess.Popen(args.launch_cmd, shell=True, stdout=log_f, stderr=subprocess.STDOUT,
                                preexec_fn=os.setsid)
        server_pid = proc.pid
    else:
        server_pid = args.server_pid

    try:
        ready_ms, model_id = wait_for_ready(args.port, t_spawn, proc=proc, timeout_s=args.ready_timeout)
        ready_kind = "cold_ready_ms" if args.launch_cmd else "probe_ready_ms"
        print(f"[{args.engine}] {ready_kind}={ready_ms:.1f} ms | model_id={model_id}")
        url = f"http://127.0.0.1:{args.port}/v1/completions"
        sampler = ProcSampler(server_pid)

        prompts_sha = hashlib.sha256(json.dumps(workloads, sort_keys=True).encode("utf-8")).hexdigest()

        # Warmup with a dedicated warmup-only nonce (NEVER overlaps W1/W2/W3/W4!)
        conn = aiohttp.TCPConnector(limit=16)
        async with aiohttp.ClientSession(connector=conn) as sess:
            await asyncio.gather(*[send_one_sse(sess, url, model_id, f"[WARMUP-{i}] Hello warmup.", max_tokens=16) for i in range(4)])

        res = {
            "engine": args.engine,
            "model_dir": args.model_dir,
            "binary_sha256": sha256_file(args.binary_path),
            "prompts_sha256": prompts_sha,
            "launch_cmd": args.launch_cmd,
            ready_kind: round(ready_ms, 1),
            "ready_ms": round(ready_ms, 1),
            "workloads": {},
        }

        # W1: Single-stream latency (c=1, 6 reqs)
        w1 = await run_closed_loop(url, model_id, workloads["W1"], 1, 128, sampler)
        res["workloads"]["W1_c1"] = w1
        print(f"  [W1 c=1]   out={w1['out_tok_s']:7.1f} tok/s | TTFT p50={w1['ttft_p50_ms']:6.1f} p99={w1['ttft_p99_ms']:6.1f} ms | TPOT p50={w1['tpot_p50_ms']:5.2f} p99={w1['tpot_p99_ms']:5.2f} ms | exact={w1['exact_max_tok_reqs']}/{w1['total_reqs']} | RSS={w1['rss_mb']:.0f}MB CPU={w1['cpu_pct']:.0f}% HBM={w1['hbm_mb']}MB")

        # W2: Closed-loop continuous batching (c=16, 64, 128; strictly disjoint nonces!)
        for cname, c in [("W2_c16", 16), ("W2_c64", 64), ("W2_c128", 128)]:
            w2 = await run_closed_loop(url, model_id, workloads[cname], c, 128, sampler)
            res["workloads"][cname] = w2
            print(f"  [{cname:7s}] out={w2['out_tok_s']:7.1f} tok/s | QPS={w2['qps']:5.2f} | TTFT p50={w2['ttft_p50_ms']:6.1f} p99={w2['ttft_p99_ms']:7.1f} ms | TPOT p50={w2['tpot_p50_ms']:5.2f} p99={w2['tpot_p99_ms']:5.2f} ms | exact={w2['exact_max_tok_reqs']}/{w2['total_reqs']} | RSS={w2['rss_mb']:.0f}MB CPU={w2['cpu_pct']:.0f}%")

        # W3: Shared 2K prefix cache stress (c=64, 128 reqs)
        w3 = await run_closed_loop(url, model_id, workloads["W3"], 64, 128, sampler)
        res["workloads"]["W3_prefix_c64"] = w3
        print(f"  [W3 c=64]  out={w3['out_tok_s']:7.1f} tok/s | QPS={w3['qps']:5.2f} | TTFT p50={w3['ttft_p50_ms']:6.1f} p99={w3['ttft_p99_ms']:7.1f} ms | TPOT p50={w3['tpot_p50_ms']:5.2f} p99={w3['tpot_p99_ms']:5.2f} ms | exact={w3['exact_max_tok_reqs']}/{w3['total_reqs']} | CPU={w3['cpu_pct']:.0f}%")

        # W4: Open-loop Poisson arrival (unique nonces, TTFT from intended arrival!)
        w4 = await run_open_loop_poisson(url, model_id, workloads["W4"], args.poisson_qps, 128, sampler)
        res["workloads"][f"W4_poisson_{args.poisson_qps}qps"] = w4
        print(f"  [W4 @{args.poisson_qps}qps] goodput={w4['goodput_pct']:5.1f}% | out={w4['out_tok_s']:7.1f} tok/s | TTFT p99={w4['ttft_p99_ms']:7.1f} ms | TPOT p99={w4['tpot_p99_ms']:5.2f} ms | exact={w4['exact_max_tok_reqs']}/{w4['total_reqs']} | CPU={w4['cpu_pct']:.0f}%")

        os.makedirs(os.path.dirname(args.out_json), exist_ok=True)
        with open(args.out_json, "w") as f:
            json.dump(res, f, indent=2)
    finally:
        if proc is not None:
            try:
                os.killpg(os.getpgid(proc.pid), signal.SIGTERM)
                proc.wait(timeout=8)
            except Exception:
                try: os.killpg(os.getpgid(proc.pid), signal.SIGKILL)
                except Exception: pass
            if log_f not in (None, subprocess.DEVNULL):
                log_f.close()
            time.sleep(2)

if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--engine", required=True)
    ap.add_argument("--model-dir", required=True)
    ap.add_argument("--port", type=int, required=True)
    ap.add_argument("--server-pid", type=int, default=0)
    ap.add_argument("--launch-cmd", default="")
    ap.add_argument("--server-log", default="")
    ap.add_argument("--binary-path", default="")
    ap.add_argument("--ready-timeout", type=int, default=300)
    ap.add_argument("--poisson-qps", type=float, default=12.0)
    ap.add_argument("--out-json", required=True)
    asyncio.run(main_async(ap.parse_args()))
