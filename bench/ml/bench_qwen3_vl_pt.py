#!/usr/bin/env python3
"""Standalone PyTorch BF16 reference & benchmark for Qwen3-VL-8B-Instruct.

Loads real HuggingFace Qwen3-VL-8B-Instruct safetensors shards directly without external
`transformers` or `safetensors` packages, runs exact 27-layer ViT + DeepStack + 3D MRoPE
+ 36-layer Qwen3-8B decoder (TF32 disabled), generates 5 crisp visual-reasoning test images,
saves reference ViT/DeepStack/teacher-forced tensors for Alien-ML parity checks, and measures
Vision Encode, Multimodal TTFT, Decode tok/s (B=1, 8, 32 at S=512), and Peak VRAM.
"""
import argparse
import glob
import json
import math
import mmap
import os
import re
import struct
import sys
import time

import numpy as np
from PIL import Image, ImageDraw, ImageFont
import torch
import torch.nn.functional as F

torch.backends.cuda.matmul.allow_tf32 = False
torch.backends.cudnn.allow_tf32 = False


# ---------------------------------------------------------------------------
# Dependency-free Qwen3 byte-level BPE tokenizer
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


_QWEN_PAT = re.compile(
    r"(?i:'s|'t|'re|'ve|'m|'ll|'d)|[^\r\nA-Za-z0-9]?[A-Za-z]+|[0-9]| ?[^\sA-Za-z0-9]+[\r\n]*|\s*[\r\n]+|\s+(?!\S)|\s+"
)


class QwenTokenizer:
    def __init__(self, ckpt_dir):
        t = json.load(open(os.path.join(ckpt_dir, "tokenizer.json"), encoding="utf-8"))
        self.vocab = t["model"]["vocab"]
        merges = t["model"]["merges"]
        self.ranks = {}
        for i, m in enumerate(merges):
            a, b = m.split(" ", 1) if isinstance(m, str) else (m[0], m[1])
            self.ranks[(a, b)] = i
        self.special = {a["content"]: a["id"] for a in t["added_tokens"]}
        self.special_ids = set(self.special.values())
        self.inv = {v: k for k, v in self.vocab.items()}
        self.inv.update({v: k for k, v in self.special.items()})
        self.b2u = _bytes_to_unicode()
        self.u2b = {v: k for k, v in self.b2u.items()}
        self.cache = {}

    def _bpe(self, word):
        if word in self.cache:
            return self.cache[word]
        parts = list(word)
        while len(parts) > 1:
            best = None
            for i in range(len(parts) - 1):
                r = self.ranks.get((parts[i], parts[i + 1]))
                if r is not None and (best is None or r < best[0]):
                    best = (r, i)
            if best is None:
                break
            i = best[1]
            parts = parts[:i] + [parts[i] + parts[i + 1]] + parts[i + 2 :]
        ids = [self.vocab[p] for p in parts]
        self.cache[word] = ids
        return ids

    def encode_text(self, text):
        out = []
        for piece in _QWEN_PAT.findall(text):
            out.extend(self._bpe("".join(self.b2u[b] for b in piece.encode("utf-8"))))
        return out

    def build_vlm_prompt(self, question, n_image_tokens):
        im_start = self.special["<|im_start|>"]
        im_end = self.special["<|im_end|>"]
        vis_start = self.special["<|vision_start|>"]
        vis_end = self.special["<|vision_end|>"]
        img_pad = self.special["<|image_pad|>"]
        return (
            [im_start]
            + self.encode_text("user\n")
            + [vis_start]
            + [img_pad] * n_image_tokens
            + [vis_end]
            + self.encode_text(question)
            + [im_end]
            + self.encode_text("\n")
            + [im_start]
            + self.encode_text("assistant\n")
        )

    def decode(self, ids):
        out = bytearray()
        for i in ids:
            s = self.inv.get(i, "")
            if i in self.special_ids:
                out.extend(s.encode("utf-8"))
            else:
                out.extend(bytes(self.u2b[c] for c in s))
        return out.decode("utf-8", errors="replace")


# ---------------------------------------------------------------------------
# Pure-Python safetensors reader & writer (no external package needed)
# ---------------------------------------------------------------------------
_ST_DTYPE = {
    "BF16": (torch.bfloat16, 2),
    "F16": (torch.float16, 2),
    "F32": (torch.float32, 4),
    "I32": (torch.int32, 4),
}


def load_safetensors_dir(ckpt_dir, device="cuda"):
    idx_path = os.path.join(ckpt_dir, "model.safetensors.index.json")
    if os.path.isfile(idx_path):
        wm = json.load(open(idx_path))["weight_map"]
        shards = sorted(set(wm.values()))
    else:
        shards = ["model.safetensors"]
    weights = {}
    for sh in shards:
        p = os.path.join(ckpt_dir, sh)
        with open(p, "rb") as f:
            mm = mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ)
            hlen = struct.unpack("<Q", mm[:8])[0]
            hdr = json.loads(mm[8 : 8 + hlen])
            base = 8 + hlen
            for k, info in hdr.items():
                if k == "__metadata__":
                    continue
                dt, _ = _ST_DTYPE[info["dtype"]]
                b0, b1 = info["data_offsets"]
                mv = memoryview(mm)[base + b0 : base + b1]
                t = torch.frombuffer(mv, dtype=dt).reshape(info["shape"])
                weights[k] = t.to(device=device)
                del t
                mv.release()
            mm.close()
    torch.cuda.synchronize()
    return weights


