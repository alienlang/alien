#!/usr/bin/env python3
"""
AlienServe Wave 3 Pillar 4 Benchmark & Exact Lossless Proof:
In-Graph Lossless Speculative Decoding (CUDA-Graph-Captured K-token Verify + Leviathan/Chen Rejection Sampling)
vs Non-Speculative Target, vLLM 0.35.0 (ngram), and SGLang 1.0.0 (NGRAM).
"""
import argparse
import json
import os
import signal
import subprocess
import sys
import time
import urllib.request
from pathlib import Path
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _bench_common import write_compact_json

PROMPTS = {
    "code_edit": (
        "Here is a C function:\n"
        "```c\n"
        "int compute_paged_block_offset(int seq_slot, int logical_block, int head_idx, int tok_in_blk) {\n"
        "    int phys_blk = block_table[seq_slot * MAX_BLOCKS_PER_SEQ + logical_block];\n"
        "    int kv_stride = NUM_KV_HEADS * BLOCK_SIZE * HEAD_DIM;\n"
        "    int base = phys_blk * 2 * kv_stride + head_idx * BLOCK_SIZE * HEAD_DIM;\n"
        "    return base + tok_in_blk * HEAD_DIM;\n"
        "}\n"
        "```\n"
        "Rewrite this exact C function verbatim, changing ONLY `int` to `int64_t` for the return type and local variables:\n"
        "```c\n"
    ),
    "rag_extract": (
        "Document:\n"
        "AlienServe is a single-binary, zero-Python continuous-batching LLM inference engine written in compiled Pure Alien "
        "linked directly in-process against a direct CUDA engine supporting BF16 and AutoAWQ W4A16 weights on Llama-3.1-8B-Instruct "
        "and Qwen3-8B. It features a 56-bit keyed Radix prefix cache with O(log K) indexed binary min-heap LRU eviction, "
        "8-way Shared-Prefix Cascade FlashDecoding, Marlin-class W4A16 Tensor Core MMA kernels with zero register spills, "
        "GPU-resident AlienFSM structured JSON decoding inside CUDA Graphs, and in-graph speculative decoding.\n\n"
        "Task: Quote the exact architecture description from the Document above word-for-word without changing any technical terms:\n"
        "Quote: "
    ),
    "summary": (
        "System Log Excerpt:\n"
        "Node dev-gpu-01 initialized 26264 paged KV cache blocks with block size 16 tokens (capacity 420224 tokens). "
        "Radix prefix cache hit rate reached 97.5 percent on 2048-token shared system prompts and 98.0 percent on 4096-token shared system prompts. "
        "CUDA graph capture completed in 420 milliseconds across 14 batch buckets and 8 speculative verification buckets with zero register spills.\n\n"
        "Repeat the key operational facts from the System Log Excerpt verbatim as bullet points:\n"
        "- "
    ),
}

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

def req_comp(port, model_id, prompt, max_tokens=128, temperature=0.0, seed=42):
    payload = json.dumps({
        "model": model_id,
        "prompt": prompt,
        "max_tokens": max_tokens,
        "temperature": temperature,
        "seed": seed,
        "ignore_eos": False,
    }).encode()
    req = urllib.request.Request(
        f"http://127.0.0.1:{port}/v1/completions",
        data=payload,
        headers={"Content-Type": "application/json"},
    )
    t0 = time.perf_counter()
    with urllib.request.urlopen(req, timeout=60) as r:
        d = json.loads(r.read().decode())
    dt = time.perf_counter() - t0
    txt = d["choices"][0]["text"]
    ctoks = int(d["usage"]["completion_tokens"])
    return txt, ctoks, dt

def run_engine(name, port, launch_cmd, out_path, compare_ref=None, binary_path=""):
    import hashlib
    bin_sha = hashlib.sha256(open(binary_path, "rb").read()).hexdigest() if binary_path and os.path.exists(binary_path) else ""
    proc = subprocess.Popen(launch_cmd, shell=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, start_new_session=True)
    try:
        mid = wait_ready(port, proc, timeout_s=300)
        # Warmup
        req_comp(port, mid, "Warmup: 1 2 3 4 5", max_tokens=16, temperature=0.0)
        rep = {
            "engine": name, "model_id": mid,
            "binary_sha256": bin_sha, "launch_cmd": launch_cmd,
            "timestamp": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
            "workloads": {}, "exact_greedy_matches": 0, "exact_greedy_total": 0,
            "exact_case_matches": 0, "exact_case_total": 0,
        }
        for wname, prompt in PROMPTS.items():
            # 3 UNIQUE cold prompt variants per category (prevents cross-request output memoization!)
            texts, ctoks_list, dts = [], [], []
            for v_idx in range(3):
                p_var = f"[Case #{v_idx + 1}] {prompt}"
                txt, ct, dt = req_comp(port, mid, p_var, max_tokens=128, temperature=0.0)
                texts.append(txt); ctoks_list.append(ct); dts.append(dt)
            med_idx = int(np.argsort(dts)[1])
            tok_s = round(ctoks_list[med_idx] / dts[med_idx], 1)
            exact_ok = None
            per_case = None
            if compare_ref is not None:
                ref_texts = compare_ref["workloads"][wname]["texts"]
                per_case = [a == b for a, b in zip(texts, ref_texts)]
                exact_ok = all(per_case)
                rep["exact_greedy_total"] += 1
                if exact_ok: rep["exact_greedy_matches"] += 1
                rep["exact_case_total"] += len(per_case)
                rep["exact_case_matches"] += sum(1 for x in per_case if x)
            rep["workloads"][wname] = {
                "tok_s": tok_s,
                "comp_tokens": ctoks_list[med_idx],
                "wall_ms": round(dts[med_idx] * 1000.0, 2),
                "exact_match_target": exact_ok,
                "per_case_exact_matches": per_case,
                "text": texts[0],
                "texts": texts,
            }
            tag = f" | exact_vs_target={exact_ok}" if exact_ok is not None else ""
            print(f"  [{name:24s} {wname:12s}] {tok_s:6.1f} tok/s ({ctoks_list[med_idx]} toks in {dts[med_idx]*1000:.1f}ms){tag}")
        write_compact_json(out_path, rep)
        print(f"Saved {out_path}")
        return rep
    finally:
        try: os.killpg(os.getpgid(proc.pid), signal.SIGTERM)
        except Exception: proc.terminate()
        try: proc.wait(timeout=15)
        except Exception:
            try: os.killpg(os.getpgid(proc.pid), signal.SIGKILL)
            except Exception: proc.kill()
        time.sleep(2.0)

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--engine", required=True)
    ap.add_argument("--port", type=int, required=True)
    ap.add_argument("--launch-cmd", required=True)
    ap.add_argument("--binary-path", default="")
    ap.add_argument("--out", required=True)
    ap.add_argument("--ref-json", default="")
    args = ap.parse_args()
    ref = json.load(open(args.ref_json)) if args.ref_json else None
    run_engine(args.engine, args.port, args.launch_cmd, args.out, compare_ref=ref, binary_path=args.binary_path)

if __name__ == "__main__":
    main()
