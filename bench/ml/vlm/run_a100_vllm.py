#!/usr/bin/env python3
"""Formal vLLM BF16 W1..W4 A100 Benchmark Driver (Pure-OSS, CLI paths only)."""
import argparse
import json
import math
import statistics
import time
from PIL import Image
from vllm import LLM, SamplingParams


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--qwen-dir", required=True)
    ap.add_argument("--out-json", required=True)
    args = ap.parse_args()

    llm = LLM(
        model=args.qwen_dir,
        dtype="bfloat16",
        max_model_len=4096,
        gpu_memory_utilization=0.90,
        enable_prefix_caching=False,
        mm_processor_cache_gb=0,
        limit_mm_per_prompt={"image": 4},
    )
    workloads = [
        ("W1", [(448, 448)]),
        ("W2", [(1024, 1024)]),
        ("W3", [(1536, 1024)]),
        ("W4", [(448, 448)] * 4),
    ]
    sp1 = SamplingParams(temperature=0.0, max_tokens=1, ignore_eos=True)
    sp64 = SamplingParams(temperature=0.0, max_tokens=64, ignore_eos=True)

    res = {}
    for key, sizes in workloads:
        placeholders = "".join("<|vision_start|><|image_pad|><|vision_end|>" for _ in sizes)
        prompt = f"<|im_start|>user\n{placeholders}Describe the image in detail.<|im_end|>\n<|im_start|>assistant\n"
        ttfts, e2es = [], []
        for it in range(-3, 9):
            c = (50 + it * 7) % 255
            imgs1 = [Image.new("RGB", sz, (c, (c + 33) % 255, (c + 77) % 255)) for sz in sizes]
            imgs2 = [Image.new("RGB", sz, ((c + 13) % 255, (c + 55) % 255, (c + 99) % 255)) for sz in sizes]
            req1 = {"prompt": prompt, "multi_modal_data": {"image": imgs1 if len(imgs1) > 1 else imgs1[0]}}
            req2 = {"prompt": prompt, "multi_modal_data": {"image": imgs2 if len(imgs2) > 1 else imgs2[0]}}
            t0 = time.perf_counter()
            o1 = llm.generate([req1], sampling_params=sp1, use_tqdm=False)
            t1 = time.perf_counter()
            o64 = llm.generate([req2], sampling_params=sp64, use_tqdm=False)
            t2 = time.perf_counter()
            n1 = len(o1[0].outputs[0].token_ids)
            n64 = len(o64[0].outputs[0].token_ids)
            if n1 != 1 or n64 != 64:
                raise RuntimeError(f"vLLM {key} unexpected generated lengths: n1={n1} n64={n64}")
            if it >= 0:
                dt1 = (t1 - t0) * 1000.0
                dt2 = (t2 - t1) * 1000.0
                if not math.isfinite(dt1) or dt1 <= 0.0 or not math.isfinite(dt2) or dt2 <= 0.0:
                    raise RuntimeError(f"vLLM {key} invalid wall-clock times: ttft={dt1} e2e={dt2}")
                ttfts.append(dt1)
                e2es.append(dt2)
        ttft = statistics.median(ttfts)
        e2e = statistics.median(e2es)
        dec = e2e - ttft
        if not math.isfinite(dec) or dec <= 0.0:
            raise RuntimeError(f"vLLM {key} invalid derived decode duration: e2e={e2e} ttft={ttft}")
        res[key] = {
            "ttft_ms": round(ttft, 2),
            "dec63_ms": round(dec, 2),
            "dec_tok_s": round(63000.0 / dec, 2),
            "e2e_ms": round(e2e, 2),
        }
        print(f"[vLLM {key}] TTFT={ttft:.2f} ms | Dec63={dec:.2f} ms ({63000.0/dec:.1f} tok/s) | E2E={e2e:.2f} ms", flush=True)

    with open(args.out_json, "w") as f:
        json.dump(res, f, indent=2)


if __name__ == "__main__":
    main()