def save_safetensors(path, tensors):
    hdr = {}
    chunks = []
    off = 0
    for name, t in tensors.items():
        tc = t.detach().cpu().contiguous()
        if tc.dtype == torch.bfloat16:
            dt = "BF16"
            raw = tc.view(torch.uint16).numpy().tobytes()
        elif tc.dtype == torch.float32:
            dt = "F32"
            raw = tc.numpy().tobytes()
        elif tc.dtype == torch.int32:
            dt = "I32"
            raw = tc.numpy().tobytes()
        else:
            raise ValueError(f"Unsupported dtype {tc.dtype}")
        hdr[name] = {"dtype": dt, "shape": list(tc.shape), "data_offsets": [off, off + len(raw)]}
        chunks.append(raw)
        off += len(raw)
    hbytes = json.dumps(hdr, separators=(",", ":")).encode("utf-8")
    with open(path, "wb") as f:
        f.write(struct.pack("<Q", len(hbytes)))
        f.write(hbytes)
        for c in chunks:
            f.write(c)


# ---------------------------------------------------------------------------
# 5 Crisp Real Test Images (PIL-rendered, zero external downloads)
# ---------------------------------------------------------------------------
def _load_font(bold=True, mono=False, size=28):
    candidates = (
        [
            "/usr/share/fonts/liberation-mono/LiberationMono-Bold.ttf",
            "/usr/share/fonts/dejavu-sans-mono-fonts/DejaVuSansMono-Bold.ttf",
        ]
        if mono
        else [
            "/usr/share/fonts/dejavu-sans-fonts/DejaVuSans-Bold.ttf" if bold else "/usr/share/fonts/dejavu-sans-fonts/DejaVuSans.ttf",
            "/usr/share/fonts/liberation-sans/LiberationSans-Bold.ttf",
        ]
    )
    for p in candidates:
        if os.path.isfile(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def generate_test_images(out_dir):
    os.makedirs(out_dir, exist_ok=True)
    cases = []

    # 1. OCR Passkey Card (448x448)
    img1 = Image.new("RGB", (448, 448), (255, 255, 255))
    d = ImageDraw.Draw(img1)
    d.rectangle([16, 16, 432, 432], outline=(20, 40, 90), width=6)
    d.rectangle([16, 16, 432, 92], fill=(20, 40, 90))
    d.text((48, 36), "SECURITY ACCESS CARD", fill=(255, 255, 255), font=_load_font(True, False, 28))
    d.text((40, 145), "ACCESS CODE:", fill=(80, 80, 80), font=_load_font(True, False, 26))
    d.text((40, 185), "ORION-8472", fill=(180, 20, 20), font=_load_font(True, True, 44))
    d.line([40, 255, 408, 255], fill=(180, 180, 180), width=3)
    d.text((40, 280), "SECTOR:", fill=(80, 80, 80), font=_load_font(True, False, 26))
    d.text((40, 320), "NORDIC-9", fill=(10, 90, 40), font=_load_font(True, True, 44))
    cases.append((
        "ocr_passkey",
        img1,
        "Read the exact ACCESS CODE and SECTOR shown on this card. Reply in one short sentence.",
        "ORION-8472 / NORDIC-9",
    ))

    # 2. Labeled Bar Chart (512x448)
    img2 = Image.new("RGB", (512, 448), (255, 255, 255))
    d = ImageDraw.Draw(img2)
    d.text((130, 18), "Quarterly Metrics", fill=(20, 20, 20), font=_load_font(True, False, 28))
    d.line([65, 370, 475, 370], fill=(0, 0, 0), width=3)
    d.line([65, 75, 65, 370], fill=(0, 0, 0), width=3)
    for val in [0, 25, 50, 75, 100]:
        y = 370 - int(val * 2.8)
        d.line([60, y, 470, y], fill=(225, 225, 225), width=1)
        d.text((18, y - 10), str(val), fill=(60, 60, 60), font=_load_font(False, False, 18))
    bars = [
        ("Alpha", 25, (45, 110, 210)),
        ("Beta", 60, (40, 165, 85)),
        ("Gamma", 40, (235, 140, 30)),
        ("Delta", 85, (215, 45, 45)),
    ]
    for i, (lbl, val, col) in enumerate(bars):
        x0 = 95 + i * 95
        x1 = x0 + 62
        y0 = 370 - int(val * 2.8)
        d.rectangle([x0, y0, x1, 370], fill=col, outline=(20, 20, 20), width=2)
        d.text((x0 + 14, y0 - 28), str(val), fill=(0, 0, 0), font=_load_font(True, False, 22))
        d.text((x0 + 2, 382), lbl, fill=(0, 0, 0), font=_load_font(True, False, 20))
    cases.append((
        "bar_chart",
        img2,
        "Which bar is the tallest in this bar chart, and what is its exact numeric value? Reply concisely.",
        "Delta = 85",
    ))

    # 3. Geometric Shapes & Counting (448x448)
    img3 = Image.new("RGB", (448, 448), (255, 255, 255))
    d = ImageDraw.Draw(img3)
    # 3 red circles (top)
    for cx in [95, 224, 353]:
        d.ellipse([cx - 42, 48, cx + 42, 132], fill=(220, 30, 30), outline=(80, 0, 0), width=3)
    # 2 blue squares (middle)
    for cx in [145, 303]:
        d.rectangle([cx - 42, 178, cx + 42, 262], fill=(30, 90, 220), outline=(0, 20, 80), width=3)
    # 1 green triangle (bottom)
    d.polygon([(224, 300), (170, 400), (278, 400)], fill=(30, 175, 65), outline=(0, 70, 20))
    cases.append((
        "shapes_count",
        img3,
        "Count the exact number of red circles, blue squares, and green triangles in this image. Reply concisely.",
        "3 red circles, 2 blue squares, 1 green triangle",
    ))

    # 4. Code Screenshot (640x384)
    img4 = Image.new("RGB", (640, 384), (24, 28, 36))
    d = ImageDraw.Draw(img4)
    d.rectangle([0, 0, 640, 44], fill=(40, 46, 58))
    d.ellipse([18, 14, 34, 30], fill=(235, 85, 80))
    d.ellipse([44, 14, 60, 30], fill=(240, 190, 65))
    d.ellipse([70, 14, 86, 30], fill=(85, 200, 95))
    d.text((115, 11), "compute.py", fill=(210, 215, 225), font=_load_font(True, True, 20))
    code_lines = [
        ("1  def compute(x):", (130, 200, 255)),
        ("2      y = x * 3 + 5", (235, 235, 235)),
        ("3      return y * 2", (150, 235, 160)),
        ("4", (120, 125, 135)),
        ("5  # What does compute(7) return?", (245, 210, 115)),
    ]
    fmono = _load_font(True, True, 28)
    for idx, (line, col) in enumerate(code_lines):
        d.text((28, 76 + idx * 54), line, fill=col, font=fmono)
    cases.append((
        "code_snippet",
        img4,
        "Read the Python function in the image. What exact integer does compute(7) return? Show the brief calculation.",
        "52 ((7*3+5)*2)",
    ))

    # 5. High-Res 3x3 Data Table (768x512)
    img5 = Image.new("RGB", (768, 512), (255, 255, 255))
    d = ImageDraw.Draw(img5)
    d.text((220, 24), "Regional Output Table", fill=(20, 30, 60), font=_load_font(True, False, 30))
    cols = ["Item", "Q1", "Q2", "Q3"]
    rows = [
        ["Alpha", "12", "18", "24"],
        ["Beta", "15", "25", "30"],
        ["Gamma", "10", "20", "35"],
    ]
    x0, y0, cw, rh = 44, 88, 170, 92
    # Header
    d.rectangle([x0, y0, x0 + 4 * cw, y0 + rh], fill=(30, 65, 125))
    fh = _load_font(True, False, 28)
    fc = _load_font(True, True, 28)
    for c_i, c_name in enumerate(cols):
        d.rectangle([x0 + c_i * cw, y0, x0 + (c_i + 1) * cw, y0 + rh], outline=(20, 20, 20), width=3)
        d.text((x0 + c_i * cw + 45, y0 + 28), c_name, fill=(255, 255, 255), font=fh)
    for r_i, row in enumerate(rows):
        ry = y0 + (r_i + 1) * rh
        bg = (242, 246, 252) if r_i % 2 == 1 else (255, 255, 255)
        d.rectangle([x0, ry, x0 + 4 * cw, ry + rh], fill=bg)
        for c_i, val in enumerate(row):
            d.rectangle([x0 + c_i * cw, ry, x0 + (c_i + 1) * cw, ry + rh], outline=(20, 20, 20), width=3)
            d.text((x0 + c_i * cw + 42, ry + 28), val, fill=(15, 15, 15), font=fc)
    cases.append((
        "data_table",
        img5,
        "From the table in this image, list the exact Q1, Q2, and Q3 values for Beta and compute their sum. Reply concisely.",
        "Beta: 15, 25, 30; sum = 70",
    ))

    meta = []
    for idx, (name, img, question, expected) in enumerate(cases):
        png_path = os.path.join(out_dir, f"img_{idx}_{name}.png")
        rgb_path = os.path.join(out_dir, f"img_{idx}_{name}.rgb")
        img.save(png_path)
        arr = np.asarray(img, dtype=np.uint8)
        with open(rgb_path, "wb") as f:
            f.write(arr.tobytes())
        h, w, _ = arr.shape
        meta.append({
            "index": idx,
            "name": name,
            "width": int(w),
            "height": int(h),
            "grid_t": 1,
            "grid_h": int(h // 16),
            "grid_w": int(w // 16),
            "n_vis_tokens": int((h // 32) * (w // 32)),
            "png": png_path,
            "rgb": rgb_path,
            "question": question,
            "expected": expected,
        })
    return meta


# ---------------------------------------------------------------------------
# Exact HuggingFace Qwen3-VL-8B-Instruct PyTorch Reference
# ---------------------------------------------------------------------------
def preprocess_rgb_to_patches(rgb_u8, patch_size=16, temporal_patch_size=2, merge_size=2):
    """rgb_u8: [H, W, 3] uint8 -> patches [N, 3*2*16*16] float32, grid_thw (1, H//16, W//16)."""
    h, w, c = rgb_u8.shape
    assert h % (patch_size * merge_size) == 0 and w % (patch_size * merge_size) == 0
    x = (rgb_u8.astype(np.float32) / 255.0 - 0.5) / 0.5  # [H, W, 3]
    x = np.transpose(x, (2, 0, 1))  # [3, H, W]
    patches = np.stack([x, x], axis=0)  # [2, 3, H, W]
    gh, gw = h // patch_size, w // patch_size
    patches = patches.reshape(
        1, temporal_patch_size, c, gh // merge_size, merge_size, patch_size, gw // merge_size, merge_size, patch_size
    )
    patches = patches.transpose(0, 3, 6, 4, 7, 2, 1, 5, 8)
    flat = patches.reshape(gh * gw, c * temporal_patch_size * patch_size * patch_size)
    return flat, (1, gh, gw)


def rotate_half(x):
    half = x.shape[-1] // 2
    return torch.cat((-x[..., half:], x[..., :half]), dim=-1)


def rms_norm(x, w, eps=1e-6):
    dt = x.dtype
    xf = x.float()
    xf = xf * torch.rsqrt(xf.pow(2).mean(-1, keepdim=True) + eps)
    return (xf.to(dt)) * w


class Qwen3VLRef:
    def __init__(self, ckpt_dir, device="cuda"):
        self.cfg = json.load(open(os.path.join(ckpt_dir, "config.json")))
        self.vcfg = self.cfg["vision_config"]
        self.tcfg = self.cfg["text_config"]
        self.device = device
        t0 = time.perf_counter()
        self.w = load_safetensors_dir(ckpt_dir, device=device)
        self.load_ms = (time.perf_counter() - t0) * 1000.0

        # Pre-flatten patch_embed weight [1152, 3, 2, 16, 16] -> [1152, 1536]
        self.patch_w = self.w["model.visual.patch_embed.proj.weight"].reshape(self.vcfg["hidden_size"], -1)
        self.patch_b = self.w["model.visual.patch_embed.proj.bias"]
        self.pos_embed = self.w["model.visual.pos_embed.weight"]
        self.num_grid_per_side = int(round(self.vcfg["num_position_embeddings"] ** 0.5))

        # Vision RoPE inv_freq (dim = head_dim // 2 = 36 -> 18 freqs)
        v_hd = self.vcfg["hidden_size"] // self.vcfg["num_heads"]
        v_rot_dim = v_hd // 2
        self.v_inv_freq = 1.0 / (10000.0 ** (torch.arange(0, v_rot_dim, 2, dtype=torch.float32, device=device) / v_rot_dim))

        # Text MRoPE inv_freq
        t_hd = self.tcfg["head_dim"]
        theta = float(self.tcfg["rope_theta"])
        self.t_inv_freq = 1.0 / (theta ** (torch.arange(0, t_hd, 2, dtype=torch.float32, device=device) / t_hd))
        self.mrope_section = self.tcfg["rope_scaling"]["mrope_section"]

    def _fast_pos_embed_interpolate(self, grid_t, grid_h, grid_w):
        S = self.num_grid_per_side
        ms = self.vcfg["spatial_merge_size"]
        h_idxs = torch.linspace(0, S - 1, grid_h)
        w_idxs = torch.linspace(0, S - 1, grid_w)
        h0 = h_idxs.int()
        w0 = w_idxs.int()
        h1 = (h0 + 1).clamp(max=S - 1)
        w1 = (w0 + 1).clamp(max=S - 1)
        dh = h_idxs - h0
        dw = w_idxs - w0
        bh0 = h0 * S
        bh1 = h1 * S
        idxs = torch.stack([
            (bh0[:, None] + w0[None, :]).flatten(),
            (bh0[:, None] + w1[None, :]).flatten(),
            (bh1[:, None] + w0[None, :]).flatten(),
            (bh1[:, None] + w1[None, :]).flatten(),
        ]).long().to(self.device)
        wts = torch.stack([
            ((1 - dh)[:, None] * (1 - dw)[None, :]).flatten(),
            ((1 - dh)[:, None] * dw[None, :]).flatten(),
            (dh[:, None] * (1 - dw)[None, :]).flatten(),
            (dh[:, None] * dw[None, :]).flatten(),
        ]).to(dtype=self.pos_embed.dtype, device=self.device)
        pe = (self.pos_embed[idxs] * wts[:, :, None]).sum(dim=0)
        pe = pe.repeat(grid_t, 1)
        pe = pe.view(grid_t, grid_h // ms, ms, grid_w // ms, ms, -1).permute(0, 1, 3, 2, 4, 5).flatten(0, 4)
        return pe

    def _rot_pos_emb(self, grid_t, grid_h, grid_w):
        ms = self.vcfg["spatial_merge_size"]
        max_hw = max(grid_h, grid_w)
        seq = torch.arange(max_hw, device=self.device, dtype=torch.float32)
        ftab = torch.outer(seq, self.v_inv_freq)
        mh, mw = grid_h // ms, grid_w // ms
        br = torch.arange(mh, device=self.device)
        bc = torch.arange(mw, device=self.device)
        ir = torch.arange(ms, device=self.device)
        ic = torch.arange(ms, device=self.device)
        ridx = (br[:, None, None, None] * ms + ir[None, None, :, None]).expand(mh, mw, ms, ms).reshape(-1)
        cidx = (bc[None, :, None, None] * ms + ic[None, None, None, :]).expand(mh, mw, ms, ms).reshape(-1)
        coords = torch.stack((ridx, cidx), dim=-1)
        if grid_t > 1:
            coords = coords.repeat(grid_t, 1)
        freqs = ftab[coords].flatten(1)
        emb = torch.cat((freqs, freqs), dim=-1)
        return emb.cos(), emb.sin()

    def _run_merger(self, x, prefix, postshuffle_norm):
        ms2 = self.vcfg["spatial_merge_size"] ** 2
        hdim = self.vcfg["hidden_size"] * ms2
        nw = self.w[f"{prefix}.norm.weight"]
        nb = self.w[f"{prefix}.norm.bias"]
        if postshuffle_norm:
            x = F.layer_norm(x.view(-1, hdim), (hdim,), nw, nb, 1e-6)
        else:
            x = F.layer_norm(x, (self.vcfg["hidden_size"],), nw, nb, 1e-6).view(-1, hdim)
        x = F.linear(x, self.w[f"{prefix}.linear_fc1.weight"], self.w[f"{prefix}.linear_fc1.bias"])
        x = F.gelu(x)  # exact GELU in Qwen3VLVisionPatchMerger
        x = F.linear(x, self.w[f"{prefix}.linear_fc2.weight"], self.w[f"{prefix}.linear_fc2.bias"])
        return x

    @torch.inference_mode()
    def encode_vision(self, pixel_values, grid_thw):
        grid_t, grid_h, grid_w = grid_thw
        x = pixel_values.to(device=self.device, dtype=torch.bfloat16)
        x = F.linear(x, self.patch_w, self.patch_b)
        x = x + self._fast_pos_embed_interpolate(grid_t, grid_h, grid_w)
        cos, sin = self._rot_pos_emb(grid_t, grid_h, grid_w)
        cos_u = cos.unsqueeze(-2)
        sin_u = sin.unsqueeze(-2)

        N = x.shape[0]
        H = self.vcfg["num_heads"]
        Dh = self.vcfg["hidden_size"] // H
        scale = Dh ** -0.5
        ds_idxs = self.vcfg["deepstack_visual_indexes"]
        ds_list = []

        for l in range(self.vcfg["depth"]):
            p = f"model.visual.blocks.{l}"
            xn = F.layer_norm(x, (self.vcfg["hidden_size"],), self.w[f"{p}.norm1.weight"], self.w[f"{p}.norm1.bias"], 1e-6)
            qkv = F.linear(xn, self.w[f"{p}.attn.qkv.weight"], self.w[f"{p}.attn.qkv.bias"])
            q, k, v = qkv.reshape(N, 3, H, Dh).permute(1, 0, 2, 3).unbind(0)
            qf = q.float()
            kf = k.float()
            q = ((qf * cos_u) + (rotate_half(qf) * sin_u)).to(torch.bfloat16)
            k = ((kf * cos_u) + (rotate_half(kf) * sin_u)).to(torch.bfloat16)
            # [1, H, N, Dh]
            q4 = q.transpose(0, 1).unsqueeze(0)
            k4 = k.transpose(0, 1).unsqueeze(0)
            v4 = v.transpose(0, 1).unsqueeze(0)
            ao = F.scaled_dot_product_attention(q4, k4, v4, is_causal=False, scale=scale)
            ao = ao.squeeze(0).transpose(0, 1).reshape(N, self.vcfg["hidden_size"]).contiguous()
            ao = F.linear(ao, self.w[f"{p}.attn.proj.weight"], self.w[f"{p}.attn.proj.bias"])
            x = x + ao

            xn2 = F.layer_norm(x, (self.vcfg["hidden_size"],), self.w[f"{p}.norm2.weight"], self.w[f"{p}.norm2.bias"], 1e-6)
            mh = F.linear(xn2, self.w[f"{p}.mlp.linear_fc1.weight"], self.w[f"{p}.mlp.linear_fc1.bias"])
            mh = F.gelu(mh, approximate="tanh")
            mo = F.linear(mh, self.w[f"{p}.mlp.linear_fc2.weight"], self.w[f"{p}.mlp.linear_fc2.bias"])
            x = x + mo

            if l in ds_idxs:
                k_idx = ds_idxs.index(l)
                ds_list.append(self._run_merger(x, f"model.visual.deepstack_merger_list.{k_idx}", True))

        vis_out = self._run_merger(x, "model.visual.merger", False)
        return vis_out, ds_list

    def get_rope_index_single(self, input_ids, grid_thw):
        """Returns pos_ids [3, S] (long) and rope_delta (int) for single-image prompt."""
        img_tok = self.cfg["image_token_id"]
        ms = self.vcfg["spatial_merge_size"]
        ed = input_ids.index(img_tok)
        t, h, w = grid_thw
        lt, lh, lw = t, h // ms, w // ms
        n_img = lt * lh * lw
        S = len(input_ids)
        pos = torch.zeros((3, S), dtype=torch.long, device=self.device)
        # Prefix text
        ar_pre = torch.arange(ed, device=self.device)
        pos[:, :ed] = ar_pre[None, :]
        # Image grid
        t_idx = torch.arange(lt, device=self.device).view(-1, 1).expand(-1, lh * lw).flatten() + ed
        h_idx = torch.arange(lh, device=self.device).view(1, -1, 1).expand(lt, -1, lw).flatten() + ed
        w_idx = torch.arange(lw, device=self.device).view(1, 1, -1).expand(lt, lh, -1).flatten() + ed
        pos[0, ed : ed + n_img] = t_idx
        pos[1, ed : ed + n_img] = h_idx
        pos[2, ed : ed + n_img] = w_idx
        # Suffix text
        st = ed + n_img
        st_idx = int(pos[:, :st].max().item()) + 1
        rem = S - st
        if rem > 0:
            ar_suf = torch.arange(rem, device=self.device) + st_idx
            pos[:, st:] = ar_suf[None, :]
        delta = int(pos.max().item()) + 1 - S
        return pos, delta

    def compute_mrope_cos_sin(self, pos_ids):
        """pos_ids: [3, B, S] -> cos, sin [B, S, Dh] in bf16."""
        # freqs: [3, B, S, Dh//2]
        freqs = torch.einsum("d,cbs->cbsd", self.t_inv_freq, pos_ids.float())
        freqs_t = freqs[0].clone()
        for dim, offset in ((1, 1), (2, 2)):
            length = self.mrope_section[dim] * 3
            idx = slice(offset, length, 3)
            freqs_t[..., idx] = freqs[dim, ..., idx]
        emb = torch.cat((freqs_t, freqs_t), dim=-1)
        return emb.cos().to(torch.bfloat16), emb.sin().to(torch.bfloat16)

    @torch.inference_mode()
    def llm_forward(self, inputs_embeds, pos_ids, kv_cache, cache_pos, visual_mask=None, deepstack_embeds=None):
        """Single forward (prefill or decode) with static preallocated KV cache."""
        B, S, D = inputs_embeds.shape
        Hq = self.tcfg["num_attention_heads"]
        Hkv = self.tcfg["num_key_value_heads"]
        Dh = self.tcfg["head_dim"]
        eps = float(self.tcfg["rms_norm_eps"])
        scale = Dh ** -0.5

        cos, sin = self.compute_mrope_cos_sin(pos_ids)  # [B, S, Dh]
        cos_u = cos.unsqueeze(1)
        sin_u = sin.unsqueeze(1)
        h = inputs_embeds

        for l in range(self.tcfg["num_hidden_layers"]):
            p = f"model.language_model.layers.{l}"
            xn = rms_norm(h, self.w[f"{p}.input_layernorm.weight"], eps)
            q = F.linear(xn, self.w[f"{p}.self_attn.q_proj.weight"]).view(B, S, Hq, Dh)
            k = F.linear(xn, self.w[f"{p}.self_attn.k_proj.weight"]).view(B, S, Hkv, Dh)
            v = F.linear(xn, self.w[f"{p}.self_attn.v_proj.weight"]).view(B, S, Hkv, Dh)
            q = rms_norm(q, self.w[f"{p}.self_attn.q_norm.weight"], eps).transpose(1, 2)
            k = rms_norm(k, self.w[f"{p}.self_attn.k_norm.weight"], eps).transpose(1, 2)
            v = v.transpose(1, 2)
            q = (q * cos_u) + (rotate_half(q) * sin_u)
            k = (k * cos_u) + (rotate_half(k) * sin_u)

            kc, vc = kv_cache[l]
            kc[:, :, cache_pos : cache_pos + S, :] = k
            vc[:, :, cache_pos : cache_pos + S, :] = v
            k_full = kc[:, :, : cache_pos + S, :]
            v_full = vc[:, :, : cache_pos + S, :]
            ao = F.scaled_dot_product_attention(q, k_full, v_full, is_causal=(S > 1), scale=scale, enable_gqa=True)
            ao = ao.transpose(1, 2).reshape(B, S, Hq * Dh)
            h = h + F.linear(ao, self.w[f"{p}.self_attn.o_proj.weight"])

            xn2 = rms_norm(h, self.w[f"{p}.post_attention_layernorm.weight"], eps)
            gate = F.linear(xn2, self.w[f"{p}.mlp.gate_proj.weight"])
            up = F.linear(xn2, self.w[f"{p}.mlp.up_proj.weight"])
            h = h + F.linear(F.silu(gate) * up, self.w[f"{p}.mlp.down_proj.weight"])

            if deepstack_embeds is not None and l < len(deepstack_embeds):
                h[0, visual_mask, :] = h[0, visual_mask, :] + deepstack_embeds[l]

        h = rms_norm(h, self.w["model.language_model.norm.weight"], eps)
        logits = F.linear(h[:, -1:, :], self.w["lm_head.weight"]).float()
        return logits[:, 0, :]

    def alloc_kv(self, B, max_ctx):
        nl = self.tcfg["num_hidden_layers"]
        Hkv = self.tcfg["num_key_value_heads"]
        Dh = self.tcfg["head_dim"]
        return [
            (
                torch.empty((B, Hkv, max_ctx, Dh), dtype=torch.bfloat16, device=self.device),
                torch.empty((B, Hkv, max_ctx, Dh), dtype=torch.bfloat16, device=self.device),
            )
            for _ in range(nl)
        ]

    @torch.inference_mode()
    def generate_vlm(self, rgb_u8, input_ids, max_new=64, eos_ids=(151645, 151643), collect_logits=0):
        patches_np, grid_thw = preprocess_rgb_to_patches(rgb_u8)
        patches = torch.from_numpy(patches_np).to(self.device)
        vis_out, ds_list = self.encode_vision(patches, grid_thw)

        ids_t = torch.tensor([input_ids], dtype=torch.long, device=self.device)
        emb = F.embedding(ids_t, self.w["model.language_model.embed_tokens.weight"])
        vis_mask = ids_t[0] == self.cfg["image_token_id"]
        emb[0, vis_mask, :] = vis_out

        pos_ids, rope_delta = self.get_rope_index_single(input_ids, grid_thw)
        S = len(input_ids)
        kv = self.alloc_kv(1, S + max_new + 4)

        logits = self.llm_forward(emb, pos_ids.unsqueeze(1), kv, 0, visual_mask=vis_mask, deepstack_embeds=ds_list)
        saved_logits = [logits[0].clone()] if collect_logits > 0 else []
        tok = int(logits[0].argmax().item())
        gen = [tok]
        cur_len = S

        for step in range(1, max_new):
            if tok in eos_ids:
                break
            nxt_t = torch.tensor([[tok]], dtype=torch.long, device=self.device)
            nxt_emb = F.embedding(nxt_t, self.w["model.language_model.embed_tokens.weight"])
            p = cur_len + rope_delta
            p3 = torch.full((3, 1, 1), p, dtype=torch.long, device=self.device)
            logits = self.llm_forward(nxt_emb, p3, kv, cur_len)
            if len(saved_logits) < collect_logits:
                saved_logits.append(logits[0].clone())
            tok = int(logits[0].argmax().item())
            gen.append(tok)
            cur_len += 1
            if tok in eos_ids:
                break

        return gen, vis_out, ds_list, saved_logits


def run_qa(args):
    tok = QwenTokenizer(args.ckpt_dir)
    cases = generate_test_images(args.img_dir)
    for c in cases:
        c["prompt_ids"] = tok.build_vlm_prompt(c["question"], c["n_vis_tokens"])
    with open(os.path.join(args.img_dir, "cases.json"), "w") as f:
        json.dump(cases, f, indent=2)

    if args.only_gen_images:
        print(f"Generated {len(cases)} test images & cases.json in {args.img_dir}")
        return

    torch.cuda.reset_peak_memory_stats()
    model = Qwen3VLRef(args.ckpt_dir)
    print(f"[PT] Loaded Qwen3-VL-8B-Instruct in {model.load_ms:.1f} ms")

    results = []
    for c in cases:
        rgb = np.fromfile(c["rgb"], dtype=np.uint8).reshape(c["height"], c["width"], 3)
        t0 = time.perf_counter()
        gen, vis_out, ds_list, tf_logits = model.generate_vlm(
            rgb, c["prompt_ids"], max_new=args.max_new, collect_logits=args.tf_steps
        )
        torch.cuda.synchronize()
        dt_ms = (time.perf_counter() - t0) * 1000.0
        ans = tok.decode([x for x in gen if x not in (151645, 151643)]).strip()
        print(f"\n=== Case {c['index']} ({c['name']}, {c['width']}x{c['height']}, {c['n_vis_tokens']} vis toks) ===")
        print(f"Q: {c['question']}")
        print(f"Expected: {c['expected']}")
        print(f"PT Answer ({len(gen)} toks, {dt_ms:.1f} ms): {ans}")

        # Save reference ViT + DeepStack + teacher-forced logits for parity checks
        ref_tensors = {
            "vis_out": vis_out.float(),
            "ds0": ds_list[0].float(),
            "ds1": ds_list[1].float(),
            "ds2": ds_list[2].float(),
        }
        for i, lg in enumerate(tf_logits):
            ref_tensors[f"p{i}"] = lg.float()
        ref_path = os.path.join(args.img_dir, f"pt_ref_{c['index']}.safetensors")
        save_safetensors(ref_path, ref_tensors)

        results.append({
            "index": c["index"],
            "name": c["name"],
            "width": c["width"],
            "height": c["height"],
            "n_vis_tokens": c["n_vis_tokens"],
            "prompt_len": len(c["prompt_ids"]),
            "gen_ids": gen,
            "answer": ans,
            "expected": c["expected"],
            "total_ms": dt_ms,
            "ref_path": ref_path,
        })

    peak_gib = torch.cuda.max_memory_allocated() / (1024.0 ** 3)
    out = {
        "torch_version": torch.__version__,
        "load_ms": model.load_ms,
        "peak_vram_gib": peak_gib,
        "cases": results,
    }
    out_path = args.out_json or os.path.join(args.img_dir, "pt_qa_results.json")
    with open(out_path, "w") as f:
        json.dump(out, f, indent=2)
    print(f"\n[PT] Peak VRAM: {peak_gib:.2f} GiB | Saved: {out_path}")


def run_bench(args):
    torch.cuda.reset_peak_memory_stats()
    model = Qwen3VLRef(args.ckpt_dir)
    tok = QwenTokenizer(args.ckpt_dir)
    print(f"[PT-BENCH] Loaded in {model.load_ms:.1f} ms | torch={torch.__version__}")

    # 1. Vision Encode Latency across 4 resolutions
    vit_results = {}
    for w, h in [(224, 224), (448, 448), (768, 512), (1024, 1024)]:
        rng = np.random.default_rng(42)
        rgb = rng.integers(0, 256, size=(h, w, 3), dtype=np.uint8)
        patches_np, grid_thw = preprocess_rgb_to_patches(rgb)
        patches = torch.from_numpy(patches_np).to("cuda")
        # Warmup
        for _ in range(3):
            model.encode_vision(patches, grid_thw)
        torch.cuda.synchronize()
        iters = 10
        times = []
        for _ in range(iters):
            t0 = time.perf_counter()
            model.encode_vision(patches, grid_thw)
            torch.cuda.synchronize()
            times.append((time.perf_counter() - t0) * 1000.0)
        med = float(np.median(times))
        vit_results[f"{w}x{h}"] = {"median_ms": med, "patches": patches.shape[0], "vis_tokens": patches.shape[0] // 4}
        print(f"  ViT {w}x{h} (N={patches.shape[0]}): {med:.2f} ms")

    # 2. Multimodal TTFT (ViT + LLM Prefill)
    ttft_results = {}
    for w, h in [(448, 448), (768, 512)]:
        rng = np.random.default_rng(43)
        rgb = rng.integers(0, 256, size=(h, w, 3), dtype=np.uint8)
        patches_np, grid_thw = preprocess_rgb_to_patches(rgb)
        patches = torch.from_numpy(patches_np).to("cuda")
        n_vis = patches.shape[0] // 4
        prompt_ids = tok.build_vlm_prompt("Describe this image in detail.", n_vis)
        ids_t = torch.tensor([prompt_ids], dtype=torch.long, device="cuda")
        vis_mask = ids_t[0] == model.cfg["image_token_id"]
        pos_ids, _ = model.get_rope_index_single(prompt_ids, grid_thw)
        kv = model.alloc_kv(1, len(prompt_ids) + 16)

        def one_ttft():
            vo, ds = model.encode_vision(patches, grid_thw)
            emb = F.embedding(ids_t, model.w["model.language_model.embed_tokens.weight"])
            emb[0, vis_mask, :] = vo
            lg = model.llm_forward(emb, pos_ids.unsqueeze(1), kv, 0, visual_mask=vis_mask, deepstack_embeds=ds)
            return int(lg[0].argmax().item())

        for _ in range(2):
            one_ttft()
        torch.cuda.synchronize()
        times = []
        for _ in range(5):
            t0 = time.perf_counter()
            one_ttft()
            torch.cuda.synchronize()
            times.append((time.perf_counter() - t0) * 1000.0)
        med = float(np.median(times))
        ttft_results[f"{w}x{h}"] = {"median_ms": med, "prompt_tokens": len(prompt_ids), "vis_tokens": n_vis}
        print(f"  TTFT {w}x{h} (S={len(prompt_ids)}, vis={n_vis}): {med:.2f} ms")
        del kv

    # 3. Decode tok/s (B=1, 8, 32, S=512)
    decode_results = {}
    S_ctx = 512
    steps = 32
    for B in [1, 8, 32]:
        kv = model.alloc_kv(B, S_ctx + steps + 16)
        # Seed dummy KV at S_ctx
        toks = torch.full((B, 1), 100, dtype=torch.long, device="cuda")
        # Warmup 4 steps
        for s in range(4):
            emb = F.embedding(toks, model.w["model.language_model.embed_tokens.weight"])
            p3 = torch.full((3, B, 1), S_ctx + s, dtype=torch.long, device="cuda")
            model.llm_forward(emb, p3, kv, S_ctx + s)
        torch.cuda.synchronize()
        t0 = time.perf_counter()
        for s in range(steps):
            emb = F.embedding(toks, model.w["model.language_model.embed_tokens.weight"])
            p3 = torch.full((3, B, 1), S_ctx + 4 + s, dtype=torch.long, device="cuda")
            lg = model.llm_forward(emb, p3, kv, S_ctx + 4 + s)
            toks = lg.argmax(dim=-1, keepdim=True)
        torch.cuda.synchronize()
        dt = time.perf_counter() - t0
        tps = (B * steps) / dt
        decode_results[f"B{B}_S{S_ctx}"] = {"tok_s": tps, "ms_per_step": (dt * 1000.0) / steps}
        print(f"  Decode B={B} S={S_ctx}: {tps:.1f} tok/s ({(dt*1000.0)/steps:.2f} ms/step)")
        del kv
        torch.cuda.empty_cache()

    peak_gib = torch.cuda.max_memory_allocated() / (1024.0 ** 3)
    out = {
        "torch_version": torch.__version__,
        "load_ms": model.load_ms,
        "peak_vram_gib": peak_gib,
        "vit": vit_results,
        "ttft": ttft_results,
        "decode": decode_results,
    }
    out_path = args.out_json or "/tmp/wave5_results/pt_bench_qwen3_vl.json"
    with open(out_path, "w") as f:
        json.dump(out, f, indent=2)
    print(f"[PT-BENCH] Peak VRAM: {peak_gib:.2f} GiB | Saved: {out_path}")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--ckpt-dir", default="/tmp/ckpts/qwen3_vl_8b")
    ap.add_argument("--img-dir", default="/tmp/wave5_results/vlm_cases")
    ap.add_argument("--mode", choices=["qa", "bench"], default="qa")
    ap.add_argument("--only-gen-images", action="store_true")
    ap.add_argument("--max-new", type=int, default=128)
    ap.add_argument("--tf-steps", type=int, default=16)
    ap.add_argument("--out-json", default="")
    args = ap.parse_args()
    if args.mode == "qa":
        run_qa(args)
    else:
        run_bench(args)


if __name__ == "__main__":
    main()
