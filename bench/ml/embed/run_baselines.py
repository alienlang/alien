#!/usr/bin/env python3
"""
Pure-OSS external baselines on 1x NVIDIA A100 80GB SXM4:
- Live vLLM 0.35.0 (--runner pooling, BF16, max_num_batched_tokens=16384, max_num_seqs=256)
- PyTorch 2.14 BF16 HuggingFace SDPA (padded-64 and torch.compile length-sorted)
Covering Text (Qwen3-Embedding-0.6B), Vision (SigLIP2-SO400M-384), and Multimodal (Qwen3-VL-8B).
"""
import io
import json
import os
import subprocess
import sys
import time
import numpy as np
import torch
import torch.nn.functional as F
from PIL import Image
from transformers import (
    AutoModel,
    AutoProcessor,
    AutoTokenizer,
    Qwen3VLForConditionalGeneration,
    SiglipVisionModel,
)

os.environ["TOKENIZERS_PARALLELISM"] = "true"
MODEL_ROOT = os.environ.get("AE_MODEL_ROOT", "./models")
DATA_ROOT = os.environ.get("AE_DATA_ROOT", "./bench/ml/embed/data")


def load_lines(path):
    return [line for line in open(path).read().splitlines() if line.strip()]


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


def run_pytorch_text():
    mdir = f"{MODEL_ROOT}/qwen3-embed-0.6b"
    tok = AutoTokenizer.from_pretrained(mdir)
    if tok.pad_token is None:
        tok.pad_token = tok.eos_token
    tok.padding_side = "left"
    corpora = [
        ("Text-200", f"{DATA_ROOT}/text_200.txt"),
        ("Text-Mixed", f"{DATA_ROOT}/text_mixed.txt"),
        ("Text-450", f"{DATA_ROOT}/text_450.txt"),
        ("Long-Stress", f"{DATA_ROOT}/long_stress.txt"),
    ]
    for compiled in (False, True):
        torch.cuda.empty_cache()
        torch.cuda.reset_peak_memory_stats()
        model = (
            AutoModel.from_pretrained(
                mdir, dtype=torch.bfloat16, attn_implementation="sdpa"
            )
            .cuda()
            .eval()
        )
        if compiled:
            model = torch.compile(model, dynamic=True)
        for name, cp in corpora:
            texts = load_lines(cp)
            bs = 64 if "Long" not in name else 16

            def step(m=model, txts=texts, comp=compiled, bsz=bs):
                t0 = time.perf_counter()
                ordered = sorted(txts, key=len, reverse=True) if comp else txts
                tot = 0
                with torch.no_grad():
                    for i in range(0, len(ordered), bsz):
                        enc = tok(
                            ordered[i : i + bsz],
                            padding=True,
                            truncation=True,
                            max_length=8192,
                            return_tensors="pt",
                        )
                        tot += int(enc["attention_mask"].sum().item())
                        inp = {k: v.cuda(non_blocking=True) for k, v in enc.items()}
                        _ = F.normalize(
                            m(**inp).last_hidden_state[:, -1].float(), p=2, dim=-1
                        ).cpu()
                torch.cuda.synchronize()
                return (time.perf_counter() - t0) * 1000.0, tot

            step()
            if compiled:
                step()
            times = []
            tot_toks = 0
            for _ in range(3):
                ms, nt = step()
                times.append(ms)
                tot_toks = nt
            med = float(np.median(times))
            qps = len(texts) * 1000.0 / med
            print(
                json.dumps(
                    {
                        "engine": "pytorch-compiled-sorted"
                        if compiled
                        else "pytorch-hf-padded64",
                        "workload": name,
                        "docs": len(texts),
                        "tokens": tot_toks,
                        "e2e_ms": med,
                        "qps": qps,
                        "tok_per_sec": tot_toks * 1000.0 / med,
                        "gpu_hrs_per_1m": 1e6 / (qps * 3600.0),
                        "hbm_mb": torch.cuda.max_memory_allocated() / 1048576.0,
                    }
                ),
                flush=True,
            )
        del model
        torch.cuda.empty_cache()


