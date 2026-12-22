#!/usr/bin/env python3
"""PyTorch rival baseline worker for AlienVLM dual-arch paired ABBA benchmarks."""
import gc, hashlib, json, math, os, sys, time
import torch
import torch.nn.functional as F

MASK32 = 0xFFFFFFFF
QWEN_MEAN = (0.48145466, 0.4578275, 0.40821073)
QWEN_STD = (0.26862954, 0.26130258, 0.27577711)
WL_SPECS = {
    "W1_448x448": ("qwen", 448, 448, 1, 284, [(3, 256)], 5001, 5011),
    "W2_1024x1024": ("qwen", 1036, 1036, 1, 1397, [(3, 1369)], 5002, 5012),
    "W3_1024x1536": ("qwen", 1036, 1540, 1, 2063, [(3, 2035)], 5003, 5013),
    "W4_4x448": ("qwen", 448, 448, 4, 1064, [(3, 256), (265, 256), (527, 256), (789, 256)], 5004, 5014),
    "W5_Qwen_B8_ViT": ("qwen_vit", 448, 448, 8, 0, [], 5005, 0),
    "W6_SigLIP_B1": ("siglip", 384, 384, 1, 0, [], 5006, 0),
    "W6_SigLIP_B16": ("siglip", 384, 384, 16, 0, [], 5007, 0),
}


def sanitize_ver(v: str) -> str:
    return v.split("+", 1)[0] if v else "unknown"


def fmix32_s(x: int) -> int:
    x = (((x ^ (x >> 16)) & MASK32) * 0x85EBCA6B) & MASK32
    x = (((x ^ (x >> 13)) & MASK32) * 0xC2B2AE35) & MASK32
    return (x ^ (x >> 16)) & MASK32


def fmix32_t(x: torch.Tensor) -> torch.Tensor:
    for shift, mult in ((16, 0x85EBCA6B), (13, 0xC2B2AE35)):
        a = (x ^ (x >> shift)) & MASK32
        x = (((a & 0xFFFF) * mult) + (((((a >> 16) & 0xFFFF) * mult) & 0xFFFF) << 16)) & MASK32
    return (x ^ (x >> 16)) & MASK32


def init_bf16_2d(tid: int, rows: int, cols: int, base: float, exp2: int, dev: torch.device) -> torch.Tensor:
    total, out = rows * cols, torch.empty(rows * cols, dtype=torch.bfloat16, device=dev)
    k0, k1, scale, chunk = fmix32_s(tid & MASK32), fmix32_s((tid ^ 0x9E3779B9) & MASK32), math.ldexp(1.0, exp2), 4 * 1024 * 1024
    for off in range(0, total, chunk):
        n = min(chunk, total - off)
        idx = torch.arange(off, off + n, dtype=torch.int64, device=dev)
        h = fmix32_t((fmix32_t((idx ^ k1) & MASK32) ^ k0) & MASK32)
        b16 = ((((h >> 16) - 32768).to(torch.float32) * scale) + base).to(torch.bfloat16)
        b16.view(torch.int16).masked_fill_(b16.view(torch.int16) == -32768, 0)
        out[off : off + n] = b16
    return out.view(rows, cols) if rows > 1 else out.view(cols)


def init_rgb8(tid: int, n_bytes: int, dev: torch.device) -> torch.Tensor:
    k0, k1 = fmix32_s(tid & MASK32), fmix32_s((tid ^ 0x9E3779B9) & MASK32)
    idx = torch.arange(n_bytes, dtype=torch.int64, device=dev)
    return (fmix32_t((fmix32_t((idx ^ k1) & MASK32) ^ k0) & MASK32) >> 24).to(torch.uint8)


def init_prompt_ids(prompt_id: int, seq_len: int, vis_runs: list, dev: torch.device) -> torch.Tensor:
    k0, k1 = fmix32_s(prompt_id & MASK32), fmix32_s((prompt_id ^ 0x9E3779B9) & MASK32)
    ids = [100 + (fmix32_s((fmix32_s((p ^ k1) & MASK32) ^ k0) & MASK32) % 30000) for p in range(seq_len)]
    for st, cnt in vis_runs:
        ids[st : st + cnt] = [151655] * cnt
    return torch.tensor(ids, dtype=torch.int64, device=dev)


def sha256_tensors(tensors: list) -> str:
    h, step = hashlib.sha256(), 32 * 1024 * 1024
    for t in tensors:
        flat = t.contiguous().view(torch.uint8).view(-1)
        for off in range(0, flat.numel(), step):
            h.update(flat[off : off + step].cpu().numpy().tobytes())
    return h.hexdigest()


def rmsnorm(x: torch.Tensor, w: torch.Tensor, eps: float = 1e-6) -> torch.Tensor:
    xf = x.float()
    return (xf * torch.rsqrt(xf.pow(2).mean(dim=-1, keepdim=True) + eps) * w.float()).to(torch.bfloat16)


def apply_rope_half(x: torch.Tensor, cos: torch.Tensor, sin: torch.Tensor) -> torch.Tensor:
    half = x.shape[-1] // 2
    x0, x1, c, s = x[..., :half].float(), x[..., half:].float(), cos.unsqueeze(-2), sin.unsqueeze(-2)
    return torch.cat((x0 * c - x1 * s, x1 * c + x0 * s), dim=-1).to(torch.bfloat16)


