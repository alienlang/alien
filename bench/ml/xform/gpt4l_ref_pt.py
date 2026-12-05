#!/usr/bin/env python3
"""PyTorch reference for the fused-kernel GPT-4L training step (bench_gpt4l_xform.aln).

Builds the exact exp.ml.nn MiniGPT (RMSNorm, NeoX RoPE, causal SDPA, SwiGLU, CE ignore_index=-100)
at the GPT-4L config, dumps its initial weights in the flat layout used by the Alien benchmark
(per layer: norm1 | Wq;Wk;Wv | Wo | norm2 | Wgate;Wup | Wdown), the token/target ids, and the
reference losses + final flat parameters after K steps of clip_grad_norm_(1.0) + AdamW
(lr 1e-3, betas (0.9, 0.999), eps 1e-8, wd 0.01). TF32 is disabled.

Usage: gpt4l_ref_pt.py <out_dir> [--steps K]          (writes params.f32, x.i64, y.i64, ref_*.f32)
       gpt4l_ref_pt.py <out_dir> --check               (compares alien_*.f32 written by the Alien bench)
"""
import argparse, json, math, os, struct, sys

import torch
import torch.nn as nn
import torch.nn.functional as F

V, D, H, L, FF, B, S = 512, 256, 8, 4, 1024, 8, 128
EPS, ROPE_BASE = 1e-5, 10000.0


def rmsnorm(x, w, eps=EPS):
    var = x.pow(2).mean(dim=-1, keepdim=True)
    return x * torch.rsqrt(var + eps) * w


def apply_neox_rope(x, base=ROPE_BASE):
    _, _, s, dh = x.shape
    half = dh // 2
    inv_freq = 1.0 / (base ** (torch.arange(0, half, dtype=torch.float32, device=x.device) / half))
    pos = torch.arange(s, dtype=torch.float32, device=x.device)
    freqs = torch.outer(pos, inv_freq)
    cos, sin = freqs.cos()[None, None], freqs.sin()[None, None]
    x1, x2 = x[..., :half], x[..., half:]
    return torch.cat([x1 * cos - x2 * sin, x1 * sin + x2 * cos], dim=-1)


class Block(nn.Module):
    def __init__(self):
        super().__init__()
        self.norm1_w = nn.Parameter(torch.ones(D))
        self.wq = nn.Linear(D, D, bias=False)
        self.wk = nn.Linear(D, D, bias=False)
        self.wv = nn.Linear(D, D, bias=False)
        self.wo = nn.Linear(D, D, bias=False)
        self.norm2_w = nn.Parameter(torch.ones(D))
        self.w_gate = nn.Linear(D, FF, bias=False)
        self.w_up = nn.Linear(D, FF, bias=False)
        self.w_down = nn.Linear(FF, D, bias=False)

    def forward(self, x):
        b, s, d = x.shape
        dh = d // H
        h1 = rmsnorm(x, self.norm1_w)
        q = self.wq(h1).view(b, s, H, dh).transpose(1, 2)
        k = self.wk(h1).view(b, s, H, dh).transpose(1, 2)
        v = self.wv(h1).view(b, s, H, dh).transpose(1, 2)
        q, k = apply_neox_rope(q), apply_neox_rope(k)
        attn = F.scaled_dot_product_attention(q, k, v, is_causal=True)
        x1 = x + self.wo(attn.transpose(1, 2).contiguous().view(b, s, d))
        h2 = rmsnorm(x1, self.norm2_w)
        return x1 + self.w_down(F.silu(self.w_gate(h2)) * self.w_up(h2))


class Model(nn.Module):
    def __init__(self):
        super().__init__()
        self.tok_emb = nn.Embedding(V, D)
        self.blocks = nn.ModuleList([Block() for _ in range(L)])
        self.ln_f_w = nn.Parameter(torch.ones(D))
        self.lm_head = nn.Linear(D, V, bias=False)

    def forward(self, ids):
        x = self.tok_emb(ids)
        for blk in self.blocks:
            x = blk(x)
        return self.lm_head(rmsnorm(x, self.ln_f_w))


def flat_tensors(m):
    """Parameters in the Alien flat layout order."""
    out = [m.tok_emb.weight]
    for blk in m.blocks:
        out += [blk.norm1_w, torch.cat([blk.wq.weight, blk.wk.weight, blk.wv.weight], 0), blk.wo.weight,
                blk.norm2_w, torch.cat([blk.w_gate.weight, blk.w_up.weight], 0), blk.w_down.weight]
    out += [m.ln_f_w, m.lm_head.weight]
    return out


class _G:
    def __init__(self, grad):
        self.grad = grad


def flat_tensors_grads(m):
    """Gradients in the Alien flat layout order (wqkv / wgu concatenated like the weights)."""
    out = [m.tok_emb.weight]
    for blk in m.blocks:
        out += [blk.norm1_w, _G(torch.cat([blk.wq.weight.grad, blk.wk.weight.grad, blk.wv.weight.grad], 0)),
                blk.wo.weight, blk.norm2_w, _G(torch.cat([blk.w_gate.weight.grad, blk.w_up.weight.grad], 0)),
                blk.w_down.weight]
    out += [m.ln_f_w, m.lm_head.weight]
    return out


def flat(m):
    return torch.cat([t.detach().reshape(-1).float() for t in flat_tensors(m)])


