#!/usr/bin/env python3
"""
AlienServe Wave 3 Pillar 3 Benchmark:
Pure-Alien Radix KV Prefix Cache + 8-Way Cascade FlashDecoding + Non-HOL Cold Coalescing
vs vLLM 0.35.0 (--enable-prefix-caching) and SGLang 1.0.0 (RadixAttention).

Workloads (context length 12,288):
  1. P2K_c32: 2K-token shared system prompt, concurrency 32, 64 reqs, 128 out toks
  2. P4K_c32: 4K-token shared system prompt, concurrency 32, 64 reqs, 128 out toks
  3. P8K_c16: 8K-token shared system prompt, concurrency 16, 32 reqs, 128 out toks
  4. MultiTurn_4t_c16: 16 concurrent 4-turn conversations over a 2K shared system prompt
"""
import argparse
import asyncio
import json
import os
import signal
import subprocess
import sys
import time
import urllib.request
from pathlib import Path
import aiohttp
import numpy as np
from transformers import AutoTokenizer

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _bench_common import write_compact_json

def wait_ready(port, proc, timeout_s=300):
    t0 = time.perf_counter()
    while time.perf_counter() - t0 < timeout_s:
        if proc.poll() is not None:
            raise RuntimeError(f"Server exited early rc={proc.returncode}")
        try:
            with urllib.request.urlopen(f"http://127.0.0.1:{port}/v1/models", timeout=2) as r:
                if r.status == 200:
                    return json.loads(r.read().decode())["data"][0]["id"]
        except Exception:
            time.sleep(0.25)
    raise TimeoutError("Server did not become ready")

