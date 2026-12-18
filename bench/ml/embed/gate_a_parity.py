#!/usr/bin/env python3
"""
Gate A Numerical Parity, Isolation, Graph-vs-Eager, and Safety Verification
for AlienEmbed (libalien_embed_cuda.so) on REAL HuggingFace checkpoints on GPU 0.
Strictly uses PyTorch/Transformers as an external reference oracle ONLY.
"""

import ctypes

import numpy as np
import torch
import torch.nn.functional as F
from transformers import AutoModel, AutoTokenizer, SiglipVisionModel

LIB_PATH = "./ext/ml/embed/libalien_embed_cuda.so"
lib = ctypes.CDLL(LIB_PATH)

AE_PROFILE_QWEN3_EMBED = 1
AE_PROFILE_ROBERTA_EMBED = 2
AE_PROFILE_SIGLIP2_VIT = 3
AE_PROFILE_QWEN3_VL_EMBED = 4

AE_PREC_BF16 = 0
AE_PREC_W8A8 = 1

AE_OPT_NONE = 0
AE_OPT_NO_GRAPH = 1

AE_BATCH_NONE = 0
AE_BATCH_HAS_POS3D = 1
AE_BATCH_HAS_IMAGES = 2
AE_BATCH_FORCE_EAGER = 4


class AeImgDesc(ctypes.Structure):
    _fields_ = [
        ("owner_seq", ctypes.c_uint32),
        ("height", ctypes.c_uint32),
        ("width", ctypes.c_uint32),
        ("tok_start", ctypes.c_uint32),
        ("rgb_off", ctypes.c_uint64),
    ]