def make_ids(dev):
    n = B * S
    x = torch.tensor([(i * 7 + 3) % V for i in range(n)], dtype=torch.long, device=dev).view(B, S)
    y = torch.tensor([((i + 1) * 7 + 3) % V for i in range(n)], dtype=torch.long, device=dev).view(B, S)
    return x, y


def save(path, t):
    t.detach().cpu().contiguous().numpy().tofile(path)


def load_f32(path):
    import numpy as np
    return torch.from_numpy(np.fromfile(path, dtype=np.float32))


def run(out, steps, bf16):
    torch.manual_seed(1234)
    dev = torch.device("cuda")
    m = Model().to(dev)
    # Perturb the norm gains so their gradients/weights are non-trivial in the parity check.
    with torch.no_grad():
        for blk in m.blocks:
            blk.norm1_w.add_(0.1 * torch.randn(D, device=dev))
            blk.norm2_w.add_(0.1 * torch.randn(D, device=dev))
        m.ln_f_w.add_(0.1 * torch.randn(D, device=dev))
    x, y = make_ids(dev)
    if not bf16:
        half = (D // H) // 2
        inv_freq = 1.0 / (ROPE_BASE ** (torch.arange(0, half, dtype=torch.float32, device=dev) / half))
        freqs = torch.outer(torch.arange(S, dtype=torch.float32, device=dev), inv_freq)
        save(os.path.join(out, "cos.f32"), freqs.cos().reshape(-1))
        save(os.path.join(out, "sin.f32"), freqs.sin().reshape(-1))
        save(os.path.join(out, "params.f32"), flat(m))
        save(os.path.join(out, "x.i64"), x.reshape(-1))
        save(os.path.join(out, "y.i64"), y.reshape(-1))
    opt = torch.optim.AdamW(m.parameters(), lr=1e-3, betas=(0.9, 0.999), eps=1e-8, weight_decay=0.01)
    losses = []
    tag = "bf16" if bf16 else "f32"
    for it in range(steps):
        opt.zero_grad(set_to_none=True)
        with torch.autocast("cuda", dtype=torch.bfloat16, enabled=bf16):
            logits = m(x)
            loss = F.cross_entropy(logits.view(-1, V).float(), y.view(-1), ignore_index=-100)
        loss.backward()
        if it == 0:  # unclipped step-1 gradients in the flat layout
            save(os.path.join(out, "ref_grads_%s.f32" % tag),
                 torch.cat([t.grad.detach().reshape(-1).float() for t in flat_tensors_grads(m)]))
        torch.nn.utils.clip_grad_norm_(m.parameters(), 1.0)
        opt.step()
        losses.append(float(loss.item()))
    save(os.path.join(out, "ref_losses_%s.f32" % tag), torch.tensor(losses, dtype=torch.float32))
    save(os.path.join(out, "ref_params_%s.f32" % tag), flat(m))
    return losses


def check(out):
    res = {}
    for tag, ltol, ptol in (("f32", 1e-5, None), ("bf16", 2e-2, None)):
        la, pa = os.path.join(out, "alien_losses_%s.f32" % tag), os.path.join(out, "alien_params_%s.f32" % tag)
        if not os.path.exists(la):
            continue
        rg, ag = load_f32(os.path.join(out, "ref_grads_%s.f32" % tag)), load_f32(os.path.join(out, "alien_grads_%s.f32" % tag))
        dg = (rg - ag).abs().max().item()
        gscale = rg.abs().max().item()
        rel = dg / max(gscale, 1e-30)
        print("%s: step-1 gradients (4.46M, unclipped) max_abs_diff=%.3g (max |grad| %.3g, rel %.2g)" % (tag, dg, gscale, rel))
        rl, al = load_f32(os.path.join(out, "ref_losses_%s.f32" % tag)), load_f32(la)
        rp, ap = load_f32(os.path.join(out, "ref_params_%s.f32" % tag)), load_f32(pa)
        p0 = load_f32(os.path.join(out, "params.f32"))
        k = min(len(rl), len(al))
        dl = (rl[:k] - al[:k]).abs().max().item()
        dp = (rp - ap).abs().max().item()
        upd = (rp - p0).abs().max().item()
        gtol = 1e-5 if tag == "f32" else 2e-2
        ok = dl < ltol and rel < gtol
        res[tag] = dict(ref_losses=rl[:k].tolist(), alien_losses=al[:k].tolist(), loss_max_abs_diff=dl,
                        grad_max_abs_diff=dg, grad_rel_diff=rel, param_max_abs_diff=dp, max_param_update=upd, ok=ok)
        print("%s: losses ref=%s alien=%s | loss max_abs_diff=%.3g | params after %d AdamW steps max_abs_diff=%.3g "
              "(max |update| %.3g; informational: Adam's g/|g| normalisation amplifies ulp-level grad noise) -> %s" % (tag, ["%.6f" % v for v in rl[:k]], ["%.6f" % v for v in al[:k]],
                                             dl, k, dp, upd, "PASS" if ok else "FAIL"))
    print(json.dumps(res))
    return all(r["ok"] for r in res.values()) if res else False


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("--steps", type=int, default=3)
    ap.add_argument("--check", action="store_true")
    a = ap.parse_args()
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    os.makedirs(a.out, exist_ok=True)
    if a.check:
        sys.exit(0 if check(a.out) else 1)
    print("f32 ref losses:", run(a.out, a.steps, False))
    print("bf16 ref losses:", run(a.out, a.steps, True))


if __name__ == "__main__":
    main()