def make_prefix(tok, target_toks, tag):
    unit = f"Policy document section ({tag}): Distributed GPU inference servers use paged KV memory, radix prefix trees, and CUDA graphs to maximize throughput while bounding tail latency. "
    s = unit * (target_toks // 24 + 8)
    ids = tok.encode(s, add_special_tokens=False)[:target_toks]
    return tok.decode(ids)

async def send_comp(sess, url, model_id, prompt, max_tokens=128):
    payload = {
        "model": model_id,
        "prompt": prompt,
        "max_tokens": max_tokens,
        "temperature": 0.0,
        "ignore_eos": True,
        "stream": True,
        "stream_options": {"include_usage": True},
    }
    t0 = time.perf_counter()
    t_first = None
    chunks = []
    ptoks = 0
    cached = 0
    ctoks = 0
    async with sess.post(url, json=payload) as r:
        assert r.status == 200, f"HTTP {r.status}: {await r.text()}"
        async for raw in r.content:
            line = raw.decode("utf-8", errors="replace").strip()
            if not line.startswith("data:"): continue
            body = line[5:].strip()
            if body == "[DONE]": break
            now = time.perf_counter()
            try: ev = json.loads(body)
            except Exception: continue
            u = ev.get("usage")
            if u:
                ptoks = int(u.get("prompt_tokens", ptoks))
                ctoks = int(u.get("completion_tokens", ctoks))
                ptd = u.get("prompt_tokens_details") or {}
                if ptd.get("cached_tokens") is not None:
                    cached = int(ptd["cached_tokens"])
            ch = (ev.get("choices") or [{}])[0]
            txt = ch.get("text") or ""
            if txt:
                if t_first is None: t_first = now
                chunks.append(txt)
    t_end = time.perf_counter()
    ttft = ((t_first - t0) * 1000.0) if t_first else ((t_end - t0) * 1000.0)
    tpot = ((t_end - t_first) * 1000.0 / max(1, ctoks - 1)) if t_first and ctoks > 1 else 0.0
    return {"text": "".join(chunks), "ttft_ms": ttft, "tpot_ms": tpot, "ptoks": ptoks, "cached": cached, "ctoks": ctoks}

async def run_shared_prefix(url, model_id, prefix_txt, concurrency, n_reqs, max_tokens=128):
    prompts = [f"{prefix_txt}\n\nUser Question #{i}: Summarize key architectural tradeoffs for query variant {i}." for i in range(n_reqs)]
    sem = asyncio.Semaphore(concurrency)
    conn = aiohttp.TCPConnector(limit=max(128, concurrency * 2))
    async with aiohttp.ClientSession(connector=conn) as sess:
        t0 = time.perf_counter()
        async def one(p):
            async with sem:
                return await send_comp(sess, url, model_id, p, max_tokens)
        res = await asyncio.gather(*[one(p) for p in prompts])
        wall = time.perf_counter() - t0
    tot_out = sum(r["ctoks"] for r in res)
    tot_p = sum(r["ptoks"] for r in res)
    tot_c = sum(r["cached"] for r in res)
    ttfts = [r["ttft_ms"] for r in res]
    tpots = [r["tpot_ms"] for r in res]
    return {
        "n_reqs": n_reqs,
        "concurrency": concurrency,
        "avg_prompt_toks": round(tot_p / max(1, len(res)), 1),
        "cache_hit_pct": round(100.0 * tot_c / max(1, tot_p), 2),
        "wall_s": round(wall, 3),
        "out_tok_s": round(tot_out / wall, 1),
        "ttft_p50_ms": round(float(np.percentile(ttfts, 50)), 2),
        "ttft_p99_ms": round(float(np.percentile(ttfts, 99)), 2),
        "tpot_p50_ms": round(float(np.percentile(tpots, 50)), 2),
    }

async def run_multiturn(url, model_id, prefix_txt, n_sessions=16, n_turns=4, max_tokens=96):
    conn = aiohttp.TCPConnector(limit=max(128, n_sessions * 2))
    async with aiohttp.ClientSession(connector=conn) as sess:
        t0 = time.perf_counter()
        async def run_conv(cid):
            hist = f"{prefix_txt}\n\nConversation #{cid}:\n"
            turn_res = []
            for turn in range(n_turns):
                hist += f"User (turn {turn+1}): Explain subsystem aspect {cid}-{turn+1} in detail.\nAssistant:"
                r = await send_comp(sess, url, model_id, hist, max_tokens)
                hist += r["text"] + "\n"
                turn_res.append(r)
            return turn_res
        all_convs = await asyncio.gather(*[run_conv(c) for c in range(n_sessions)])
        wall = time.perf_counter() - t0
    flat = [r for conv in all_convs for r in conv]
    tot_out = sum(r["ctoks"] for r in flat)
    tot_p = sum(r["ptoks"] for r in flat)
    tot_c = sum(r["cached"] for r in flat)
    ttfts = [r["ttft_ms"] for r in flat]
    t2_plus = [r["ttft_ms"] for conv in all_convs for r in conv[1:]]
    return {
        "sessions": n_sessions,
        "turns": n_turns,
        "total_calls": len(flat),
        "cache_hit_pct": round(100.0 * tot_c / max(1, tot_p), 2),
        "wall_s": round(wall, 3),
        "out_tok_s": round(tot_out / wall, 1),
        "ttft_p50_ms": round(float(np.percentile(ttfts, 50)), 2),
        "ttft_p99_ms": round(float(np.percentile(ttfts, 99)), 2),
        "turn2plus_ttft_p50_ms": round(float(np.percentile(t2_plus, 50)), 2),
    }

async def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--engine", required=True)
    ap.add_argument("--model-dir", required=True)
    ap.add_argument("--port", type=int, required=True)
    ap.add_argument("--launch-cmd", required=True)
    ap.add_argument("--binary-path", default="")
    ap.add_argument("--out", required=True)
    args = ap.parse_args()
    import hashlib
    bin_sha = hashlib.sha256(open(args.binary_path, "rb").read()).hexdigest() if args.binary_path and os.path.exists(args.binary_path) else ""

    tok = AutoTokenizer.from_pretrained(args.model_dir)
    p2k = make_prefix(tok, 2048, "2K-sys")
    p4k = make_prefix(tok, 4096, "4K-sys")
    p8k = make_prefix(tok, 8192, "8K-sys")
    pmt = make_prefix(tok, 2048, "MT-sys")

    proc = subprocess.Popen(args.launch_cmd, shell=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, start_new_session=True)
    try:
        mid = wait_ready(args.port, proc, timeout_s=300)
        url = f"http://127.0.0.1:{args.port}/v1/completions"
        # Warmup 1 short req
        async with aiohttp.ClientSession() as s:
            await send_comp(s, url, mid, "Warmup prompt.", 16)

        rep = {
            "engine": args.engine, "model_id": mid,
            "binary_sha256": bin_sha, "launch_cmd": args.launch_cmd,
            "timestamp": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
            "workloads": {},
        }
        for name, ptxt, c, n in [("P2K_c32", p2k, 32, 64), ("P4K_c32", p4k, 32, 64), ("P8K_c16", p8k, 16, 32)]:
            r = await run_shared_prefix(url, mid, ptxt, c, n, 128)
            rep["workloads"][name] = r
            print(f"  [{args.engine:20s} {name:14s}] out={r['out_tok_s']:6.1f} tok/s | TTFT p50={r['ttft_p50_ms']:6.1f} p99={r['ttft_p99_ms']:7.1f} ms | hit={r['cache_hit_pct']:5.1f}%")
        rmt = await run_multiturn(url, mid, pmt, 16, 4, 96)
        rep["workloads"]["MultiTurn_4t_c16"] = rmt
        print(f"  [{args.engine:20s} MultiTurn_4t  ] out={rmt['out_tok_s']:6.1f} tok/s | TTFT p50={rmt['ttft_p50_ms']:6.1f} turn2+={rmt['turn2plus_ttft_p50_ms']:5.1f} ms | hit={rmt['cache_hit_pct']:5.1f}%")
        write_compact_json(args.out, rep)
        print(f"Saved {args.out}")
    finally:
        try: os.killpg(os.getpgid(proc.pid), signal.SIGTERM)
        except Exception: proc.terminate()
        try: proc.wait(timeout=15)
        except Exception:
            try: os.killpg(os.getpgid(proc.pid), signal.SIGKILL)
            except Exception: proc.kill()
        time.sleep(2.0)

if __name__ == "__main__":
    asyncio.run(main())
