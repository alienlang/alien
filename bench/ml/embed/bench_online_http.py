#!/usr/bin/env python3
"""
Live Online HTTP/1.1 Head-to-Head Benchmark on 1x NVIDIA A100 80GB GPU (CUDA_VISIBLE_DEVICES=0):
  1. AlienEmbed compiled Pure-.aln ACR server (`alien-embed-serve`, POST /v1/embeddings & POST /v1/embed/bin)
  2. Live Tuned vLLM 0.35.0 HTTP server (`vllm serve --runner pooling`, POST /v1/embeddings)
Tests both matched JSON (/v1/embeddings) and separate AE01 binary protocol tier (/v1/embed/bin),
verifying live HTTP response embeddings, malformed-frame 400 rejection, QPS, p50/p95/p99 latency, and NVML HBM.
"""

import base64
import concurrent.futures
import json
import os
import struct
import subprocess
import sys
import time
from pathlib import Path

import numpy as np
import requests

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _bench_common import write_compact_json

CUDA_LIB = "./ext/ml/embed:/usr/local/cuda/lib64"
MDIR = "./models/qwen3-embed-0.6b"


def wait_ready(url, timeout=120):
    t0 = time.time()
    while time.time() - t0 < timeout:
        try:
            r = requests.get(url, timeout=2)
            if r.status_code == 200:
                return True
        except Exception:
            pass
        time.sleep(0.5)
    return False


def nvml_hbm_mb():
    return float(
        subprocess.check_output(
            [
                "nvidia-smi",
                "-i",
                "0",
                "--query-gpu=memory.used",
                "--format=csv,noheader,nounits",
            ],
            text=True,
        ).strip()
    )


def pack_ae01(texts):
    # Header: "AE01", flags=0, B, payload_bytes
    # Descs: B * 24B (iflags=0, out_dim=1024, text_off, text_len, img_off=0, img_len=0)
    enc = [t.encode("utf-8") for t in texts]
    pay = b"".join(enc)
    hdr = struct.pack("<4sIII", b"AE01", 0, len(texts), len(pay))
    descs = bytearray()
    off = 0
    for b in enc:
        descs += struct.pack("<IIIIII", 0, 1024, off, len(b), 0, 0)
        off += len(b)
    return hdr + bytes(descs) + pay


def drive_http(url, payloads, concurrency, is_bin=False, n_reqs=2048):
    # Pre-warm keep-alive connection pool (1 session per worker) BEFORE timing, identical for both servers!
    sessions = [requests.Session() for _ in range(concurrency)]
    hdr = {
        "Content-Type": "application/x-alien-embed" if is_bin else "application/json"
    }

    def warm_one(w):
        r = sessions[w].post(
            url, data=payloads[w % len(payloads)], headers=hdr, timeout=30
        )
        assert r.status_code == 200, f"warmup status={r.status_code}"

    with concurrent.futures.ThreadPoolExecutor(max_workers=concurrency) as ex:
        list(ex.map(warm_one, range(concurrency)))

    lats = []
    errors = 0

    def worker(wid):
        sess = sessions[wid]
        my_lats = []
        my_errs = 0
        for idx in range(wid, n_reqs, concurrency):
            body = payloads[idx % len(payloads)]
            t0 = time.perf_counter()
            try:
                r = sess.post(url, data=body, headers=hdr, timeout=30)
                if r.status_code == 200:
                    my_lats.append((time.perf_counter() - t0) * 1000.0)
                else:
                    my_errs += 1
            except Exception:
                my_errs += 1
        return my_lats, my_errs

    t_start = time.perf_counter()
    with concurrent.futures.ThreadPoolExecutor(max_workers=concurrency) as ex:
        futs = [ex.submit(worker, w) for w in range(concurrency)]
        for f in futs:
            ls, es = f.result()
            lats.extend(ls)
            errors += es
    wall = time.perf_counter() - t_start
    for s in sessions:
        s.close()
    qps = len(lats) / wall
    return {
        "n_ok": len(lats),
        "errors": errors,
        "wall_s": wall,
        "qps": qps,
        "p50_ms": float(np.percentile(lats, 50)) if lats else -1,
        "p95_ms": float(np.percentile(lats, 95)) if lats else -1,
        "p99_ms": float(np.percentile(lats, 99)) if lats else -1,
    }


