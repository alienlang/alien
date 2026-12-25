#!/usr/bin/env python3
"""Thin PyTorch/Transformers rival worker for bench/ml/vlm/run_a100_abba.aln (W1..W6)."""
import argparse
import json
import math
import statistics
import time


def run_pt_rivals(qwen_dir: str, siglip_dir: str) -> dict:
    import torch
    from PIL import Image
    from transformers import AutoImageProcessor, AutoModel, AutoProcessor, Qwen2_5_VLForConditionalGeneration

    torch.backends.cuda.enable_cudnn_sdp(False)
    dev = torch.device("cuda:0")
    out = {"pt_sdpa": {}, "pt_compile": {}, "gpu_name": torch.cuda.get_device_name(0), "torch_version": torch.__version__}

    # --- SigLIP W6 B=1 & B=16 (SDPA + torch.compile) ---
    s_proc = AutoImageProcessor.from_pretrained(siglip_dir)
    s_mod = AutoModel.from_pretrained(siglip_dir, torch_dtype=torch.bfloat16).vision_model.to(dev).eval()
    s_comp = torch.compile(s_mod, mode="reduce-overhead")
    img384 = Image.new("RGB", (384, 384), (110, 120, 130))
    for tag, mod in [("pt_sdpa", s_mod), ("pt_compile", s_comp)]:
        for B, key in [(1, "W6_B1"), (16, "W6_B16")]:
            pv = s_proc(images=[img384] * B, return_tensors="pt")["pixel_values"].to(dev, torch.bfloat16)
            ts = []
            for it in range(-5, 15):
                torch.cuda.synchronize()
                t0 = time.perf_counter()
                with torch.no_grad():
                    _ = mod(pixel_values=pv).pooler_output
                torch.cuda.synchronize()
                t1 = time.perf_counter()
                if it >= 0:
                    dt = (t1 - t0) * 1000.0
                    if not math.isfinite(dt) or dt <= 0.0:
                        raise RuntimeError(f"PyTorch {tag} {key} invalid wall-clock sample: {dt}")
                    ts.append(dt)
            m = statistics.median(ts)
            out[tag][key] = {"lat_ms": round(m, 3), "img_s": round(B * 1000.0 / m, 2)}
    del s_mod, s_comp
    torch.cuda.empty_cache()

    # --- Qwen2.5-VL-7B W1..W5 (PT-SDPA) ---
    q_proc = AutoProcessor.from_pretrained(qwen_dir)
    q_mod = Qwen2_5_VLForConditionalGeneration.from_pretrained(
        qwen_dir, torch_dtype=torch.bfloat16, attn_implementation="sdpa"
    ).to(dev).eval()

    # W5: Qwen ViT B=8 @ 448x448
    img448 = Image.new("RGB", (448, 448), (110, 120, 130))
    msgs8 = [{"role": "user", "content": [{"type": "image", "image": img448}] * 8 + [{"type": "text", "text": "hi"}]}]
    txt8 = q_proc.apply_chat_template(msgs8, tokenize=False, add_generation_prompt=True)
    inp8 = q_proc(text=[txt8], images=[img448] * 8, return_tensors="pt").to(dev)
    pv8 = inp8["pixel_values"].to(torch.bfloat16)
    g8 = inp8["image_grid_thw"]
    vis_mod = getattr(q_mod, "visual", None) or q_mod.model.visual
    ev0, ev1 = torch.cuda.Event(enable_timing=True), torch.cuda.Event(enable_timing=True)
    ts = []
    for it in range(-3, 10):
        ev0.record()
        with torch.no_grad():
            _ = vis_mod(pv8, grid_thw=g8)
        ev1.record()
        torch.cuda.synchronize()
        if it >= 0:
            dt5 = float(ev0.elapsed_time(ev1))
            if not math.isfinite(dt5) or dt5 <= 0.0:
                raise RuntimeError(f"PyTorch W5 invalid CUDA event time: {dt5}")
            ts.append(dt5)
    m5 = statistics.median(ts)
    out["pt_sdpa"]["W5"] = {"lat_ms": round(m5, 3), "img_s": round(8000.0 / m5, 2)}

    # W1..W4 E2E (TTFT + 63-step decode, timed with CUDA events)
    workloads = [
        ("W1", [Image.new("RGB", (448, 448), (100, 110, 120))]),
        ("W2", [Image.new("RGB", (1024, 1024), (100, 110, 120))]),
        ("W3", [Image.new("RGB", (1536, 1024), (100, 110, 120))]),
        ("W4", [Image.new("RGB", (448, 448), (100, 110, 120)) for _ in range(4)]),
    ]
    ev2 = torch.cuda.Event(enable_timing=True)
    for key, imgs in workloads:
        content = [{"type": "image", "image": im} for im in imgs] + [{"type": "text", "text": "Describe the image in detail."}]
        txt = q_proc.apply_chat_template([{"role": "user", "content": content}], tokenize=False, add_generation_prompt=True)
        inp = q_proc(text=[txt], images=imgs, return_tensors="pt").to(dev)
        in_len = int(inp["input_ids"].shape[1])
        ttfts, e2es = [], []
        for it in range(-2, 5):
            ev0.record()
            with torch.no_grad():
                g1 = q_mod.generate(**inp, max_new_tokens=1, do_sample=False, repetition_penalty=1.0, temperature=None, top_p=None, top_k=None)
            ev1.record()
            with torch.no_grad():
                g64 = q_mod.generate(**inp, max_new_tokens=64, min_new_tokens=64, do_sample=False, repetition_penalty=1.0, temperature=None, top_p=None, top_k=None)
            ev2.record()
            torch.cuda.synchronize()
            n1 = int(g1.shape[1]) - in_len
            n64 = int(g64.shape[1]) - in_len
            if n1 != 1 or n64 != 64:
                raise RuntimeError(f"PyTorch {key} unexpected generated lengths: n1={n1} n64={n64}")
            if it >= 0:
                t1 = float(ev0.elapsed_time(ev1))
                t2 = float(ev1.elapsed_time(ev2))
                if not math.isfinite(t1) or t1 <= 0.0 or not math.isfinite(t2) or t2 <= 0.0:
                    raise RuntimeError(f"PyTorch {key} invalid CUDA event times: ttft={t1} e2e={t2}")
                ttfts.append(t1)
                e2es.append(t2)
        ttft = statistics.median(ttfts)
        e2e = statistics.median(e2es)
        dec = e2e - ttft
        if not math.isfinite(dec) or dec <= 0.0:
            raise RuntimeError(f"PyTorch {key} invalid derived decode duration: e2e={e2e} ttft={ttft}")
        out["pt_sdpa"][key] = {"ttft_ms": round(ttft, 2), "dec63_ms": round(dec, 2), "dec_tok_s": round(63000.0 / dec, 2), "e2e_ms": round(e2e, 2)}
    return out


def main() -> None:
    ap = argparse.ArgumentParser(description="Thin PyTorch/Transformers rival worker for run_a100_abba.aln.")
    ap.add_argument("pos_qwen", nargs="?")
    ap.add_argument("pos_siglip", nargs="?")
    ap.add_argument("--qwen-dir", dest="opt_qwen")
    ap.add_argument("--siglip-dir", dest="opt_siglip")
    args = ap.parse_args()
    if (args.pos_qwen is not None or args.pos_siglip is not None) and (args.opt_qwen is not None or args.opt_siglip is not None):
        ap.error("pass either positional <qwen_dir> <siglip_dir> or --qwen-dir/--siglip-dir, not both")
    qwen_dir = args.opt_qwen if args.opt_qwen is not None else args.pos_qwen
    siglip_dir = args.opt_siglip if args.opt_siglip is not None else args.pos_siglip
    if not qwen_dir or not siglip_dir:
        ap.error("both qwen_dir and siglip_dir are required")
    print(json.dumps(run_pt_rivals(qwen_dir, siglip_dir)), flush=True)


if __name__ == "__main__":
    main()
