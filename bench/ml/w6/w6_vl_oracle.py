#!/usr/bin/env python3
"""Independent Hugging Face oracle for tests/ml/models/m11_qwen3_vl_235b_test.aln (Qwen3-VL-MoE multimodal parity).

  w6_vl_oracle.py --ckpt-dir DIR --rgb IMG.rgb --height H --width W --prompt "i,j,..." --tokens "a b ..."
                  --ref REF.safetensors [--tol 0.03]

Builds transformers' Qwen3VLMoeForConditionalGeneration from DIR/config.json in float32, loads the checkpoint (index or
single file), applies the Alien runtime's W4A16 quantization to exactly the weights it quantizes (decoder q / k / v / o
projections, every expert's gate / up / down matrix, LM head: symmetric INT4, f32 group-128 scales along the input
dimension, scale = amax / 7, q = clamp(rint(w / scale), -8, 7)) and leaves the ViT, embeddings, norms and router as
loaded. The RGB bytes go through the Qwen3-VL image preprocessing (bench/ml/bench_qwen3_vl_pt.py) and one teacher-forced
forward over prompt + tokens[:-1] yields the logits after the prompt and after each generated token. Each row is
compared with the runtime's rows p0..p<n-1> of REF: greedy tokens must match and every row's max |diff| must stay within
tol x that row's max |logit| (the test uses 5%: the runtime keeps activations in bf16, the oracle in fp32). Prints
ORACLE PASS / ORACLE FAIL with the per-row ratios.
"""
import argparse
import json
import os
import sys

import numpy as np
import torch
from safetensors.torch import load_file
from transformers import AutoConfig
from transformers.models.qwen3_vl_moe.modeling_qwen3_vl_moe import Qwen3VLMoeForConditionalGeneration

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from bench_qwen3_vl_pt import preprocess_rgb_to_patches  # noqa: E402  (the Wave 5 HF-equivalent preprocessing)


def w4_fake(w):
    """Runtime W4 round trip of a [n, k] matrix (groups of 128 along k)."""
    n, k = w.shape
    g = w.float().reshape(n, k // 128, 128)
    scale = g.abs().amax(dim=-1, keepdim=True) / 7.0
    q = torch.where(scale > 0, torch.clamp(torch.round(g / torch.where(scale > 0, scale, 1.0)), -8, 7), 0.0)
    return (q * scale).reshape(n, k)


def load_state(ckpt):
    idx = os.path.join(ckpt, "model.safetensors.index.json")
    if os.path.isfile(idx):
        wm = json.load(open(idx))["weight_map"]
        sd = {}
        for f in sorted(set(wm.values())):
            part = load_file(os.path.join(ckpt, f))
            sd.update({k: v for k, v in part.items() if wm.get(k) == f})
        return sd
    return load_file(os.path.join(ckpt, "model.safetensors"))


def quantize(sd):
    for k in list(sd):
        v = sd[k].float()
        if k == "lm_head.weight" or (".language_model." in k and k.endswith(("q_proj.weight", "k_proj.weight",
                                                                               "v_proj.weight", "o_proj.weight"))):
            sd[k] = w4_fake(v)
        elif k.endswith("mlp.experts.gate_up_proj"):        # [E, D, 2I]: each half is W^T of an [I, D] matrix
            e, d, i2 = v.shape
            i = i2 // 2
            out = torch.empty_like(v)
            for x in range(e):
                out[x, :, :i] = w4_fake(v[x, :, :i].t().contiguous()).t()
                out[x, :, i:] = w4_fake(v[x, :, i:].t().contiguous()).t()
            sd[k] = out
        elif k.endswith("mlp.experts.down_proj"):           # [E, I, D]: W^T of a [D, I] matrix
            sd[k] = torch.stack([w4_fake(v[x].t().contiguous()).t() for x in range(v.shape[0])])
        else:
            sd[k] = v
    return sd


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--ckpt-dir", required=True)
    ap.add_argument("--rgb", required=True)
    ap.add_argument("--height", type=int, required=True)
    ap.add_argument("--width", type=int, required=True)
    ap.add_argument("--prompt", required=True)
    ap.add_argument("--tokens", required=True)
    ap.add_argument("--ref", required=True)
    ap.add_argument("--tol", type=float, default=0.03)
    args = ap.parse_args()
    torch.backends.cuda.matmul.allow_tf32 = False
    dev = "cuda" if torch.cuda.is_available() else "cpu"
    cfg = AutoConfig.from_pretrained(args.ckpt_dir)
    cfg._attn_implementation = "eager"
    cfg.vision_config._attn_implementation = "eager"
    cfg.text_config._attn_implementation = "eager"
    model = Qwen3VLMoeForConditionalGeneration(cfg).float()
    missing, unexpected = model.load_state_dict(quantize(load_state(args.ckpt_dir)), strict=False)
    if missing or unexpected:
        print(f"ORACLE FAIL: missing {missing[:4]} unexpected {unexpected[:4]}")
        return 1
    model = model.to(dev).eval()
    vis = cfg.vision_config
    rgb = np.fromfile(args.rgb, dtype=np.uint8).reshape(args.height, args.width, 3)
    patches, thw = preprocess_rgb_to_patches(rgb, vis.patch_size, vis.temporal_patch_size, vis.spatial_merge_size)
    prompt = [int(x) for x in args.prompt.split(",")]
    toks = [int(x) for x in args.tokens.split()]
    ids = torch.tensor([prompt + toks[:-1]], device=dev)
    with torch.no_grad():
        out = model(input_ids=ids, attention_mask=torch.ones_like(ids),
                    pixel_values=torch.from_numpy(patches).to(dev), image_grid_thw=torch.tensor([thw], device=dev))
    logits = out.logits[0].float().cpu()
    ref = load_file(args.ref)
    sl, worst, ok = len(prompt), 0.0, True
    rows = []
    for i, tk in enumerate(toks):
        hf = logits[sl - 1 + i]
        rv = ref[f"p{i}"].float()
        ratio = float((hf - rv).abs().max() / rv.abs().max().clamp_min(1e-6))
        worst = max(worst, ratio)
        same = int(hf.argmax()) == tk
        ok &= same
        rows.append(f"{ratio:.4f}{'' if same else '(argmax ' + str(int(hf.argmax())) + ')'}")
    ok &= worst <= args.tol
    print(f"ORACLE {'PASS' if ok else 'FAIL'}: HF Qwen3VLMoe (W4 emulated, fp32, {dev}) vs Alien 1-GPU rows: "
          f"max |diff| / max |logit| per row {' '.join(rows)} (worst {worst:.4f}, tol {args.tol})")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
