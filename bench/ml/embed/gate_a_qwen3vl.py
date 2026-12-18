#!/usr/bin/env python3
"""
Gate A3 Numerical Parity on REAL Qwen/Qwen3-VL-8B-Instruct (27L ViT + Main Merger
+ 3 DeepStack Mergers + 3D Interleaved MRoPE + 36L Qwen3-8B LM + Pool + L2 Norm).
"""

import ctypes

import numpy as np
import torch
import torch.nn.functional as F
from PIL import Image
from transformers import AutoProcessor, Qwen3VLForConditionalGeneration

LIB_PATH = "./ext/ml/embed/libalien_embed_cuda.so"
lib = ctypes.CDLL(LIB_PATH)

AE_PROFILE_QWEN3_VL_EMBED = 4
AE_PREC_BF16 = 0
AE_OPT_NONE = 0
AE_BATCH_HAS_POS3D = 1
AE_BATCH_HAS_IMAGES = 2


class AeImgDesc(ctypes.Structure):
    _fields_ = [
        ("owner_seq", ctypes.c_uint32),
        ("height", ctypes.c_uint32),
        ("width", ctypes.c_uint32),
        ("tok_start", ctypes.c_uint32),
        ("rgb_off", ctypes.c_uint64),
    ]


lib.ae_ffi_create_preset.argtypes = [ctypes.c_uint32] * 6 + [
    ctypes.POINTER(ctypes.c_void_p)
]
lib.ae_ffi_create_preset.restype = ctypes.c_int32
lib.ae_ffi_load_safetensors.argtypes = [ctypes.c_void_p, ctypes.c_char_p]
lib.ae_ffi_load_safetensors.restype = ctypes.c_int32
lib.ae_ffi_warmup.argtypes = [ctypes.c_void_p]
lib.ae_ffi_warmup.restype = ctypes.c_int32
lib.ae_ffi_acquire_slot.argtypes = [
    ctypes.c_void_p,
    ctypes.POINTER(ctypes.c_uint64),
    ctypes.POINTER(ctypes.c_void_p),
]
lib.ae_ffi_acquire_slot.restype = ctypes.c_int32
lib.ae_ffi_submit_slot.argtypes = (
    [ctypes.c_void_p, ctypes.c_uint32, ctypes.c_uint64]
    + [ctypes.c_uint32] * 4
    + [ctypes.c_uint64]
)
lib.ae_ffi_submit_slot.restype = ctypes.c_int32
lib.ae_ffi_wait_slot.argtypes = [
    ctypes.c_void_p,
    ctypes.c_uint32,
    ctypes.c_uint64,
    ctypes.POINTER(ctypes.c_float),
]
lib.ae_ffi_wait_slot.restype = ctypes.c_int32
lib.ae_ffi_release_slot.argtypes = [ctypes.c_void_p, ctypes.c_uint32, ctypes.c_uint64]
lib.ae_ffi_release_slot.restype = ctypes.c_int32
lib.ae_ffi_get_hbm_stats.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_uint64)]
lib.ae_ffi_get_hbm_stats.restype = ctypes.c_int32
lib.ae_ffi_destroy.argtypes = [ctypes.c_void_p]


def cos_sim(a, b):
    return float(np.dot(a, b) / (np.linalg.norm(a) * np.linalg.norm(b) + 1e-12))


def build_mrope_pos_3d(token_ids, img_spans, grid_hw):
    """Exact HF Qwen3-VL get_rope_index for 0 or 1+ images per sequence."""
    T = len(token_ids)
    pos = np.zeros((T, 3), dtype=np.int32)
    cur_t = 0
    cur_pos = 0
    for (tok_start, n_vis), (mgh, mgw) in zip(img_spans, grid_hw):
        # Text before image_pad (including <|vision_start|>)
        for t in range(cur_t, tok_start):
            pos[t, :] = cur_pos
            cur_pos += 1
        # Visual merged grid (mgh x mgw)
        base = cur_pos
        for r in range(mgh):
            for c in range(mgw):
                idx = tok_start + r * mgw + c
                pos[idx, 0] = base
                pos[idx, 1] = base + r
                pos[idx, 2] = base + c
        cur_pos = base + max(mgh, mgw)
        cur_t = tok_start + n_vis
    # Suffix text (including <|vision_end|>)
    for t in range(cur_t, T):
        pos[t, :] = cur_pos
        cur_pos += 1
    return pos


