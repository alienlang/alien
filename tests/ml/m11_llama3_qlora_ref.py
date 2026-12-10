#!/usr/bin/env python3
"""PyTorch 2.17 numerical reference for tests/ml/m11_llama3_qlora_test.aln.

Modes:
  prepare <dir>   Generates a deterministic 2-layer Llama-3.1 QLoRA fixture (BF16 base + W4
                  symmetric group-128 weights, real BF16 RMSNorm weights, FP32 LoRA A/B with
                  nonzero B so dA/dB/dX are all nontrivial, plus tokens/targets).
  verify  <dir>   Runs PyTorch 2.17 (TF32 disabled) forward+backward on the exact same W4 grid
                  and checks dX, all 14 (dA, dB) gradients, step-0 loss, and 5-step AdamW
                  with clip_grad_norm_(1.0) against Alien-ML GPU outputs dumped into <dir>.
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
BATCH = 2
SEQ = 32
RANK = 16
GROUP = 128
ALPHA = 2.0
LR = 5e-4
WD = 0.01
MAX_NORM = 1.0
THETA = 500000.0
EPS = 1e-5
STEPS = 5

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
    low_wl = orig / low_f
    high_wl = orig / high_f
    inv_f = np.empty_like(base_f)
    for j in range(half):
        if wl[j] > low_wl:
            inv_f[j] = base_f[j] / factor
        elif wl[j] < high_wl:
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


def prepare(d: Path):
    d.mkdir(parents=True, exist_ok=True)
    rng = np.random.default_rng(20261205)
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
            # Nonzero B at step 0 ensures dA, dB, dX all exercise the LoRA path on step 0!
            b = (rng.standard_normal((n, RANK)) * 0.02).astype(np.float32)
            a.tofile(f"{pfx}.a.f32")
            b.tofile(f"{pfx}.b.f32")
    ids = rng.integers(0, VOCAB, (BATCH, SEQ + 1), dtype=np.int32)
    ids[:, :-1].tofile(d / "tokens.i32")
    ids[:, 1:].tofile(d / "targets.i32")
    print("PREPARED_OK")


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

    def forward(self, x):
        base = F.linear(x, self.w_bf16)
        h = F.linear(x.float(), self.a)
        return (base.float() + ALPHA * F.linear(h, self.b)).to(x.dtype)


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

    def forward(self, tokens, return_x0=False):
        x0 = F.embedding(tokens, self.embed)
        if return_x0:
            x0 = x0.detach().requires_grad_(True)
        x = x0
        for blk in self.layers:
            z1 = rms_norm(x, blk.attn_norm)
            q = blk.self_attn_q_proj(z1).unflatten(-1, (HEADS, HEAD_DIM)).transpose(1, 2)
            k = blk.self_attn_k_proj(z1).unflatten(-1, (KV_HEADS, HEAD_DIM)).transpose(1, 2)
            v = blk.self_attn_v_proj(z1).unflatten(-1, (KV_HEADS, HEAD_DIM)).transpose(1, 2)
            q = apply_rope(q, self.cos, self.sin)
            k = apply_rope(k, self.cos, self.sin)
            attn = F.scaled_dot_product_attention(q, k, v, is_causal=True, enable_gqa=True)
            merged = attn.transpose(1, 2).flatten(2)
            x = x + blk.self_attn_o_proj(merged)
            z2 = rms_norm(x, blk.ffn_norm)
            act = (F.silu(blk.mlp_gate_proj(z2).float()) * blk.mlp_up_proj(z2).float()).to(z2.dtype)
            x = x + blk.mlp_down_proj(act)
        logits = F.linear(rms_norm(x, self.final_norm), self.lm_head)
        return (logits, x0) if return_x0 else logits


def rel_l2(a, b):
    a = a.float().cpu()
    b = b.float().cpu()
    denom = max(b.norm().item(), 1e-12)
    return (a - b).norm().item() / denom


def verify(d: Path):
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    tokens = load_raw(d / "tokens.i32", torch.int32, (BATCH, SEQ)).cuda().long()
    targets = load_raw(d / "targets.i32", torch.int32, (BATCH, SEQ)).cuda().long()

    model = QloraRefModel(d)
    # 1. Step-0 gradient parity: loss, dX, and all 14 (dA, dB).
    logits, x0 = model(tokens, return_x0=True)
    loss0 = F.cross_entropy(logits.flatten(0, 1).float(), targets.flatten())
    loss0.backward()

    alien_loss0 = float((d / "alien_loss0.txt").read_text().strip())
    loss0_rel = abs(alien_loss0 - loss0.item()) / max(abs(loss0.item()), 1e-12)
    alien_dx = load_raw(d / "alien_dx.bf16", torch.bfloat16, (BATCH, SEQ, DIM))
    dx_rel = rel_l2(alien_dx, x0.grad)

    max_da_rel = 0.0
    max_db_rel = 0.0
    for l in range(LAYERS):
        blk = model.layers[l]
        for pname, n, k in PROJ_SPECS:
            p = getattr(blk, pname.replace(".", "_"))
            alien_da = load_raw(d / f"alien_da_l{l}.{pname}.f32", torch.float32, (RANK, k))
            alien_db = load_raw(d / f"alien_db_l{l}.{pname}.f32", torch.float32, (n, RANK))
            max_da_rel = max(max_da_rel, rel_l2(alien_da, p.a.grad))
            max_db_rel = max(max_db_rel, rel_l2(alien_db, p.b.grad))

    # 2. 5-step AdamW + clip_grad_norm_(1.0) parity.
    model2 = QloraRefModel(d)
    opt = torch.optim.AdamW(model2.parameters(), lr=LR, betas=(0.9, 0.999), eps=1e-8, weight_decay=WD, fused=True)
    pt_losses = []
    for _ in range(STEPS):
        opt.zero_grad(set_to_none=True)
        logits = model2(tokens)
        loss = F.cross_entropy(logits.flatten(0, 1).float(), targets.flatten())
        loss.backward()
        torch.nn.utils.clip_grad_norm_(model2.parameters(), MAX_NORM)
        opt.step()
        pt_losses.append(loss.item())

    alien_losses = [float(x) for x in (d / "alien_losses.txt").read_text().strip().splitlines()]
    max_loss_rel = max(abs(a - b) / max(abs(b), 1e-12) for a, b in zip(alien_losses, pt_losses))

    max_pa_rel = 0.0
    max_pb_rel = 0.0
    for l in range(LAYERS):
        blk = model2.layers[l]
        for pname, n, k in PROJ_SPECS:
            p = getattr(blk, pname.replace(".", "_"))
            alien_a = load_raw(d / f"alien_pa_l{l}.{pname}.f32", torch.float32, (RANK, k))
            alien_b = load_raw(d / f"alien_pb_l{l}.{pname}.f32", torch.float32, (n, RANK))
            max_pa_rel = max(max_pa_rel, rel_l2(alien_a, p.a.detach()))
            max_pb_rel = max(max_pb_rel, rel_l2(alien_b, p.b.detach()))

    print(f"PYTORCH_VERSION={torch.__version__} TF32=off")
    print(f"STEP0 loss_pt={loss0.item():.6f} loss_alien={alien_loss0:.6f} loss_rel={loss0_rel:.6e}")
    print(f"GRAD_PARITY dx_rel={dx_rel:.6e} max_da_rel={max_da_rel:.6e} max_db_rel={max_db_rel:.6e}")
    print(f"ADAMW_5STEP pt_losses={[round(x, 6) for x in pt_losses]}")
    print(f"ADAMW_5STEP alien_losses={[round(x, 6) for x in alien_losses]}")
    print(f"ADAMW_5STEP max_loss_rel={max_loss_rel:.6e} max_pa_rel={max_pa_rel:.6e} max_pb_rel={max_pb_rel:.6e}")

    assert loss0_rel <= 5e-3, f"step-0 loss rel err too high: {loss0_rel}"
    assert dx_rel <= 2e-2, f"dX rel err too high: {dx_rel}"
    assert max_da_rel <= 2e-2, f"dA rel err too high: {max_da_rel}"
    assert max_db_rel <= 2e-2, f"dB rel err too high: {max_db_rel}"
    assert max_loss_rel <= 5e-3, f"5-step loss rel err too high: {max_loss_rel}"
    assert max_pa_rel <= 2e-2, f"5-step A param rel err too high: {max_pa_rel}"
    assert max_pb_rel <= 2e-2, f"5-step B param rel err too high: {max_pb_rel}"
    assert alien_losses[-1] < alien_losses[0], "loss did not decrease over 5 steps"
    print("QLORA_2L_PYTORCH_PARITY_PASSED")


def main():
    if len(sys.argv) != 3 or sys.argv[1] not in ("prepare", "verify"):
        print("usage: m11_llama3_qlora_ref.py prepare|verify <dir>", file=sys.stderr)
        return 2
    mode, d = sys.argv[1], Path(sys.argv[2])
    if mode == "prepare":
        prepare(d)
    else:
        verify(d)
    return 0


if __name__ == "__main__":
    sys.exit(main())
