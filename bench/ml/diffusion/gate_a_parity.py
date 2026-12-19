#!/usr/bin/env python3
"""Gate A Numerical Parity Oracle (AlienDiffusion CUDA vs PyTorch 2.11 + diffusers 0.43.0).

Tests:
  - Stage 2: Single-step DiT-XL-2-256 & FLUX.1-lite-8B-alpha raw model output parity
  - Stage 3: Standalone VAE decoder parity (100% finite VAE_F32 + PSNR + max abs err)
  - Stage 4: FLUX CLIP-L & T5-XXL text encoder parity
  - Stage 5: Full end-to-end denoising + VAE + RGB8 parity (PSNR / cosine / max abs)
"""

import argparse
import ctypes as C
import math
import os
import sys
import time
import numpy as np
import torch
from diffusers import DiTPipeline, FluxPipeline, DDIMScheduler, DPMSolverMultistepScheduler

AD_ABI_VERSION = 1
AD_ARCH_FLUX = 0
AD_ARCH_DIT = 1
AD_SCHED_FLOW_EULER = 0
AD_SCHED_DDIM = 1
AD_SCHED_DPM2M = 2
AD_QUANT_BF16 = 0
AD_STATE_BF16 = 0
AD_STATE_FP32 = 1
AD_MAX_STEPS = 256
AD_MAX_SLAB_REGIONS = 48

AD_SLOT_LAT_F32 = 0
AD_SLOT_RAW_MODEL_OUT = 1
AD_SLOT_CFG_EPS = 2
AD_SLOT_DPM_PREV_X0 = 3
AD_SLOT_PROMPT_EMBEDS = 4
AD_SLOT_POOLED_EMBEDS = 5
AD_SLOT_VAE_F32 = 6
AD_SLOT_RGB8 = 7

AD_STAT_WEIGHT_BYTES = 0
AD_STAT_WORK_SLAB_BYTES = 1
AD_STAT_GRAPH_NODES = 3
AD_STAT_E2E_MS = 107
AD_STAT_STEP_MS = 104
AD_STAT_VAE_MS = 106


class AdModelConfig(C.Structure):
    _fields_ = [
        ("abi_version", C.c_uint32),
        ("arch", C.c_int32),
        ("quant_mode", C.c_int32),
        ("has_text_encoders", C.c_int32),
        ("num_layers", C.c_int32),
        ("num_single_layers", C.c_int32),
        ("num_heads", C.c_int32),
        ("head_dim", C.c_int32),
        ("hidden_dim", C.c_int32),
        ("in_channels", C.c_int32),
        ("out_channels", C.c_int32),
        ("patch_size", C.c_int32),
        ("sample_size", C.c_int32),
        ("joint_attn_dim", C.c_int32),
        ("pooled_dim", C.c_int32),
        ("axes_dims_rope", C.c_int32 * 3),
        ("guidance_embeds", C.c_int32),
        ("num_classes", C.c_int32),
        ("vae_latent_channels", C.c_int32),
        ("vae_block_out_channels", C.c_int32 * 4),
        ("vae_layers_per_block", C.c_int32),
        ("vae_norm_num_groups", C.c_int32),
        ("vae_use_post_quant_conv", C.c_int32),
        ("clip_vocab_size", C.c_int32),
        ("clip_hidden_dim", C.c_int32),
        ("clip_num_layers", C.c_int32),
        ("clip_num_heads", C.c_int32),
        ("clip_max_len", C.c_int32),
        ("clip_eos_token_id", C.c_int32),
        ("t5_vocab_size", C.c_int32),
        ("t5_hidden_dim", C.c_int32),
        ("t5_ff_dim", C.c_int32),
        ("t5_num_layers", C.c_int32),
        ("t5_num_heads", C.c_int32),
        ("t5_rel_bias_buckets", C.c_int32),
        ("use_dynamic_shifting", C.c_int32),
        ("base_image_seq_len", C.c_int32),
        ("max_image_seq_len", C.c_int32),
        ("num_train_timesteps", C.c_int32),
        ("norm_eps", C.c_float),
        ("vae_scaling_factor", C.c_float),
        ("vae_shift_factor", C.c_float),
        ("reserved0", C.c_int32),
        ("sched_shift", C.c_double),
        ("sched_base_shift", C.c_double),
        ("sched_max_shift", C.c_double),
        ("weight_bytes", C.c_int64),
    ]


class AdRunConfig(C.Structure):
    _fields_ = [
        ("abi_version", C.c_uint32),
        ("height", C.c_int32),
        ("width", C.c_int32),
        ("batch_size", C.c_int32),
        ("txt_len", C.c_int32),
        ("num_steps", C.c_int32),
        ("sched_kind", C.c_int32),
        ("state_dtype", C.c_int32),
        ("vae_fp32", C.c_int32),
        ("use_cuda_graph", C.c_int32),
        ("deterministic_plan", C.c_int32),
        ("cfg_scale", C.c_float),
        ("guidance_scale", C.c_float),
        ("reserved0", C.c_int32),
    ]


class AdScheduleTables(C.Structure):
    _fields_ = [
        ("abi_version", C.c_uint32),
        ("num_steps", C.c_int32),
        ("sched_kind", C.c_int32),
        ("reserved", C.c_int32),
        ("sigmas", C.c_float * (AD_MAX_STEPS + 1)),
        ("timesteps", C.c_float * AD_MAX_STEPS),
        ("step_order", C.c_int32 * AD_MAX_STEPS),
        ("alpha_t", C.c_float * AD_MAX_STEPS),
        ("sigma_t", C.c_float * AD_MAX_STEPS),
        ("inv_alpha", C.c_float * AD_MAX_STEPS),
        ("sigma_over_alpha", C.c_float * AD_MAX_STEPS),
        ("ddim_a_prev", C.c_float * AD_MAX_STEPS),
        ("ddim_b_prev", C.c_float * AD_MAX_STEPS),
        ("dpm_sigma_ratio", C.c_float * AD_MAX_STEPS),
        ("dpm_alpha_expm1", C.c_float * AD_MAX_STEPS),
        ("dpm_inv_r", C.c_float * AD_MAX_STEPS),
        ("dpm_c0", C.c_float * AD_MAX_STEPS),
        ("dpm_c1", C.c_float * AD_MAX_STEPS),
        ("dpm_c2", C.c_float * AD_MAX_STEPS),
        ("guidance_scalar", C.c_float),
    ]


class AdSlabRegion(C.Structure):
    _fields_ = [
        ("region_id", C.c_int32),
        ("phase_mask", C.c_uint32),
        ("offset", C.c_uint64),
        ("size", C.c_uint64),
    ]


class AdSlabPlan(C.Structure):
    _fields_ = [
        ("abi_version", C.c_uint32),
        ("num_regions", C.c_uint32),
        ("total_work_bytes", C.c_uint64),
        ("regions", AdSlabRegion * AD_MAX_SLAB_REGIONS),
    ]


assert C.sizeof(AdModelConfig) == 224
assert C.sizeof(AdRunConfig) == 56
assert C.sizeof(AdScheduleTables) == 15384
assert C.sizeof(AdSlabPlan) == 1168


def align256(x: int) -> int:
    return (x + 255) & ~255


