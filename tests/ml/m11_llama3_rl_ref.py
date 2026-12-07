#!/usr/bin/env python3
"""PyTorch 2.17 numerical reference for tests/ml/m11_llama3_rl_test.aln (DPO + GRPO parity).

Modes:
  prepare <dir>   Generates a deterministic 2-layer Llama-3.1 QLoRA fixture plus:
                    - DPO prompt-masked chosen/rejected pairs (batch=4 = 2 pairs, seq=32)
                    - GRPO rollout batch (batch=4, seq=32), prompt-masked targets, per-token
                      advantages (both positive and negative), and perturbed lp_old exercising
                      both clipped and unclipped PPO ratios + Schulman k3 KL penalty.
  verify  <dir>   Runs PyTorch 2.17 (TF32 disabled) exact DPO and GRPO forward+backward and
                  3-step AdamW parity checks against Alien-ML GPU outputs dumped into <dir>,
                  plus zero-copy ref_logprobs verification after weights have diverged!
"""

import math
from pathlib import Path
import sys

import numpy as np
import torch
from torch import nn
from torch.nn import functional as F

LAYERS = 2
DIM = 256
HEADS = 4
KV_HEADS = 2
HEAD_DIM = 64
FFN = 512
VOCAB = 512
BATCH = 4
SEQ = 32
RANK = 16
GROUP = 128
ALPHA = 2.0
LR = 5e-4
WD = 0.01
MAX_NORM = 1.0
THETA = 500000.0
EPS = 1e-5
DPO_BETA = 0.2
GRPO_CLIP = 0.2
GRPO_KL = 0.05
STEPS = 3

PROJ_SPECS = (
    ("self_attn.q_proj", DIM, DIM),
    ("self_attn.k_proj", KV_HEADS * HEAD_DIM, DIM),
    ("self_attn.v_proj", KV_HEADS * HEAD_DIM, DIM),
    ("self_attn.o_proj", DIM, DIM),
    ("mlp.gate_proj", FFN, DIM),
    ("mlp.up_proj", FFN, DIM),
    ("mlp.down_proj", DIM, FFN),
)


def llama31_rope_tables(max_pos, head_dim, theta=THETA, factor=8.0, low_f=1.0, high_f=4.0, orig=8192):
    half = head_dim // 2
    idx = np.arange(0, half, dtype=np.float64)
    base_f = theta ** (-2.0 * idx / head_dim)
    wl = 2.0 * math.pi / base_f
    inv_f = np.empty_like(base_f)
    for j in range(half):
        if wl[j] > orig / low_f:
            inv_f[j] = base_f[j] / factor
        elif wl[j] < orig / high_f:
            inv_f[j] = base_f[j]
        else:
            sm = (orig / wl[j] - low_f) / (high_f - low_f)
            inv_f[j] = (1.0 - sm) * (base_f[j] / factor) + sm * base_f[j]
    angles = np.arange(max_pos, dtype=np.float64)[:, None] * inv_f[None, :]
    return torch.from_numpy(np.cos(angles).astype(np.float32)), torch.from_numpy(np.sin(angles).astype(np.float32))


def save_bf16(path, arr_f32):
    t = torch.from_numpy(arr_f32.astype(np.float32)).to(torch.bfloat16)
    t.view(torch.uint16).numpy().tofile(path)


def load_raw(path, dtype, shape):
    numel = math.prod(shape)
    return torch.from_file(str(path), dtype=dtype, size=numel).view(shape).clone()


def dequant_w4(packed, scales, shifts, dtype):
    n, words = packed.shape
    k = words * 8
    codes = packed[..., None].bitwise_right_shift(shifts).bitwise_and(15).sub(8).view(n, k)
    scale_k = scales.repeat_interleave(GROUP, dim=1)[:, :k]
    return (codes.float() * scale_k).to(dtype)


def rms_norm(x, w):
    f = x.float()
    return (f * (f.square().mean(dim=-1, keepdim=True) + EPS).rsqrt() * w.float()).to(x.dtype)


def apply_rope(x, cos, sin):
    a, b = x.float().chunk(2, dim=-1)
    return torch.cat((a * cos - b * sin, a * sin + b * cos), dim=-1).to(x.dtype)


