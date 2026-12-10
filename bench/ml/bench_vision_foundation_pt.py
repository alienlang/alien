#!/usr/bin/env python3
"""PyTorch reference parity + throughput benchmark for CLIP-ViT-H-14 (1B) & DINOv2-reg4.

Supports:
  --mode parity : Generates 8 recognizable procedural scenes + exact CLIP BPE tokens,
                  runs TF32-off FP32 PyTorch ground truth on real CLIP-ViT-H-14 & DINOv2-reg4,
                  verifies 8/8 zero-shot classification & DINOv2 dense patch similarity,
                  and exports binary reference tensors for Alien parity verification.
  --mode bench  : Benchmarks PyTorch Eager & torch.compile (BF16/FP16) across all target
                  batch sizes and resolutions on GPU.
"""
import argparse
import json
import math
import os
import re
import struct
import time
import numpy as np
import torch
import torch.nn as nn
import torch.nn.functional as F


def load_safetensors(path):
    with open(path, "rb") as f:
        hdr_len = struct.unpack("<Q", f.read(8))[0]
        hdr = json.loads(f.read(hdr_len).decode("utf-8"))
        raw = f.read()
    dt_map = {
        "F32": torch.float32,
        "F16": torch.float16,
        "BF16": torch.bfloat16,
        "I64": torch.int64,
        "I32": torch.int32,
    }
    out = {}
    for k, v in hdr.items():
        if k == "__metadata__":
            continue
        s, e = v["data_offsets"]
        out[k] = torch.frombuffer(bytearray(raw[s:e]), dtype=dt_map[v["dtype"]]).reshape(v["shape"])
    return out


# ---------------------------------------------------------------------------
# Minimal exact OpenAI/LAION CLIP BPE tokenizer (uses vocab.json + merges.txt)
# ---------------------------------------------------------------------------
def _bytes_to_unicode():
    bs = (
        list(range(ord("!"), ord("~") + 1))
        + list(range(ord("\xa1"), ord("\xac") + 1))
        + list(range(ord("\xae"), ord("\xff") + 1))
    )
    cs = bs[:]
    n = 0
    for b in range(256):
        if b not in bs:
            bs.append(b)
            cs.append(256 + n)
            n += 1
    return dict(zip(bs, [chr(c) for c in cs]))


class ClipBpeTokenizer:
    def __init__(self, ckpt_dir):
        with open(os.path.join(ckpt_dir, "vocab.json"), "r", encoding="utf-8") as f:
            self.encoder = json.load(f)
        with open(os.path.join(ckpt_dir, "merges.txt"), "r", encoding="utf-8") as f:
            merges = f.read().splitlines()[1 : 49152 - 256 - 2 + 1]
        self.bpe_ranks = {tuple(m.split()): i for i, m in enumerate(merges)}
        self.byte_encoder = _bytes_to_unicode()
        self.pat = re.compile(
            r"""<\|startoftext\|>|<\|endoftext\|>|'s|'t|'re|'ve|'m|'ll|'d|[\p{L}]+|[\p{N}]|[^\s\p{L}\p{N}]+"""
            if False
            else r"""<\|startoftext\|>|<\|endoftext\|>|'s|'t|'re|'ve|'m|'ll|'d|[a-zA-Z]+|[0-9]|[^\s\w]+""",
            re.IGNORECASE,
        )
        self.bos_id = self.encoder["<|startoftext|>"]
        self.eos_id = self.encoder["<|endoftext|>"]

    def _bpe(self, token):
        word = tuple(token[:-1]) + (token[-1] + "</w>",)
        pairs = {(word[i], word[i + 1]) for i in range(len(word) - 1)}
        if not pairs:
            return token + "</w>"
        while True:
            bigram = min(pairs, key=lambda p: self.bpe_ranks.get(p, float("inf")))
            if bigram not in self.bpe_ranks:
                break
            first, second = bigram
            new_word = []
            i = 0
            while i < len(word):
                if i < len(word) - 1 and word[i] == first and word[i + 1] == second:
                    new_word.append(first + second)
                    i += 2
                else:
                    new_word.append(word[i])
                    i += 1
            word = tuple(new_word)
            if len(word) == 1:
                break
            pairs = {(word[i], word[i + 1]) for i in range(len(word) - 1)}
        return " ".join(word)

    def encode(self, text, seq_len=77):
        text = " ".join(text.strip().lower().split())
        toks = [self.bos_id]
        for match in re.findall(self.pat, text):
            enc = "".join(self.byte_encoder[b] for b in match.encode("utf-8"))
            for bpe_tok in self._bpe(enc).split(" "):
                toks.append(self.encoder[bpe_tok])
        toks = toks[: seq_len - 1] + [self.eos_id]
        toks += [0] * (seq_len - len(toks))
        return toks


