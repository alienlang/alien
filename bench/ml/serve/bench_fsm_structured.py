#!/usr/bin/env python3
"""
AlienServe Wave 3 Pillar 2 Benchmark:
Fused GPU-Resident AlienFSM Structured JSON Decoding (CUDA Graph, 0 host syncs/tok)
vs vLLM 0.35.0 + xgrammar and SGLang 1.0.0 + xgrammar.

Measures:
  - Output tok/s across B = 1, 4, 16, 32, 64
  - p50 / p99 ITL (TPOT) and TTFT
  - Cold grammar compile latency (first request TTFT overhead) & cached latency
  - 100% valid JSON + strict schema conformance rate
  - Overhead vs unconstrained decode at identical concurrency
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

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _bench_common import write_compact_json

SCHEMA = {
    "type": "object",
    "properties": {
        "name": {"type": "string"},
        "age": {"type": "integer"},
        "role": {"type": "string", "enum": ["engineer", "researcher", "manager", "designer"]},
        "active": {"type": "boolean"},
        "score": {"type": "number"},
        "address": {
            "type": "object",
            "properties": {
                "city": {"type": "string"},
                "country": {"type": "string"},
            },
            "required": ["city", "country"],
            "additionalProperties": False,
        },
        "tags": {
            "type": "array",
            "items": {"type": "string"},
            "minItems": 1,
            "maxItems": 4,
        },
    },
    "required": ["name", "age", "role", "active", "score", "address", "tags"],
    "additionalProperties": False,
}

def validate_obj(txt):
    try:
        o = json.loads(txt)
    except Exception:
        return False
    if not isinstance(o, dict): return False
    req = {"name", "age", "role", "active", "score", "address", "tags"}
    if set(o.keys()) != req: return False
    if not isinstance(o["name"], str): return False
    if not isinstance(o["age"], int) or isinstance(o["age"], bool): return False
    if o["role"] not in ("engineer", "researcher", "manager", "designer"): return False
    if not isinstance(o["active"], bool): return False
    if not isinstance(o["score"], (int, float)) or isinstance(o["score"], bool): return False
    addr = o["address"]
    if not isinstance(addr, dict) or set(addr.keys()) != {"city", "country"}: return False
    if not isinstance(addr["city"], str) or not isinstance(addr["country"], str): return False
    tags = o["tags"]
    if not isinstance(tags, list) or not (1 <= len(tags) <= 4) or not all(isinstance(x, str) for x in tags):
        return False
    return True

def wait_ready(port, proc, timeout_s=300):
    t0 = time.perf_counter()
    while time.perf_counter() - t0 < timeout_s:
        if proc.poll() is not None:
            raise RuntimeError(f"Server exited early rc={proc.returncode}")
        try:
            with urllib.request.urlopen(f"http://127.0.0.1:{port}/v1/models", timeout=2) as r:
                if r.status == 200:
                    d = json.loads(r.read().decode())
                    return d["data"][0]["id"]
        except Exception:
            time.sleep(0.25)
    raise TimeoutError("Server did not become ready")

async def send_one_sse_chat(session, url, model_id, prompt, max_tokens, response_format=None, seed=42):
    payload = {
        "model": model_id,
        "messages": [{"role": "user", "content": prompt}],
        "max_tokens": max_tokens,
        "temperature": 0.2,
        "seed": seed,
        "stream": True,
        "stream_options": {"include_usage": True},
    }
    if response_format is not None:
        payload["response_format"] = response_format
    t0 = time.perf_counter()
    t_first = None
    chunks = []
    gaps = []
    t_prev = None
    comp_toks = 0
    async with session.post(url, json=payload) as resp:
        if resp.status != 200:
            err = await resp.text()
            return {"ok": False, "err": f"HTTP {resp.status}: {err[:200]}"}
        async for raw_line in resp.content:
            line = raw_line.decode("utf-8", errors="replace").strip()
            if not line.startswith("data:"):
                continue
            body = line[5:].strip()
            if body == "[DONE]":
                break
            now = time.perf_counter()
            try:
                ev = json.loads(body)
            except Exception:
                continue
            if ev.get("usage"):
                comp_toks = int(ev["usage"].get("completion_tokens", comp_toks))
            ch = (ev.get("choices") or [{}])[0]
            delta = ch.get("delta") or {}
            txt = delta.get("content") or ""
            if txt:
                if t_first is None:
                    t_first = now
                else:
                    gaps.append((now - t_prev) * 1000.0)
                t_prev = now
                chunks.append(txt)
    t_end = time.perf_counter()
    full_txt = "".join(chunks)
    if comp_toks <= 0:
        comp_toks = max(1, len(chunks))
    ttft_ms = ((t_first - t0) * 1000.0) if t_first else ((t_end - t0) * 1000.0)
    tpot_ms = ((t_end - t_first) * 1000.0 / max(1, comp_toks - 1)) if t_first and comp_toks > 1 else 0.0
    return {
        "ok": True,
        "text": full_txt,
        "valid": validate_obj(full_txt) if response_format is not None else True,
        "comp_tokens": comp_toks,
        "ttft_ms": ttft_ms,
        "tpot_ms": tpot_ms,
        "gaps_ms": gaps,
    }

async def run_batch(url, model_id, B, total_reqs, max_tokens, response_format=None):
    prompts = [
        f"Create a detailed employee profile JSON for person #{i} working on distributed systems in Seattle, Tokyo, or London. Output strictly valid JSON."
        for i in range(total_reqs)
    ]
    sem = asyncio.Semaphore(B)
    conn = aiohttp.TCPConnector(limit=max(256, B * 2))
    async with aiohttp.ClientSession(connector=conn) as sess:
        t0 = time.perf_counter()
        async def worker(i):
            async with sem:
                return await send_one_sse_chat(sess, url, model_id, prompts[i], max_tokens, response_format, seed=1000 + i)
        res = await asyncio.gather(*[worker(i) for i in range(total_reqs)])
        wall = time.perf_counter() - t0
    ok = [r for r in res if r["ok"]]
    valid = sum(1 for r in ok if r["valid"])
    tot_tok = sum(r["comp_tokens"] for r in ok)
    all_gaps = [g for r in ok for g in r["gaps_ms"]] or [0.0]
    ttfts = [r["ttft_ms"] for r in ok] or [0.0]
    tpots = [r["tpot_ms"] for r in ok] or [0.0]
    return {
        "B": B,
        "total_reqs": total_reqs,
        "ok_reqs": len(ok),
        "valid_json_reqs": valid,
        "valid_pct": round(100.0 * valid / max(1, len(ok)), 2),
        "total_comp_tokens": tot_tok,
        "wall_s": round(wall, 3),
        "out_tok_s": round(tot_tok / wall, 1) if wall > 0 else 0.0,
        "ttft_p50_ms": round(float(np.percentile(ttfts, 50)), 2),
        "ttft_p99_ms": round(float(np.percentile(ttfts, 99)), 2),
        "itl_p50_ms": round(float(np.percentile(all_gaps, 50)), 2),
        "itl_p99_ms": round(float(np.percentile(all_gaps, 99)), 2),
        "tpot_p50_ms": round(float(np.percentile(tpots, 50)), 2),
        "sample_err": next((r["err"] for r in res if not r["ok"]), ""),
        "sample_out": ok[0]["text"][:160] if ok else "",
    }

async def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--engine", required=True)
    ap.add_argument("--port", type=int, required=True)
    ap.add_argument("--launch-cmd", required=True)
    ap.add_argument("--binary-path", default="")
    ap.add_argument("--out", required=True)
    args = ap.parse_args()
    import hashlib
    bin_sha = hashlib.sha256(open(args.binary_path, "rb").read()).hexdigest() if args.binary_path and os.path.exists(args.binary_path) else ""

    proc = subprocess.Popen(args.launch_cmd, shell=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, start_new_session=True)
    try:
        mid = wait_ready(args.port, proc, timeout_s=300)
        url = f"http://127.0.0.1:{args.port}/v1/chat/completions"
        rf = {"type": "json_schema", "json_schema": {"name": "employee_profile", "schema": SCHEMA}}

        # 1. Warmup unconstrained once (so engine kernels/CUDA graphs are warm before measuring cold schema compile!)
        await run_batch(url, mid, 1, 2, 32, response_format=None)

        # 2. Measure COLD first-schema request latency vs WARM cached-schema request latency
        async with aiohttp.ClientSession() as sess:
            r_cold = await send_one_sse_chat(sess, url, mid, "Create an employee JSON profile for Alice.", 96, response_format=rf, seed=1)
            r_warm = await send_one_sse_chat(sess, url, mid, "Create an employee JSON profile for Bob.", 96, response_format=rf, seed=2)
        cold_compile_overhead_ms = round(max(0.0, r_cold["ttft_ms"] - r_warm["ttft_ms"]), 2)
        print(f"[{args.engine}] cold_schema_ttft={r_cold['ttft_ms']:.1f}ms warm_schema_ttft={r_warm['ttft_ms']:.1f}ms compile_overhead~={cold_compile_overhead_ms:.1f}ms valid={r_cold['valid']}/{r_warm['valid']}")

        report = {
            "engine": args.engine,
            "model_id": mid,
            "binary_sha256": bin_sha,
            "launch_cmd": args.launch_cmd,
            "timestamp": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
            "cold_schema_ttft_ms": round(r_cold["ttft_ms"], 2),
            "warm_schema_ttft_ms": round(r_warm["ttft_ms"], 2),
            "est_compile_overhead_ms": cold_compile_overhead_ms,
            "constrained": {},
            "unconstrained": {},
        }

        # 3. Sweep B = 1, 4, 16, 32, 64 (constrained JSON schema + unconstrained baseline for overhead ratio!)
        batches = [(1, 6), (4, 16), (16, 48), (32, 64), (64, 128)]
        for B, nreq in batches:
            rc = await run_batch(url, mid, B, nreq, 96, response_format=rf)
            ru = await run_batch(url, mid, B, nreq, 96, response_format=None)
            overhead_pct = round((1.0 - rc["out_tok_s"] / max(1e-6, ru["out_tok_s"])) * 100.0, 2)
            rc["overhead_vs_unconstrained_pct"] = overhead_pct
            report["constrained"][f"B{B}"] = rc
            report["unconstrained"][f"B{B}"] = ru
            print(f"  [{args.engine} B={B:2d}] JSON={rc['out_tok_s']:6.1f} tok/s (valid={rc['valid_json_reqs']}/{rc['ok_reqs']}, ITL p50={rc['itl_p50_ms']:5.2f} p99={rc['itl_p99_ms']:5.2f}ms) | Unconst={ru['out_tok_s']:6.1f} tok/s | overhead={overhead_pct:+.1f}%")

        write_compact_json(args.out, report)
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
