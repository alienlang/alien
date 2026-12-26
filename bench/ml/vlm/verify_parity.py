#!/usr/bin/env python3
"""Thin PyTorch/HuggingFace reference worker for bench/ml/vlm/verify_parity.aln (Gate N)."""
import argparse
import os

PROMPT_448 = (
    "Describe every visual color, pattern, texture, and region in this image in detail over several sentences."
)


def _read_exact(path: str, expected_bytes: int) -> bytes:
    with open(path, "rb") as fh:
        data = fh.read(expected_bytes + 1)
    if len(data) != expected_bytes:
        raise SystemExit(f"[FAIL] Gate N worker: {path} size {len(data)} != {expected_bytes}")
    return data


def _dump(path: str, arr, dtype: str) -> None:
    import numpy as np

    np.ascontiguousarray(arr, dtype=dtype).tofile(path)


def _chat_inputs(qp, img, prompt: str):
    txt = qp.apply_chat_template(
        [{"role": "user", "content": [{"type": "image", "image": img}, {"type": "text", "text": prompt}]}],
        tokenize=False,
        add_generation_prompt=True,
    )
    return qp(text=[txt], images=[img], return_tensors="pt")


def _run_siglip(model_dir: str, wdir: str) -> None:
    import torch
    from PIL import Image
    from transformers import AutoImageProcessor, AutoModel

    torch.backends.cuda.enable_cudnn_sdp(False)
    dev = torch.device("cuda:0")
    frame = 384 * 384 * 3
    raw = _read_exact(os.path.join(wdir, "siglip_rgb_b16.bin"), 16 * frame)
    imgs = [Image.frombytes("RGB", (384, 384), raw[i * frame : (i + 1) * frame]) for i in range(16)]
    sp = AutoImageProcessor.from_pretrained(model_dir)
    sm = AutoModel.from_pretrained(model_dir, dtype=torch.bfloat16).to(dev).eval()
    for batch in (1, 16):
        inp = sp(images=imgs[:batch], return_tensors="pt").to(dev)
        with torch.no_grad():
            ref = sm.get_image_features(pixel_values=inp["pixel_values"].to(torch.bfloat16))
            if not isinstance(ref, torch.Tensor):
                ref = ref.pooler_output
            _dump(os.path.join(wdir, f"hf_siglip_b{batch}.bin"), ref.float().cpu().numpy(), "<f4")


def _run_qwen_prep(model_dir: str, wdir: str) -> None:
    import torch
    from PIL import Image
    from transformers import AutoProcessor

    im448 = Image.frombytes("RGB", (448, 448), _read_exact(os.path.join(wdir, "qwen_img448_rgb.bin"), 448 * 448 * 3))
    inp = _chat_inputs(AutoProcessor.from_pretrained(model_dir), im448, PROMPT_448)
    _dump(os.path.join(wdir, "qwen_img448_ids.bin"), inp["input_ids"][0].to(torch.int32).cpu().numpy(), "<i4")


def _run_qwen_ref(model_dir: str, wdir: str) -> None:
    import numpy as np
    import torch
    from PIL import Image
    from transformers import AutoProcessor, Qwen2_5_VLForConditionalGeneration

    torch.backends.cuda.enable_cudnn_sdp(False)
    dev = torch.device("cuda:0")
    im448 = Image.frombytes("RGB", (448, 448), _read_exact(os.path.join(wdir, "qwen_img448_rgb.bin"), 448 * 448 * 3))
    im224 = Image.frombytes("RGB", (448, 224), _read_exact(os.path.join(wdir, "qwen_img224x448_rgb.bin"), 224 * 448 * 3))
    with open(os.path.join(wdir, "alien_qwen448_toks64.bin"), "rb") as fh:
        raw_toks = fh.read(260)
    if not raw_toks or (len(raw_toks) % 4) != 0:
        raise SystemExit(f"[FAIL] Gate N worker: invalid got_toks byte size {len(raw_toks)}")
    got_toks = np.frombuffer(raw_toks, dtype="<i4")
    if not (1 <= len(got_toks) <= 64):
        raise SystemExit(f"[FAIL] Gate N worker: invalid got_toks shape {got_toks.shape}")

    qp = AutoProcessor.from_pretrained(model_dir)
    inp = _chat_inputs(qp, im448, PROMPT_448).to(dev)
    qm = Qwen2_5_VLForConditionalGeneration.from_pretrained(
        model_dir, dtype=torch.bfloat16, attn_implementation="sdpa"
    ).to(dev).eval()
    with torch.no_grad():
        vis_mod = getattr(qm, "visual", None) or qm.model.visual
        vis_raw = vis_mod(inp["pixel_values"].to(torch.bfloat16), grid_thw=inp["image_grid_thw"])
        vis_t = vis_raw.pooler_output if hasattr(vis_raw, "pooler_output") else vis_raw
        _dump(os.path.join(wdir, "hf_qwen448_vis.bin"), vis_t.float().cpu().numpy(), "<f4")

        out = qm(**inp)
        _dump(os.path.join(wdir, "hf_qwen448_logits.bin"), out.logits[0, -1].float().cpu().numpy(), "<f4")

        gen = qm.generate(
            **inp, do_sample=False, max_new_tokens=64, repetition_penalty=1.0, temperature=None, top_p=None, top_k=None
        )
        _dump(os.path.join(wdir, "hf_qwen448_toks64.bin"), gen[0, inp["input_ids"].shape[1] :].cpu().numpy(), "<i4")

        inp_a = _chat_inputs(qp, im224, "Describe.").to(dev)
        asym_raw = vis_mod(inp_a["pixel_values"].to(torch.bfloat16), grid_thw=inp_a["image_grid_thw"])
        asym_t = asym_raw.pooler_output if hasattr(asym_raw, "pooler_output") else asym_raw
        _dump(os.path.join(wdir, "hf_qwen224x448_vis.bin"), asym_t.float().cpu().numpy(), "<f4")

        ext_n = len(got_toks) - 1
        tf_ids = torch.cat([inp["input_ids"], torch.tensor(got_toks[:-1], dtype=torch.long, device=dev).unsqueeze(0)], dim=1)
        tf_inp = dict(inp, input_ids=tf_ids, attention_mask=torch.ones_like(tf_ids))
        if "mm_token_type_ids" in inp and ext_n > 0:
            pad_mm = torch.zeros((1, ext_n), dtype=inp["mm_token_type_ids"].dtype, device=dev)
            tf_inp["mm_token_type_ids"] = torch.cat([inp["mm_token_type_ids"], pad_mm], dim=1)
        tf_logits = qm(**tf_inp).logits[0, inp["input_ids"].shape[1] - 1 :, :]
        if not bool(torch.isfinite(tf_logits).all()):
            raise SystemExit("[FAIL] Gate N worker: nonfinite teacher-forced decode logits")
        _dump(os.path.join(wdir, "hf_qwen448_tf_argmax.bin"), tf_logits.argmax(dim=-1).cpu().numpy(), "<i4")


def main() -> None:
    ap = argparse.ArgumentParser(description="Thin PyTorch/Transformers reference worker for verify_parity.aln.")
    ap.add_argument("mode", choices=("siglip", "qwen-prep", "qwen-ref"))
    ap.add_argument("model_dir")
    ap.add_argument("work_dir")
    args = ap.parse_args()
    {"siglip": _run_siglip, "qwen-prep": _run_qwen_prep, "qwen-ref": _run_qwen_ref}[args.mode](
        args.model_dir, args.work_dir
    )


if __name__ == "__main__":
    main()