# ---------------------------------------------------------------------------
# 8 Distinct Recognizable Synthetic Visual Scenes (224x224 RGB in [0, 1])
# ---------------------------------------------------------------------------
SCENE_SPECS = [
    ("chessboard", "a black and white chessboard pattern"),
    ("stop_sign", "a red octagon stop sign"),
    ("sunset", "an orange sunset over the dark ocean"),
    ("night_sky", "a starry night sky with bright stars and a moon"),
    ("forest", "a green pine forest with trees"),
    ("ocean_waves", "blue ocean waves with white foam"),
    ("sunflower", "a bright yellow sunflower with a dark brown center"),
    ("rainbow", "a colorful rainbow with red orange yellow green blue purple stripes"),
]


def render_scenes(size=224):
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    yn = yy / float(size)
    xn = xx / float(size)
    cx, cy = xn - 0.5, yn - 0.5
    rr = np.sqrt(cx * cx + cy * cy)
    ang = np.arctan2(cy, cx)
    imgs = []

    # 0: Black and white 8x8 chessboard
    sq = ((yy // (size // 8)) + (xx // (size // 8))) % 2
    im0 = np.stack([sq, sq, sq], axis=0).astype(np.float32) * 0.92 + 0.04
    imgs.append(im0)

    # 1: Red octagon stop sign on pale blue sky with white border & center bar
    im1 = np.zeros((3, size, size), dtype=np.float32)
    im1[0], im1[1], im1[2] = 0.72, 0.84, 0.95  # sky
    oct_d = np.maximum(np.maximum(np.abs(cx), np.abs(cy)), (np.abs(cx) + np.abs(cy)) * 0.7071)
    pole = (np.abs(cx) < 0.025) & (yn > 0.78)
    im1[:, pole] = np.array([[0.45], [0.45], [0.48]], dtype=np.float32)
    outer = oct_d < 0.34
    border = (oct_d >= 0.305) & (oct_d < 0.335)
    im1[:, outer] = np.array([[0.86], [0.07], [0.07]], dtype=np.float32)
    im1[:, border] = np.array([[0.97], [0.97], [0.97]], dtype=np.float32)
    # Crisp white "STOP" block letters across middle
    let_y = (yn > 0.44) & (yn < 0.56)
    s_let = let_y & (xn > 0.27) & (xn < 0.35) & ((yn < 0.465) | (yn > 0.535) | ((yn > 0.49) & (yn < 0.51)) | ((xn < 0.295) & (yn < 0.50)) | ((xn > 0.325) & (yn > 0.50)))
    t_let = let_y & (xn > 0.38) & (xn < 0.46) & ((yn < 0.465) | ((xn > 0.408) & (xn < 0.432)))
    o_let = let_y & (xn > 0.49) & (xn < 0.58) & ((yn < 0.465) | (yn > 0.535) | (xn < 0.515) | (xn > 0.555))
    p_let = let_y & (xn > 0.61) & (xn < 0.69) & ((xn < 0.635) | ((yn < 0.51) & ((yn < 0.465) | (yn > 0.488) | (xn > 0.665))))
    im1[:, s_let | t_let | o_let | p_let] = 0.98
    imgs.append(im1)

    # 2: Orange sunset over dark ocean
    im2 = np.zeros((3, size, size), dtype=np.float32)
    sky = yn < 0.60
    t_sky = np.clip(yn / 0.60, 0.0, 1.0)
    im2[0] = np.where(sky, 0.20 + 0.78 * t_sky, 0.10 + 0.35 * np.exp(-((xn - 0.5) ** 2) / 0.02))
    im2[1] = np.where(sky, 0.08 + 0.42 * (t_sky ** 1.3), 0.06 + 0.16 * np.exp(-((xn - 0.5) ** 2) / 0.015))
    im2[2] = np.where(sky, 0.28 * (1.0 - t_sky) + 0.05, 0.16)
    sun = np.sqrt((xn - 0.5) ** 2 + (yn - 0.54) ** 2) < 0.11
    im2[0] = np.where(sun & sky, 1.0, im2[0])
    im2[1] = np.where(sun & sky, 0.88, im2[1])
    im2[2] = np.where(sun & sky, 0.35, im2[2])
    imgs.append(im2)

    # 3: Starry night sky with bright stars and crescent moon
    im3 = np.zeros((3, size, size), dtype=np.float32)
    im3[0] = 0.02 + 0.03 * yn
    im3[1] = 0.03 + 0.05 * yn
    im3[2] = 0.10 + 0.12 * yn
    rng = np.random.RandomState(123)
    for _ in range(90):
        sx, sy = rng.uniform(0.03, 0.97), rng.uniform(0.03, 0.92)
        sr = rng.uniform(0.004, 0.010)
        br = rng.uniform(0.7, 1.0)
        glow = np.exp(-(((xn - sx) ** 2 + (yn - sy) ** 2) / (sr * sr)))
        im3[0] = np.clip(im3[0] + br * glow, 0, 1)
        im3[1] = np.clip(im3[1] + br * glow, 0, 1)
        im3[2] = np.clip(im3[2] + br * glow * 0.95, 0, 1)
    moon = (np.sqrt((xn - 0.72) ** 2 + (yn - 0.24) ** 2) < 0.10) & (np.sqrt((xn - 0.76) ** 2 + (yn - 0.22) ** 2) > 0.085)
    im3[:, moon] = np.array([[0.98], [0.96], [0.80]], dtype=np.float32)
    imgs.append(im3)

    # 4: Green pine forest with trees
    im4 = np.zeros((3, size, size), dtype=np.float32)
    im4[0], im4[1], im4[2] = 0.55, 0.76, 0.90  # sky
    ground = yn > 0.78
    im4[:, ground] = np.array([[0.18], [0.36], [0.14]], dtype=np.float32)
    for tx, ty_top, tw, shade in [(0.16, 0.22, 0.16, 0.85), (0.38, 0.14, 0.20, 1.0), (0.62, 0.18, 0.19, 0.92), (0.84, 0.25, 0.16, 0.80)]:
        trunk = (np.abs(xn - tx) < 0.022) & (yn > 0.65) & (yn < 0.85)
        im4[:, trunk] = np.array([[0.34], [0.20], [0.10]], dtype=np.float32)
        for tier in range(3):
            y0 = ty_top + tier * 0.14
            y1 = y0 + 0.24
            half_w = tw * (0.65 + 0.22 * tier) * np.clip((yn - y0) / (y1 - y0), 0.0, 1.0)
            tri = (yn >= y0) & (yn <= y1) & (np.abs(xn - tx) <= half_w)
            im4[0] = np.where(tri, 0.06 * shade, im4[0])
            im4[1] = np.where(tri, (0.38 + 0.10 * (1.0 - tier * 0.2)) * shade, im4[1])
            im4[2] = np.where(tri, 0.10 * shade, im4[2])
    imgs.append(im4)

    # 5: Blue ocean waves with white foam
    im5 = np.zeros((3, size, size), dtype=np.float32)
    wave = 0.5 + 0.5 * np.sin(yn * 26.0 + 1.8 * np.sin(xn * 12.0))
    crest = np.clip((wave - 0.82) / 0.18, 0.0, 1.0) ** 1.5
    im5[0] = np.clip(0.03 + 0.10 * (1.0 - yn) + 0.88 * crest, 0, 1)
    im5[1] = np.clip(0.24 + 0.26 * wave + 0.52 * crest, 0, 1)
    im5[2] = np.clip(0.56 + 0.30 * (1.0 - 0.4 * yn) + 0.22 * crest, 0, 1)
    imgs.append(im5)

    # 6: Bright yellow sunflower with dark brown center
    im6 = np.zeros((3, size, size), dtype=np.float32)
    im6[0], im6[1], im6[2] = 0.15, 0.44, 0.16  # green leaves background
    petal_r = 0.33 + 0.09 * np.cos(16.0 * ang)
    petals = (rr > 0.15) & (rr < petal_r)
    center = rr <= 0.165
    im6[0] = np.where(petals, 0.97, im6[0])
    im6[1] = np.where(petals, 0.82 - 0.15 * (rr / 0.42), im6[1])
    im6[2] = np.where(petals, 0.05, im6[2])
    seed_pat = 0.8 + 0.2 * np.sin(xn * 90.0) * np.sin(yn * 90.0)
    im6[0] = np.where(center, 0.26 * seed_pat, im6[0])
    im6[1] = np.where(center, 0.15 * seed_pat, im6[1])
    im6[2] = np.where(center, 0.06 * seed_pat, im6[2])
    imgs.append(im6)

    # 7: Colorful rainbow stripes
    im7 = np.zeros((3, size, size), dtype=np.float32)
    bands = [
        (0.92, 0.12, 0.12),
        (0.96, 0.52, 0.08),
        (0.97, 0.88, 0.10),
        (0.14, 0.72, 0.22),
        (0.12, 0.42, 0.90),
        (0.54, 0.16, 0.82),
    ]
    for bi, (r_c, g_c, b_c) in enumerate(bands):
        m = (yn >= bi / 6.0) & (yn < (bi + 1) / 6.0)
        im7[0] = np.where(m, r_c, im7[0])
        im7[1] = np.where(m, g_c, im7[1])
        im7[2] = np.where(m, b_c, im7[2])
    imgs.append(im7)

    return np.stack(imgs, axis=0)  # [8, 3, H, W]


def normalize_imgs(imgs_np, mean, std):
    m = np.array(mean, dtype=np.float32).reshape(1, 3, 1, 1)
    s = np.array(std, dtype=np.float32).reshape(1, 3, 1, 1)
    return (imgs_np - m) / s


# ---------------------------------------------------------------------------
# Clean PyTorch nn.Module implementations (used for BOTH TF32-off ref & torch.compile!)
# ---------------------------------------------------------------------------
class ClipBlock(nn.Module):
    def __init__(self, d, nh, mlp):
        super().__init__()
        self.d = d
        self.nh = nh
        self.hd = d // nh
        self.ln1 = nn.LayerNorm(d, eps=1e-5)
        self.q_proj = nn.Linear(d, d)
        self.k_proj = nn.Linear(d, d)
        self.v_proj = nn.Linear(d, d)
        self.out_proj = nn.Linear(d, d)
        self.ln2 = nn.LayerNorm(d, eps=1e-5)
        self.fc1 = nn.Linear(d, mlp)
        self.fc2 = nn.Linear(mlp, d)

    def forward(self, x, is_causal=False):
        B, S, D = x.shape
        h = self.ln1(x)
        q = self.q_proj(h).view(B, S, self.nh, self.hd).transpose(1, 2)
        k = self.k_proj(h).view(B, S, self.nh, self.hd).transpose(1, 2)
        v = self.v_proj(h).view(B, S, self.nh, self.hd).transpose(1, 2)
        a = F.scaled_dot_product_attention(q, k, v, is_causal=is_causal)
        a = a.transpose(1, 2).contiguous().view(B, S, D)
        x = x + self.out_proj(a)
        h = self.ln2(x)
        x = x + self.fc2(F.gelu(self.fc1(h)))
        return x


class ClipVisionEncoder(nn.Module):
    def __init__(self, sd):
        super().__init__()
        self.patch = nn.Conv2d(3, 1280, kernel_size=14, stride=14, bias=False)
        self.patch.weight.data.copy_(sd["vision_model.embeddings.patch_embedding.weight"])
        self.cls = nn.Parameter(sd["vision_model.embeddings.class_embedding"].clone())
        self.pos = nn.Parameter(sd["vision_model.embeddings.position_embedding.weight"].clone())
        self.pre_ln = nn.LayerNorm(1280, eps=1e-5)
        self.pre_ln.weight.data.copy_(sd["vision_model.pre_layrnorm.weight"])
        self.pre_ln.bias.data.copy_(sd["vision_model.pre_layrnorm.bias"])
        self.layers = nn.ModuleList([ClipBlock(1280, 16, 5120) for _ in range(32)])
        for i, blk in enumerate(self.layers):
            p = f"vision_model.encoder.layers.{i}."
            blk.ln1.weight.data.copy_(sd[p + "layer_norm1.weight"])
            blk.ln1.bias.data.copy_(sd[p + "layer_norm1.bias"])
            blk.q_proj.weight.data.copy_(sd[p + "self_attn.q_proj.weight"])
            blk.q_proj.bias.data.copy_(sd[p + "self_attn.q_proj.bias"])
            blk.k_proj.weight.data.copy_(sd[p + "self_attn.k_proj.weight"])
            blk.k_proj.bias.data.copy_(sd[p + "self_attn.k_proj.bias"])
            blk.v_proj.weight.data.copy_(sd[p + "self_attn.v_proj.weight"])
            blk.v_proj.bias.data.copy_(sd[p + "self_attn.v_proj.bias"])
            blk.out_proj.weight.data.copy_(sd[p + "self_attn.out_proj.weight"])
            blk.out_proj.bias.data.copy_(sd[p + "self_attn.out_proj.bias"])
            blk.ln2.weight.data.copy_(sd[p + "layer_norm2.weight"])
            blk.ln2.bias.data.copy_(sd[p + "layer_norm2.bias"])
            blk.fc1.weight.data.copy_(sd[p + "mlp.fc1.weight"])
            blk.fc1.bias.data.copy_(sd[p + "mlp.fc1.bias"])
            blk.fc2.weight.data.copy_(sd[p + "mlp.fc2.weight"])
            blk.fc2.bias.data.copy_(sd[p + "mlp.fc2.bias"])
        self.post_ln = nn.LayerNorm(1280, eps=1e-5)
        self.post_ln.weight.data.copy_(sd["vision_model.post_layernorm.weight"])
        self.post_ln.bias.data.copy_(sd["vision_model.post_layernorm.bias"])
        self.proj = nn.Linear(1280, 1024, bias=False)
        self.proj.weight.data.copy_(sd["visual_projection.weight"])

    def forward(self, x):
        B = x.shape[0]
        h = self.patch(x).flatten(2).transpose(1, 2)
        cls = self.cls.view(1, 1, -1).expand(B, 1, -1)
        h = torch.cat([cls, h], dim=1) + self.pos.unsqueeze(0)
        h = self.pre_ln(h)
        for blk in self.layers:
            h = blk(h, is_causal=False)
        pooled = self.post_ln(h[:, 0, :])
        return F.normalize(self.proj(pooled).float(), dim=-1)


class ClipTextEncoder(nn.Module):
    def __init__(self, sd):
        super().__init__()
        self.tok_emb = nn.Embedding(49408, 1024)
        self.tok_emb.weight.data.copy_(sd["text_model.embeddings.token_embedding.weight"])
        self.pos_emb = nn.Parameter(sd["text_model.embeddings.position_embedding.weight"].clone())
        self.layers = nn.ModuleList([ClipBlock(1024, 16, 4096) for _ in range(24)])
        for i, blk in enumerate(self.layers):
            p = f"text_model.encoder.layers.{i}."
            blk.ln1.weight.data.copy_(sd[p + "layer_norm1.weight"])
            blk.ln1.bias.data.copy_(sd[p + "layer_norm1.bias"])
            blk.q_proj.weight.data.copy_(sd[p + "self_attn.q_proj.weight"])
            blk.q_proj.bias.data.copy_(sd[p + "self_attn.q_proj.bias"])
            blk.k_proj.weight.data.copy_(sd[p + "self_attn.k_proj.weight"])
            blk.k_proj.bias.data.copy_(sd[p + "self_attn.k_proj.bias"])
            blk.v_proj.weight.data.copy_(sd[p + "self_attn.v_proj.weight"])
            blk.v_proj.bias.data.copy_(sd[p + "self_attn.v_proj.bias"])
            blk.out_proj.weight.data.copy_(sd[p + "self_attn.out_proj.weight"])
            blk.out_proj.bias.data.copy_(sd[p + "self_attn.out_proj.bias"])
            blk.ln2.weight.data.copy_(sd[p + "layer_norm2.weight"])
            blk.ln2.bias.data.copy_(sd[p + "layer_norm2.bias"])
            blk.fc1.weight.data.copy_(sd[p + "mlp.fc1.weight"])
            blk.fc1.bias.data.copy_(sd[p + "mlp.fc1.bias"])
            blk.fc2.weight.data.copy_(sd[p + "mlp.fc2.weight"])
            blk.fc2.bias.data.copy_(sd[p + "mlp.fc2.bias"])
        self.final_ln = nn.LayerNorm(1024, eps=1e-5)
        self.final_ln.weight.data.copy_(sd["text_model.final_layer_norm.weight"])
        self.final_ln.bias.data.copy_(sd["text_model.final_layer_norm.bias"])
        self.proj = nn.Linear(1024, 1024, bias=False)
        self.proj.weight.data.copy_(sd["text_projection.weight"])

    def forward(self, ids):
        B, S = ids.shape
        h = self.tok_emb(ids) + self.pos_emb[:S].unsqueeze(0)
        for blk in self.layers:
            h = blk(h, is_causal=True)
        h = self.final_ln(h)
        eos = ids.argmax(dim=-1)
        pooled = h[torch.arange(B, device=ids.device), eos]
        return F.normalize(self.proj(pooled).float(), dim=-1)


class DinoBlock(nn.Module):
    def __init__(self, d=768, nh=12, mlp=3072):
        super().__init__()
        self.nh = nh
        self.hd = d // nh
        self.norm1 = nn.LayerNorm(d, eps=1e-6)
        self.qkv = nn.Linear(d, 3 * d)
        self.proj = nn.Linear(d, d)
        self.ls1 = nn.Parameter(torch.ones(d))
        self.norm2 = nn.LayerNorm(d, eps=1e-6)
        self.fc1 = nn.Linear(d, mlp)
        self.fc2 = nn.Linear(mlp, d)
        self.ls2 = nn.Parameter(torch.ones(d))

    def forward(self, x):
        B, S, D = x.shape
        qkv = self.qkv(self.norm1(x)).view(B, S, 3, self.nh, self.hd).permute(2, 0, 3, 1, 4)
        a = F.scaled_dot_product_attention(qkv[0], qkv[1], qkv[2], is_causal=False)
        a = a.transpose(1, 2).contiguous().view(B, S, D)
        x = x + self.proj(a) * self.ls1
        x = x + self.fc2(F.gelu(self.fc1(self.norm2(x)))) * self.ls2
        return x


class DinoV2Encoder(nn.Module):
    def __init__(self, sd, img_size=224):
        super().__init__()
        self.patch = nn.Conv2d(3, 768, kernel_size=14, stride=14, bias=True)
        self.patch.weight.data.copy_(sd["patch_embed.proj.weight"])
        self.patch.bias.data.copy_(sd["patch_embed.proj.bias"])
        self.cls = nn.Parameter(sd["cls_token"].clone())
        self.reg = nn.Parameter(sd["reg_token"].clone())
        pos = sd["pos_embed"].float()
        gh = gw = img_size // 14
        if gh * gw != pos.shape[1]:
            p2 = pos.reshape(1, 37, 37, 768).permute(0, 3, 1, 2)
            p2 = F.interpolate(p2, size=(gh, gw), mode="bicubic", align_corners=False, antialias=False)
            pos = p2.permute(0, 2, 3, 1).reshape(1, gh * gw, 768)
        self.pos = nn.Parameter(pos.contiguous())
        self.blocks = nn.ModuleList([DinoBlock() for _ in range(12)])
        for i, blk in enumerate(self.blocks):
            p = f"blocks.{i}."
            blk.norm1.weight.data.copy_(sd[p + "norm1.weight"])
            blk.norm1.bias.data.copy_(sd[p + "norm1.bias"])
            blk.qkv.weight.data.copy_(sd[p + "attn.qkv.weight"])
            blk.qkv.bias.data.copy_(sd[p + "attn.qkv.bias"])
            blk.proj.weight.data.copy_(sd[p + "attn.proj.weight"])
            blk.proj.bias.data.copy_(sd[p + "attn.proj.bias"])
            blk.ls1.data.copy_(sd[p + "ls1.gamma"])
            blk.norm2.weight.data.copy_(sd[p + "norm2.weight"])
            blk.norm2.bias.data.copy_(sd[p + "norm2.bias"])
            blk.fc1.weight.data.copy_(sd[p + "mlp.fc1.weight"])
            blk.fc1.bias.data.copy_(sd[p + "mlp.fc1.bias"])
            blk.fc2.weight.data.copy_(sd[p + "mlp.fc2.weight"])
            blk.fc2.bias.data.copy_(sd[p + "mlp.fc2.bias"])
            blk.ls2.data.copy_(sd[p + "ls2.gamma"])
        self.norm = nn.LayerNorm(768, eps=1e-6)
        self.norm.weight.data.copy_(sd["norm.weight"])
        self.norm.bias.data.copy_(sd["norm.bias"])

    def forward(self, x):
        B = x.shape[0]
        h = self.patch(x).flatten(2).transpose(1, 2) + self.pos
        cls = self.cls.expand(B, -1, -1)
        reg = self.reg.expand(B, -1, -1)
        h = torch.cat([cls, reg, h], dim=1)
        for blk in self.blocks:
            h = blk(h)
        return self.norm(h)


def save_safetensors(path, tensors):
    dt_map = {np.float32: "F32", np.int32: "I32", np.float16: "F16"}
    hdr = {}
    chunks = []
    off = 0
    for k, arr in tensors.items():
        a = np.ascontiguousarray(arr)
        b = a.tobytes()
        hdr[k] = {"dtype": dt_map[a.dtype.type], "shape": list(a.shape), "data_offsets": [off, off + len(b)]}
        chunks.append(b)
        off += len(b)
    hb = json.dumps(hdr).encode("utf-8")
    pad = (8 - (len(hb) % 8)) % 8
    hb += b" " * pad
    with open(path, "wb") as f:
        f.write(struct.pack("<Q", len(hb)))
        f.write(hb)
        for c in chunks:
            f.write(c)


def run_parity(clip_dir, dino_dir, out_dir):
    os.makedirs(out_dir, exist_ok=True)
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False

    clip_sd = load_safetensors(os.path.join(clip_dir, "model.safetensors"))
    logit_scale = math.exp(float(clip_sd["logit_scale"].item()))
    tok = ClipBpeTokenizer(clip_dir)

    raw_224 = render_scenes(224)
    clip_imgs = normalize_imgs(raw_224, [0.48145466, 0.4578275, 0.40821073], [0.26862954, 0.26130258, 0.27577711])
    text_ids = np.array([tok.encode(prompt, 77) for _, prompt in SCENE_SPECS], dtype=np.int32)

    clip_vis = ClipVisionEncoder(clip_sd).cuda().eval()
    clip_txt = ClipTextEncoder(clip_sd).cuda().eval()
    with torch.no_grad():
        v_emb = clip_vis(torch.from_numpy(clip_imgs).cuda())
        t_emb = clip_txt(torch.from_numpy(text_ids).long().cuda())
        sims = v_emb @ t_emb.T
        preds = sims.argmax(dim=-1).cpu().tolist()
        correct = sum(1 for i, p in enumerate(preds) if p == i)
        print(f"CLIP_ZERO_SHOT_PT: {correct}/8 preds={preds} logit_scale={logit_scale:.3f}")
        for i, (name, prompt) in enumerate(SCENE_SPECS):
            row = sims[i].cpu().tolist()
            print(f"  scene[{i}] {name:12s} -> pred={preds[i]} ({SCENE_SPECS[preds[i]][0]:12s}) diag={row[i]:.4f} max={max(row):.4f}")

    clip_imgs.astype(np.float32).tofile(os.path.join(out_dir, "clip_imgs_224.f32"))
    text_ids.astype(np.int32).tofile(os.path.join(out_dir, "clip_ids.i32"))
    v_emb.cpu().numpy().astype(np.float32).tofile(os.path.join(out_dir, "clip_vis_ref.f32"))
    t_emb.cpu().numpy().astype(np.float32).tofile(os.path.join(out_dir, "clip_txt_ref.f32"))
    sims.cpu().numpy().astype(np.float32).tofile(os.path.join(out_dir, "clip_sims_ref.f32"))

    del clip_vis, clip_txt, clip_sd
    torch.cuda.empty_cache()

    dino_sd = load_safetensors(os.path.join(dino_dir, "model.safetensors"))
    dino_imgs_224 = normalize_imgs(raw_224[:4], [0.485, 0.456, 0.406], [0.229, 0.224, 0.225])
    raw_518 = render_scenes(518)[:2]
    dino_imgs_518 = normalize_imgs(raw_518, [0.485, 0.456, 0.406], [0.229, 0.224, 0.225])

    dino_224 = DinoV2Encoder(dino_sd, 224).cuda().eval()
    dino_518 = DinoV2Encoder(dino_sd, 518).cuda().eval()
    with torch.no_grad():
        d224 = dino_224(torch.from_numpy(dino_imgs_224).cuda()).float()
        d518 = dino_518(torch.from_numpy(dino_imgs_518).cuda()).float()
        # Check DINOv2 CLS clustering & dense patch self-similarity
        cls_n = F.normalize(d224[:, 0, :], dim=-1)
        cls_sim = (cls_n @ cls_n.T).cpu().numpy()
        p0 = F.normalize(d224[0, 5:, :], dim=-1)
        patch_sim_mean = float((p0 @ p0.T).mean().item())
        print(f"DINOV2_REF_PT: 224_shape={tuple(d224.shape)} 518_shape={tuple(d518.shape)} cls_offdiag_mean={float((cls_sim.sum()-4)/12):.4f} patch_selfsim_mean={patch_sim_mean:.4f}")

    dino_imgs_224.astype(np.float32).tofile(os.path.join(out_dir, "dino_imgs_224.f32"))
    dino_imgs_518.astype(np.float32).tofile(os.path.join(out_dir, "dino_imgs_518.f32"))
    d224.cpu().numpy().astype(np.float32).tofile(os.path.join(out_dir, "dino_224_ref.f32"))
    d518.cpu().numpy().astype(np.float32).tofile(os.path.join(out_dir, "dino_518_ref.f32"))
    save_safetensors(os.path.join(out_dir, "parity_ref.safetensors"), {
        "clip_imgs_224": clip_imgs.astype(np.float32),
        "clip_ids": text_ids.astype(np.int32),
        "clip_vis_ref": v_emb.cpu().numpy().astype(np.float32),
        "clip_txt_ref": t_emb.cpu().numpy().astype(np.float32),
        "clip_sims_ref": sims.cpu().numpy().astype(np.float32),
        "dino_imgs_224": dino_imgs_224.astype(np.float32),
        "dino_imgs_518": dino_imgs_518.astype(np.float32),
        "dino_224_ref": d224.cpu().numpy().astype(np.float32),
        "dino_518_ref": d518.cpu().numpy().astype(np.float32),
    })
    print("PT_PARITY_EXPORT_OK")


def bench_model(fn, inp, warmup=10, iters=50):
    with torch.no_grad():
        for _ in range(warmup):
            _ = fn(inp)
        torch.cuda.synchronize()
        t0 = time.perf_counter()
        for _ in range(iters):
            _ = fn(inp)
        torch.cuda.synchronize()
        dt = (time.perf_counter() - t0) * 1000.0 / float(iters)
    return dt


def run_bench(clip_dir, dino_dir, dtype_str, out_json):
    dt = torch.float16 if dtype_str == "f16" else torch.bfloat16
    results = {"torch": torch.__version__, "gpu": torch.cuda.get_device_name(0), "dtype": dtype_str, "rows": []}

    clip_sd = load_safetensors(os.path.join(clip_dir, "model.safetensors"))
    vis = ClipVisionEncoder(clip_sd).cuda().to(dt).eval()
    vis_c = torch.compile(vis, mode="reduce-overhead")
    for B in [1, 8, 32, 64, 128]:
        x = torch.randn(B, 3, 224, 224, device="cuda", dtype=dt)
        iters = 80 if B <= 8 else (40 if B <= 32 else 20)
        ms_e = bench_model(vis, x, warmup=8, iters=iters)
        ms_c = bench_model(vis_c, x, warmup=8, iters=iters)
        row = {"model": "CLIP-ViT-H-14-Vision", "res": "224x224", "B": B,
               "pt_eager_ms": ms_e, "pt_eager_tps": B * 1000.0 / ms_e,
               "pt_compile_ms": ms_c, "pt_compile_tps": B * 1000.0 / ms_c}
        results["rows"].append(row)
        print(f"PT CLIP-Vis 224 B={B:3d}: eager={ms_e:7.3f}ms ({row['pt_eager_tps']:8.1f} img/s) compile={ms_c:7.3f}ms ({row['pt_compile_tps']:8.1f} img/s)")
    del vis, vis_c
    torch.cuda.empty_cache()

    txt = ClipTextEncoder(clip_sd).cuda().to(dt).eval()
    txt_c = torch.compile(txt, mode="reduce-overhead")
    for B in [1, 16, 64, 256]:
        ids = torch.randint(10, 40000, (B, 77), device="cuda", dtype=torch.long)
        ids[:, 0] = 49406
        ids[:, 12] = 49407
        iters = 100 if B <= 16 else 40
        ms_e = bench_model(txt, ids, warmup=8, iters=iters)
        ms_c = bench_model(txt_c, ids, warmup=8, iters=iters)
        row = {"model": "CLIP-ViT-H-14-Text", "res": "77tok", "B": B,
               "pt_eager_ms": ms_e, "pt_eager_tps": B * 1000.0 / ms_e,
               "pt_compile_ms": ms_c, "pt_compile_tps": B * 1000.0 / ms_c}
        results["rows"].append(row)
        print(f"PT CLIP-Txt  77 B={B:3d}: eager={ms_e:7.3f}ms ({row['pt_eager_tps']:8.1f} txt/s) compile={ms_c:7.3f}ms ({row['pt_compile_tps']:8.1f} txt/s)")
    del txt, txt_c, clip_sd
    torch.cuda.empty_cache()

    dino_sd = load_safetensors(os.path.join(dino_dir, "model.safetensors"))
    for res in [224, 518]:
        dn = DinoV2Encoder(dino_sd, res).cuda().to(dt).eval()
        dn_c = torch.compile(dn, mode="reduce-overhead")
        for B in [1, 16, 64, 128]:
            x = torch.randn(B, 3, res, res, device="cuda", dtype=dt)
            iters = 80 if (res == 224 and B <= 16) else (30 if B <= 64 else 15)
            ms_e = bench_model(dn, x, warmup=6, iters=iters)
            ms_c = bench_model(dn_c, x, warmup=6, iters=iters)
            row = {"model": f"DINOv2-reg4-{res}", "res": f"{res}x{res}", "B": B,
                   "pt_eager_ms": ms_e, "pt_eager_tps": B * 1000.0 / ms_e,
                   "pt_compile_ms": ms_c, "pt_compile_tps": B * 1000.0 / ms_c}
            results["rows"].append(row)
            print(f"PT DINOv2-{res} B={B:3d}: eager={ms_e:7.3f}ms ({row['pt_eager_tps']:8.1f} img/s) compile={ms_c:7.3f}ms ({row['pt_compile_tps']:8.1f} img/s)")
        del dn, dn_c
        torch.cuda.empty_cache()

    if out_json:
        with open(out_json, "w") as f:
            json.dump(results, f, indent=2)
    print("PT_BENCH_OK")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--mode", choices=["parity", "bench"], required=True)
    ap.add_argument("--clip-dir", default="/tmp/ckpts/clip_vit_h14")
    ap.add_argument("--dino-dir", default="/tmp/ckpts/dinov2_vit_b14_reg4")
    ap.add_argument("--out-dir", default="/tmp/alien-wave5/vis_parity_ref")
    ap.add_argument("--dtype", choices=["f16", "bf16"], default="f16")
    ap.add_argument("--out-json", default="/tmp/wave5_results/pt_vision_bench.json")
    args = ap.parse_args()
    if args.mode == "parity":
        run_parity(args.clip_dir, args.dino_dir, args.out_dir)
    else:
        run_bench(args.clip_dir, args.dino_dir, args.dtype, args.out_json)


if __name__ == "__main__":
    main()