class QloraRefProj(nn.Module):
    def __init__(self, pfx, n, k, shifts):
        super().__init__()
        packed = load_raw(f"{pfx}.packed.i32", torch.int32, (n, k // 8)).cuda()
        scales = load_raw(f"{pfx}.scales.f32", torch.float32, (n, k // GROUP)).cuda()
        self.register_buffer("w_bf16", dequant_w4(packed, scales, shifts, torch.bfloat16))
        self.a = nn.Parameter(load_raw(f"{pfx}.a.f32", torch.float32, (RANK, k)).cuda())
        self.b = nn.Parameter(load_raw(f"{pfx}.b.f32", torch.float32, (n, RANK)).cuda())

    def forward(self, x, bypass_lora=False):
        base = F.linear(x, self.w_bf16)
        if bypass_lora:
            return base
        # Match cuBLAS BF16 Tensor Core GEMM with FP32 accumulator and fused beta=1.0 add.
        h = F.linear(x, self.a.to(x.dtype))
        lora = F.linear(h.float(), self.b.to(x.dtype).float())
        return (base.float() + ALPHA * lora).to(x.dtype)


class QloraRefModel(nn.Module):
    def __init__(self, d: Path):
        super().__init__()
        shifts = torch.arange(0, 32, 4, device="cuda", dtype=torch.int32)
        self.register_buffer("embed", load_raw(d / "embed.bf16", torch.bfloat16, (VOCAB, DIM)).cuda())
        self.register_buffer("final_norm", load_raw(d / "final_norm.bf16", torch.bfloat16, (DIM,)).cuda())
        self.register_buffer("lm_head", load_raw(d / "lm_head.bf16", torch.bfloat16, (VOCAB, DIM)).cuda())
        cos, sin = llama31_rope_tables(SEQ, HEAD_DIM)
        self.register_buffer("cos", cos.cuda())
        self.register_buffer("sin", sin.cuda())
        self.layers = nn.ModuleList()
        for l in range(LAYERS):
            blk = nn.Module()
            blk.register_buffer("attn_norm", load_raw(d / f"l{l}.attn_norm.bf16", torch.bfloat16, (DIM,)).cuda())
            blk.register_buffer("ffn_norm", load_raw(d / f"l{l}.ffn_norm.bf16", torch.bfloat16, (DIM,)).cuda())
            for pname, n, k in PROJ_SPECS:
                setattr(blk, pname.replace(".", "_"), QloraRefProj(d / f"l{l}.{pname}", n, k, shifts))
            self.layers.append(blk)

    def forward(self, tokens, bypass_lora=False, return_x0=False):
        x0 = F.embedding(tokens, self.embed)
        if return_x0:
            x0 = x0.detach().requires_grad_(True)
        x = x0
        for blk in self.layers:
            z1 = rms_norm(x, blk.attn_norm)
            q = blk.self_attn_q_proj(z1, bypass_lora).unflatten(-1, (HEADS, HEAD_DIM)).transpose(1, 2)
            k = blk.self_attn_k_proj(z1, bypass_lora).unflatten(-1, (KV_HEADS, HEAD_DIM)).transpose(1, 2)
            v = blk.self_attn_v_proj(z1, bypass_lora).unflatten(-1, (KV_HEADS, HEAD_DIM)).transpose(1, 2)
            q = apply_rope(q, self.cos, self.sin)
            k = apply_rope(k, self.cos, self.sin)
            attn = F.scaled_dot_product_attention(q, k, v, is_causal=True, enable_gqa=True)
            merged = attn.transpose(1, 2).flatten(2)
            x = x + blk.self_attn_o_proj(merged, bypass_lora)
            z2 = rms_norm(x, blk.ffn_norm)
            act = (F.silu(blk.mlp_gate_proj(z2, bypass_lora).float()) * blk.mlp_up_proj(z2, bypass_lora).float()).to(z2.dtype)
            x = x + blk.mlp_down_proj(act, bypass_lora)
        logits = F.linear(rms_norm(x, self.final_norm), self.lm_head)
        return (logits, x0) if return_x0 else logits


def per_token_logprobs(logits, targets):
    logp = F.log_softmax(logits.float(), dim=-1)
    valid = targets != -100
    safe_t = torch.where(valid, targets, torch.zeros_like(targets))
    lp = logp.gather(-1, safe_t.unsqueeze(-1)).squeeze(-1)
    return torch.where(valid, lp, torch.zeros_like(lp))


def dpo_loss_pt(lp_theta, lp_ref, targets, beta):
    valid = (targets != -100).float()
    diff = (lp_theta - lp_ref) * valid
    seq_diff = diff.sum(dim=-1)  # [2*P]
    rw = beta * seq_diff[0::2]
    rl = beta * seq_diff[1::2]
    margin = rw - rl
    loss = -F.logsigmoid(margin).mean()
    return loss, rw.mean().item(), rl.mean().item(), margin.mean().item()


def grpo_loss_pt(lp_theta, lp_old, lp_ref, adv, targets, clip_eps, beta_kl):
    valid = (targets != -100).float()
    n_valid = valid.sum().clamp_min(1.0)
    log_r = (lp_theta - lp_old).clamp(-20.0, 20.0)
    r = torch.exp(log_r)
    rc = torch.clamp(r, 1.0 - clip_eps, 1.0 + clip_eps)
    s1 = r * adv
    s2 = rc * adv
    pg = -torch.minimum(s1, s2)
    delta = (lp_ref - lp_theta).clamp(-20.0, 20.0)
    kl = torch.exp(delta) - delta - 1.0
    total = ((pg + beta_kl * kl) * valid).sum() / n_valid
    mean_kl = (kl * valid).sum() / n_valid
    clip_frac = (((s2 < s1).float()) * valid).sum() / n_valid
    return total, mean_kl.item(), clip_frac.item()


def prepare(d: Path):
    d.mkdir(parents=True, exist_ok=True)
    rng = np.random.default_rng(20261206)
    save_bf16(d / "embed.bf16", rng.standard_normal((VOCAB, DIM)) * 0.05)
    save_bf16(d / "final_norm.bf16", 1.0 + rng.standard_normal((DIM,)) * 0.05)
    save_bf16(d / "lm_head.bf16", rng.standard_normal((VOCAB, DIM)) * 0.05)
    for l in range(LAYERS):
        save_bf16(d / f"l{l}.attn_norm.bf16", 1.0 + rng.standard_normal((DIM,)) * 0.05)
        save_bf16(d / f"l{l}.ffn_norm.bf16", 1.0 + rng.standard_normal((DIM,)) * 0.05)
        for pname, n, k in PROJ_SPECS:
            pfx = d / f"l{l}.{pname}"
            packed = rng.integers(0, 2**32, (n, k // 8), dtype=np.uint32)
            packed.tofile(f"{pfx}.packed.i32")
            std = 0.03 / (math.sqrt(2 * LAYERS) if pname in ("self_attn.o_proj", "mlp.down_proj") else 1.0)
            scales = (rng.uniform(0.75, 1.25, (n, k // GROUP)).astype(np.float32) * (std / math.sqrt(21.25)))
            scales.tofile(f"{pfx}.scales.f32")
            a = (rng.standard_normal((RANK, k)) * (0.25 / math.sqrt(k))).astype(np.float32)
            # Nonzero B at step 0 ensures dA, dB, dX, and policy != ref are all nontrivial!
            b = (rng.standard_normal((n, RANK)) * 0.04).astype(np.float32)
            a.tofile(f"{pfx}.a.f32")
            b.tofile(f"{pfx}.b.f32")

    # DPO prompt-masked pairs (2 pairs = 4 rows; shared prompt length 10, masked targets < 9).
    dpo_ids = rng.integers(0, VOCAB, (BATCH, SEQ + 1), dtype=np.int32)
    dpo_ids[1, :10] = dpo_ids[0, :10]
    dpo_ids[3, :10] = dpo_ids[2, :10]
    dpo_toks = dpo_ids[:, :-1].copy()
    dpo_tgts = dpo_ids[:, 1:].copy()
    dpo_tgts[:, :9] = -100
    dpo_tgts[0, 26:] = -100
    dpo_tgts[3, 28:] = -100
    dpo_toks.tofile(d / "dpo_tokens.i32")
    dpo_tgts.tofile(d / "dpo_targets.i32")

    # GRPO rollout batch (4 rollouts of 1 prompt of length 8; distinct positive/negative advantages).
    grpo_ids = rng.integers(0, VOCAB, (BATCH, SEQ + 1), dtype=np.int32)
    for r in range(1, BATCH):
        grpo_ids[r, :8] = grpo_ids[0, :8]
    grpo_toks = grpo_ids[:, :-1].copy()
    grpo_tgts = grpo_ids[:, 1:].copy()
    grpo_tgts[:, :7] = -100
    grpo_tgts[2, 24:] = -100
    grpo_toks.tofile(d / "grpo_tokens.i32")
    grpo_tgts.tofile(d / "grpo_targets.i32")

    # Sequence-level normalized advantages with rich sign + magnitude diversity.
    seq_adv = np.array([1.35, 0.45, -0.60, -1.20], dtype=np.float32)
    adv_tok = np.repeat(seq_adv[:, None], SEQ, axis=1).astype(np.float32)
    adv_tok.tofile(d / "grpo_adv.f32")

    # Build lp_old = lp_theta + deliberate perturbation in [-0.45, +0.45] so ~40% tokens clip and ~60% don't!
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    m = QloraRefModel(d)
    with torch.no_grad():
        gt = torch.from_numpy(grpo_toks).cuda().long()
        gy = torch.from_numpy(grpo_tgts).cuda().long()
        lp0 = per_token_logprobs(m(gt, bypass_lora=False), gy).cpu().numpy()
    perturb = rng.uniform(-0.45, 0.45, size=(BATCH, SEQ)).astype(np.float32)
    lp_old = np.where(grpo_tgts != -100, lp0 + perturb, 0.0).astype(np.float32)
    lp_old.tofile(d / "grpo_lp_old.f32")
    print("PREPARED_RL_OK")


def rel_l2(a, b):
    a = a.float().cpu()
    b = b.float().cpu()
    denom = max(b.norm().item(), 1e-12)
    return (a - b).norm().item() / denom


def check_grads(d: Path, model: QloraRefModel, x0_grad, pfx: str):
    alien_dx = load_raw(d / f"{pfx}_dx.bf16", torch.bfloat16, (BATCH, SEQ, DIM))
    dx_rel = rel_l2(alien_dx, x0_grad)
    max_da, max_db = 0.0, 0.0
    for l in range(LAYERS):
        blk = model.layers[l]
        for pname, n, k in PROJ_SPECS:
            p = getattr(blk, pname.replace(".", "_"))
            ada = load_raw(d / f"{pfx}_da_l{l}.{pname}.f32", torch.float32, (RANK, k))
            adb = load_raw(d / f"{pfx}_db_l{l}.{pname}.f32", torch.float32, (n, RANK))
            max_da = max(max_da, rel_l2(ada, p.a.grad))
            max_db = max(max_db, rel_l2(adb, p.b.grad))
    return dx_rel, max_da, max_db


def verify(d: Path):
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False

    # -------------------- 1. DPO step-0 gradient + 3-step AdamW parity --------------------
    dpo_toks = load_raw(d / "dpo_tokens.i32", torch.int32, (BATCH, SEQ)).cuda().long()
    dpo_tgts = load_raw(d / "dpo_targets.i32", torch.int32, (BATCH, SEQ)).cuda().long()
    m_dpo = QloraRefModel(d)
    with torch.no_grad():
        dpo_ref_lp = per_token_logprobs(m_dpo(dpo_toks, bypass_lora=True), dpo_tgts)
    logits, x0 = m_dpo(dpo_toks, bypass_lora=False, return_x0=True)
    lp_theta = per_token_logprobs(logits, dpo_tgts)
    dpo_l0, rw0, rl0, marg0 = dpo_loss_pt(lp_theta, dpo_ref_lp, dpo_tgts, DPO_BETA)
    dpo_l0.backward()
    dpo_dx, dpo_da, dpo_db = check_grads(d, m_dpo, x0.grad, "alien_dpo")
    alien_dpo_l0 = float((d / "alien_dpo_loss0.txt").read_text().strip())
    dpo_l0_rel = abs(alien_dpo_l0 - dpo_l0.item()) / max(abs(dpo_l0.item()), 1e-12)

    m_dpo2 = QloraRefModel(d)
    opt_dpo = torch.optim.AdamW(m_dpo2.parameters(), lr=LR, betas=(0.9, 0.999), eps=1e-8, weight_decay=WD, fused=True)
    pt_dpo_ls, pt_dpo_ms = [], []
    for _ in range(STEPS):
        opt_dpo.zero_grad(set_to_none=True)
        with torch.no_grad():
            rlp = per_token_logprobs(m_dpo2(dpo_toks, bypass_lora=True), dpo_tgts)
        lpt = per_token_logprobs(m_dpo2(dpo_toks, bypass_lora=False), dpo_tgts)
        ls, _, _, mg = dpo_loss_pt(lpt, rlp, dpo_tgts, DPO_BETA)
        ls.backward()
        torch.nn.utils.clip_grad_norm_(m_dpo2.parameters(), MAX_NORM)
        opt_dpo.step()
        pt_dpo_ls.append(ls.item())
        pt_dpo_ms.append(mg)
    alien_dpo_ls = [float(x) for x in (d / "alien_dpo_losses.txt").read_text().strip().splitlines()]
    dpo_multi_rel = max(abs(a - b) / max(abs(b), 1e-12) for a, b in zip(alien_dpo_ls, pt_dpo_ls))

    # Zero-extra-VRAM ref_logprobs parity AFTER 3 DPO steps (policy weights diverged from base!).
    alien_ref_post = load_raw(d / "alien_ref_post.f32", torch.float32, (BATCH, SEQ))
    ref_post_rel = rel_l2(alien_ref_post, dpo_ref_lp)

    # -------------------- 2. GRPO step-0 gradient + 3-step AdamW parity --------------------
    grpo_toks = load_raw(d / "grpo_tokens.i32", torch.int32, (BATCH, SEQ)).cuda().long()
    grpo_tgts = load_raw(d / "grpo_targets.i32", torch.int32, (BATCH, SEQ)).cuda().long()
    grpo_adv = load_raw(d / "grpo_adv.f32", torch.float32, (BATCH, SEQ)).cuda()
    grpo_lpo = load_raw(d / "grpo_lp_old.f32", torch.float32, (BATCH, SEQ)).cuda()

    m_grpo = QloraRefModel(d)
    with torch.no_grad():
        grpo_ref_lp = per_token_logprobs(m_grpo(grpo_toks, bypass_lora=True), grpo_tgts)
    logits_g, x0_g = m_grpo(grpo_toks, bypass_lora=False, return_x0=True)
    lp_g = per_token_logprobs(logits_g, grpo_tgts)
    grpo_l0, grpo_kl0, grpo_cf0 = grpo_loss_pt(lp_g, grpo_lpo, grpo_ref_lp, grpo_adv, grpo_tgts, GRPO_CLIP, GRPO_KL)
    grpo_l0.backward()
    grpo_dx, grpo_da, grpo_db = check_grads(d, m_grpo, x0_g.grad, "alien_grpo")
    alien_grpo_m0 = [float(x) for x in (d / "alien_grpo_m0.txt").read_text().strip().split(",")]
    grpo_l0_rel = abs(alien_grpo_m0[0] - grpo_l0.item()) / max(abs(grpo_l0.item()), 1e-6)
    grpo_kl0_rel = abs(alien_grpo_m0[1] - grpo_kl0) / max(abs(grpo_kl0), 1e-6)
    grpo_cf0_diff = abs(alien_grpo_m0[2] - grpo_cf0)

    m_grpo2 = QloraRefModel(d)
    opt_grpo = torch.optim.AdamW(m_grpo2.parameters(), lr=LR, betas=(0.9, 0.999), eps=1e-8, weight_decay=WD, fused=True)
    pt_grpo_ls = []
    for _ in range(STEPS):
        opt_grpo.zero_grad(set_to_none=True)
        with torch.no_grad():
            rlp = per_token_logprobs(m_grpo2(grpo_toks, bypass_lora=True), grpo_tgts)
        lpt = per_token_logprobs(m_grpo2(grpo_toks, bypass_lora=False), grpo_tgts)
        ls, _, _ = grpo_loss_pt(lpt, grpo_lpo, rlp, grpo_adv, grpo_tgts, GRPO_CLIP, GRPO_KL)
        ls.backward()
        torch.nn.utils.clip_grad_norm_(m_grpo2.parameters(), MAX_NORM)
        opt_grpo.step()
        pt_grpo_ls.append(ls.item())
    alien_grpo_ls = [float(x) for x in (d / "alien_grpo_losses.txt").read_text().strip().splitlines()]
    grpo_multi_rel = max(abs(a - b) / max(abs(b), 1e-6) for a, b in zip(alien_grpo_ls, pt_grpo_ls))

    print(f"PYTORCH_VERSION={torch.__version__} TF32=off")
    print(f"DPO_STEP0 pt={dpo_l0.item():.6f} alien={alien_dpo_l0:.6f} rel={dpo_l0_rel:.6e} margin={marg0:.6f}")
    print(f"DPO_GRAD  dx_rel={dpo_dx:.6e} max_da_rel={dpo_da:.6e} max_db_rel={dpo_db:.6e}")
    print(f"DPO_3STEP pt={[round(x, 6) for x in pt_dpo_ls]} alien={[round(x, 6) for x in alien_dpo_ls]} max_rel={dpo_multi_rel:.6e}")
    print(f"REF_ZERO_COPY_POST_TRAIN rel_l2={ref_post_rel:.6e}")
    print(f"GRPO_STEP0 pt={grpo_l0.item():.6f} alien={alien_grpo_m0[0]:.6f} rel={grpo_l0_rel:.6e} kl_pt={grpo_kl0:.6f} kl_alien={alien_grpo_m0[1]:.6f} kl_rel={grpo_kl0_rel:.6e} clip_pt={grpo_cf0:.4f} clip_alien={alien_grpo_m0[2]:.4f}")
    print(f"GRPO_GRAD  dx_rel={grpo_dx:.6e} max_da_rel={grpo_da:.6e} max_db_rel={grpo_db:.6e}")
    print(f"GRPO_3STEP pt={[round(x, 6) for x in pt_grpo_ls]} alien={[round(x, 6) for x in alien_grpo_ls]} max_rel={grpo_multi_rel:.6e}")

    assert dpo_l0_rel <= 2e-3, f"DPO step-0 loss rel too high: {dpo_l0_rel}"
    assert dpo_dx <= 2e-2 and dpo_da <= 2e-2 and dpo_db <= 2e-2, f"DPO grad parity fail: {dpo_dx}, {dpo_da}, {dpo_db}"
    assert dpo_multi_rel <= 5e-3, f"DPO 3-step loss rel too high: {dpo_multi_rel}"
    assert alien_dpo_ls[-1] < alien_dpo_ls[0], "DPO loss did not decrease over 3 steps"
    assert ref_post_rel <= 2e-3, f"Zero-copy ref_logprobs diverged after training: {ref_post_rel}"
    assert grpo_l0_rel <= 2e-3, f"GRPO step-0 loss rel too high: {grpo_l0_rel}"
    assert grpo_kl0_rel <= 2e-3, f"GRPO step-0 KL rel too high: {grpo_kl0_rel}"
    assert grpo_cf0_diff <= 0.02, f"GRPO clip_frac mismatch: {grpo_cf0_diff}"
    assert grpo_dx <= 2e-2 and grpo_da <= 2e-2 and grpo_db <= 2e-2, f"GRPO grad parity fail: {grpo_dx}, {grpo_da}, {grpo_db}"
    assert grpo_multi_rel <= 5e-3, f"GRPO 3-step loss rel too high: {grpo_multi_rel}"
    assert alien_grpo_ls[-1] < alien_grpo_ls[0], "GRPO loss did not decrease over 3 steps"
    print("RL_2L_PYTORCH_PARITY_PASSED")


def main():
    if len(sys.argv) != 3 or sys.argv[1] not in ("prepare", "verify"):
        print("usage: m11_llama3_rl_ref.py prepare|verify <dir>", file=sys.stderr)
        return 2
    if sys.argv[1] == "prepare":
        prepare(Path(sys.argv[2]))
    else:
        verify(Path(sys.argv[2]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