def build_vit_plan(H: int, W: int, ni: int, dev: torch.device):
    hp, wp = H // 14, W // 14
    hm, wm, n_per = hp // 2, wp // 2, hp * wp
    perm, m_order, win_sizes = [], [], []
    for im in range(ni):
        bp, bm = im * n_per, im * hm * wm
        for wy in range(0, hm, 4):
            for wx in range(0, wm, 4):
                mh, mw = min(4, hm - wy), min(4, wm - wx)
                win_sizes.append(mh * mw * 4)
                for r in range(wy, wy + mh):
                    for c in range(wx, wx + mw):
                        m_order.append(bm + r * wm + c)
                        for dy in (0, 1):
                            for dx in (0, 1):
                                perm.append(bp + (r * 2 + dy) * wp + (c * 2 + dx))
    inv_list = [0] * len(m_order)
    for new_i, old_i in enumerate(m_order):
        inv_list[old_i] = new_i
    freqs = 10000.0 ** (-torch.arange(0, 40, 2, dtype=torch.float32, device=dev) / 40.0)
    ys = torch.tensor([(p % n_per) // wp for p in perm], dtype=torch.float32, device=dev)
    xs = torch.tensor([(p % n_per) % wp for p in perm], dtype=torch.float32, device=dev)
    ang = torch.cat((ys[:, None] * freqs[None, :], xs[:, None] * freqs[None, :]), dim=-1)
    buckets, off = {}, 0
    for ws in win_sizes:
        buckets.setdefault(ws, []).append(off)
        off += ws
    bspecs = [(ws, len(os_), torch.tensor([o + j for o in os_ for j in range(ws)], dtype=torch.int64, device=dev))
              for ws, os_ in sorted(buckets.items())]
    return {"perm": torch.tensor(perm, dtype=torch.int64, device=dev),
            "inv_m": torch.tensor(inv_list, dtype=torch.int64, device=dev),
            "cos": torch.cos(ang), "sin": torch.sin(ang), "buckets": bspecs, "ni": ni, "n_per": n_per, "H": H, "W": W}


def build_mrope_3d(seq_len: int, H: int, W: int, vis_runs: list, dev: torch.device):
    hm, wm = (H // 14) // 2, (W // 14) // 2
    pos3, vmap, p_cur, i = torch.zeros((seq_len, 3), dtype=torch.int64), {st: cnt for st, cnt in vis_runs}, 0, 0
    while i < seq_len:
        if i in vmap:
            cnt = vmap[i]
            for k in range(cnt):
                pos3[i + k, 0], pos3[i + k, 1], pos3[i + k, 2] = p_cur, p_cur + k // wm, p_cur + k % wm
            p_cur += max(hm, wm)
            i += cnt
        else:
            pos3[i, :] = p_cur
            p_cur += 1
            i += 1
    p3d, freqs = pos3.to(dev), 1000000.0 ** (-torch.arange(0, 128, 2, dtype=torch.float32, device=dev) / 128.0)
    ang = torch.cat((p3d[:, 0:1].float() * freqs[:16], p3d[:, 1:2].float() * freqs[16:40], p3d[:, 2:3].float() * freqs[40:64]), dim=-1)
    dec_ang = torch.arange(int(pos3.max().item()) + 1, int(pos3.max().item()) + 65, dtype=torch.float32, device=dev)[:, None] * freqs[None, :]
    return pos3, torch.cos(ang), torch.sin(ang), torch.cos(dec_ang), torch.sin(dec_ang)


def detect_sdpa_backend() -> str:
    return "+".join(n for n, f in (
        ("flash", torch.backends.cuda.flash_sdp_enabled), ("mem_efficient", torch.backends.cuda.mem_efficient_sdp_enabled),
        ("cudnn", torch.backends.cuda.cudnn_sdp_enabled), ("math", torch.backends.cuda.math_sdp_enabled)) if f()) or "none"


def measure_cg_replays(run_once) -> int:
    orig, cnt = torch.cuda.CUDAGraph.replay, [0]

    def wrapped(self, *a, **kw):
        cnt[0] += 1
        return orig(self, *a, **kw)

    torch.cuda.CUDAGraph.replay = wrapped
    try:
        run_once()
    finally:
        torch.cuda.CUDAGraph.replay = orig
    return cnt[0]


class QwenVLM:
    def __init__(self, dev: torch.device):
        self.dev = dev
        self.patch_w = init_bf16_2d(1000, 1280, 1176, 0.0, -21, dev)
        self.vit = [tuple(init_bf16_2d(1024 + l * 16 + j, r, c, b0, e2, dev) for j, r, c, b0, e2 in (
            (0, 1, 1280, 1.0, -21), (1, 3840, 1280, 0.0, -21), (2, 1, 3840, 0.0, -20),
            (3, 1280, 1280, 0.0, -21), (4, 1, 1280, 0.0, -20), (5, 1, 1280, 1.0, -21),
            (6, 3420, 1280, 0.0, -21), (7, 1, 3420, 0.0, -20), (8, 3420, 1280, 0.0, -21),
            (9, 1, 3420, 0.0, -20), (10, 1280, 3420, 0.0, -21), (11, 1, 1280, 0.0, -20))) for l in range(32)]
        self.m_ln, self.m_fc1_w = init_bf16_2d(2000, 1, 1280, 1.0, -21, dev), init_bf16_2d(2001, 5120, 5120, 0.0, -21, dev)
        self.m_fc1_b, self.m_fc2_w = init_bf16_2d(2002, 1, 5120, 0.0, -20, dev), init_bf16_2d(2003, 3584, 5120, 0.0, -21, dev)
        self.m_fc2_b, self.embed = init_bf16_2d(2004, 1, 3584, 0.0, -20, dev), init_bf16_2d(3000, 152064, 3584, 0.0, -20, dev)
        self.fnorm, self.lm_head = init_bf16_2d(3001, 1, 3584, 1.0, -21, dev), init_bf16_2d(3007, 152064, 3584, 0.0, -21, dev)
        self.llm = [tuple(init_bf16_2d(3024 + l * 16 + j, r, c, b0, e2, dev) for j, r, c, b0, e2 in (
            (0, 1, 3584, 1.0, -21), (1, 4608, 3584, 0.0, -21), (2, 1, 4608, 0.0, -20), (3, 3584, 3584, 0.0, -21),
            (4, 1, 3584, 1.0, -21), (5, 18944, 3584, 0.0, -21), (6, 18944, 3584, 0.0, -21), (7, 3584, 18944, 0.0, -21))) for l in range(28)]
        self.mean = torch.tensor(QWEN_MEAN, dtype=torch.float32, device=dev).view(1, 1, 1, 3)
        self.inv_std = (1.0 / torch.tensor(QWEN_STD, dtype=torch.float32, device=dev)).view(1, 1, 1, 3)

    def digest(self) -> str:
        ts = [self.patch_w, self.m_ln, self.m_fc1_w, self.m_fc1_b, self.m_fc2_w, self.m_fc2_b, self.embed, self.fnorm, self.lm_head]
        for l in range(32):
            ts.extend(self.vit[l])
        for l in range(28):
            ts.extend(self.llm[l])
        return sha256_tensors(ts)

    def patchify(self, rgb: torch.Tensor, plan: dict) -> torch.Tensor:
        ni, H, W, n_per = plan["ni"], plan["H"], plan["W"], plan["n_per"]
        hp, wp = H // 14, W // 14
        x = (rgb.view(ni, H, W, 3).float() * (1.0 / 255.0) - self.mean) * self.inv_std
        x = x.permute(0, 3, 1, 2).reshape(ni, 3, hp, 14, wp, 14).permute(0, 2, 4, 1, 3, 5)
        return x.unsqueeze(4).expand(ni, hp, wp, 3, 2, 14, 14).reshape(ni * n_per, 1176).to(torch.bfloat16)

    def run_vit(self, rgb: torch.Tensor, plan: dict) -> torch.Tensor:
        ni, n_per = plan["ni"], plan["n_per"]
        x = F.linear(self.patchify(rgb, plan), self.patch_w).index_select(0, plan["perm"])
        cos, sin, buckets = plan["cos"], plan["sin"], plan["buckets"]
        for l, (n1, qkv_w, qkv_b, ow, ob, n2, gw, gb, uw, ub, dw, db) in enumerate(self.vit):
            qkv = F.linear(rmsnorm(x, n1), qkv_w, qkv_b).view(-1, 3, 16, 80)
            q, k, v = apply_rope_half(qkv[:, 0], cos, sin), apply_rope_half(qkv[:, 1], cos, sin), qkv[:, 2]
            if l in (7, 15, 23, 31):
                ao = F.scaled_dot_product_attention(q.view(ni, n_per, 16, 80).transpose(1, 2), k.view(ni, n_per, 16, 80).transpose(1, 2),
                                                    v.view(ni, n_per, 16, 80).transpose(1, 2), is_causal=False).transpose(1, 2).reshape(-1, 1280)
            else:
                ao = torch.empty((x.shape[0], 1280), dtype=torch.bfloat16, device=self.dev)
                for ws, nw, idx in buckets:
                    ob_t = F.scaled_dot_product_attention(q.index_select(0, idx).view(nw, ws, 16, 80).transpose(1, 2),
                                                          k.index_select(0, idx).view(nw, ws, 16, 80).transpose(1, 2),
                                                          v.index_select(0, idx).view(nw, ws, 16, 80).transpose(1, 2), is_causal=False)
                    ao.index_copy_(0, idx, ob_t.transpose(1, 2).reshape(nw * ws, 1280))
            x = x + F.linear(ao, ow, ob)
            h2 = rmsnorm(x, n2)
            x = x + F.linear(F.silu(F.linear(h2, gw, gb)) * F.linear(h2, uw, ub), dw, db)
        m = rmsnorm(x, self.m_ln).view(-1, 5120)
        return F.linear(F.gelu(F.linear(m, self.m_fc1_w, self.m_fc1_b)), self.m_fc2_w, self.m_fc2_b).index_select(0, plan["inv_m"])

    def run_prefill(self, vis: torch.Tensor, pids: torch.Tensor, vidx: torch.Tensor, cos: torch.Tensor, sin: torch.Tensor, kv_k: torch.Tensor, kv_v: torch.Tensor):
        x, S = F.embedding(pids, self.embed).index_copy(0, vidx, vis), pids.shape[0]
        for l, (n1, qkv_w, qkv_b, ow, n2, gw, uw, dw) in enumerate(self.llm):
            qkv = F.linear(rmsnorm(x, n1), qkv_w, qkv_b)
            q = apply_rope_half(qkv[:, :3584].view(S, 28, 128), cos, sin)
            k, v = apply_rope_half(qkv[:, 3584:4096].view(S, 4, 128), cos, sin), qkv[:, 4096:].view(S, 4, 128)
            kv_k[l, 0, :, :S, :].copy_(k.transpose(0, 1))
            kv_v[l, 0, :, :S, :].copy_(v.transpose(0, 1))
            ao = F.scaled_dot_product_attention(q.transpose(0, 1).unsqueeze(0), k.transpose(0, 1).unsqueeze(0), v.transpose(0, 1).unsqueeze(0),
                                                is_causal=True, enable_gqa=True).squeeze(0).transpose(0, 1).reshape(S, 3584)
            x = x + F.linear(ao, ow)
            h2 = rmsnorm(x, n2)
            x = x + F.linear(F.silu(F.linear(h2, gw)) * F.linear(h2, uw), dw)
        last_h = rmsnorm(x[-1:], self.fnorm)
        logits = F.linear(last_h, self.lm_head).squeeze(0)
        return torch.argmax(logits), logits, last_h

    def decode_step(self, tok_id: torch.Tensor, pos_idx: torch.Tensor, cos_t: torch.Tensor, sin_t: torch.Tensor,
                    attn_mask: torch.Tensor, kv_k: torch.Tensor, kv_v: torch.Tensor, live_len: int = 0) -> torch.Tensor:
        x = F.embedding(tok_id, self.embed)
        for l, (n1, qkv_w, qkv_b, ow, n2, gw, uw, dw) in enumerate(self.llm):
            qkv = F.linear(rmsnorm(x, n1), qkv_w, qkv_b)
            q = apply_rope_half(qkv[:, :3584].view(1, 28, 128), cos_t, sin_t)
            k, v = apply_rope_half(qkv[:, 3584:4096].view(1, 4, 128), cos_t, sin_t), qkv[:, 4096:].view(1, 4, 128)
            kv_k[l].index_copy_(2, pos_idx, k.transpose(0, 1).unsqueeze(0))
            kv_v[l].index_copy_(2, pos_idx, v.transpose(0, 1).unsqueeze(0))
            if live_len > 0:
                ao = F.scaled_dot_product_attention(q.transpose(0, 1).unsqueeze(0), kv_k[l, :, :, :live_len, :], kv_v[l, :, :, :live_len, :], enable_gqa=True)
            else:
                ao = F.scaled_dot_product_attention(q.transpose(0, 1).unsqueeze(0), kv_k[l], kv_v[l], attn_mask=attn_mask, enable_gqa=True)
            x = x + F.linear(ao.squeeze(0).transpose(0, 1).reshape(1, 3584), ow)
            h2 = rmsnorm(x, n2)
            x = x + F.linear(F.silu(F.linear(h2, gw)) * F.linear(h2, uw), dw)
        return F.linear(rmsnorm(x, self.fnorm), self.lm_head).squeeze(0)


class SigLIPModel:
    def __init__(self, dev: torch.device):
        self.dev = dev
        for nm, tid, r, c, b0, e2 in (
            ("patch_w", 4000, 1152, 588, 0.0, -21), ("patch_b", 4001, 1, 1152, 0.0, -20), ("pos_emb", 4002, 729, 1152, 0.0, -20),
            ("post_ln_w", 4003, 1, 1152, 1.0, -21), ("post_ln_b", 4004, 1, 1152, 0.0, -20), ("probe", 4005, 1, 1152, 0.0, -20),
            ("mq_w", 4006, 1152, 1152, 0.0, -21), ("mq_b", 4007, 1, 1152, 0.0, -20), ("mk_w", 4008, 1152, 1152, 0.0, -21),
            ("mk_b", 4009, 1, 1152, 0.0, -20), ("mv_w", 4010, 1152, 1152, 0.0, -21), ("mv_b", 4011, 1, 1152, 0.0, -20),
            ("mo_w", 4012, 1152, 1152, 0.0, -21), ("mo_b", 4013, 1, 1152, 0.0, -20), ("mln_w", 4014, 1, 1152, 1.0, -21),
            ("mln_b", 4015, 1, 1152, 0.0, -20), ("mf1_w", 4016, 4304, 1152, 0.0, -21), ("mf1_b", 4017, 1, 4304, 0.0, -20),
            ("mf2_w", 4018, 1152, 4304, 0.0, -21), ("mf2_b", 4019, 1, 1152, 0.0, -20)):
            setattr(self, nm, init_bf16_2d(tid, r, c, b0, e2, dev))
        self.layers = [tuple(init_bf16_2d(4032 + l * 16 + j, r, c, b0, e2, dev) for j, r, c, b0, e2 in (
            (0, 1, 1152, 1.0, -21), (1, 1, 1152, 0.0, -20), (2, 3456, 1152, 0.0, -21), (3, 1, 3456, 0.0, -20),
            (4, 1152, 1152, 0.0, -21), (5, 1, 1152, 0.0, -20), (6, 1, 1152, 1.0, -21), (7, 1, 1152, 0.0, -20),
            (8, 4304, 1152, 0.0, -21), (9, 1, 4304, 0.0, -20), (10, 1152, 4304, 0.0, -21), (11, 1, 1152, 0.0, -20))) for l in range(27)]

    def digest(self) -> str:
        ts = [getattr(self, nm) for nm in ("patch_w", "patch_b", "pos_emb", "post_ln_w", "post_ln_b", "probe", "mq_w", "mq_b", "mk_w",
              "mk_b", "mv_w", "mv_b", "mo_w", "mo_b", "mln_w", "mln_b", "mf1_w", "mf1_b", "mf2_w", "mf2_b")]
        for l in range(27):
            ts.extend(self.layers[l])
        return sha256_tensors(ts)

    def forward(self, rgb: torch.Tensor, B: int) -> torch.Tensor:
        x = (rgb.view(B, 384, 384, 3).float() * (2.0 / 255.0) - 1.0).permute(0, 3, 1, 2)[:, :, :378, :378]
        x = F.linear(x.reshape(B, 3, 27, 14, 27, 14).permute(0, 2, 4, 1, 3, 5).reshape(B, 729, 588).to(torch.bfloat16), self.patch_w, self.patch_b) + self.pos_emb
        for l1w, l1b, qkv_w, qkv_b, ow, ob, l2w, l2b, f1w, f1b, f2w, f2b in self.layers:
            qkv = F.linear(F.layer_norm(x, (1152,), l1w, l1b, 1e-6), qkv_w, qkv_b).view(B, 729, 3, 16, 72)
            ao = F.scaled_dot_product_attention(qkv[:, :, 0].transpose(1, 2), qkv[:, :, 1].transpose(1, 2), qkv[:, :, 2].transpose(1, 2), is_causal=False).transpose(1, 2).reshape(B, 729, 1152)
            x = x + F.linear(ao, ow, ob)
            h2 = F.layer_norm(x, (1152,), l2w, l2b, 1e-6)
            x = x + F.linear(F.gelu(F.linear(h2, f1w, f1b), approximate="tanh"), f2w, f2b)
        x = F.layer_norm(x, (1152,), self.post_ln_w, self.post_ln_b, 1e-6)
        q = F.linear(self.probe.view(1, 1, 1152).expand(B, 1, 1152), self.mq_w, self.mq_b).view(B, 1, 16, 72).transpose(1, 2)
        k, v = F.linear(x, self.mk_w, self.mk_b).view(B, 729, 16, 72).transpose(1, 2), F.linear(x, self.mv_w, self.mv_b).view(B, 729, 16, 72).transpose(1, 2)
        h_pool = F.linear(F.scaled_dot_product_attention(q, k, v, is_causal=False).transpose(1, 2).reshape(B, 1152), self.mo_w, self.mo_b)
        return h_pool + F.linear(F.gelu(F.linear(F.layer_norm(h_pool, (1152,), self.mln_w, self.mln_b, 1e-6), self.mf1_w, self.mf1_b), approximate="tanh"), self.mf2_w, self.mf2_b)


def capture_decode_cg(dec_fn, st: dict):
    with torch.no_grad():
        for _ in range(3):
            _ = dec_fn(st["tok_buf"], st["pos_cur"], st["cos_cur"], st["sin_cur"], st["mask_cur"], st["kv_k"], st["kv_v"])
        torch.cuda.synchronize()
        g = torch.cuda.CUDAGraph()
        with torch.cuda.graph(g):
            lg_out = dec_fn(st["tok_buf"], st["pos_cur"], st["cos_cur"], st["sin_cur"], st["mask_cur"], st["kv_k"], st["kv_v"])
            nxt_out = torch.argmax(lg_out)
        torch.cuda.synchronize()
    return g, lg_out, nxt_out


def run_qwen_e2e(st: dict, vit_fn, pre_fn, dec_obj, return_logits: bool = False):
    st["kv_k"].zero_()
    st["kv_v"].zero_()
    torch.cuda.synchronize()
    t0 = time.perf_counter()
    if hasattr(torch, "compiler") and hasattr(torch.compiler, "cudagraph_mark_step_begin"):
        torch.compiler.cudagraph_mark_step_begin()
    vis = vit_fn(st["rgb"])
    if hasattr(torch, "compiler") and hasattr(torch.compiler, "cudagraph_mark_step_begin"):
        torch.compiler.cudagraph_mark_step_begin()
    tok0, lg0, last_h = pre_fn(vis)
    torch.cuda.synchronize()
    t1 = time.perf_counter()
    st["tok_buf"].copy_(tok0.view(1))
    st["tok_out"][0].copy_(tok0)
    tf_all = torch.empty((63, 152064), dtype=torch.bfloat16, device="cpu") if return_logits else None
    is_cg = isinstance(dec_obj, tuple)
    for s in range(63):
        if is_cg:
            g, lg_out, nxt_out = dec_obj
            st["pos_cur"].copy_(st["pos_t"][s])
            st["cos_cur"].copy_(st["cos_d"][s : s + 1])
            st["sin_cur"].copy_(st["sin_d"][s : s + 1])
            st["mask_cur"].copy_(st["masks"][s])
            g.replay()
            if tf_all is not None:
                tf_all[s].copy_(lg_out, non_blocking=False)
            st["tok_buf"].copy_(nxt_out.view(1))
            st["tok_out"][s + 1].copy_(nxt_out)
        else:
            lg = dec_obj(st["tok_buf"], st["pos_t"][s], st["cos_d"][s : s + 1], st["sin_d"][s : s + 1], st["masks"][s], st["kv_k"], st["kv_v"])
            if tf_all is not None:
                tf_all[s].copy_(lg, non_blocking=False)
            nxt = torch.argmax(lg)
            st["tok_buf"].copy_(nxt.view(1))
            st["tok_out"][s + 1].copy_(nxt)
    torch.cuda.synchronize()
    t2 = time.perf_counter()
    return (t1 - t0) * 1000.0, (t2 - t1) * 1000.0, (t2 - t0) * 1000.0, st["tok_out"].tolist(), vis, lg0, last_h, tf_all


def build_compiled(kind: str, cmode: str, qwen, siglip, st: dict):
    torch._dynamo.reset()
    torch._dynamo.utils.counters.clear()
    if kind == "qwen":
        pl, pids, vidx, cp, sp, kk, kv = st["plan"], st["prompt_ids"], st["vis_idx"], st["cos_p"], st["sin_p"], st["kv_k"], st["kv_v"]
        vit_fn = torch.compile(lambda r: qwen.run_vit(r, pl), mode=cmode, fullgraph=True)
        pre_fn = torch.compile(lambda v: qwen.run_prefill(v, pids, vidx, cp, sp, kk, kv), mode=cmode, fullgraph=True)
        dec_mode = "max-autotune-no-cudagraphs" if cmode == "max-autotune" else "default"
        dec_fn = torch.compile(qwen.decode_step, mode=dec_mode, fullgraph=True)
        return (vit_fn, pre_fn, capture_decode_cg(dec_fn, st))
    pl_or_ni = st["plan"] if kind == "qwen_vit" else st["ni"]
    raw_fn = (lambda r: qwen.run_vit(r, pl_or_ni)) if kind == "qwen_vit" else (lambda r: siglip.forward(r, pl_or_ni))
    return torch.compile(raw_fn, mode=cmode, fullgraph=True)


def verify_kv_mask(qwen: QwenVLM, st: dict, dec_obj=None) -> bool:
    sl, obj = st["seq_len"], (dec_obj if dec_obj is not None else qwen.decode_step)
    def run_one():
        if isinstance(obj, tuple):
            g, lg_out, _ = obj
            st["pos_cur"].copy_(st["pos_t"][0]); st["cos_cur"].copy_(st["cos_d"][0:1])
            st["sin_cur"].copy_(st["sin_d"][0:1]); st["mask_cur"].copy_(st["masks"][0])
            g.replay(); torch.cuda.synchronize(); return lg_out.float().clone()
        return obj(st["tok_buf"], st["pos_t"][0], st["cos_d"][0:1], st["sin_d"][0:1], st["masks"][0], st["kv_k"], st["kv_v"]).float().clone()
    with torch.no_grad():
        vis0 = qwen.run_vit(st["rgb"], st["plan"])
        tok0, _, _ = qwen.run_prefill(vis0, st["prompt_ids"], st["vis_idx"], st["cos_p"], st["sin_p"], st["kv_k"], st["kv_v"])
        st["tok_buf"].copy_(tok0.view(1)); st["kv_k"][:, :, :, sl + 1 :, :].zero_(); st["kv_v"][:, :, :, sl + 1 :, :].zero_()
        l_sl = qwen.decode_step(st["tok_buf"], st["pos_t"][0], st["cos_d"][0:1], st["sin_d"][0:1], st["masks"][0], st["kv_k"], st["kv_v"], live_len=sl + 1).float().clone()
        l_cl = run_one()
        st["kv_k"][:, :, :, sl + 1 :, :].fill_(1e4); st["kv_v"][:, :, :, sl + 1 :, :].fill_(1e4)
        l_po = run_one()
        q0 = st["kv_k"][0, :, :1, :1, :].expand(1, 28, 1, 128)
        a_sl = F.scaled_dot_product_attention(q0, st["kv_k"][0, :, :, : sl + 1, :], st["kv_v"][0, :, :, : sl + 1, :], enable_gqa=True).float()
        a_po = F.scaled_dot_product_attention(q0, st["kv_k"][0], st["kv_v"][0], attn_mask=st["masks"][0], enable_gqa=True).float()
        st["kv_k"][:, :, :, sl + 1 :, :].zero_(); st["kv_v"][:, :, :, sl + 1 :, :].zero_()
        c1, cs = float(F.cosine_similarity(a_po.reshape(1, -1), a_sl.reshape(1, -1)).item()), float(F.cosine_similarity(l_po.unsqueeze(0), l_sl.unsqueeze(0)).item())
        return bool(torch.isfinite(l_po).all().item() and (l_po - l_cl).abs().max().item() == 0.0 and c1 >= 0.99999 and (a_po - a_sl).abs().max().item() <= 0.01 and cs >= 0.9995 and (l_po - l_sl).abs().max().item() <= 0.1)


def upd_peaks(dev, peaks: list) -> None:
    peaks[0] = max(peaks[0], int(torch.cuda.max_memory_reserved(dev)))
    peaks[1] = max(peaks[1], int(torch.cuda.max_memory_allocated(dev)))


def handle_prep_wl(req: dict, dev, qwen, siglip, state: dict, sdpa: str, peaks: list) -> dict:
    wl, want_c = req["wl"], bool(req.get("compile", False))
    upd_peaks(dev, peaks)
    state.clear(); torch._dynamo.reset(); gc.collect(); torch.cuda.empty_cache(); torch.cuda.reset_peak_memory_stats(dev)
    kind, H, W, ni, sl, vruns, rgb_id, pr_id = WL_SPECS[wl]
    rgb = init_rgb8(rgb_id, ni * H * W * 3, dev)
    st = {"wl": wl, "kind": kind, "H": H, "W": W, "ni": ni, "rgb": rgb, "seq_len": sl, "fixture_digest": sha256_tensors([rgb])}
    if kind in ("qwen", "qwen_vit"):
        st["plan"] = build_vit_plan(H, W, ni, dev)
    if kind == "qwen":
        st["prompt_ids"] = init_prompt_ids(pr_id, sl, vruns, dev)
        st["vis_idx"] = torch.tensor([j for s0, c in vruns for j in range(s0, s0 + c)], dtype=torch.int64, device=dev)
        pos3, c_p, s_p, c_d, s_d = build_mrope_3d(sl, H, W, vruns, dev)
        kv_cap = ((sl + 63 + 15) // 16) * 16
        st.update({
            "pos3": pos3, "cos_p": c_p, "sin_p": s_p, "cos_d": c_d, "sin_d": s_d, "kv_cap": kv_cap,
            "fixture_digest": sha256_tensors([rgb, st["prompt_ids"].to(torch.int32), pos3.to(torch.int32).to(dev)]),
            "kv_k": torch.zeros((28, 1, 4, kv_cap, 128), dtype=torch.bfloat16, device=dev),
            "kv_v": torch.zeros((28, 1, 4, kv_cap, 128), dtype=torch.bfloat16, device=dev),
            "pos_t": [torch.tensor([sl + s], dtype=torch.int64, device=dev) for s in range(63)],
            "pos_cur": torch.tensor([sl], dtype=torch.int64, device=dev),
            "cos_cur": c_d[0:1].clone(), "sin_cur": s_d[0:1].clone(),
            "mask_cur": (torch.arange(kv_cap, device=dev) <= sl).view(1, 1, 1, kv_cap),
            "tok_buf": torch.zeros((1,), dtype=torch.int64, device=dev),
            "tok_out": torch.zeros((64,), dtype=torch.int64, device=dev),
            "masks": [(torch.arange(kv_cap, device=dev) <= (sl + s)).view(1, 1, 1, kv_cap) for s in range(63)],
        })
        st["mask_ok"] = verify_kv_mask(qwen, st)
    probe_ms, best_mode, c_valid, gbreaks, cg_delta, cached = {}, "none", False, -1, 0, {}
    if want_c:
        for cmode in ("reduce-overhead", "max-autotune"):
            try:
                fns = build_compiled(kind, cmode, qwen, siglip, st)
                with torch.no_grad():
                    if kind == "qwen":
                        for _ in range(2):
                            run_qwen_e2e(st, *fns)
                        probe_ms[cmode] = run_qwen_e2e(st, *fns)[2]
                    else:
                        for _ in range(2):
                            _ = fns(rgb)
                        torch.cuda.synchronize()
                        ta = time.perf_counter()
                        _ = fns(rgb)
                        torch.cuda.synchronize()
                        probe_ms[cmode] = (time.perf_counter() - ta) * 1000.0
                cached[cmode] = (fns, sum(torch._dynamo.utils.counters["graph_break"].values()))
            except Exception as ex:
                probe_ms[cmode] = f"ERR:{type(ex).__name__}"
        vmodes = sorted((v, k) for k, v in probe_ms.items() if isinstance(v, float))
        eager_m_ok = st.get("mask_ok", True)
        for _, cmode in vmodes:
            cfns, cgb = cached[cmode]
            with torch.no_grad():
                if kind == "qwen":
                    run_qwen_e2e(st, *cfns); cm_ok = bool(eager_m_ok and verify_kv_mask(qwen, st, cfns[2]))
                else:
                    _ = cfns(rgb); torch.cuda.synchronize(); cm_ok = True
                ccg = measure_cg_replays((lambda: run_qwen_e2e(st, *cfns)) if kind == "qwen"
                                         else (lambda: (cfns(rgb), torch.cuda.synchronize())))
            cand_ok = (cgb == 0 and cm_ok and (ccg >= 63 if kind == "qwen" else ccg >= 1))
            if cand_ok or best_mode == "none":
                best_mode, st["comp_fn"], gbreaks, cg_delta, c_valid = cmode, cfns, cgb, ccg, cand_ok
                if kind == "qwen": st["mask_ok"] = cm_ok
            if cand_ok: break
    state[wl] = st
    torch.cuda.synchronize()
    upd_peaks(dev, peaks)
    return {"ok": True, "wl": wl, "probe_ms": probe_ms, "selected_mode": best_mode, "compile_valid": c_valid,
            "graph_breaks": gbreaks, "cg_replay_delta": cg_delta, "mask_ok": st.get("mask_ok", True), "kv_cap": st.get("kv_cap", 0),
            "sdpa_backend": sdpa, "fixture_digest": st["fixture_digest"], "allocated": peaks[1], "reserved": peaks[0]}


def handle_cut_or_parity(cmd: str, req: dict, dev, qwen, siglip, state: dict, peaks: list) -> dict:
    st = state[req["wl"]]
    kind, use_c = st["kind"], (req["arm"] == "compile") and ("comp_fn" in st)
    with torch.no_grad():
        if kind == "qwen":
            fns = st["comp_fn"] if use_c else (lambda r: qwen.run_vit(r, st["plan"]),
                lambda v: qwen.run_prefill(v, st["prompt_ids"], st["vis_idx"], st["cos_p"], st["sin_p"], st["kv_k"], st["kv_v"]), qwen.decode_step)
            if cmd == "CUT":
                ttft, dec63, e2e, toks, _, _, _, _ = run_qwen_e2e(st, *fns)
                res = {"ok": True, "ttft_ms": ttft, "dec63_ms": dec63, "e2e_ms": e2e, "tokens": toks}
            else:
                od = req["out_dir"]
                _, _, _, toks, vis, lg0, lh, tf = run_qwen_e2e(st, *fns, return_logits=True)
                for fnm, arr in (("vis.f32", vis.float()), ("lg0.f32", lg0.float()), ("lasth.f32", lh.float()),
                                 ("pos3.i32", st["pos3"].to(torch.int32)), ("vidx.i32", st["vis_idx"].to(torch.int32)),
                                 ("patch.bf16", qwen.patchify(st["rgb"], st["plan"]).contiguous().view(torch.int16))):
                    arr.cpu().numpy().tofile(os.path.join(od, fnm))
                tf.view(torch.int16).numpy().tofile(os.path.join(od, "dec_all.bf16"))
                res = {"ok": True, "tokens": toks, "vis_rows": int(vis.shape[0])}
        else:
            fn = st["comp_fn"] if use_c else ((lambda r: qwen.run_vit(r, st["plan"])) if kind == "qwen_vit" else (lambda r: siglip.forward(r, st["ni"])))
            if cmd == "CUT":
                torch.cuda.synchronize(); t0 = time.perf_counter(); _ = fn(st["rgb"]); torch.cuda.synchronize()
                res = {"ok": True, "e2e_ms": (time.perf_counter() - t0) * 1000.0}
            else:
                out = fn(st["rgb"])
                out.float().cpu().numpy().tofile(os.path.join(req["out_dir"], "vis.f32" if kind == "qwen_vit" else "siglip.f32"))
                if kind == "qwen_vit":
                    qwen.patchify(st["rgb"], st["plan"]).contiguous().view(torch.int16).cpu().numpy().tofile(os.path.join(req["out_dir"], "patch.bf16"))
                res = {"ok": True, "rows": int(out.shape[0])}
    upd_peaks(dev, peaks)
    res["reserved"] = peaks[0]
    return res


def main():
    dev = torch.device("cuda:0")
    torch.backends.cuda.matmul.allow_tf32 = False
    l2_buf = (torch.arange(64 * 1024 * 1024, dtype=torch.int64, device=dev) * 0x9E3779B9).to(torch.int32)
    qwen, siglip, state, sdpa, peaks = None, None, {}, detect_sdpa_backend(), [0, 0]
    send = lambda obj: (sys.stdout.write(json.dumps(obj) + "\n"), sys.stdout.flush())
    for raw in sys.stdin:
        if not raw.strip():
            continue
        req = json.loads(raw)
        cmd = req["cmd"]
        if cmd == "QUIT":
            send({"ok": True}); break
        elif cmd == "INFO":
            try:
                import triton; tv = sanitize_ver(triton.__version__)
            except Exception:
                tv = "none"
            wsha = hashlib.sha256(open(__file__, "rb").read()).hexdigest() if os.path.isfile(__file__) else ""
            send({"ok": True, "pid": os.getpid(), "python": sanitize_ver(sys.version.split()[0]), "worker_sha256": wsha,
                  "torch": sanitize_ver(torch.__version__), "cuda": sanitize_ver(torch.version.cuda or ""),
                  "cudnn": str(torch.backends.cudnn.version()), "triton": tv, "gpu": torch.cuda.get_device_name(0), "sdpa_backend": sdpa})
        elif cmd == "LOAD_QWEN":
            torch.cuda.reset_peak_memory_stats(dev); qwen = QwenVLM(dev); torch.cuda.synchronize()
            peaks[:] = [int(torch.cuda.max_memory_reserved(dev)), int(torch.cuda.max_memory_allocated(dev))]
            send({"ok": True, "digest": qwen.digest(), "reserved": peaks[0]})
        elif cmd == "FREE_QWEN":
            qwen = None; state.clear(); torch._dynamo.reset(); gc.collect(); torch.cuda.empty_cache(); torch.cuda.synchronize()
            send({"ok": True, "reserved": torch.cuda.memory_reserved(dev)})
        elif cmd == "LOAD_SIGLIP":
            torch.cuda.reset_peak_memory_stats(dev); siglip = SigLIPModel(dev); torch.cuda.synchronize()
            peaks[:] = [int(torch.cuda.max_memory_reserved(dev)), int(torch.cuda.max_memory_allocated(dev))]
            send({"ok": True, "digest": siglip.digest(), "reserved": peaks[0]})
        elif cmd == "L2_FLUSH":
            torch.bitwise_xor(l2_buf, int(req["salt"]) & 0x7FFFFFFF, out=l2_buf); _ = int(l2_buf[0].item()); torch.cuda.synchronize()
            send({"ok": True})
        elif cmd == "PREP_WL":
            send(handle_prep_wl(req, dev, qwen, siglip, state, sdpa, peaks))
        elif cmd in ("CUT", "PARITY_DUMP"):
            send(handle_cut_or_parity(cmd, req, dev, qwen, siglip, state, peaks))
        elif cmd == "MEM_STATS":
            upd_peaks(dev, peaks); send({"ok": True, "max_reserved_bytes": peaks[0], "max_allocated_bytes": peaks[1]})
        else:
            send({"ok": False, "err": f"unknown cmd {cmd}"})


if __name__ == "__main__":
    main()