def main():
    print(
        "\n=== GATE A3 (Multimodal-Qwen3-VL-8B): Qwen/Qwen3-VL-8B-Instruct (REAL 8B CHECKPOINT) ==="
    )
    mdir = "./models/qwen3-vl-8b"
    proc = AutoProcessor.from_pretrained(mdir)

    # Create 2 distinct 576x576 product images (36x36 patches -> 18x18 = 324 merged vision tokens!)
    rng = np.random.default_rng(2026)
    img0 = rng.integers(0, 256, size=(576, 576, 3), dtype=np.uint8)
    img1 = rng.integers(0, 256, size=(576, 576, 3), dtype=np.uint8)
    pil0 = Image.fromarray(img0, mode="RGB")
    pil1 = Image.fromarray(img1, mode="RGB")

    prompts = [
        (
            "product_0",
            pil0,
            "Wireless Bluetooth earbuds charging case waterproof black edition",
        ),
        (
            "product_1",
            pil1,
            "Stainless steel insulated travel mug 20oz leakproof lid for coffee and tea with double wall vacuum",
        ),
        (
            "text_only",
            None,
            "Standalone text-only product listing without an attached image",
        ),
    ]

    # Run independent HF Qwen3-VL-8B BF16 reference (get last-token hidden state + L2 norm)
    hf_model = (
        Qwen3VLForConditionalGeneration.from_pretrained(mdir, dtype=torch.bfloat16)
        .cuda()
        .eval()
    )
    ref_vecs = []
    ae_seqs = []
    ae_pos3d = []
    ae_imgs = []
    rgb_chunks = []
    rgb_off = 0

    with torch.no_grad():
        for b_idx, (name, pil_im, text) in enumerate(prompts):
            if pil_im is not None:
                msgs = [
                    {
                        "role": "user",
                        "content": [
                            {"type": "image", "image": pil_im},
                            {"type": "text", "text": text},
                        ],
                    }
                ]
                txt = proc.apply_chat_template(
                    msgs, tokenize=False, add_generation_prompt=False
                )
                inp = proc(text=[txt], images=[pil_im], return_tensors="pt").to("cuda")
                # Check HF pixel_values grid_thw
                thw = inp["image_grid_thw"][0].tolist()
                print(
                    f"  [{name}] HF input_ids len={inp['input_ids'].shape[1]} image_grid_thw={thw}"
                )
            else:
                msgs = [{"role": "user", "content": [{"type": "text", "text": text}]}]
                txt = proc.apply_chat_template(
                    msgs, tokenize=False, add_generation_prompt=False
                )
                inp = proc(text=[txt], return_tensors="pt").to("cuda")
                print(
                    f"  [{name}] HF input_ids len={inp['input_ids'].shape[1]} (text-only)"
                )

            # Run HF backbone directly (avoiding lm_head logits memory)
            out = hf_model.model(**inp)
            h_last = out.last_hidden_state[0, -1].float()
            h_last = F.normalize(h_last, p=2, dim=-1)
            ref_vecs.append(h_last.cpu().numpy())

            ids = inp["input_ids"][0].cpu().numpy().astype(np.int32)
            # Extract exact HF rope_index to compare with our build_mrope_pos_3d!
            if pil_im is not None:
                mm_tt = inp.get(
                    "mm_token_type_ids", (inp["input_ids"] == 151655).long()
                )
                hf_pos, _ = hf_model.model.get_rope_index(
                    inp["input_ids"], mm_tt, image_grid_thw=inp["image_grid_thw"]
                )
                hf_pos_np = hf_pos[:, 0, :].T.cpu().numpy().astype(np.int32)  # [T, 3]
                # Locate image_pad span
                img_mask = np.where(ids == 151655)[0]
                tok_start = int(img_mask[0])
                n_vis = len(img_mask)
                mgh, mgw = thw[1] // 2, thw[2] // 2
                our_pos = build_mrope_pos_3d(ids, [(tok_start, n_vis)], [(mgh, mgw)])
                assert np.array_equal(our_pos, hf_pos_np), (
                    f"MRoPE mismatch! max diff={np.max(np.abs(our_pos - hf_pos_np))}"
                )
                print(
                    f"  [{name}] MRoPE get_rope_index BIT-EXACT match! (tok_start={tok_start}, n_vis={n_vis})"
                )
                # Resize raw image to exact thw*16 if HF processor resized it
                H_t, W_t = thw[1] * 16, thw[2] * 16
                raw_rgb = np.array(
                    pil_im.resize((W_t, H_t), Image.BICUBIC), dtype=np.uint8
                )
                ae_imgs.append((b_idx, H_t, W_t, tok_start, rgb_off))
                rgb_chunks.append(raw_rgb.tobytes())
                rgb_off += raw_rgb.nbytes
                ae_pos3d.append(our_pos)
            else:
                our_pos = build_mrope_pos_3d(ids, [], [])
                ae_pos3d.append(our_pos)
            ae_seqs.append(ids)

    ref_vecs = np.stack(ref_vecs)
    del hf_model
    torch.cuda.empty_cache()

    # Now run AlienEmbed Qwen3-VL-8B on GPU 0 (ALL 3 mixed multimodal + text-only items in ONE ragged batch!)
    eng = ctypes.c_void_p()
    assert (
        lib.ae_ffi_create_preset(
            AE_PROFILE_QWEN3_VL_EMBED,
            AE_PREC_BF16,
            4096,
            32,
            16,
            AE_OPT_NONE,
            ctypes.byref(eng),
        )
        == 0
    )
    assert lib.ae_ffi_load_safetensors(eng, mdir.encode()) == 0
    assert lib.ae_ffi_warmup(eng) == 0

    hbm = (ctypes.c_uint64 * 10)()
    lib.ae_ffi_get_hbm_stats(eng, hbm)
    print(
        f"  [HBM Qwen3-VL-8B] weights={hbm[0] / 1e9:.2f}GB vis_out={hbm[1] / 1e6:.1f}MB work={hbm[2] / 1e6:.1f}MB kv_cache={hbm[6]}B total={hbm[7] / 1e9:.2f}GB"
    )
    assert hbm[6] == 0

    sg = (ctypes.c_uint64 * 2)()
    ptrs = (ctypes.c_void_p * 9)()
    assert lib.ae_ffi_acquire_slot(eng, sg, ptrs) == 0
    sid, gen = int(sg[0]), int(sg[1])

    B = len(ae_seqs)
    T = sum(len(s) for s in ae_seqs)
    tok_buf = (ctypes.c_int32 * T).from_address(ptrs[0])
    cu_buf = (ctypes.c_int32 * (B + 1)).from_address(ptrs[1])
    p3_buf = (ctypes.c_int32 * (T * 3)).from_address(ptrs[3])
    od_buf = (ctypes.c_int32 * B).from_address(ptrs[4])

    off = 0
    cu_buf[0] = 0
    seq_offs = []
    for b, (s, p3) in enumerate(zip(ae_seqs, ae_pos3d)):
        seq_offs.append(off)
        for i in range(len(s)):
            tok_buf[off + i] = int(s[i])
            p3_buf[(off + i) * 3 + 0] = int(p3[i, 0])
            p3_buf[(off + i) * 3 + 1] = int(p3[i, 1])
            p3_buf[(off + i) * 3 + 2] = int(p3[i, 2])
        off += len(s)
        cu_buf[b + 1] = off
        od_buf[b] = 4096

    rgb_blob = b"".join(rgb_chunks)
    if rgb_blob:
        ctypes.memmove(ptrs[5], rgb_blob, len(rgb_blob))
    descs = (AeImgDesc * len(ae_imgs)).from_address(ptrs[6])
    for idx, (owner, H_t, W_t, local_tok_start, r_off) in enumerate(ae_imgs):
        descs[idx].owner_seq = owner
        descs[idx].height = H_t
        descs[idx].width = W_t
        descs[idx].tok_start = seq_offs[owner] + local_tok_start
        descs[idx].rgb_off = r_off

    assert (
        lib.ae_ffi_submit_slot(
            eng,
            sid,
            gen,
            B,
            T,
            len(ae_imgs),
            AE_BATCH_HAS_POS3D | AE_BATCH_HAS_IMAGES,
            len(rgb_blob),
        )
        == 0
    )
    st = (ctypes.c_float * 4)()
    assert lib.ae_ffi_wait_slot(eng, sid, gen, st) == 0
    ae_out = (
        np.ctypeslib.as_array((ctypes.c_float * (B * 4096)).from_address(ptrs[7]))
        .copy()
        .reshape(B, 4096)
    )
    assert lib.ae_ffi_release_slot(eng, sid, gen) == 0
    lib.ae_ffi_destroy(eng)

    for b, (name, _, _) in enumerate(prompts):
        c = cos_sim(ae_out[b], ref_vecs[b])
        print(f"  [Gate A3 Qwen3-VL-8B] {name}: cosine_sim vs HF-BF16 = {c:.6f}")
    min_c = min(cos_sim(ae_out[b], ref_vecs[b]) for b in range(B))
    print(
        f"  [Timing] H2D={st[0]:.2f}ms Compute={st[1]:.2f}ms D2H={st[2]:.2f}ms Total={st[3]:.2f}ms (B=3, T={T}, 2x576x576 imgs)"
    )
    assert min_c >= 0.999, f"Qwen3-VL-8B parity failed: {min_c}"
    print("  >>> GATE A3 (Qwen3-VL-8B-Instruct) PASSED!")


if __name__ == "__main__":
    main()