def run_vllm_text():
    from vllm import LLM

    mdir = f"{MODEL_ROOT}/qwen3-embed-0.6b"
    llm = LLM(
        model=mdir,
        runner="pooling",
        dtype="bfloat16",
        max_num_batched_tokens=16384,
        max_num_seqs=256,
        gpu_memory_utilization=0.85,
        enforce_eager=False,
        enable_prefix_caching=False,
    )
    hbm = nvml_hbm_mb()
    for name, cp in [
        ("Text-200", f"{DATA_ROOT}/text_200.txt"),
        ("Text-Mixed", f"{DATA_ROOT}/text_mixed.txt"),
        ("Text-450", f"{DATA_ROOT}/text_450.txt"),
        ("Long-Stress", f"{DATA_ROOT}/long_stress.txt"),
    ]:
        texts = load_lines(cp)
        _ = llm.embed(texts[:64])
        times = []
        tot_toks = 0
        for _ in range(3):
            t0 = time.perf_counter()
            outs = llm.embed(texts)
            times.append((time.perf_counter() - t0) * 1000.0)
            tot_toks = sum(len(o.prompt_token_ids) for o in outs)
        med = float(np.median(times))
        qps = len(texts) * 1000.0 / med
        print(
            json.dumps(
                {
                    "engine": "vllm-0.35-tuned",
                    "workload": name,
                    "docs": len(texts),
                    "tokens": tot_toks,
                    "e2e_ms": med,
                    "qps": qps,
                    "tok_per_sec": tot_toks * 1000.0 / med,
                    "gpu_hrs_per_1m": 1e6 / (qps * 3600.0),
                    "hbm_mb": hbm,
                }
            ),
            flush=True,
        )
    del llm
    torch.cuda.empty_cache()


def run_pytorch_vision():
    mdir = f"{MODEL_ROOT}/siglip2-so400m-384"
    paths = load_lines(f"{DATA_ROOT}/vision_imgs/manifest.txt")
    raw_blobs = [open(p, "rb").read() for p in paths]
    for compiled in (False, True):
        torch.cuda.empty_cache()
        torch.cuda.reset_peak_memory_stats()
        model = (
            SiglipVisionModel.from_pretrained(
                mdir, dtype=torch.bfloat16, attn_implementation="sdpa"
            )
            .cuda()
            .eval()
        )
        if compiled:
            model = torch.compile(model, mode="default")

        def step(m=model):
            t0 = time.perf_counter()
            arrs = [
                np.asarray(
                    Image.open(io.BytesIO(b))
                    .convert("RGB")
                    .resize((384, 384), Image.BILINEAR),
                    dtype=np.uint8,
                )
                for b in raw_blobs
            ]
            batch_np = np.stack(arrs)
            with torch.no_grad():
                for i in range(0, len(arrs), 32):
                    x = torch.from_numpy(batch_np[i : i + 32]).cuda(non_blocking=True)
                    x = (x.permute(0, 3, 1, 2).to(torch.bfloat16) / 255.0 - 0.5) / 0.5
                    _ = F.normalize(
                        m(pixel_values=x).pooler_output.float(), p=2, dim=-1
                    ).cpu()
            torch.cuda.synchronize()
            return (time.perf_counter() - t0) * 1000.0

        step()
        if compiled:
            step()
        med = float(np.median([step() for _ in range(3)]))
        ips = len(paths) * 1000.0 / med
        print(
            json.dumps(
                {
                    "engine": "pytorch-compiled-vit" if compiled else "pytorch-hf-vit",
                    "workload": "Vision-SigLIP2",
                    "images": len(paths),
                    "e2e_ms": med,
                    "img_per_sec": ips,
                    "gpu_hrs_per_1m": 1e6 / (ips * 3600.0),
                    "hbm_mb": torch.cuda.max_memory_allocated() / 1048576.0,
                }
            ),
            flush=True,
        )
        del model
        torch.cuda.empty_cache()