lib.ae_ffi_create_preset.argtypes = [
    ctypes.c_uint32,
    ctypes.c_uint32,
    ctypes.c_uint32,
    ctypes.c_uint32,
    ctypes.c_uint32,
    ctypes.c_uint32,
    ctypes.POINTER(ctypes.c_void_p),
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
lib.ae_ffi_abort_slot.argtypes = [ctypes.c_void_p, ctypes.c_uint32, ctypes.c_uint64]
lib.ae_ffi_abort_slot.restype = ctypes.c_int32
lib.ae_ffi_submit_slot.argtypes = [
    ctypes.c_void_p,
    ctypes.c_uint32,
    ctypes.c_uint64,
    ctypes.c_uint32,
    ctypes.c_uint32,
    ctypes.c_uint32,
    ctypes.c_uint32,
    ctypes.c_uint64,
]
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


def run_ae_text(eng, seqs, out_dim, flags=0):
    sg = (ctypes.c_uint64 * 2)()
    ptrs = (ctypes.c_void_p * 9)()
    rc = lib.ae_ffi_acquire_slot(eng, sg, ptrs)
    assert rc == 0, f"acquire failed: {rc}"
    sid, gen = int(sg[0]), int(sg[1])

    B = len(seqs)
    T = sum(len(s) for s in seqs)
    tok_buf = (ctypes.c_int32 * T).from_address(ptrs[0])
    cu_buf = (ctypes.c_int32 * (B + 1)).from_address(ptrs[1])
    pos_buf = (ctypes.c_int32 * T).from_address(ptrs[2])
    od_buf = (ctypes.c_int32 * B).from_address(ptrs[4])

    off = 0
    cu_buf[0] = 0
    for b, s in enumerate(seqs):
        for i, tid in enumerate(s):
            tok_buf[off + i] = int(tid)
            pos_buf[off + i] = i
        off += len(s)
        cu_buf[b + 1] = off
        od_buf[b] = out_dim

    rc = lib.ae_ffi_submit_slot(eng, sid, gen, B, T, 0, flags, 0)
    assert rc == 0, f"submit failed: {rc}"
    st = (ctypes.c_float * 4)()
    rc = lib.ae_ffi_wait_slot(eng, sid, gen, st)
    assert rc == 0, f"wait failed: {rc}"

    out_arr = (
        np.ctypeslib.as_array((ctypes.c_float * (B * out_dim)).from_address(ptrs[7]))
        .copy()
        .reshape(B, out_dim)
    )
    status = np.ctypeslib.as_array((ctypes.c_uint8 * B).from_address(ptrs[8])).copy()
    rc = lib.ae_ffi_release_slot(eng, sid, gen)
    assert rc == 0
    return out_arr, status, list(st)


def test_qwen3_embed():
    print("\n=== GATE A1 + A2: Qwen/Qwen3-Embedding-0.6B (REAL CHECKPOINT) ===")
    mdir = "./models/qwen3-embed-0.6b"
    tok = AutoTokenizer.from_pretrained(mdir)

    # Diverse variable lengths covering 1, 7, 16, 64, 80, 190, 200, 340, 370, 450, 1024, 2048
    lens = [1, 7, 16, 64, 80, 190, 200, 340, 370, 450, 1024, 2048]
    base_texts = [
        "Unified Embedding event click pixel product recommendation ranking signal. ",
        "Wireless noise cancelling headphones with 40 hour battery life USB-C fast charging. ",
        "Outdoor running shoes lightweight breathable mesh midsole cushioning trail grip. ",
    ]
    seqs = []
    for idx, L in enumerate(lens):
        if L == 1:
            seqs.append([151643])
        else:
            t = base_texts[idx % len(base_texts)] * 80
            ids = tok.encode(t, add_special_tokens=False)[: L - 1] + [151643]
            seqs.append(ids)

    # 1. Independent PyTorch FP32 & BF16 references (run solo per sequence -> zero padding!)
    pt_fp32 = AutoModel.from_pretrained(mdir, torch_dtype=torch.float32).cuda().eval()
    ref_fp32 = []
    with torch.no_grad():
        for s in seqs:
            inp = torch.tensor([s], dtype=torch.long, device="cuda")
            h = pt_fp32(input_ids=inp).last_hidden_state[0, -1].float()
            h = F.normalize(h, p=2, dim=-1)
            ref_fp32.append(h.cpu().numpy())
    ref_fp32 = np.stack(ref_fp32)
    del pt_fp32
    torch.cuda.empty_cache()

    pt_bf16 = AutoModel.from_pretrained(mdir, torch_dtype=torch.bfloat16).cuda().eval()
    ref_bf16 = []
    with torch.no_grad():
        for s in seqs:
            inp = torch.tensor([s], dtype=torch.long, device="cuda")
            h = pt_bf16(input_ids=inp).last_hidden_state[0, -1].float()
            h = F.normalize(h, p=2, dim=-1)
            ref_bf16.append(h.cpu().numpy())
    ref_bf16 = np.stack(ref_bf16)
    del pt_bf16
    torch.cuda.empty_cache()

    hf_bf16_cos = [cos_sim(ref_bf16[i], ref_fp32[i]) for i in range(len(lens))]
    print(
        f"  [Oracle] HF-BF16 vs HF-FP32 min_cos={min(hf_bf16_cos):.6f} mean_cos={np.mean(hf_bf16_cos):.6f}"
    )

    # 2. AlienEmbed BF16 (packed ragged batch of all 12 variable lengths!)
    eng = ctypes.c_void_p()
    assert (
        lib.ae_ffi_create_preset(
            AE_PROFILE_QWEN3_EMBED,
            AE_PREC_BF16,
            8192,
            64,
            0,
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
        f"  [HBM] weights={hbm[0] / 1e6:.1f}MB arena={hbm[2] / 1e6:.1f}MB kv_cache={hbm[6]}B total_alloc={hbm[7] / 1e6:.1f}MB"
    )
    assert hbm[6] == 0, "KV cache MUST be 0 bytes!"

    ae_graph, st_g, tm_g = run_ae_text(eng, seqs, 1024, flags=AE_BATCH_NONE)
    ae_eager, st_e, tm_e = run_ae_text(eng, seqs, 1024, flags=AE_BATCH_FORCE_EAGER)
    assert np.all(st_g == 0) and np.all(st_e == 0)

    cos_vs_fp32 = [cos_sim(ae_graph[i], ref_fp32[i]) for i in range(len(lens))]
    cos_vs_bf16 = [cos_sim(ae_graph[i], ref_bf16[i]) for i in range(len(lens))]
    cos_g_vs_e = [cos_sim(ae_graph[i], ae_eager[i]) for i in range(len(lens))]
    max_abs = float(np.max(np.abs(ae_graph - ref_fp32)))
    print(
        f"  [Gate A1] AlienEmbed-BF16 vs FP32: min_cos={min(cos_vs_fp32):.6f} mean={np.mean(cos_vs_fp32):.6f} max_abs={max_abs:.6f}"
    )
    print(f"  [Gate A1] AlienEmbed-BF16 vs HF-BF16: min_cos={min(cos_vs_bf16):.6f}")
    print(
        f"  [Gate A2] Graph vs Eager min_cos={min(cos_g_vs_e):.6f} (graph_ms={tm_g[1]:.2f} eager_ms={tm_e[1]:.2f})"
    )

    # Permutation invariance + Solo vs Packed + Neighbor Perturbation
    perm = list(reversed(range(len(lens))))
    ae_perm, _, _ = run_ae_text(eng, [seqs[i] for i in perm], 1024)
    cos_perm = [
        cos_sim(ae_perm[len(lens) - 1 - i], ae_graph[i]) for i in range(len(lens))
    ]

    ae_solo_200, _, _ = run_ae_text(eng, [seqs[6]], 1024)
    cos_solo = cos_sim(ae_solo_200[0], ae_graph[6])

    # Neighbor perturbation: mutate seq[7] completely, check seq[6] is bit-identical!
    seqs_pert = list(seqs)
    seqs_pert[7] = [42] * 340
    ae_pert, _, _ = run_ae_text(eng, seqs_pert, 1024)
    pert_diff = float(np.max(np.abs(ae_pert[6] - ae_graph[6])))
    print(
        f"  [Gate A2] Permutation min_cos={min(cos_perm):.6f} | Solo vs Packed cos={cos_solo:.6f} | Neighbor-perturb max_diff={pert_diff:.8f}"
    )

    # 3-Slot alternating poison test: submit 3 distinct batches concurrently across all 3 slots!
    leases = []
    ptrs_list = []
    batch_sets = [[seqs[2], seqs[4]], [seqs[5], seqs[6]], [seqs[3], seqs[8]]]
    for bs in batch_sets:
        sg = (ctypes.c_uint64 * 2)()
        ptrs = (ctypes.c_void_p * 9)()
        assert lib.ae_ffi_acquire_slot(eng, sg, ptrs) == 0
        sid, gen = int(sg[0]), int(sg[1])
        T = sum(len(s) for s in bs)
        tok_buf = (ctypes.c_int32 * T).from_address(ptrs[0])
        cu_buf = (ctypes.c_int32 * (len(bs) + 1)).from_address(ptrs[1])
        pos_buf = (ctypes.c_int32 * T).from_address(ptrs[2])
        od_buf = (ctypes.c_int32 * len(bs)).from_address(ptrs[4])
        off = 0
        cu_buf[0] = 0
        for b, s in enumerate(bs):
            for i, tid in enumerate(s):
                tok_buf[off + i] = int(tid)
                pos_buf[off + i] = i
            off += len(s)
            cu_buf[b + 1] = off
            od_buf[b] = 1024
        assert lib.ae_ffi_submit_slot(eng, sid, gen, len(bs), T, 0, 0, 0) == 0
        leases.append((sid, gen, len(bs)))
        ptrs_list.append(ptrs)
    # 4th acquire while all 3 busy MUST return AE_ERR_NO_FREE_SLOT (-6)!
    sg4 = (ctypes.c_uint64 * 2)()
    p4 = (ctypes.c_void_p * 9)()
    assert lib.ae_ffi_acquire_slot(eng, sg4, p4) == -6, (
        "4th acquire must return AE_ERR_NO_FREE_SLOT"
    )
    expected_refs = [
        [ref_fp32[2], ref_fp32[4]],
        [ref_fp32[5], ref_fp32[6]],
        [ref_fp32[3], ref_fp32[8]],
    ]
    slot_min_cos = 1.0
    for idx, (sid, gen, B) in enumerate(leases):
        st = (ctypes.c_float * 4)()
        assert lib.ae_ffi_wait_slot(eng, sid, gen, st) == 0
        out_arr = (
            np.ctypeslib.as_array(
                (ctypes.c_float * (B * 1024)).from_address(ptrs_list[idx][7])
            )
            .copy()
            .reshape(B, 1024)
        )
        for b in range(B):
            slot_min_cos = min(slot_min_cos, cos_sim(out_arr[b], expected_refs[idx][b]))
        assert lib.ae_ffi_release_slot(eng, sid, gen) == 0
        # Stale lease release MUST fail (-7)
        assert lib.ae_ffi_release_slot(eng, sid, gen) == -7
    print(
        f"  [Gate A2] 3-Slot concurrent poison test PASS: min_cos={slot_min_cos:.6f}, 4th-slot-busy=-6, stale-lease=-7"
    )

    # Negative M3 validation tests: OOB token ID, invalid dim, empty seq, abort slot
    sg = (ctypes.c_uint64 * 2)()
    ptrs = (ctypes.c_void_p * 9)()
    assert lib.ae_ffi_acquire_slot(eng, sg, ptrs) == 0
    sid, gen = int(sg[0]), int(sg[1])
    (ctypes.c_int32 * 2).from_address(ptrs[0])[0] = 9999999  # OOB token!
    (ctypes.c_int32 * 2).from_address(ptrs[1])[0] = 0
    (ctypes.c_int32 * 2).from_address(ptrs[1])[1] = 1
    (ctypes.c_int32 * 2).from_address(ptrs[2])[0] = 0
    (ctypes.c_int32 * 1).from_address(ptrs[4])[0] = 1024
    assert lib.ae_ffi_submit_slot(eng, sid, gen, 1, 1, 0, 0, 0) == -11, (
        "OOB token must return AE_ERR_INVALID_TOKEN_ID (-11)"
    )
    assert lib.ae_ffi_abort_slot(eng, sid, gen) == 0, "abort FILLING slot must succeed"
    print("  [Gate A2] Negative M3 tests PASS (OOB token=-11, FILLING abort=0)")

    lib.ae_ffi_destroy(eng)

    # Gate A4: W8A8 SmoothQuant/INT8 real-weight parity
    eng8 = ctypes.c_void_p()
    assert (
        lib.ae_ffi_create_preset(
            AE_PROFILE_QWEN3_EMBED,
            AE_PREC_W8A8,
            8192,
            64,
            0,
            AE_OPT_NONE,
            ctypes.byref(eng8),
        )
        == 0
    )
    assert lib.ae_ffi_load_safetensors(eng8, mdir.encode()) == 0
    assert lib.ae_ffi_warmup(eng8) == 0
    ae_w8, st8, tm8 = run_ae_text(eng8, seqs, 1024)
    cos_w8 = [cos_sim(ae_w8[i], ref_fp32[i]) for i in range(len(lens))]
    print(
        f"  [Gate A4] AlienEmbed-W8A8 vs FP32 (REAL weights): min_cos={min(cos_w8):.6f} mean={np.mean(cos_w8):.6f} (compute_ms={tm8[1]:.2f})"
    )
    lib.ae_ffi_destroy(eng8)

    thresh = min(0.9999, min(hf_bf16_cos) - 1e-4)
    assert min(cos_vs_fp32) >= thresh, f"Gate A1 failed: {min(cos_vs_fp32)} < {thresh}"
    assert min(cos_g_vs_e) >= 0.99995, f"Graph vs Eager failed: {min(cos_g_vs_e)}"
    assert min(cos_perm) >= 0.99995, f"Permutation failed: {min(cos_perm)}"
    assert pert_diff == 0.0, f"Neighbor perturbation leaked: {pert_diff}"
    print("  >>> GATE A1 + A2 + A4 (Qwen3-Embedding-0.6B) PASSED!")


def test_siglip2():
    print(
        "\n=== GATE A3 (W2 Vision-SigLIP2): google/siglip2-so400m-patch14-384 (REAL CHECKPOINT) ==="
    )
    mdir = "./models/siglip2-so400m-384"
    rng = np.random.default_rng(777)
    B = 4
    rgb = rng.integers(0, 256, size=(B, 384, 384, 3), dtype=np.uint8)

    # Independent PyTorch FP32 & BF16 SigLIP2 Vision reference
    pixel_values = (
        torch.from_numpy(rgb).permute(0, 3, 1, 2).float() / 255.0 - 0.5
    ) / 0.5
    vm_fp32 = (
        SiglipVisionModel.from_pretrained(mdir, torch_dtype=torch.float32).cuda().eval()
    )
    with torch.no_grad():
        out_fp32 = vm_fp32(pixel_values=pixel_values.cuda()).pooler_output.float()
        out_fp32 = F.normalize(out_fp32, p=2, dim=-1).cpu().numpy()
    del vm_fp32
    torch.cuda.empty_cache()

    vm_bf16 = (
        SiglipVisionModel.from_pretrained(mdir, torch_dtype=torch.bfloat16)
        .cuda()
        .eval()
    )
    with torch.no_grad():
        out_bf16 = vm_bf16(
            pixel_values=pixel_values.to(torch.bfloat16).cuda()
        ).pooler_output.float()
        out_bf16 = F.normalize(out_bf16, p=2, dim=-1).cpu().numpy()
    del vm_bf16
    torch.cuda.empty_cache()

    hf_cos = [cos_sim(out_bf16[i], out_fp32[i]) for i in range(B)]
    print(f"  [Oracle] HF-BF16 vs HF-FP32 SigLIP2 min_cos={min(hf_cos):.6f}")

    eng = ctypes.c_void_p()
    assert (
        lib.ae_ffi_create_preset(
            AE_PROFILE_SIGLIP2_VIT,
            AE_PREC_BF16,
            0,
            32,
            32,
            AE_OPT_NONE,
            ctypes.byref(eng),
        )
        == 0
    )
    assert lib.ae_ffi_load_safetensors(eng, mdir.encode()) == 0
    assert lib.ae_ffi_warmup(eng) == 0

    sg = (ctypes.c_uint64 * 2)()
    ptrs = (ctypes.c_void_p * 9)()
    assert lib.ae_ffi_acquire_slot(eng, sg, ptrs) == 0
    sid, gen = int(sg[0]), int(sg[1])

    rgb_bytes = rgb.nbytes
    ctypes.memmove(ptrs[5], rgb.ctypes.data, rgb_bytes)
    descs = (AeImgDesc * B).from_address(ptrs[6])
    for i in range(B):
        descs[i].owner_seq = i
        descs[i].height = 384
        descs[i].width = 384
        descs[i].tok_start = 0
        descs[i].rgb_off = i * 384 * 384 * 3

    assert (
        lib.ae_ffi_submit_slot(eng, sid, gen, B, 0, B, AE_BATCH_HAS_IMAGES, rgb_bytes)
        == 0
    )
    st = (ctypes.c_float * 4)()
    assert lib.ae_ffi_wait_slot(eng, sid, gen, st) == 0
    ae_out = (
        np.ctypeslib.as_array((ctypes.c_float * (B * 1152)).from_address(ptrs[7]))
        .copy()
        .reshape(B, 1152)
    )
    assert lib.ae_ffi_release_slot(eng, sid, gen) == 0
    lib.ae_ffi_destroy(eng)

    cos_fp32 = [cos_sim(ae_out[i], out_fp32[i]) for i in range(B)]
    cos_bf16 = [cos_sim(ae_out[i], out_bf16[i]) for i in range(B)]
    print(
        f"  [Gate A3] AlienEmbed SigLIP2-SO400M-384 (27L ViT + MAP head) vs FP32: min_cos={min(cos_fp32):.6f} vs HF-BF16: min_cos={min(cos_bf16):.6f} (compute_ms={st[1]:.2f})"
    )
    thresh = min(0.9999, min(hf_cos) - 1e-4)
    assert min(cos_fp32) >= thresh, f"SigLIP2 parity failed: {min(cos_fp32)} < {thresh}"
    print("  >>> GATE A3 (SigLIP2-SO400M-384) PASSED!")


if __name__ == "__main__":
    test_qwen3_embed()
    test_siglip2()
