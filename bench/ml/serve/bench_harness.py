#!/usr/bin/env python3
"""Minimal AutoTokenizer prompt-sizing helper for bench/ml/serve/bench_harness.aln."""
import argparse
import hashlib
import json
import random
import sys
from transformers import AutoTokenizer

TOPICS = (
    "distributed consensus protocols and Paxos/Raft state machine replication",
    "GPU memory hierarchies, HBM3 bandwidth saturation, and Tensor Core MMA pipelines",
    "BPE tokenization, Unicode normalization, and zero-copy streaming HTTP/SSE parsers",
    "continuous batching, paged KV caches, and Radix prefix trees with LRU eviction",
    "quantized W4A16 inference, group-wise scales, and zero-point dequantization",
    "Linux epoll event loops, green actors, and deterministic tail-latency scheduling",
    "transformer rotary position embeddings, grouped-query attention, and FlashDecoding",
    "CUDA graph capture, fixed-grid padding, and asynchronous descriptor pipelining",
)

def build_workloads(model_dir: str) -> dict:
    tok = AutoTokenizer.from_pretrained(model_dir)
    rng = random.Random(20261217)
    def make_prompt(target_tokens: int, seed_idx: int, nonce_tag: str) -> str:
        txt = f"[{nonce_tag} req-{seed_idx}] Analyze the systems engineering of {TOPICS[seed_idx % len(TOPICS)]}. "
        sentences = [
            f"Design dimension {k} examines memory traffic, L2 residency, warp occupancy, and latency variance under load #{(seed_idx * 31 + k) % 997}. "
            for k in range(160)
        ]
        tag_seed = int(hashlib.sha256(nonce_tag.encode("utf-8")).hexdigest()[:8], 16)
        random.Random(seed_idx * 1337 + tag_seed).shuffle(sentences)
        ids = tok.encode(txt)
        for s in sentences:
            if len(ids) >= target_tokens:
                break
            txt += s
            ids = tok.encode(txt)
        return tok.decode(ids[:target_tokens], skip_special_tokens=True)
    w1 = [make_prompt(512, i, "W1-COLD") for i in range(6)]
    w2_c16 = [make_prompt(rng.randint(256, 768), i, "W2-C16") for i in range(48)]
    w2_c64 = [make_prompt(rng.randint(256, 768), i, "W2-C64") for i in range(128)]
    w2_c128 = [make_prompt(rng.randint(256, 768), i, "W2-C128") for i in range(192)]
    w4 = [make_prompt(rng.randint(256, 768), i, "W4-POISSON") for i in range(120)]
    prefix = make_prompt(2048, 9999, "W3-SHARED-SYS")
    w3 = [prefix + "\nUser query: " + make_prompt(128, 5000 + i, f"W3-Q{i}") for i in range(128)]
    return {"W1": w1, "W2_c16": w2_c16, "W2_c64": w2_c64, "W2_c128": w2_c128, "W3": w3, "W4": w4}

if __name__ == "__main__":
    ap = argparse.ArgumentParser(description="Emit tokenized W1..W4 prompt JSON for bench_harness.aln")
    ap.add_argument("--model-dir", required=True)
    sys.stdout.write(json.dumps(build_workloads(ap.parse_args().model_dir), sort_keys=True) + "\n")