def run_multimodal_baselines():
    mdir = f"{MODEL_ROOT}/qwen3-vl-8b"
    proc = AutoProcessor.from_pretrained(mdir)
    img_paths = load_lines(f"{DATA_ROOT}/vl_shard/imgs.txt")
    texts = load_lines(f"{DATA_ROOT}/vl_shard/texts.txt")
    raw_blobs = [open(p, "rb").read() for p in img_paths]

    torch.cuda.empty_cache()
    torch.cuda.reset_peak_memory_stats()
    model = (
        Qwen3VLForConditionalGeneration.from_pretrained(
            mdir, dtype=torch.bfloat16, attn_implementation="sdpa"
        )
        .cuda()
        .eval()
    )

    def step_hf(sort_len=False, m=model):
        t0 = time.perf_counter()
        idx = (
            sorted(range(len(texts)), key=lambda i: len(texts[i]), reverse=True)
            if sort_len
            else list(range(len(texts)))
        )
        with torch.no_grad():
            for off in range(0, len(idx), 16):
                sub = idx[off : off + 16]
                pils = [
                    Image.open(io.BytesIO(raw_blobs[j])).convert("RGB") for j in sub
                ]
                chat_txts = [
                    proc.apply_chat_template(
                        [
                            {
                                "role": "user",
                                "content": [
                                    {"type": "image", "image": im},
                                    {"type": "text", "text": texts[j]},
                                ],
                            }
                        ],
                        tokenize=False,
                        add_generation_prompt=False,
                    )
                    for j, im in zip(sub, pils)
                ]
                inp = proc(
                    text=chat_txts, images=pils, padding=True, return_tensors="pt"
                ).to("cuda")
                out = m.model(**inp).last_hidden_state
                lens = inp["attention_mask"].sum(dim=1) - 1
                _ = F.normalize(
                    out[torch.arange(len(sub), device="cuda"), lens].float(),
                    p=2,
                    dim=-1,
                ).cpu()
        torch.cuda.synchronize()
        return (time.perf_counter() - t0) * 1000.0

    step_hf(False)
    for label, sl in [("pytorch-hf-padded16", False), ("pytorch-hf-sorted16", True)]:
        med = float(np.median([step_hf(sl) for _ in range(3)]))
        ips = len(texts) * 1000.0 / med
        print(
            json.dumps(
                {
                    "engine": label,
                    "workload": "Multimodal-Qwen3-VL-8B",
                    "items": len(texts),
                    "e2e_ms": med,
                    "items_per_sec": ips,
                    "gpu_hrs_per_1m": 1e6 / (ips * 3600.0),
                    "hbm_mb": torch.cuda.max_memory_allocated() / 1048576.0,
                }
            ),
            flush=True,
        )
    del model
    torch.cuda.empty_cache()

    from vllm import LLM

    llm = LLM(
        model=mdir,
        runner="pooling",
        dtype="bfloat16",
        max_model_len=4096,
        max_num_batched_tokens=16384,
        max_num_seqs=64,
        gpu_memory_utilization=0.88,
        limit_mm_per_prompt={"image": 1},
        enable_prefix_caching=False,
        mm_processor_cache_gb=0,
    )
    hbm = nvml_hbm_mb()

    def step_vllm(tag, engine=llm):
        t0 = time.perf_counter()
        reqs = []
        for b, txt in zip(raw_blobs, texts):
            im = Image.open(io.BytesIO(b)).convert("RGB")
            prompt = proc.apply_chat_template(
                [
                    {
                        "role": "user",
                        "content": [
                            {"type": "image", "image": im},
                            {"type": "text", "text": f"[{tag}] {txt}"},
                        ],
                    }
                ],
                tokenize=False,
                add_generation_prompt=False,
            )
            reqs.append({"prompt": prompt, "multi_modal_data": {"image": im}})
        _ = engine.embed(reqs)
        return (time.perf_counter() - t0) * 1000.0

    step_vllm("warm")
    med = float(np.median([step_vllm(f"iter{k}") for k in range(3)]))
    ips = len(texts) * 1000.0 / med
    print(
        json.dumps(
            {
                "engine": "vllm-0.35-tuned",
                "workload": "Multimodal-Qwen3-VL-8B",
                "items": len(texts),
                "e2e_ms": med,
                "items_per_sec": ips,
                "gpu_hrs_per_1m": 1e6 / (ips * 3600.0),
                "hbm_mb": hbm,
            }
        ),
        flush=True,
    )
    del llm
    torch.cuda.empty_cache()


if __name__ == "__main__":
    mode = sys.argv[1] if len(sys.argv) > 1 else "all"
    if mode in ("all", "pt-text"):
        run_pytorch_text()
    if mode in ("all", "vllm-text"):
        run_vllm_text()
    if mode in ("all", "pt-vit"):
        run_pytorch_vision()
    if mode in ("all", "multimodal"):
        run_multimodal_baselines()