def run_online():
    texts_200 = [
        line
        for line in open("./bench/ml/embed/data/text_200.txt").read().splitlines()
        if line.strip()
    ]
    texts_mix = [
        line
        for line in open("./bench/ml/embed/data/text_mixed.txt")
        .read()
        .splitlines()
        if line.strip()
    ]

    # Matched OpenAI JSON payloads (encoding_format="base64" for fast wire + standard float parity check)
    json_200_b64 = [
        json.dumps({"model": MDIR, "input": t, "encoding_format": "base64"}).encode()
        for t in texts_200
    ]
    json_mix_b64 = [
        json.dumps({"model": MDIR, "input": t, "encoding_format": "base64"}).encode()
        for t in texts_mix
    ]
    json_200_flt = [
        json.dumps({"model": MDIR, "input": t, "encoding_format": "float"}).encode()
        for t in texts_200
    ]
    bin_200 = [pack_ae01([t]) for t in texts_200]

    results = {}

    # 1. Start AlienEmbed Pure-.aln ACR Server
    env = os.environ.copy()
    env["CUDA_VISIBLE_DEVICES"] = "0"
    env["LD_LIBRARY_PATH"] = CUDA_LIB
    env["AE_MODE"] = "serve"
    env["AE_PORT"] = "18081"
    env["AE_ACCEPTORS"] = "4"
    env["ALIEN_ACR_WORKERS"] = "16"
    p_ae = subprocess.Popen(
        ["./ext/ml/embed/alien-embed-serve"],
        env=env,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
    )
    try:
        assert wait_ready("http://127.0.0.1:18081/health", 60), (
            "AlienEmbed server failed to start"
        )
        hbm_ae = nvml_hbm_mb()
        # Verify malformed AE01 returns 400
        r_bad = requests.post(
            "http://127.0.0.1:18081/v1/embed/bin", data=b"BAD_MAGIC_12345678"
        )
        assert r_bad.status_code == 400, (
            f"Malformed AE01 must return 400, got {r_bad.status_code}"
        )
        # Verify live embedding vector on item 0 (both JSON base64 and AE01 binary!)
        r_j = requests.post(
            "http://127.0.0.1:18081/v1/embeddings",
            data=json_200_b64[0],
            headers={"Content-Type": "application/json"},
        ).json()
        v_j = np.frombuffer(
            base64.b64decode(r_j["data"][0]["embedding"]), dtype=np.float32
        )
        r_b = requests.post("http://127.0.0.1:18081/v1/embed/bin", data=bin_200[0])
        assert r_b.status_code == 200 and r_b.content[:4] == b"AE01"
        v_b = np.frombuffer(r_b.content[16:], dtype=np.float32)
        assert np.allclose(v_j, v_b, atol=1e-5), (
            "JSON base64 and AE01 binary vectors differ!"
        )
        print(
            f"[AlienEmbed HTTP] READY! NVML HBM={hbm_ae:.0f} MB, dim={len(v_j)}, norm={np.linalg.norm(v_j):.6f}, AE01-400-guard=OK",
            flush=True,
        )

        results["alien_json_b64_200_c64"] = {
            **drive_http(
                "http://127.0.0.1:18081/v1/embeddings", json_200_b64, 64, False, 1024
            ),
            "hbm_mb": hbm_ae,
        }
        results["alien_json_b64_mix_c64"] = {
            **drive_http(
                "http://127.0.0.1:18081/v1/embeddings", json_mix_b64, 64, False, 1024
            ),
            "hbm_mb": hbm_ae,
        }
        results["alien_json_flt_200_c64"] = {
            **drive_http(
                "http://127.0.0.1:18081/v1/embeddings", json_200_flt, 64, False, 512
            ),
            "hbm_mb": hbm_ae,
        }
        results["alien_ae01_bin_200_c64"] = {
            **drive_http(
                "http://127.0.0.1:18081/v1/embed/bin", bin_200, 64, True, 1024
            ),
            "hbm_mb": hbm_ae,
        }
        results["alien_json_b64_200_c1"] = {
            **drive_http(
                "http://127.0.0.1:18081/v1/embeddings", json_200_b64, 1, False, 64
            ),
            "hbm_mb": hbm_ae,
        }
        for k, v in results.items():
            print("  ", k, json.dumps(v), flush=True)
    finally:
        p_ae.terminate()
        try:
            p_ae.wait(timeout=5)
        except Exception:
            p_ae.kill()
        time.sleep(2)

    # 2. Start Live Tuned vLLM 0.35.0 HTTP Server on exact same GPU 0
    env2 = os.environ.copy()
    env2["CUDA_VISIBLE_DEVICES"] = "0"
    p_vl = subprocess.Popen(
        [
            "vllm",
            "serve",
            MDIR,
            "--runner",
            "pooling",
            "--dtype",
            "bfloat16",
            "--max-num-batched-tokens",
            "16384",
            "--max-num-seqs",
            "256",
            "--no-enable-prefix-caching",
            "--gpu-memory-utilization",
            "0.85",
            "--port",
            "18082",
            "--host",
            "127.0.0.1",
        ],
        env=env2,
        stdout=open("/tmp/alien_embed_vllm_serve.log", "w"),
        stderr=subprocess.STDOUT,
    )
    try:
        assert wait_ready("http://127.0.0.1:18082/health", 120), (
            "vLLM server failed to start"
        )
        hbm_vl = nvml_hbm_mb()
        # Cross-check live HTTP parity between AlienEmbed and vLLM on item 0!
        r_v = requests.post(
            "http://127.0.0.1:18082/v1/embeddings",
            data=json_200_b64[0],
            headers={"Content-Type": "application/json"},
        ).json()
        v_v = np.frombuffer(
            base64.b64decode(r_v["data"][0]["embedding"]), dtype=np.float32
        )
        live_cos = float(np.dot(v_j, v_v) / (np.linalg.norm(v_j) * np.linalg.norm(v_v)))
        print(
            f"[vLLM 0.35 HTTP] READY! NVML HBM={hbm_vl:.0f} MB, Live HTTP cosine(AlienEmbed, vLLM)={live_cos:.6f}",
            flush=True,
        )
        results["live_http_cosine_alien_vs_vllm"] = live_cos

        results["vllm_json_b64_200_c64"] = {
            **drive_http(
                "http://127.0.0.1:18082/v1/embeddings", json_200_b64, 64, False, 1024
            ),
            "hbm_mb": hbm_vl,
        }
        results["vllm_json_b64_mix_c64"] = {
            **drive_http(
                "http://127.0.0.1:18082/v1/embeddings", json_mix_b64, 64, False, 1024
            ),
            "hbm_mb": hbm_vl,
        }
        results["vllm_json_flt_200_c64"] = {
            **drive_http(
                "http://127.0.0.1:18082/v1/embeddings", json_200_flt, 64, False, 512
            ),
            "hbm_mb": hbm_vl,
        }
        results["vllm_json_b64_200_c1"] = {
            **drive_http(
                "http://127.0.0.1:18082/v1/embeddings", json_200_b64, 1, False, 64
            ),
            "hbm_mb": hbm_vl,
        }
        for k in (
            "vllm_json_b64_200_c64",
            "vllm_json_b64_mix_c64",
            "vllm_json_flt_200_c64",
            "vllm_json_b64_200_c1",
        ):
            print("  ", k, json.dumps(results[k]), flush=True)
    finally:
        p_vl.terminate()
        try:
            p_vl.wait(timeout=10)
        except Exception:
            p_vl.kill()

    write_compact_json("./bench/ml/embed/online_http_results.json", results)
    print("SAVED ./bench/ml/embed/online_http_results.json", flush=True)


if __name__ == "__main__":
    run_online()
