#!/usr/bin/env python3
"""Gate N Numerical Parity Comparator: AlienVLM vs HuggingFace Transformers (SigLIP & Qwen2.5-VL-7B)."""
import argparse
import os
import subprocess
import tempfile
import numpy as np
import torch
from PIL import Image
from transformers import AutoImageProcessor, AutoModel, AutoProcessor, Qwen2_5_VLForConditionalGeneration


def require(cond: bool, msg: str) -> None:
    if not cond:
        raise SystemExit(f"[FAIL] Gate N: {msg}")


def metrics(ref: np.ndarray, got: np.ndarray) -> tuple[float, float]:
    require(ref.shape == got.shape, f"shape mismatch: ref={ref.shape} got={got.shape}")
    require(np.all(np.isfinite(ref)) and np.all(np.isfinite(got)), "nonfinite tensor value detected")
    a = ref.astype(np.float64).ravel()
    b = got.astype(np.float64).ravel()
    cos = float(np.dot(a, b) / (np.linalg.norm(a) * np.linalg.norm(b) + 1e-18))
    rel = float(np.linalg.norm(a - b) / (np.linalg.norm(a) + 1e-18))
    return cos, rel


def kl_logits(ref: np.ndarray, got: np.ndarray) -> float:
    require(ref.shape == got.shape, f"logit shape mismatch: ref={ref.shape} got={got.shape}")
    a = ref.astype(np.float64)
    b = got.astype(np.float64)
    a = a - np.max(a)
    b = b - np.max(b)
    pa = np.exp(a) / np.sum(np.exp(a))
    pb = np.exp(b) / np.sum(np.exp(b))
    return float(np.sum(pa * (np.log(pa + 1e-30) - np.log(pb + 1e-30))))


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--parity-bin", required=True)
    ap.add_argument("--qwen-dir", required=True)
    ap.add_argument("--siglip-dir", required=True)
    args = ap.parse_args()

    torch.backends.cuda.enable_cudnn_sdp(False)
    dev = torch.device("cuda:0")
    with tempfile.TemporaryDirectory() as wdir:
        # 1. SigLIP B=1 and B=16 parity
        rng = np.random.default_rng(42)
        sig_imgs = [Image.fromarray(rng.integers(0, 255, (384, 384, 3), dtype=np.uint8)) for _ in range(16)]
        raw_sig = b"".join(np.asarray(im, dtype=np.uint8).tobytes() for im in sig_imgs)
        with open(os.path.join(wdir, "siglip_rgb_b16.bin"), "wb") as f:
            f.write(raw_sig)
        subprocess.run([args.parity_bin, "siglip", args.siglip_dir, wdir], check=True)

        sp = AutoImageProcessor.from_pretrained(args.siglip_dir)
        sm = AutoModel.from_pretrained(args.siglip_dir, dtype=torch.bfloat16).to(dev).eval()
        for B in (1, 16):
            inp = sp(images=sig_imgs[:B], return_tensors="pt").to(dev)
            with torch.no_grad():
                ref = sm.get_image_features(pixel_values=inp["pixel_values"].to(torch.bfloat16))
                if not isinstance(ref, torch.Tensor):
                    ref = ref.pooler_output
                ref_np = ref.float().cpu().numpy()
            raw_got = np.fromfile(os.path.join(wdir, f"alien_siglip_b{B}.bin"), dtype=np.float32)
            require(raw_got.size == ref_np.size, f"SigLIP B={B} count mismatch: {raw_got.size} vs {ref_np.size}")
            cos, rel = metrics(ref_np, raw_got.reshape(ref_np.shape))
            print(f"[Gate N] SigLIP B={B:2d}: cos={cos:.6f} rel_l2={rel:.6f}")
            require(cos >= 0.9995 and rel <= 0.015, f"SigLIP B={B} parity fail: cos={cos:.6f} rel={rel:.6f}")
        del sm
        torch.cuda.empty_cache()

        # 2. Qwen2.5-VL-7B 448x448 ViT + Prefill Logits + matched-EOS greedy decode + 224x448 asymmetric ViT
        # Deterministic textured multi-color scene (natural per-patch variance + clear visual semantics)
        yy, xx = np.meshgrid(np.linspace(0.0, 1.0, 448), np.linspace(0.0, 1.0, 448), indexing="ij")
        tex = (28.0 * np.sin(xx * np.pi * 16.0) * np.cos(yy * np.pi * 16.0)
               + 18.0 * np.sin((xx + yy) * np.pi * 24.0))[..., None]
        grain = rng.integers(-20, 21, (448, 448, 3)).astype(np.float32)
        arr448 = np.zeros((448, 448, 3), dtype=np.float32)
        arr448[:224, :224] = (205.0, 50.0, 50.0)   # red quadrant
        arr448[:224, 224:] = (50.0, 185.0, 55.0)   # green quadrant
        arr448[224:, :224] = (50.0, 75.0, 210.0)   # blue quadrant
        arr448[224:, 224:] = (215.0, 195.0, 50.0)  # yellow quadrant
        arr448 = np.clip(arr448 + tex + grain, 0.0, 255.0).astype(np.uint8)
        im448 = Image.fromarray(arr448)
        im224 = Image.fromarray(rng.integers(0, 255, (224, 448, 3), dtype=np.uint8))
        with open(os.path.join(wdir, "qwen_img448_rgb.bin"), "wb") as f:
            f.write(np.asarray(im448, dtype=np.uint8).tobytes())
        with open(os.path.join(wdir, "qwen_img224x448_rgb.bin"), "wb") as f:
            f.write(np.asarray(im224, dtype=np.uint8).tobytes())

        qp = AutoProcessor.from_pretrained(args.qwen_dir)
        txt = qp.apply_chat_template(
            [{
                "role": "user",
                "content": [
                    {"type": "image", "image": im448},
                    {"type": "text", "text": "Describe every visual color, pattern, texture, and region in this image in detail over several sentences."},
                ],
            }],
            tokenize=False,
            add_generation_prompt=True,
        )
        inp = qp(text=[txt], images=[im448], return_tensors="pt").to(dev)
        inp["input_ids"][0].to(torch.int32).cpu().numpy().tofile(os.path.join(wdir, "qwen_img448_ids.bin"))
        subprocess.run([args.parity_bin, "qwen", args.qwen_dir, wdir], check=True)

        qm = Qwen2_5_VLForConditionalGeneration.from_pretrained(
            args.qwen_dir, dtype=torch.bfloat16, attn_implementation="sdpa"
        ).to(dev).eval()
        with torch.no_grad():
            vis_mod = getattr(qm, "visual", None) or qm.model.visual
            vis_raw = vis_mod(inp["pixel_values"].to(torch.bfloat16), grid_thw=inp["image_grid_thw"])
            vis_t = vis_raw.pooler_output if hasattr(vis_raw, "pooler_output") else vis_raw
            ref_vis = vis_t.float().cpu().numpy()
            out = qm(**inp)
            ref_logits = out.logits[0, -1].float().cpu().numpy()
            # Matched raw greedy argmax & EOS behavior (override stock repetition_penalty=1.05 -> 1.0)
            gen = qm.generate(
                **inp,
                do_sample=False,
                max_new_tokens=64,
                repetition_penalty=1.0,
                temperature=None,
                top_p=None,
                top_k=None,
            )
            ref_toks = gen[0, inp["input_ids"].shape[1]:].cpu().numpy().astype(np.int32)
            txt_a = qp.apply_chat_template(
                [{"role": "user", "content": [{"type": "image", "image": im224}, {"type": "text", "text": "Describe."}]}],
                tokenize=False,
                add_generation_prompt=True,
            )
            inp_a = qp(text=[txt_a], images=[im224], return_tensors="pt").to(dev)
            asym_raw = vis_mod(inp_a["pixel_values"].to(torch.bfloat16), grid_thw=inp_a["image_grid_thw"])
            asym_t = asym_raw.pooler_output if hasattr(asym_raw, "pooler_output") else asym_raw
            ref_asym = asym_t.float().cpu().numpy()

            raw_vis = np.fromfile(os.path.join(wdir, "alien_qwen448_vis.bin"), dtype=np.float32)
            raw_logits = np.fromfile(os.path.join(wdir, "alien_qwen448_logits.bin"), dtype=np.float32)
            got_toks = np.fromfile(os.path.join(wdir, "alien_qwen448_toks64.bin"), dtype=np.int32)
            raw_asym = np.fromfile(os.path.join(wdir, "alien_qwen224x448_vis.bin"), dtype=np.float32)

            require(raw_vis.size == ref_vis.size, f"448x448 vis size {raw_vis.size} != {ref_vis.size}")
            require(raw_asym.size == ref_asym.size, f"224x448 vis size {raw_asym.size} != {ref_asym.size}")
            require(raw_logits.size == ref_logits.size, f"logits size {raw_logits.size} != {ref_logits.size}")
            require(got_toks.ndim == 1 and 1 <= len(got_toks) <= 64, f"invalid got_toks shape {got_toks.shape}")
            require(ref_toks.ndim == 1 and 1 <= len(ref_toks) <= 64, f"invalid ref_toks shape {ref_toks.shape}")

            # Teacher-forced per-step oracle on Alien's generated prefix (extending mm_token_type_ids for Transformers 5.x)
            ext_n = len(got_toks) - 1
            tf_ids = torch.cat(
                [inp["input_ids"], torch.tensor(got_toks[:-1], dtype=torch.long, device=dev).unsqueeze(0)], dim=1
            )
            tf_inp = dict(inp)
            tf_inp["input_ids"] = tf_ids
            tf_inp["attention_mask"] = torch.ones_like(tf_ids)
            if "mm_token_type_ids" in inp and ext_n > 0:
                pad_mm = torch.zeros((1, ext_n), dtype=inp["mm_token_type_ids"].dtype, device=dev)
                tf_inp["mm_token_type_ids"] = torch.cat([inp["mm_token_type_ids"], pad_mm], dim=1)
            tf_logits = qm(**tf_inp).logits[0, inp["input_ids"].shape[1] - 1:, :]
            tf_argmax = tf_logits.argmax(dim=-1).cpu().numpy().astype(np.int32)

        v_cos, v_rel = metrics(ref_vis, raw_vis.reshape(ref_vis.shape))
        a_cos, a_rel = metrics(ref_asym, raw_asym.reshape(ref_asym.shape))
        l_cos, l_rel = metrics(ref_logits, raw_logits.reshape(ref_logits.shape))
        l_kl = kl_logits(ref_logits, raw_logits.reshape(ref_logits.shape))

        eos_raw = getattr(qm.generation_config, "eos_token_id", [])
        eos_set = set(eos_raw) if isinstance(eos_raw, (list, tuple)) else ({int(eos_raw)} if eos_raw is not None else set())
        min_len = min(len(ref_toks), len(got_toks))
        prefix_len = 0
        while prefix_len < min_len and int(ref_toks[prefix_len]) == int(got_toks[prefix_len]):
            prefix_len += 1
        tf_match = int(np.sum(tf_argmax[:len(got_toks)] == got_toks))
        tf_rate = tf_match / float(len(got_toks))

        print(f"[Gate N] Qwen2.5-VL-7B 448x448 ViT:    cos={v_cos:.6f} rel_l2={v_rel:.6f}")
        print(f"[Gate N] Qwen2.5-VL-7B 224x448 ViT:    cos={a_cos:.6f} rel_l2={a_rel:.6f}")
        print(f"[Gate N] Qwen2.5-VL-7B 448x448 Logits: cos={l_cos:.6f} rel_l2={l_rel:.6f} KL={l_kl:.6e}")
        print(
            f"[Gate N] Qwen2.5-VL-7B greedy decode:  len={len(got_toks)}/{len(ref_toks)} "
            f"common_prefix={prefix_len} teacher_forced={tf_match}/{len(got_toks)} ({tf_rate*100:.1f}%)"
        )
        require(v_cos >= 0.997 and v_rel <= 0.07 and a_cos >= 0.999 and a_rel <= 0.03,
                f"ViT parity fail: 448={v_cos:.6f}/{v_rel:.6f} 224={a_cos:.6f}/{a_rel:.6f}")
        require(l_cos >= 0.9995 and l_kl <= 1e-3, f"Logit parity fail: cos={l_cos:.6f} KL={l_kl:.6e}")
        # Require non-trivial decode replay (>= 16 tokens) and valid EOS termination if < 64
        require(len(ref_toks) >= 16, f"Reference fixture stopped too early ({len(ref_toks)} tokens) to test decode replay")
        require(len(got_toks) >= 16, f"AlienVLM decode stopped prematurely ({len(got_toks)} tokens vs ref {len(ref_toks)})")
        if len(got_toks) < 64:
            require(int(got_toks[-1]) in eos_set, f"Short decode ({len(got_toks)}) did not end on EOS")
        require(prefix_len >= 16, f"Greedy common prefix too short: {prefix_len}/{min_len}")
        require(tf_rate >= 0.90, f"Teacher-forced per-step argmax agreement too low: {tf_match}/{len(got_toks)}")
        print("[PASS] Gate N HF numerical & token parity verified!")


if __name__ == "__main__":
    main()