def build_slab_plan(mc: AdModelConfig, rc: AdRunConfig) -> AdSlabPlan:
    """Matches DiffusionProofs.lean / diff_slab.aln bit-for-bit."""
    plan = AdSlabPlan()
    plan.abi_version = AD_ABI_VERSION
    B = rc.batch_size
    H, W = rc.height, rc.width
    H_lat, W_lat = H // 8, W // 8
    is_flux = (mc.arch == AD_ARCH_FLUX)
    S_txt = rc.txt_len if is_flux else 0
    S_img = (H_lat // 2) * (W_lat // 2) if is_flux else 256
    S_tot = S_txt + S_img
    D = mc.hidden_dim
    B_eff = B if is_flux else 2 * B
    lat_elems = B * mc.vae_latent_channels * H_lat * W_lat

    regions = []
    cursor = 0

    def add_reg(rid: int, phase: int, size: int, base: int = None) -> int:
        nonlocal cursor
        off = align256(cursor if base is None else base)
        sz = align256(max(size, 256)) if size > 0 else 0
        r = AdSlabRegion(rid, phase, off, sz)
        regions.append(r)
        return off + sz

    # Persistent regions (0..16), phase = 7
    persist_sizes = [
        (0, lat_elems * 4),                                          # Z0
        (1, lat_elems * 4),                                          # LAT_F32
        (2, lat_elems * 2),                                          # LAT_BF16
        (3, B * S_txt * 4096 * 2 if is_flux else 0),                 # PROMPT_EMBEDS
        (4, B * 768 * 2 if is_flux else 0),                          # POOLED_EMBEDS
        (5, 0 if is_flux else 2 * B * 4),                            # CLASS_IDS
        (6, S_tot * 64 * 4 if is_flux else 0),                       # ROPE_COS
        (7, S_tot * 64 * 4 if is_flux else 0),                       # ROPE_SIN
        (8, 0 if is_flux else 256 * 1152 * 2),                       # POS_EMB
        (9, C.sizeof(AdScheduleTables)),                             # SCHED_TABLES
        (10, 4),                                                     # STEP_IDX
        (11, 32 * 1024 * 1024),                                      # CUBLAS_WS
        (12, 16 * 1024 * 1024),                                      # GEMM_F32_STRIP
        (13, B * H * W * 3),                                         # RGB8_OUT
        (14, lat_elems * 4 if is_flux else 2 * B * 8 * 32 * 32 * 4), # RAW_MODEL_OUT
        (15, 0 if is_flux else lat_elems * 4),                       # CFG_EPS
        (16, 0 if is_flux else lat_elems * 4),                       # DPM_PREV_X0
    ]
    for rid, sz in persist_sizes:
        if sz > 0:
            cursor = add_reg(rid, 7, sz)
        else:
            regions.append(AdSlabRegion(rid, 7, 0, 0))
    phase_base = align256(cursor)

    # Phase 1: Text encoders (17..23)
    c_txt = phase_base
    if is_flux and mc.has_text_encoders:
        txt_sizes = [
            (17, B * (77 + S_txt) * 4),
            (18, B * S_txt * 4096 * 2),
            (19, B * S_txt * 3 * 4096 * 2),
            (20, B * S_txt * 4096 * 2),
            (21, B * S_txt * 10240 * 2),
            (22, B * S_txt * 10240 * 2),
            (23, (2 * S_txt - 1)),
        ]
        for rid, sz in txt_sizes:
            c_txt = add_reg(rid, 1, sz, c_txt)
    else:
        for rid in range(17, 24):
            regions.append(AdSlabRegion(rid, 1, 0, 0))

    # Phase 2: Transformer (24..35)
    c_xf = phase_base
    qkv_cols = 3 * D
    xf_sizes = [
        (24, B * S_txt * D * 2 if is_flux else 0),
        (25, B_eff * S_img * D * 2),
        (26, B_eff * S_tot * D * 2),
        (27, B_eff * S_tot * D * 2),
        (28, B_eff * (S_tot if is_flux else S_img) * qkv_cols * 2),
        (29, B_eff * S_tot * D * 2),
        (30, B_eff * S_tot * D * 2),
        (31, B_eff * S_tot * D * 2),
        (32, B * S_tot * 3 * D * 2 if is_flux else B_eff * S_img * D * 2),
        (33, B_eff * S_tot * 4 * D * 2),
        (34, B_eff * (12 if is_flux else 6) * D * 2),
        (35, B_eff * D * 2),
    ]
    for rid, sz in xf_sizes:
        if sz > 0:
            c_xf = add_reg(rid, 2, sz, c_xf)
        else:
            regions.append(AdSlabRegion(rid, 2, 0, 0))

    # Phase 4: VAE (36..42)
    c_vae = phase_base
    S_vae = H_lat * W_lat
    Br = min(256, S_vae)
    pong_sz = max(B * (H // 2) * (W // 2) * 512 * 2, B * H * W * 128 * 2)
    vae_sizes = [
        (36, B * H * W * 256 * 2),
        (37, pong_sz),
        (38, pong_sz),
        (39, max(48 * 1024 * 1024, S_vae * 1536 * 2)),
        (40, Br * S_vae * 6),
        (41, 4 * 1024 * 1024),
        (42, B * H * W * 3 * 2),
    ]
    for rid, sz in vae_sizes:
        c_vae = add_reg(rid, 4, sz, c_vae)

    plan.num_regions = len(regions)
    plan.total_work_bytes = max(phase_base, c_txt, c_xf, c_vae)
    for i, r in enumerate(regions):
        plan.regions[i] = r
    return plan


def build_dit_schedule(sched_kind: int, num_steps: int) -> AdScheduleTables:
    """Exact diffusers v0.43.0 DDIM / DPM-Solver++ 2M tables."""
    st = AdScheduleTables()
    st.abi_version = AD_ABI_VERSION
    st.num_steps = num_steps
    st.sched_kind = sched_kind

    betas = torch.linspace(0.0001, 0.02, 1000, dtype=torch.float32)
    alphas = 1.0 - betas
    abar = torch.cumprod(alphas.double(), dim=0).float()

    if sched_kind == AD_SCHED_DDIM:
        sch = DDIMScheduler(num_train_timesteps=1000, beta_start=0.0001, beta_end=0.02, beta_schedule="linear",
                            clip_sample=False, set_alpha_to_one=True, steps_offset=0, timestep_spacing="leading")
        sch.set_timesteps(num_steps)
        ts = sch.timesteps.tolist()
        step_ratio = 1000 // num_steps
        for i, t in enumerate(ts):
            prev_t = t - step_ratio
            at = float(abar[t])
            ap = float(abar[prev_t]) if prev_t >= 0 else 1.0
            st.timesteps[i] = float(t)
            st.step_order[i] = 1
            st.alpha_t[i] = math.sqrt(at)
            st.sigma_t[i] = math.sqrt(1.0 - at)
            st.inv_alpha[i] = 1.0 / math.sqrt(at)
            st.sigma_over_alpha[i] = math.sqrt(1.0 - at) / math.sqrt(at)
            st.ddim_a_prev[i] = math.sqrt(ap)
            st.ddim_b_prev[i] = math.sqrt(1.0 - ap)
    else:
        sch = DPMSolverMultistepScheduler(num_train_timesteps=1000, beta_start=0.0001, beta_end=0.02,
                                          beta_schedule="linear", solver_order=2, algorithm_type="dpmsolver++",
                                          lower_order_final=True)
        sch.set_timesteps(num_steps)
        ts = sch.timesteps.tolist()
        sigmas_raw = sch.sigmas.float().tolist()
        for i in range(num_steps + 1):
            st.sigmas[i] = sigmas_raw[i]
        lams = []
        al = []
        sg = []
        for s_raw in sigmas_raw:
            a = np.float32(1.0) / np.float32(math.sqrt(float(np.float32(s_raw) * np.float32(s_raw) + np.float32(1.0))))
            s = np.float32(s_raw) * a
            al.append(float(a))
            sg.append(float(s))
            lams.append(float(np.float32(math.log(float(a))) - np.float32(math.log(float(s)))) if s > 0 else float("inf"))
        for i in range(num_steps):
            st.timesteps[i] = float(ts[i])
            st.alpha_t[i] = al[i]
            st.sigma_t[i] = sg[i]
            st.inv_alpha[i] = float(np.float32(1.0) / np.float32(al[i]))
            st.sigma_over_alpha[i] = float(np.float32(sg[i]) / np.float32(al[i]))
            is_first = (i == 0)
            is_last = (i == num_steps - 1)
            ord_i = 1 if (is_first or is_last) else 2
            st.step_order[i] = ord_i
            if is_last:
                st.dpm_c0[i] = 0.0
                st.dpm_c1[i] = 1.0
                st.dpm_c2[i] = 0.0
            else:
                h = float(np.float32(lams[i + 1]) - np.float32(lams[i]))
                sr = float(np.float32(sg[i + 1]) / np.float32(sg[i]))
                aex = float(np.float32(al[i + 1]) * np.float32(math.expm1(-h)))
                st.dpm_sigma_ratio[i] = sr
                st.dpm_alpha_expm1[i] = aex
                if ord_i == 1:
                    st.dpm_c0[i] = sr
                    st.dpm_c1[i] = -aex
                    st.dpm_c2[i] = 0.0
                else:
                    h_prev = float(np.float32(lams[i]) - np.float32(lams[i - 1]))
                    r0 = float(np.float32(h_prev) / np.float32(h))
                    inv_r = float(np.float32(1.0) / np.float32(r0))
                    st.dpm_inv_r[i] = inv_r
                    st.dpm_c0[i] = sr
                    st.dpm_c1[i] = float(np.float32(-aex) * np.float32(1.0 + 0.5 * inv_r))
                    st.dpm_c2[i] = float(np.float32(aex) * np.float32(0.5 * inv_r))
    return st


def build_flux_schedule(mc: AdModelConfig, rc: AdRunConfig) -> AdScheduleTables:
    st = AdScheduleTables()
    st.abi_version = AD_ABI_VERSION
    st.num_steps = rc.num_steps
    st.sched_kind = AD_SCHED_FLOW_EULER
    N = rc.num_steps
    img_seq_len = (rc.height // 16) * (rc.width // 16)
    m = (mc.sched_max_shift - mc.sched_base_shift) / float(mc.max_image_seq_len - mc.base_image_seq_len)
    b = mc.sched_base_shift - m * float(mc.base_image_seq_len)
    mu = float(img_seq_len) * m + b
    emu = np.float32(math.exp(mu))
    ts = np.linspace(1.0, 1.0 / N, N, dtype=np.float32)
    for i in range(N):
        t = np.float32(ts[i])
        s = emu / np.float32(emu + np.float32(1.0 / float(t) - 1.0)) if float(t) < 1.0 else np.float32(1.0)
        st.sigmas[i] = float(s)
        st.timesteps[i] = float(np.float32(s * np.float32(1000.0)))
        st.step_order[i] = 1
        st.alpha_t[i] = 1.0
    st.sigmas[N] = 0.0
    # Final BF16 cast after * 1000.0f
    st.guidance_scalar = float(torch.tensor(rc.guidance_scale * 1000.0, dtype=torch.bfloat16).float().item())
    return st


def metrics(a: np.ndarray, b: np.ndarray):
    a64 = a.astype(np.float64).ravel()
    b64 = b.astype(np.float64).ravel()
    diff = np.abs(a64 - b64)
    max_abs = float(diff.max())
    rmse = float(np.sqrt(np.mean(diff ** 2)))
    cos = float(np.dot(a64, b64) / (np.linalg.norm(a64) * np.linalg.norm(b64) + 1e-12))
    return cos, max_abs, rmse


def psnr_u8(a: np.ndarray, b: np.ndarray) -> float:
    mse = float(np.mean((a.astype(np.float64) - b.astype(np.float64)) ** 2))
    if mse == 0.0:
        return 99.99
    return 10.0 * math.log10((255.0 ** 2) / mse)


def check(cond: bool, msg: str) -> None:
    """Fail-closed check that NEVER disappears under `python -O`."""
    if not cond:
        raise RuntimeError(msg)


def check_rc(rc: int, label: str) -> None:
    if rc != 0:
        raise RuntimeError(f"{label} failed with rc={rc}")


def run_stage1_tokenizer_parity(cli: str, flux_dir: str) -> None:
    """Stage 1: Exact token-ID parity of Pure-Alien CLIP BPE & T5 Unigram vs HuggingFace checkpoints."""
    import subprocess
    from transformers import CLIPTokenizer, T5TokenizerFast
    print("\n================ STAGE 1 NATIVE TOKENIZER PARITY ================")
    c_tok = CLIPTokenizer.from_pretrained(flux_dir, subfolder="tokenizer")
    t_tok = T5TokenizerFast.from_pretrained(flux_dir, subfolder="tokenizer_2")
    prompts = [
        "a red apple on a wooden table in warm sunlight",
        "  CAT's   42!  don't they're we've you'll  ",
        "cat <|endoftext|> cat",
        "hello</s>world",
        "cafe\u0301 au lait",
        " ".join(["photorealistic futuristic skyline at dusk"] * 25),
        "\u732b\u3002\u72ac",                         # CJK letters split by CJK punctuation U+3002
        "Hello\u2014world! \U0001f680",               # Em dash + emoji (non-letter symbols)
        "\uff21\uff22\uff23 123",                     # Fullwidth ASCII (CLIP NFC+lower vs T5 NFKC)
        "na\u00efve fa\u00e7ade",                     # Precomposed Latin-1 accents
        "caf\u00e9 vs cafe\u0301",                    # NFC vs NFD equivalence
        "100% \u2014 3.14",                           # Digits + Unicode punctuation
        "a\u0661b",                                   # Arabic-Indic digit (Nd) splitting Latin letters
        "\u0928\u092e\u0938\u094d\u0924\u0947\u0964\u0926\u0941\u0928\u093f\u092f\u093e",  # Devanagari + danda (Po)
        "\u10d2\u10d0\u10db\u10d0\u10e0\u10ef\u10dd\u10d1\u10d0",                          # Georgian Ll letters
        "\u2163 \u2460 \ufb01",                       # Roman Nl + circled No + fi ligature (NFKC -> fi)
        "\U00010400",                                 # SMP Deseret uppercase Lu -> lowercase U+10428
        "hello\u202fworld",                           # Narrow NBSP U+202F (Zs whitespace)
        "a\u0315\u0300",                              # UAX #15 canonical combining mark reordering (ccc 232 > 230)
        "\u1100\u1161\u11a8",                         # Hangul Jamo L+V+T vs SentencePiece Precompiled
        "\u212b",                                     # Angstrom U+212B -> U+00C5
        "\u0344",                                     # Combining Greek Dialytika Tonos U+0344 -> U+0308 + U+0301
        "a\x07b",                                     # ASCII BEL control char (deleted by SentencePiece Precompiled)
        "hello\u200bworld",                           # Zero-width space U+200B (mapped to space by Precompiled)
        "a\u001cb",                                   # U+001C File Separator (excluded from Unicode White_Space)
        "\uFF21\u030A",                               # Fullwidth A + combining ring (< 6B grapheme -> first-prefix "A")
        "\uFF21\u030A\u0301",                         # >= 6B grapheme -> per-codepoint transform in Precompiled
        "a\ufe0f",                                    # Base + variation selector U+FE0F
        "\U0001f468\u200d\U0001f469\u200d\U0001f467", # Multi-codepoint ZWJ emoji family sequence
        "a\u200cb",                                   # Short grapheme miss -> per-cp fallback converts ZWNJ to space
        "\u0600A\u030A",                              # UAX #29 Prepend + base + mark -> single grapheme
        "\u00b2\u200d\u4e2d",                         # Non-pictographic ZWJ splits before CJK (GB11)
        "\u00a9\u200d\u200d\u2122\u0301",             # Double-ZWJ resets GB11 before TM + acute
    ]
    for p in prompts:
        proc = subprocess.run(
            [cli, "--model", flux_dir, "--tokenize-only", "--prompt", p, "--txt-len", "512"],
            capture_output=True, text=True, check=False,
        )
        check(proc.returncode == 0, f"--tokenize-only failed ({proc.returncode}): {proc.stderr or proc.stdout}")
        got_c = got_t = None
        for ln in proc.stdout.splitlines():
            if ln.startswith("CLIP_IDS="):
                got_c = [int(x) for x in ln.split("=", 1)[1].split(",") if x]
            elif ln.startswith("T5_IDS="):
                got_t = [int(x) for x in ln.split("=", 1)[1].split(",") if x]
        ref_c = c_tok(p, padding="max_length", max_length=77, truncation=True).input_ids
        ref_t = t_tok(p, padding="max_length", max_length=512, truncation=True).input_ids
        check(got_c == ref_c, f"Stage 1 CLIP mismatch on {p!r}: got[:12]={got_c[:12] if got_c else None} ref[:12]={ref_c[:12]}")
        check(got_t == ref_t, f"Stage 1 T5 mismatch on {p!r}: got[:12]={got_t[:12] if got_t else None} ref[:12]={ref_t[:12]}")
    print(f"[Stage 1 Tokenizers] PASS 100% exact CLIP-L (77) & T5-XXL (512) token-ID match across {len(prompts)} prompts!")


def run_stage1b_dpm2m_schedule_parity(wave1_bin: str):
    check(bool(wave1_bin) and os.path.isfile(wave1_bin),
          f"Stage 1b requires built test_aln_wave1 binary (got {wave1_bin!r})")
    import subprocess
    from diffusers import DPMSolverMultistepScheduler
    print("\n================ STAGE 1b NATIVE DPM2M SCHEDULE PARITY (N=1..256) ================")
    proc = subprocess.run([wave1_bin, "dump-dpm"], capture_output=True, text=True, check=False)
    check(proc.returncode == 0, f"test_aln_wave1 dump-dpm failed ({proc.returncode}): {proc.stderr or proc.stdout}")
    sched = DPMSolverMultistepScheduler(
        num_train_timesteps=1000, beta_start=0.0001, beta_end=0.02,
        beta_schedule="linear", algorithm_type="dpmsolver++", solver_order=2,
        final_sigmas_type="zero", timestep_spacing="linspace",
    )
    seen_ns = set()
    for ln in proc.stdout.splitlines():
        if ":" not in ln:
            continue
        ns, vs = ln.split(":", 1)
        n = int(ns)
        check(n not in seen_ns, f"Stage 1b DPM2M duplicate row for N={n}")
        seen_ns.add(n)
        got = [int(x) for x in vs.split(",") if x]
        sched.set_timesteps(n)
        ref = [int(t) for t in sched.timesteps.tolist()]
        check(got == ref, f"Stage 1b DPM2M timestep mismatch at N={n}: got={got[:16]} ref={ref[:16]}")
    check(seen_ns == set(range(1, 257)),
          f"Stage 1b DPM2M incomplete step coverage: got {len(seen_ns)} unique N values")
    print("[Stage 1b DPM2M Schedule] PASS 100% exact Alien vs diffusers timestep parity across all N=1..256 (incl. N=26)!")


def run_dit_parity(lib, model_dir: str):
    print("\n================ DiT-XL-2-256 GATE A PARITY (AD_STATE_BF16 + B=4 + 16-SEED) ================")
    handle = C.c_int64(0)
    check_rc(lib.ad_ffi_create(model_dir.encode(), AD_ARCH_DIT, AD_QUANT_BF16, 0, 70 * 1024**3, C.byref(handle)), "ad_ffi_create DiT")
    mc = AdModelConfig()
    check_rc(lib.ad_ffi_get_model_config(handle, C.byref(mc)), "get_model_config DiT")
    print(f"Loaded DiT-XL-2-256: weights={mc.weight_bytes/1e9:.3f} GB, layers={mc.num_layers}, D={mc.hidden_dim}")

    # Production default AD_STATE_BF16
    run_cfg = AdRunConfig(
        abi_version=AD_ABI_VERSION, height=256, width=256, batch_size=1, txt_len=0,
        num_steps=25, sched_kind=AD_SCHED_DPM2M, state_dtype=AD_STATE_BF16,
        vae_fp32=0, use_cuda_graph=1, deterministic_plan=1, cfg_scale=4.0, guidance_scale=0.0, reserved0=0)
    sched = build_dit_schedule(AD_SCHED_DPM2M, 25)
    plan = build_slab_plan(mc, run_cfg)
    rc = lib.ad_ffi_prepare_run(handle, C.byref(run_cfg), C.byref(sched), C.byref(plan))
    if rc != 0:
        buf = C.create_string_buffer(512)
        lib.ad_ffi_last_error(handle, buf, 512)
        raise RuntimeError(f"prepare_run failed ({rc}): {buf.value.decode()}")
    gnodes = C.c_int64(0)
    lib.ad_ffi_get_stat_i64(handle, AD_STAT_GRAPH_NODES, C.byref(gnodes))
    print(f"Prepared DiT BF16 (work_slab={plan.total_work_bytes/1e6:.1f} MB, graph_e2e_nodes={gnodes.value})")

    pipe = DiTPipeline.from_pretrained(model_dir, torch_dtype=torch.bfloat16).to("cuda")
    pipe.scheduler = DPMSolverMultistepScheduler.from_config(pipe.scheduler.config)
    pipe.scheduler.set_timesteps(25)

    g = torch.Generator(device="cuda").manual_seed(42)
    z0_t = torch.randn((1, 4, 32, 32), generator=g, device="cuda", dtype=torch.float32)
    z0_np = np.ascontiguousarray(z0_t.cpu().numpy())
    cls = (C.c_int32 * 1)(207)
    check_rc(lib.ad_ffi_set_class_ids(handle, cls, 1), "set_class_ids")
    check_rc(lib.ad_ffi_set_latents_host(handle, z0_np.ctypes.data_as(C.POINTER(C.c_float)), z0_np.size), "set_latents_host")

    # Stage 2: Single-step raw model output parity (step 0, apply_sched=0)
    check_rc(lib.ad_ffi_set_step_state(handle, 0, z0_np.ctypes.data_as(C.POINTER(C.c_float)), z0_np.size, None, 0), "set_step_state")
    check_rc(lib.ad_ffi_run_step(handle, 0, 0), "run_step(0, 0)")
    ad_raw = np.empty((2, 8, 32, 32), dtype=np.float32)
    check_rc(lib.ad_ffi_copy_tensor_out(handle, AD_SLOT_RAW_MODEL_OUT, ad_raw.ctypes.data_as(C.c_void_p), ad_raw.nbytes), "copy raw_out")

    with torch.no_grad():
        lat_in = torch.cat([z0_t.to(torch.bfloat16), z0_t.to(torch.bfloat16)], dim=0)
        t0 = pipe.scheduler.timesteps[0].expand(2).to("cuda")
        cls_t = torch.tensor([207, 1000], device="cuda", dtype=torch.long)
        pt_raw = pipe.transformer(lat_in, timestep=t0, class_labels=cls_t).sample.float().cpu().numpy()
    cos, max_e, rmse = metrics(ad_raw, pt_raw)
    print(f"[Stage 2 DiT step-0 raw_out] cos={cos:.6f}, max_abs={max_e:.5f}, rmse={rmse:.5f}")
    check(np.isfinite(ad_raw).all() and cos >= 0.9998, f"Stage 2 DiT raw_out FAILED: cos={cos:.6f}")

    # Stage 2b: Step-0 with scheduler update applied (BF16 state)
    check_rc(lib.ad_ffi_set_step_state(handle, 0, z0_np.ctypes.data_as(C.POINTER(C.c_float)), z0_np.size, None, 0), "set_step_state 2b")
    check_rc(lib.ad_ffi_run_step(handle, 0, 1), "run_step(0, 1)")
    ad_lat1 = np.empty((1, 4, 32, 32), dtype=np.float32)
    check_rc(lib.ad_ffi_copy_tensor_out(handle, AD_SLOT_LAT_F32, ad_lat1.ctypes.data_as(C.c_void_p), ad_lat1.nbytes), "copy lat1")
    with torch.no_grad():
        pipe.scheduler.set_timesteps(25)
        t0 = pipe.scheduler.timesteps[0]
        eps_c, eps_u = torch.from_numpy(pt_raw)[:, :4].chunk(2, dim=0)
        eps_cfg = eps_u + 4.0 * (eps_c - eps_u)
        pt_lat1 = pipe.scheduler.step(eps_cfg.to("cuda"), t0, z0_t.to(torch.bfloat16).float()).prev_sample.to(torch.bfloat16).float().cpu().numpy()
    lcos, lmax, lrmse = metrics(ad_lat1, pt_lat1)
    print(f"[Stage 2b DiT B=1 BF16 step-0 post-sched] cos={lcos:.6f}, max_abs={lmax:.5f}, rmse={lrmse:.5f}")
    check(np.isfinite(ad_lat1).all() and lcos >= 0.9998, f"Stage 2b DiT post-sched FAILED: cos={lcos:.6f}")

    # Stage 3: Standalone VAE parity
    check_rc(lib.ad_ffi_set_step_state(handle, 0, z0_np.ctypes.data_as(C.POINTER(C.c_float)), z0_np.size, None, 0), "set_step_state vae")
    check_rc(lib.ad_ffi_run_vae(handle), "run_vae")
    ad_vae = np.empty((1, 256, 256, 3), dtype=np.float32)
    check_rc(lib.ad_ffi_copy_tensor_out(handle, AD_SLOT_VAE_F32, ad_vae.ctypes.data_as(C.c_void_p), ad_vae.nbytes), "copy vae")
    check(np.isfinite(ad_vae).all(), "NaN/Inf in DiT VAE_F32!")
    with torch.no_grad():
        pt_vae = pipe.vae.decode((z0_t / pipe.vae.config.scaling_factor).to(torch.bfloat16)).sample.float().permute(0, 2, 3, 1).cpu().numpy()
    vcos, vmax, vrmse = metrics(ad_vae, pt_vae)
    print(f"[Stage 3 DiT standalone VAE] finite=100%, cos={vcos:.6f}, max_abs={vmax:.5f}, rmse={vrmse:.5f}")
    check(vcos >= 0.9998, f"Stage 3 DiT VAE FAILED: cos={vcos:.6f}")

    # Stage 5: 16-seed calibrated E2E PSNR (production AD_STATE_BF16 vs PyTorch BF16, calibrated against PyTorch BF16 vs FP32)
    pipe_f32 = DiTPipeline.from_pretrained(model_dir, torch_dtype=torch.float32).to("cuda")
    pipe_f32.scheduler = DPMSolverMultistepScheduler.from_config(pipe_f32.scheduler.config)
    psnr_ad_vs_bf, psnr_bf_vs_f32 = [], []
    for seed in range(16):
        gs = torch.Generator(device="cuda").manual_seed(1000 + seed)
        zs = torch.randn((1, 4, 32, 32), generator=gs, device="cuda", dtype=torch.float32)
        zs_np = np.ascontiguousarray(zs.cpu().numpy())
        check_rc(lib.ad_ffi_set_latents_host(handle, zs_np.ctypes.data_as(C.POINTER(C.c_float)), zs_np.size), "set_latents 16-seed")
        check_rc(lib.ad_ffi_run_e2e(handle), "run_e2e 16-seed")
        ad_rgb = np.empty((1, 256, 256, 3), dtype=np.uint8)
        check_rc(lib.ad_ffi_copy_tensor_out(handle, AD_SLOT_RGB8, ad_rgb.ctypes.data_as(C.c_void_p), ad_rgb.nbytes), "copy rgb8")
        ad_vae_e2e = np.empty((1, 256, 256, 3), dtype=np.float32)
        check_rc(lib.ad_ffi_copy_tensor_out(handle, AD_SLOT_VAE_F32, ad_vae_e2e.ctypes.data_as(C.c_void_p), ad_vae_e2e.nbytes), "copy vae_e2e")
        check(np.isfinite(ad_vae_e2e).all(), f"NaN/Inf in DiT E2E VAE_F32 on seed {seed}!")
        with torch.no_grad():
            cls_t = torch.tensor([207, 1000], device="cuda", dtype=torch.long)
            # PyTorch BF16 trajectory
            lat = zs.to(torch.bfloat16)
            pipe.scheduler.set_timesteps(25)
            for t in pipe.scheduler.timesteps:
                lat_in = torch.cat([lat, lat], dim=0)
                out = pipe.transformer(lat_in, timestep=t.expand(2).to("cuda"), class_labels=cls_t).sample.float()
                eps_c, eps_u = out[:, :4].chunk(2, dim=0)
                lat = pipe.scheduler.step(eps_u + 4.0 * (eps_c - eps_u), t, lat.float()).prev_sample.to(torch.bfloat16)
            dec = pipe.vae.decode((lat.float() / pipe.vae.config.scaling_factor).to(torch.bfloat16)).sample
            pt_bf_rgb = ((dec * 0.5 + 0.5).clamp(0, 1).float() * 255.0).round().to(torch.uint8).permute(0, 2, 3, 1).cpu().numpy()
            # PyTorch FP32 reference trajectory
            lat32 = zs.clone()
            pipe_f32.scheduler.set_timesteps(25)
            for t in pipe_f32.scheduler.timesteps:
                lat_in = torch.cat([lat32, lat32], dim=0)
                out = pipe_f32.transformer(lat_in, timestep=t.expand(2).to("cuda"), class_labels=cls_t).sample
                eps_c, eps_u = out[:, :4].chunk(2, dim=0)
                lat32 = pipe_f32.scheduler.step(eps_u + 4.0 * (eps_c - eps_u), t, lat32).prev_sample
            dec32 = pipe_f32.vae.decode(lat32 / pipe_f32.vae.config.scaling_factor).sample
            pt_f32_rgb = ((dec32 * 0.5 + 0.5).clamp(0, 1) * 255.0).round().to(torch.uint8).permute(0, 2, 3, 1).cpu().numpy()
        psnr_ad_vs_bf.append(psnr_u8(ad_rgb, pt_bf_rgb))
        psnr_bf_vs_f32.append(psnr_u8(pt_bf_rgb, pt_f32_rgb))
    del pipe_f32
    torch.cuda.empty_cache()
    med_ad, min_ad = float(np.median(psnr_ad_vs_bf)), float(np.min(psnr_ad_vs_bf))
    med_ref, min_ref = float(np.median(psnr_bf_vs_f32)), float(np.min(psnr_bf_vs_f32))
    print(f"[Stage 5 DiT 16-seed BF16 E2E] Alien vs PT-BF16: median={med_ad:.2f} dB, min={min_ad:.2f} dB | Calib PT-BF16 vs FP32: median={med_ref:.2f} dB, min={min_ref:.2f} dB")
    check(med_ad >= med_ref - 1.0 and min_ad >= min_ref - 2.0,
          f"Stage 5 DiT 16-seed calibrated PSNR FAILED: ad=({med_ad:.2f},{min_ad:.2f}) ref=({med_ref:.2f},{min_ref:.2f})")

    # Stage 2c: B=4 DPM-Solver++ 2M interior (step 1, order=2) & terminal (step 24, order=1) step parity!
    rc_b4 = AdRunConfig(
        abi_version=AD_ABI_VERSION, height=256, width=256, batch_size=4, txt_len=0,
        num_steps=25, sched_kind=AD_SCHED_DPM2M, state_dtype=AD_STATE_BF16,
        vae_fp32=0, use_cuda_graph=0, deterministic_plan=1, cfg_scale=4.0, guidance_scale=0.0, reserved0=0)
    plan_b4 = build_slab_plan(mc, rc_b4)
    check_rc(lib.ad_ffi_prepare_run(handle, C.byref(rc_b4), C.byref(sched), C.byref(plan_b4)), "prepare_run DiT B=4")
    cls4 = (C.c_int32 * 4)(207, 360, 387, 974)
    check_rc(lib.ad_ffi_set_class_ids(handle, cls4, 4), "set_class_ids B=4")
    g4 = torch.Generator(device="cuda").manual_seed(77)
    z4 = torch.randn((4, 4, 32, 32), generator=g4, device="cuda", dtype=torch.float32)
    z4_np = np.ascontiguousarray(z4.cpu().numpy())
    check_rc(lib.ad_ffi_set_step_state(handle, 0, z4_np.ctypes.data_as(C.POINTER(C.c_float)), z4_np.size, None, 0), "set_step_state B=4 s0")
    check_rc(lib.ad_ffi_run_step(handle, 0, 1), "run_step B=4 s0")
    check_rc(lib.ad_ffi_run_step(handle, 1, 1), "run_step B=4 s1 (interior order-2)")
    ad_b4_s2 = np.empty((4, 4, 32, 32), dtype=np.float32)
    check_rc(lib.ad_ffi_copy_tensor_out(handle, AD_SLOT_LAT_F32, ad_b4_s2.ctypes.data_as(C.c_void_p), ad_b4_s2.nbytes), "copy B=4 s2")
    with torch.no_grad():
        pipe.scheduler.set_timesteps(25)
        lat4 = z4.to(torch.bfloat16)
        cls4_t = torch.tensor([207, 360, 387, 974, 1000, 1000, 1000, 1000], device="cuda", dtype=torch.long)
        for si in (0, 1):
            t = pipe.scheduler.timesteps[si]
            out = pipe.transformer(torch.cat([lat4, lat4], dim=0), timestep=t.expand(8).to("cuda"), class_labels=cls4_t).sample.float()
            ec, eu = out[:, :4].chunk(2, dim=0)
            lat4 = pipe.scheduler.step(eu + 4.0 * (ec - eu), t, lat4.float()).prev_sample.to(torch.bfloat16)
        pt_b4_s2 = lat4.float().cpu().numpy()
    b4_int_cos, b4_int_max, _ = metrics(ad_b4_s2, pt_b4_s2)
    # Terminal step 24 (order-1, prev_x0 == nullptr)
    check_rc(lib.ad_ffi_set_step_state(handle, 24, z4_np.ctypes.data_as(C.POINTER(C.c_float)), z4_np.size, None, 0), "set_step_state B=4 s24")
    check_rc(lib.ad_ffi_run_step(handle, 24, 1), "run_step B=4 s24 (terminal order-1)")
    ad_b4_term = np.empty((4, 4, 32, 32), dtype=np.float32)
    check_rc(lib.ad_ffi_copy_tensor_out(handle, AD_SLOT_LAT_F32, ad_b4_term.ctypes.data_as(C.c_void_p), ad_b4_term.nbytes), "copy B=4 s24")
    with torch.no_grad():
        pipe.scheduler.set_timesteps(25)
        pipe.scheduler.model_outputs = [None] * pipe.scheduler.config.solver_order
        pipe.scheduler.lower_order_nums = 0
        pipe.scheduler._step_index = 24
        t24 = pipe.scheduler.timesteps[24]
        out = pipe.transformer(torch.cat([z4.to(torch.bfloat16)] * 2, dim=0), timestep=t24.expand(8).to("cuda"), class_labels=cls4_t).sample.float()
        ec, eu = out[:, :4].chunk(2, dim=0)
        pt_b4_term = pipe.scheduler.step(eu + 4.0 * (ec - eu), t24, z4.to(torch.bfloat16).float()).prev_sample.to(torch.bfloat16).float().cpu().numpy()
    b4_term_cos, b4_term_max, _ = metrics(ad_b4_term, pt_b4_term)
    print(f"[Stage 2c DiT B=4 DPM2M] interior(s1,ord2) cos={b4_int_cos:.6f} max={b4_int_max:.5f} | terminal(s24,ord1) cos={b4_term_cos:.6f} max={b4_term_max:.5f}")
    check(b4_int_cos >= 0.9995 and b4_term_cos >= 0.9998, f"Stage 2c DiT B=4 DPM2M FAILED: int={b4_int_cos:.6f}, term={b4_term_cos:.6f}")
    lib.ad_ffi_destroy(handle)


def run_flux_text_parity(lib, model_dir: str):
    print("\n================ FLUX STAGE 4 TEXT ENCODERS PARITY ================")
    from transformers import CLIPTokenizer, CLIPTextModel, T5TokenizerFast, T5EncoderModel
    prompt = "a red apple on a wooden table in warm sunlight"
    c_tok = CLIPTokenizer.from_pretrained(model_dir, subfolder="tokenizer")
    t_tok = T5TokenizerFast.from_pretrained(model_dir, subfolder="tokenizer_2")
    c_ids = c_tok(prompt, padding="max_length", max_length=77, truncation=True, return_tensors="pt").input_ids.to(torch.int32)
    t_ids = t_tok(prompt, padding="max_length", max_length=512, truncation=True, return_tensors="pt").input_ids.to(torch.int32)

    c_enc = CLIPTextModel.from_pretrained(model_dir, subfolder="text_encoder", dtype=torch.bfloat16).to("cuda")
    t_enc = T5EncoderModel.from_pretrained(model_dir, subfolder="text_encoder_2", dtype=torch.bfloat16).to("cuda")
    with torch.no_grad():
        ref_clip = c_enc(c_ids.to("cuda")).pooler_output.float().cpu()
        ref_t5   = t_enc(t_ids.to("cuda")).last_hidden_state.float().cpu()
        ref_t5_f32 = t_enc.float()(t_ids.to("cuda")).last_hidden_state.float().cpu()
    del c_enc, t_enc
    torch.cuda.empty_cache()
    pt_t5_err = 1.0 - torch.nn.functional.cosine_similarity(ref_t5.flatten(), ref_t5_f32.flatten(), dim=0).item()
    pt_t5_rel_l2 = float(torch.linalg.norm(ref_t5 - ref_t5_f32) / (torch.linalg.norm(ref_t5_f32) + 1e-12))
    pt_per_tok = torch.nn.functional.cosine_similarity(ref_t5[0], ref_t5_f32[0], dim=-1)
    pt_min_tok_err = 1.0 - float(pt_per_tok.min().item())

    for det_plan, tag in [(1, "deterministic"), (0, "autotune")]:
        h = C.c_int64(0)
        check_rc(lib.ad_ffi_create(model_dir.encode(), AD_ARCH_FLUX, AD_QUANT_BF16, 1, 70 * 1024**3, C.byref(h)), "ad_ffi_create FLUX text")
        mc = AdModelConfig()
        check_rc(lib.ad_ffi_get_model_config(h, C.byref(mc)), "get_model_config FLUX text")
        rc = AdRunConfig(
            abi_version=AD_ABI_VERSION, height=512, width=512, batch_size=1, txt_len=512,
            num_steps=4, sched_kind=AD_SCHED_FLOW_EULER, state_dtype=AD_STATE_BF16,
            vae_fp32=0, use_cuda_graph=1, deterministic_plan=det_plan, cfg_scale=1.0, guidance_scale=3.5, reserved0=0)
        sc = build_flux_schedule(mc, rc)
        pl = build_slab_plan(mc, rc)
        check_rc(lib.ad_ffi_prepare_run(h, C.byref(rc), C.byref(sc), C.byref(pl)), "prepare_run FLUX text")
        c_np = np.ascontiguousarray(c_ids.numpy())
        t_np = np.ascontiguousarray(t_ids.numpy())
        z0 = np.full((1, 16, 64, 64), 0.1, dtype=np.float32)
        check_rc(lib.ad_ffi_set_latents_host(h, z0.ctypes.data_as(C.POINTER(C.c_float)), z0.size), "set_latents FLUX text")

        # Sequence: encode_text -> run_e2e (overwrites PHASE_TEXT overlay!) -> encode_text again!
        check_rc(lib.ad_ffi_encode_text(h, 1, c_np.ctypes.data_as(C.POINTER(C.c_int32)), 77,
                                        t_np.ctypes.data_as(C.POINTER(C.c_int32)), 512), "encode_text 1")
        check_rc(lib.ad_ffi_run_e2e(h), "run_e2e overlay clobber test")
        check_rc(lib.ad_ffi_encode_text(h, 1, c_np.ctypes.data_as(C.POINTER(C.c_int32)), 77,
                                        t_np.ctypes.data_as(C.POINTER(C.c_int32)), 512), "encode_text 2")

        # Verify VAE_F32 was invalidated by encode_text (AD_ERR_STATE == -8)
        vae_chk = np.empty((1, 512, 512, 3), dtype=np.float32)
        check(lib.ad_ffi_copy_tensor_out(h, AD_SLOT_VAE_F32, vae_chk.ctypes.data_as(C.c_void_p), vae_chk.nbytes) == -8,
              "Expected AD_ERR_STATE (-8) on VAE_F32 after encode_text")

        got_t5 = np.empty((1, 512, 4096), dtype=np.float32)
        got_cl = np.empty((1, 768), dtype=np.float32)
        check_rc(lib.ad_ffi_copy_tensor_out(h, AD_SLOT_PROMPT_EMBEDS, got_t5.ctypes.data_as(C.c_void_p), got_t5.nbytes), "copy T5")
        check_rc(lib.ad_ffi_copy_tensor_out(h, AD_SLOT_POOLED_EMBEDS, got_cl.ctypes.data_as(C.c_void_p), got_cl.nbytes), "copy CLIP")

        got_t5_t = torch.from_numpy(got_t5)
        cos_c = torch.nn.functional.cosine_similarity(torch.from_numpy(got_cl).flatten(), ref_clip.flatten(), dim=0).item()
        cos_t_bf = torch.nn.functional.cosine_similarity(got_t5_t.flatten(), ref_t5.flatten(), dim=0).item()
        cos_t_f32 = torch.nn.functional.cosine_similarity(got_t5_t.flatten(), ref_t5_f32.flatten(), dim=0).item()
        per_tok_cos = torch.nn.functional.cosine_similarity(got_t5_t[0], ref_t5_f32[0], dim=-1)
        min_tok_cos = float(per_tok_cos.min().item())
        med_tok_cos = float(per_tok_cos.median().item())
        ad_min_tok_err = 1.0 - min_tok_cos
        tok_min_ratio = ad_min_tok_err / max(pt_min_tok_err, 1e-9)
        ad_t5_rel_l2 = float(torch.linalg.norm(got_t5_t - ref_t5_f32) / (torch.linalg.norm(ref_t5_f32) + 1e-12))
        ad_t5_err = 1.0 - cos_t_f32
        ratio = ad_t5_err / max(pt_t5_err, 1e-9)
        l2_ratio = ad_t5_rel_l2 / max(pt_t5_rel_l2, 1e-9)
        print(f"[Stage 4 {tag}] CLIP cos={cos_c:.6f} | T5 vs FP32 cos={cos_t_f32:.6f} (per-tok med={med_tok_cos:.6f}, min={min_tok_cos:.6f} vs PT-BF16 min={1.0-pt_min_tok_err:.6f} [{tok_min_ratio:.2f}x], err_ratio={ratio:.2f}x, rel_L2_ratio={l2_ratio:.2f}x) | vs PT-BF16={cos_t_bf:.6f}")
        check(cos_c >= 0.9998, f"Stage 4 CLIP ({tag}) FAILED: cos={cos_c:.6f}")
        check(ratio <= 1.25 and l2_ratio <= 1.25 and med_tok_cos >= 0.999 and tok_min_ratio <= 1.25,
              f"Stage 4 T5 ({tag}) FAILED: ratio={ratio:.2f}x, l2_ratio={l2_ratio:.2f}x, med_tok={med_tok_cos:.6f}, tok_min_ratio={tok_min_ratio:.2f}x")
        lib.ad_ffi_destroy(h)


def load_native_flux_schedules(wave1_bin: str, model_dir: str) -> dict:
    """Exercise native Pure-Alien diff_scheduler.aln via test_aln_wave1 dump-flux and verify 0 bit diffs vs diffusers."""
    check(bool(wave1_bin) and os.path.isfile(wave1_bin),
          f"FLUX Gate A requires built test_aln_wave1 binary for native schedule verification (got {wave1_bin!r})")
    import struct, subprocess, torch
    from diffusers import FlowMatchEulerDiscreteScheduler

    proc = subprocess.run([wave1_bin, "dump-flux"], capture_output=True, text=True, check=False)
    check(proc.returncode == 0, f"test_aln_wave1 dump-flux failed ({proc.returncode}): {proc.stderr or proc.stdout}")
    pt_sched = FlowMatchEulerDiscreteScheduler.from_pretrained(model_dir, subfolder="scheduler")
    m_sh = (float(pt_sched.config.max_shift) - float(pt_sched.config.base_shift)) / float(
        pt_sched.config.max_image_seq_len - pt_sched.config.base_image_seq_len
    )

    def u32_to_f32(u: int) -> float:
        return struct.unpack("f", struct.pack("I", u))[0]

    def f32_to_u32(x: float) -> int:
        return struct.unpack("I", struct.pack("f", float(x)))[0]

    parsed = {}
    for ln in proc.stdout.splitlines():
        if ":SIGMAS=" not in ln:
            continue
        label, rest = ln.split(":SIGMAS=", 1)
        sig_s, rest2 = rest.split(":TS=", 1)
        ts_s, guid_s = rest2.split(":GUID=", 1)
        sigs_u = [int(x) for x in sig_s.split(",") if x]
        ts_u = [int(x) for x in ts_s.split(",") if x]
        guid_u = int(guid_s)
        hw_s, steps_s = label.split("_")
        h_val, w_val = [int(x) for x in hw_s.split("x")]
        n_steps = int(steps_s)
        check(len(sigs_u) == n_steps + 1 and len(ts_u) == n_steps, f"Malformed dump-flux row {label}")

        seq = (h_val // 16) * (w_val // 16)
        mu = seq * m_sh + (float(pt_sched.config.base_shift) - m_sh * float(pt_sched.config.base_image_seq_len))
        pt_sched.set_timesteps(n_steps, sigmas=np.linspace(1.0, 1.0 / n_steps, n_steps).tolist(), mu=mu)
        for i in range(n_steps + 1):
            ref_u = f32_to_u32(pt_sched.sigmas[i].item())
            check(sigs_u[i] == ref_u,
                  f"Native FLUX sigma bit mismatch ({label} idx={i}): alien=0x{sigs_u[i]:08x} ref=0x{ref_u:08x}")
        for i in range(n_steps):
            t_pipe = pt_sched.timesteps[i].to(torch.bfloat16) / 1000.0
            ts_ref_u = f32_to_u32((t_pipe.to(torch.bfloat16) * 1000.0).item())
            check(ts_u[i] == ts_ref_u,
                  f"Native FLUX BF16 timestep bit mismatch ({label} idx={i}): alien=0x{ts_u[i]:08x} ref=0x{ts_ref_u:08x}")

        st = AdScheduleTables()
        st.abi_version = AD_ABI_VERSION
        st.sched_kind = AD_SCHED_FLOW_EULER
        st.num_steps = n_steps
        st.guidance_scalar = u32_to_f32(guid_u)
        for i in range(n_steps + 1):
            st.sigmas[i] = u32_to_f32(sigs_u[i])
        for i in range(n_steps):
            st.timesteps[i] = u32_to_f32(ts_u[i])
            st.step_order[i] = 1
        parsed[label] = st

    check({"512x512_8", "1024x1024_8", "1024x1024_28"}.issubset(parsed.keys()),
          f"Incomplete dump-flux coverage: {sorted(parsed.keys())}")
    print("[Stage 1c Native FLUX Schedule] PASS 0 bit diffs across all 44 Alien vs diffusers sigmas & BF16 timesteps!")
    return parsed


def run_flux_parity(lib, model_dir: str, wave1_bin: str = ""):
    print("\n================ FLUX.1-lite-8B-alpha GATE A PARITY (1024x1024 + 16-SEED 512x512) ================")
    native_flux_scheds = load_native_flux_schedules(wave1_bin, model_dir)
    handle = C.c_int64(0)
    check_rc(lib.ad_ffi_create(model_dir.encode(), AD_ARCH_FLUX, AD_QUANT_BF16, 0, 70 * 1024**3, C.byref(handle)), "ad_ffi_create FLUX")
    mc = AdModelConfig()
    check_rc(lib.ad_ffi_get_model_config(handle, C.byref(mc)), "get_model_config FLUX")
    print(f"Loaded FLUX.1-lite-8B: weights={mc.weight_bytes/1e9:.3f} GB, dbl={mc.num_layers}, sgl={mc.num_single_layers}")

    run_cfg = AdRunConfig(
        abi_version=AD_ABI_VERSION, height=1024, width=1024, batch_size=1, txt_len=512,
        num_steps=8, sched_kind=AD_SCHED_FLOW_EULER, state_dtype=AD_STATE_BF16,
        vae_fp32=0, use_cuda_graph=1, deterministic_plan=1, cfg_scale=1.0, guidance_scale=3.5, reserved0=0)
    sched = native_flux_scheds["1024x1024_8"]
    plan = build_slab_plan(mc, run_cfg)
    rc = lib.ad_ffi_prepare_run(handle, C.byref(run_cfg), C.byref(sched), C.byref(plan))
    if rc != 0:
        buf = C.create_string_buffer(512)
        lib.ad_ffi_last_error(handle, buf, 512)
        raise RuntimeError(f"FLUX prepare_run failed ({rc}): {buf.value.decode()}")
    gnodes = C.c_int64(0)
    lib.ad_ffi_get_stat_i64(handle, AD_STAT_GRAPH_NODES, C.byref(gnodes))
    print(f"Prepared FLUX 1024x1024 8-step (work_slab={plan.total_work_bytes/1e6:.1f} MB, graph_e2e_nodes={gnodes.value})")

    from diffusers import FluxTransformer2DModel, AutoencoderKL
    from safetensors.torch import save_file
    tf = FluxTransformer2DModel.from_pretrained(model_dir, subfolder="transformer", torch_dtype=torch.bfloat16).to("cuda")
    vae = AutoencoderKL.from_pretrained(model_dir, subfolder="vae", torch_dtype=torch.bfloat16).to("cuda")

    g = torch.Generator(device="cuda").manual_seed(123)
    z0_t = torch.randn((1, 16, 128, 128), generator=g, device="cuda", dtype=torch.float32)
    prompt_emb = torch.randn((1, 512, 4096), generator=g, device="cuda", dtype=torch.bfloat16) * 0.1
    pooled_emb = torch.randn((1, 768), generator=g, device="cuda", dtype=torch.bfloat16) * 0.1
    os.makedirs("/tmp/alien-diffusion", exist_ok=True)
    cond_path = "/tmp/alien-diffusion/flux_cond_test.safetensors"
    save_file({"z0": z0_t.cpu(), "prompt_embeds": prompt_emb.cpu(), "pooled_prompt_embeds": pooled_emb.cpu()}, cond_path)
    check_rc(lib.ad_ffi_load_cond_safetensors(handle, cond_path.encode(), 3), "load_cond FLUX")

    # Stage 2: Single-step raw model output parity
    z0_np = np.ascontiguousarray(z0_t.cpu().numpy())
    check_rc(lib.ad_ffi_set_step_state(handle, 0, z0_np.ctypes.data_as(C.POINTER(C.c_float)), z0_np.size, None, 0), "set_step_state FLUX")
    check_rc(lib.ad_ffi_run_step(handle, 0, 0), "run_step FLUX")
    ad_raw = np.empty((1, 16, 128, 128), dtype=np.float32)
    check_rc(lib.ad_ffi_copy_tensor_out(handle, AD_SLOT_RAW_MODEL_OUT, ad_raw.ctypes.data_as(C.c_void_p), ad_raw.nbytes), "copy raw FLUX")

    with torch.no_grad():
        z_bf = z0_t.to(torch.bfloat16)
        z_pack = z_bf.view(1, 16, 64, 2, 64, 2).permute(0, 2, 4, 1, 3, 5).reshape(1, 4096, 64)
        txt_ids = torch.zeros((512, 3), device="cuda", dtype=torch.bfloat16)
        img_ids = torch.zeros((64, 64, 3), device="cuda", dtype=torch.bfloat16)
        img_ids[..., 1] = torch.arange(64, device="cuda")[:, None]
        img_ids[..., 2] = torch.arange(64, device="cuda")[None, :]
        img_ids = img_ids.reshape(4096, 3)
        t0 = torch.tensor([sched.sigmas[0]], device="cuda", dtype=torch.bfloat16)
        guid = torch.tensor([3.5], device="cuda", dtype=torch.bfloat16)
        out_p = tf(hidden_states=z_pack, encoder_hidden_states=prompt_emb, pooled_projections=pooled_emb,
                   timestep=t0, guidance=guid, img_ids=img_ids, txt_ids=txt_ids).sample
        pt_raw = out_p.view(1, 64, 64, 16, 2, 2).permute(0, 3, 1, 4, 2, 5).reshape(1, 16, 128, 128).float().cpu().numpy()
    cos, max_e, rmse = metrics(ad_raw, pt_raw)
    print(f"[Stage 2 FLUX step-0 raw_out] cos={cos:.6f}, max_abs={max_e:.5f}, rmse={rmse:.5f}")
    check(np.isfinite(ad_raw).all() and cos >= 0.9998, f"Stage 2 FLUX raw_out FAILED: cos={cos:.6f}")

    # Stage 3: Standalone VAE parity
    check_rc(lib.ad_ffi_run_vae(handle), "run_vae FLUX")
    ad_vae = np.empty((1, 1024, 1024, 3), dtype=np.float32)
    check_rc(lib.ad_ffi_copy_tensor_out(handle, AD_SLOT_VAE_F32, ad_vae.ctypes.data_as(C.c_void_p), ad_vae.nbytes), "copy vae FLUX")
    check(np.isfinite(ad_vae).all(), "NaN/Inf in FLUX VAE_F32!")
    with torch.no_grad():
        lat_v = ((z0_t / mc.vae_scaling_factor) + mc.vae_shift_factor).to(torch.bfloat16)
        pt_vae = vae.decode(lat_v).sample.float().permute(0, 2, 3, 1).cpu().numpy()
    vcos, vmax, vrmse = metrics(ad_vae, pt_vae)
    print(f"[Stage 3 FLUX 1024x1024 VAE] finite=100%, cos={vcos:.6f}, max_abs={vmax:.5f}, rmse={vrmse:.5f}")
    check(vcos >= 0.9998, f"Stage 3 FLUX VAE FAILED: cos={vcos:.6f}")

    # Stage 5a: 1024x1024 8-step E2E + pre-RGB8 VAE_F32 finiteness + RGB8 PSNR
    check_rc(lib.ad_ffi_run_e2e(handle), "run_e2e FLUX 1024")
    ad_vae_e2e = np.empty((1, 1024, 1024, 3), dtype=np.float32)
    check_rc(lib.ad_ffi_copy_tensor_out(handle, AD_SLOT_VAE_F32, ad_vae_e2e.ctypes.data_as(C.c_void_p), ad_vae_e2e.nbytes), "copy vae_e2e FLUX")
    check(np.isfinite(ad_vae_e2e).all(), "NaN/Inf in FLUX E2E VAE_F32!")
    ad_rgb = np.empty((1, 1024, 1024, 3), dtype=np.uint8)
    check_rc(lib.ad_ffi_copy_tensor_out(handle, AD_SLOT_RGB8, ad_rgb.ctypes.data_as(C.c_void_p), ad_rgb.nbytes), "copy rgb8 FLUX")

    from diffusers import FlowMatchEulerDiscreteScheduler
    pt_sched = FlowMatchEulerDiscreteScheduler.from_pretrained(model_dir, subfolder="scheduler")
    # Bitwise FlowMatchEulerDiscreteScheduler.step witness matching ALIEN-DIFFUSION-DESIGN.md & ad_kernels.cuh
    pt_sched.sigmas = torch.tensor([0.3, 0.0], dtype=torch.float32, device="cuda")
    pt_sched.timesteps = torch.tensor([300.0], dtype=torch.float32, device="cuda")
    pt_sched._step_index = 0
    w_out = pt_sched.step(
        torch.tensor([1.0234375], dtype=torch.bfloat16, device="cuda"),
        pt_sched.timesteps[0],
        torch.tensor([0.0], dtype=torch.bfloat16, device="cuda"),
        return_dict=False,
    )[0]
    check(float(w_out.item()) == -0.30859375,
          f"FlowMatchEulerDiscreteScheduler.step bitwise witness mismatch: got {w_out.item()!r}, want -0.30859375")

    with torch.no_grad():
        seq1024 = (1024 // 16) ** 2
        m_sh = (float(pt_sched.config.max_shift) - float(pt_sched.config.base_shift)) / float(pt_sched.config.max_image_seq_len - pt_sched.config.base_image_seq_len)
        mu1024 = seq1024 * m_sh + (float(pt_sched.config.base_shift) - m_sh * float(pt_sched.config.base_image_seq_len))
        pt_sched.set_timesteps(8, device="cuda", sigmas=np.linspace(1.0, 1.0 / 8.0, 8).tolist(), mu=mu1024)
        lat = z0_t.to(torch.bfloat16)
        for i in range(8):
            z_pack = lat.view(1, 16, 64, 2, 64, 2).permute(0, 2, 4, 1, 3, 5).reshape(1, 4096, 64)
            ti = (pt_sched.timesteps[i].to(torch.bfloat16) / 1000.0).expand(1)
            out_p = tf(hidden_states=z_pack, encoder_hidden_states=prompt_emb, pooled_projections=pooled_emb,
                       timestep=ti, guidance=guid, img_ids=img_ids, txt_ids=txt_ids).sample
            v = out_p.view(1, 64, 64, 16, 2, 2).permute(0, 3, 1, 4, 2, 5).reshape(1, 16, 128, 128)
            lat = pt_sched.step(v, pt_sched.timesteps[i], lat, return_dict=False)[0]
        dec = vae.decode((lat.float() / mc.vae_scaling_factor + mc.vae_shift_factor).to(torch.bfloat16)).sample
        pt_rgb = ((dec * 0.5 + 0.5).clamp(0, 1).float() * 255.0).round().to(torch.uint8).permute(0, 2, 3, 1).cpu().numpy()

    p1024 = psnr_u8(ad_rgb, pt_rgb)
    print(f"[Stage 5a FLUX 1024x1024 8-step E2E] finite=100%, PSNR={p1024:.2f} dB")
    check(p1024 >= 26.0, f"Stage 5a FLUX 1024 E2E PSNR {p1024:.2f} dB < 26.0 dB")

    # Stage 5b: 16-seed FLUX 512x512 8-step E2E PSNR sweep (median & worst-case across 16 seeds)
    rc512 = AdRunConfig(
        abi_version=AD_ABI_VERSION, height=512, width=512, batch_size=1, txt_len=512,
        num_steps=8, sched_kind=AD_SCHED_FLOW_EULER, state_dtype=AD_STATE_BF16,
        vae_fp32=0, use_cuda_graph=1, deterministic_plan=1, cfg_scale=1.0, guidance_scale=3.5, reserved0=0)
    sc512 = native_flux_scheds["512x512_8"]
    pl512 = build_slab_plan(mc, rc512)
    check_rc(lib.ad_ffi_prepare_run(handle, C.byref(rc512), C.byref(sc512), C.byref(pl512)), "prepare_run FLUX 512 16-seed")
    img_ids_512 = torch.zeros((32, 32, 3), device="cuda", dtype=torch.bfloat16)
    img_ids_512[..., 1] = torch.arange(32, device="cuda")[:, None]
    img_ids_512[..., 2] = torch.arange(32, device="cuda")[None, :]
    img_ids_512 = img_ids_512.reshape(1024, 3)
    seq512 = (512 // 16) ** 2
    mu512 = seq512 * m_sh + (float(pt_sched.config.base_shift) - m_sh * float(pt_sched.config.base_image_seq_len))
    flux_psnrs, flux_sdp_diag_psnrs = [], []
    for seed in range(16):
        gs = torch.Generator(device="cuda").manual_seed(2000 + seed)
        zs = torch.randn((1, 16, 64, 64), generator=gs, device="cuda", dtype=torch.float32)
        if seed == 0:
            c512 = "/tmp/alien-diffusion/flux_cond_512.safetensors"
            save_file({"z0": zs.cpu(), "prompt_embeds": prompt_emb.cpu(), "pooled_prompt_embeds": pooled_emb.cpu()}, c512)
            check_rc(lib.ad_ffi_load_cond_safetensors(handle, c512.encode(), 3), "load_cond 512")
        else:
            zs_np = np.ascontiguousarray(zs.cpu().numpy())
            check_rc(lib.ad_ffi_set_latents_host(handle, zs_np.ctypes.data_as(C.POINTER(C.c_float)), zs_np.size), "set_latents 512")
        check_rc(lib.ad_ffi_run_e2e(handle), "run_e2e 512")
        ad_rgb5 = np.empty((1, 512, 512, 3), dtype=np.uint8)
        check_rc(lib.ad_ffi_copy_tensor_out(handle, AD_SLOT_RGB8, ad_rgb5.ctypes.data_as(C.c_void_p), ad_rgb5.nbytes), "copy rgb8 512")
        ad_vae5 = np.empty((1, 512, 512, 3), dtype=np.float32)
        check_rc(lib.ad_ffi_copy_tensor_out(handle, AD_SLOT_VAE_F32, ad_vae5.ctypes.data_as(C.c_void_p), ad_vae5.nbytes), "copy vae_f32 512")
        check(np.isfinite(ad_vae5).all(), f"NaN/Inf in FLUX 512 E2E VAE_F32 on seed {seed}!")
        with torch.no_grad():
            def run_pt_flux(use_math_sdp: bool):
                pt_sched.set_timesteps(8, device="cuda", sigmas=np.linspace(1.0, 1.0 / 8.0, 8).tolist(), mu=mu512)
                lat = zs.to(torch.bfloat16)
                ctx = torch.nn.attention.sdpa_kernel(
                    torch.nn.attention.SDPBackend.MATH if use_math_sdp else torch.nn.attention.SDPBackend.FLASH_ATTENTION
                )
                with ctx:
                    for i in range(8):
                        z_pack = lat.view(1, 16, 32, 2, 32, 2).permute(0, 2, 4, 1, 3, 5).reshape(1, 1024, 64)
                        ti = (pt_sched.timesteps[i].to(torch.bfloat16) / 1000.0).expand(1)
                        out_p = tf(hidden_states=z_pack, encoder_hidden_states=prompt_emb, pooled_projections=pooled_emb,
                                   timestep=ti, guidance=guid, img_ids=img_ids_512, txt_ids=txt_ids).sample
                        v = out_p.view(1, 32, 32, 16, 2, 2).permute(0, 3, 1, 4, 2, 5).reshape(1, 16, 64, 64)
                        lat = pt_sched.step(v, pt_sched.timesteps[i], lat, return_dict=False)[0]
                dec = vae.decode((lat.float() / mc.vae_scaling_factor + mc.vae_shift_factor).to(torch.bfloat16)).sample
                return ((dec * 0.5 + 0.5).clamp(0, 1).float() * 255.0).round().to(torch.uint8).permute(0, 2, 3, 1).cpu().numpy()
            pt_rgb5 = run_pt_flux(False)
            pt_math5 = run_pt_flux(True)
        flux_psnrs.append(psnr_u8(ad_rgb5, pt_rgb5))
        flux_sdp_diag_psnrs.append(psnr_u8(pt_rgb5, pt_math5))
    med_f, min_f = float(np.median(flux_psnrs)), float(np.min(flux_psnrs))
    med_fc, min_fc = float(np.median(flux_sdp_diag_psnrs)), float(np.min(flux_sdp_diag_psnrs))
    print(f"[Stage 5b FLUX 512x512 16-seed E2E] finite=16/16 | Alien vs PT-Flash: median={med_f:.2f} dB, min={min_f:.2f} dB | Info PT-Flash vs PT-Math SDP: median={med_fc:.2f} dB, min={min_fc:.2f} dB")
    # Explicit BF16 E2E parity floors (see ALIEN-DIFFUSION-DESIGN.md Stage 5): PT-Flash vs PT-Math is logged strictly as an informational SDP-only diagnostic.
    check(med_f >= 28.0 and min_f >= 26.0,
          f"Stage 5b FLUX 16-seed PSNR FAILED: ad=({med_f:.2f},{min_f:.2f}) floors=(28.0,26.0)")
    lib.ad_ffi_destroy(handle)


def bind_lib(lib):
    lib.ad_ffi_create.argtypes = [C.c_char_p, C.c_int32, C.c_int32, C.c_int32, C.c_int64, C.POINTER(C.c_int64)]
    lib.ad_ffi_create.restype = C.c_int32
    lib.ad_ffi_destroy.argtypes = [C.c_int64]
    lib.ad_ffi_get_model_config.argtypes = [C.c_int64, C.POINTER(AdModelConfig)]
    lib.ad_ffi_prepare_run.argtypes = [C.c_int64, C.POINTER(AdRunConfig), C.POINTER(AdScheduleTables), C.POINTER(AdSlabPlan)]
    lib.ad_ffi_encode_text.argtypes = [C.c_int64, C.c_int32, C.POINTER(C.c_int32), C.c_int32, C.POINTER(C.c_int32), C.c_int32]
    lib.ad_ffi_encode_text.restype = C.c_int32
    lib.ad_ffi_set_class_ids.argtypes = [C.c_int64, C.POINTER(C.c_int32), C.c_int32]
    lib.ad_ffi_set_latents_host.argtypes = [C.c_int64, C.POINTER(C.c_float), C.c_int64]
    lib.ad_ffi_set_step_state.argtypes = [C.c_int64, C.c_int32, C.POINTER(C.c_float), C.c_int64, C.c_void_p, C.c_int64]
    lib.ad_ffi_load_cond_safetensors.argtypes = [C.c_int64, C.c_char_p, C.c_uint32]
    lib.ad_ffi_run_e2e.argtypes = [C.c_int64]
    lib.ad_ffi_run_step.argtypes = [C.c_int64, C.c_int32, C.c_int32]
    lib.ad_ffi_run_vae.argtypes = [C.c_int64]
    lib.ad_ffi_copy_tensor_out.argtypes = [C.c_int64, C.c_int32, C.c_void_p, C.c_int64]
    lib.ad_ffi_get_stat_i64.argtypes = [C.c_int64, C.c_int32, C.POINTER(C.c_int64)]
    lib.ad_ffi_get_stat_f64.argtypes = [C.c_int64, C.c_int32, C.POINTER(C.c_double)]
    lib.ad_ffi_last_error.argtypes = [C.c_int64, C.c_char_p, C.c_int64]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--lib", default="ext/ml/diffusion/build/libalien_diffusion_cuda.so")
    ap.add_argument("--cli", default="ext/ml/diffusion/build/alien-diffusion")
    ap.add_argument("--wave1-bin", default="build/ml-diffusion-host/test_aln_wave1")
    ap.add_argument("--dit-dir", default="models/DiT-XL-2-256")
    ap.add_argument("--flux-dir", default="models/flux.1-lite-8B-alpha")
    ap.add_argument("--only", choices=["tok", "dit", "flux", "both"], default="both")
    args = ap.parse_args()
    if args.only in ("tok", "flux", "both"):
        run_stage1_tokenizer_parity(args.cli, args.flux_dir)
    if args.only in ("tok", "dit", "both"):
        run_stage1b_dpm2m_schedule_parity(args.wave1_bin)
    if args.only == "tok":
        return
    lib = C.CDLL(args.lib)
    bind_lib(lib)
    if args.only in ("dit", "both"):
        run_dit_parity(lib, args.dit_dir)
    if args.only in ("flux", "both"):
        run_flux_text_parity(lib, args.flux_dir)
        run_flux_parity(lib, args.flux_dir, args.wave1_bin)


if __name__ == "__main__":
    main()
