#!/usr/bin/env python3
"""bench/ml/msl/bench_msl_4gpu_235b_live_serving_oss.py -- MSL-13b 235B MoE Live HTTP/SSE Shootout.

Ruthlessly fair, zero-sandbag live HTTP/1.1 + Server-Sent Events benchmark on real 94-layer
Qwen3-235B-A22B-GPTQ-Int4 (128 experts, top-8, 22B active, QK-Norm, 16:1 GQA) comparing:
  1. Alien-ML (Native ACR HTTP/SSE + 4x A100 TP4 Qwen3-MoE GPTQ-INT4 + Radix KV Prefix Cache +
               Bucketed Whole-Step CUDA Graphs T=1..32 / dec 1..32 & 1-RPC SHM DMA EXT_MULTI T=48..2048
               with mb=2 overlap, FlashDecoding pure-decode, direct W4 MoE at T<6 & zero-repack
               TC grouped W4 MoE at T>=6, router GEMV at hb<=16, 2 KiB sharded argmax)
  2. vLLM 0.34.0 (GPTQ-Marlin MoE, --enable-prefix-caching, --enable-chunked-prefill,
                  --max-num-batched-tokens 2048, CUDA Graphs ON)
  3. SGLang 1.0.0 (gptq_marlin MoE, UnifiedRadixCache ON, chunked prefill ON, CUDA Graphs ON)

All three engines serve the EXACT SAME real Qwen3-235B-A22B-GPTQ-Int4 checkpoint on 4x A100-80GB
(PCIe-only, symmetric NCCL_SHM_DISABLE=0 on all engines) and are driven by the exact same
pure-stdlib asyncio HTTP/1.1 + SSE client with `stream_options: {include_usage: true}` across
3 independent trials per workload (C=1 interactive, C=8 prefix cache, C=32 saturated).
"""

from __future__ import annotations

import argparse
import asyncio
import json
import os
import shutil
import subprocess
import tempfile
from typing import Any, Dict, List

from bench_msl_4gpu_live_serving_oss import (
    benchmark_engine,
    compare_text_lists,
    file_sha256,
    parse_alien_shutdown,
    probe_py_versions,
)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ckpt-dir", default="/tmp/ckpts/qwen3_235b_a22b_gptq_int4")
    parser.add_argument("--alien-bin", required=True, help="Compiled native ACR Alien 235B MoE server ELF")
    parser.add_argument("--rt-bin", required=True, help="Compiled alien-ml-rt CUDA daemon binary")
    parser.add_argument("--vllm-python", default="/tmp/w7_oss_baselines/vllm_venv/bin/python")
    parser.add_argument("--sglang-python", default="/tmp/w7_oss_baselines/sglang_venv/bin/python")
    parser.add_argument("--repo-root", default=".")
    parser.add_argument("--out-json", required=True)
    parser.add_argument("--trials", type=int, default=3)
    parser.add_argument("--engines", default="alien_ml,vllm,sglang")
    parser.add_argument("--base-port", type=int, default=31610)
    parser.add_argument("--alien-tmax", type=int, default=2048)
    parser.add_argument("--alien-chunk", type=int, default=2048)
    parser.add_argument("--alien-mix-budget", type=int, default=192)
    parser.add_argument("--alien-pf-mode", default="fcfs")
    parser.add_argument("--alien-pf-win", type=int, default=12)
    parser.add_argument("--alien-no-dense-prefill", action="store_true")
    parser.add_argument("--vllm-max-batched-tokens", type=int, default=2048)
    parser.add_argument("--sglang-chunked-prefill-size", type=int, default=2048)
    args = parser.parse_args()

    engines_req = [e.strip() for e in args.engines.split(",") if e.strip()]
    tmpdir = tempfile.mkdtemp(prefix="msl13b_235b_serve_")
    try:
        return _run_shootout(args, engines_req, tmpdir)
    finally:
        shutil.rmtree(tmpdir, ignore_errors=True)


def _run_shootout(args: argparse.Namespace, engines_req: List[str], tmpdir: str) -> int:
    """Runs all requested 235B MoE engines using tmpdir for ephemeral server logs/stop files."""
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
    dense_attn_on = not args.alien_no_dense_prefill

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
        if not dense_attn_on:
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
            f"dense_attn_bf16_cache={'on' if dense_attn_on else 'off'}",
            "moe=direct_sk4(T<6)+dstc_tc_sk2(T*K<E)+dstc_tc_i512(T*K>=E)",
            "router=gemv(hb<=16)+xform_gemm(hb>16)",
            f"buckets=({bkts})",
            f"graphs=bucketed({cg_bkts})",
            "dec-graphs=bucketed(1,2,4,8,12,16,20,24,28,32)",
            "shm-dma-ar=ext_multi_1rpc(T>=48)",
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

    prompt_match: Dict[str, Any] = {}
    for e1, e2 in [("alien_ml", "vllm"), ("alien_ml", "sglang"), ("vllm", "sglang")]:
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
            per_wl["all_41_prompts"] = {"total": tot_n, "exact_match": tot_ex, "prefix_64char_match": tot_p64}
            prompt_match[pk] = per_wl
    parity["workload_greedy_match"] = prompt_match

    sha: Dict[str, str] = {}
    for rel in [
        "bench/ml/msl/bench_msl_4gpu_235b_live_serving_oss.aln",
        "bench/ml/msl/bench_msl_4gpu_235b_live_serving_oss.py",
        "bench/ml/msl/bench_msl_4gpu_live_serving_oss.py",
        "tests/ml/m15_msl_4gpu_235b_live_serving_oss_parity_test.aln",
    ]:
        fp = os.path.join(args.repo_root, rel)
        if os.path.isfile(fp):
            sha[rel] = file_sha256(fp)

    prec_str = (
        "W4A16 GPTQ-Int4 pure 4-bit across all decode steps (C=1/C=8/C=32 pure decode, T<=32) and "
        "all MoE experts; BF16 dequantized attention weight cache for mixed/prefill steps at T>=48 "
        "[3.35 GiB/GPU]; vLLM & SGLang: GPTQ-Marlin W4A16; BF16/FP16 activations & KV cache"
        if dense_attn_on
        else "W4A16 g128 symmetric GPTQ-INT4 weights (pure 4-bit across all 3 engines), BF16/FP16 activations & KV cache"
    )

    out = {
        "meta": {
            "benchmark": "MSL-13b: 4x A100-SXM4-80GB (PCIe-only) Live Concurrent HTTP/SSE 235B MoE Shootout (Qwen3-235B-A22B-GPTQ-Int4)",
            "gpu": "NVIDIA A100-SXM4-80GB (PCIe-only, no NVLink)",
            "world": 4,
            "interconnect": "PCIe/SHM (NCCL_SHM_DISABLE=0 on all engines)",
            "nccl_shm_disable": 0,
            "checkpoint": "Qwen3-235B-A22B-GPTQ-Int4 (94L, 128E top-8, 22B active, QK-Norm, 16:1 GQA; identical safetensors across all engines)",
            "precision": prec_str,
            "alien_dense_attn_bf16_cache": dense_attn_on,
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
    print(f"\nWrote MSL-13b 235B MoE results to {args.out_json}", flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
