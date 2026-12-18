#!/usr/bin/env python3
"""Generate deterministic, SHA-256-hashed realistic corpora for Text, W2 (Vision-SigLIP2), and Multimodal-Qwen3-VL-8B."""

import hashlib
import os

import numpy as np
from PIL import Image, ImageDraw
from transformers import AutoTokenizer

OUT = "./bench/ml/embed/data"
os.makedirs(f"{OUT}/vision_imgs", exist_ok=True)
os.makedirs(f"{OUT}/vl_shard", exist_ok=True)

tok = AutoTokenizer.from_pretrained("./models/qwen3-embed-0.6b")
rng = np.random.default_rng(20261217)

WORDS = [
    "event",
    "click",
    "pixel",
    "checkout",
    "product",
    "catalog",
    "wireless",
    "headphones",
    "running",
    "shoes",
    "lightweight",
    "waterproof",
    "stainless",
    "insulated",
    "coffee",
    "jacket",
    "outdoor",
    "camera",
    "sensor",
    "battery",
    "charging",
    "premium",
    "leather",
    "backpack",
    "laptop",
    "stand",
    "ergonomic",
    "mechanical",
    "keyboard",
    "monitor",
    "display",
    "smartwatch",
    "fitness",
    "tracker",
    "bluetooth",
    "speaker",
    "portable",
    "travel",
    "kitchen",
    "blender",
    "espresso",
    "organic",
    "cotton",
    "sweater",
    "denim",
    "sneakers",
    "sunglasses",
    "ranking",
    "conversion",
    "impression",
    "session",
    "browser",
    "mobile",
    "feed",
    "reel",
    "merchant",
    "inventory",
    "discount",
    "shipping",
    "delivery",
    "review",
    "rating",
    "verified",
]


def make_text_approx_tokens(idx, target_toks):
    # Deterministic unique text hitting target_toks closely
    w_cnt = max(4, int(target_toks * 0.72))
    chosen = rng.choice(WORDS, size=w_cnt)
    s = (
        f"item_{idx} sku_{100000 + idx} cat_{idx % 37} price=${10 + (idx % 190)}.99 "
        + " ".join(chosen)
    )
    ids = tok.encode(s, add_special_tokens=False)
    while len(ids) < target_toks:
        extra = " " + " ".join(rng.choice(WORDS, size=max(8, target_toks - len(ids))))
        s += extra
        ids = tok.encode(s, add_special_tokens=False)
    return tok.decode(ids[: max(1, target_toks - 1)], skip_special_tokens=True).replace(
        "\n", " "
    )


def sample_text_mixed_len():
    # 50% 3P (p50=80, p95=190, p99=275), 50% 1P (p50=105, p95=340, p99=370)
    u = rng.random()
    if rng.random() < 0.5:
        if u < 0.50:
            return int(rng.integers(24, 81))
        if u < 0.95:
            return int(rng.integers(81, 191))
        if u < 0.99:
            return int(rng.integers(191, 276))
        return int(rng.integers(276, 360))
    else:
        if u < 0.50:
            return int(rng.integers(32, 106))
        if u < 0.95:
            return int(rng.integers(106, 341))
        if u < 0.99:
            return int(rng.integers(341, 371))
        return int(rng.integers(371, 480))


def sample_vl_text_len():
    # Heavy-tailed product description (16..2048, median ~120, p95 ~1100, p99 ~2048)
    u = rng.random()
    if u < 0.50:
        return int(rng.integers(16, 125))
    if u < 0.85:
        return int(rng.integers(125, 450))
    if u < 0.95:
        return int(rng.integers(450, 1100))
    return int(rng.integers(1100, 2000))


def write_corpus(path, lines):
    with open(path, "w") as f:
        for line in lines:
            f.write(line.replace("\n", " ").strip() + "\n")
    h = hashlib.sha256(open(path, "rb").read()).hexdigest()[:16]
    lens = [len(tok.encode(line, add_special_tokens=False)) + 1 for line in lines]
    print(
        f"WROTE {path}: n={len(lines)} p50={np.percentile(lens, 50):.0f} p95={np.percentile(lens, 95):.0f} p99={np.percentile(lens, 99):.0f} total_toks={sum(lens)} sha256={h}"
    )


# W1a: Text-200 (512 docs x ~200 tok)
write_corpus(
    f"{OUT}/text_200.txt", [make_text_approx_tokens(i, 200) for i in range(512)]
)
# W1b: Text-Mixed empirical 3P+1P (512 docs)
write_corpus(
    f"{OUT}/text_mixed.txt",
    [make_text_approx_tokens(10000 + i, sample_text_mixed_len()) for i in range(512)],
)
# W1c: Text-450 (256 docs) & Long-Stress 450..2048 (128 docs)
write_corpus(
    f"{OUT}/text_450.txt", [make_text_approx_tokens(20000 + i, 450) for i in range(256)]
)
write_corpus(
    f"{OUT}/long_stress.txt",
    [
        make_text_approx_tokens(30000 + i, int(rng.integers(450, 2048)))
        for i in range(128)
    ],
)

# W2: Vision-SigLIP2 64 unique JPEG (70%) + WebP (30%) product crops (mixed 384..768)
vision_paths = []
sizes = [384, 512, 640, 768]
for i in range(64):
    sz = int(sizes[i % len(sizes)])
    # Structured synthetic product-like image (not pure noise so JPEG compression is realistic!)
    arr = np.zeros((sz, sz, 3), dtype=np.uint8)
    bg = rng.integers(180, 250, size=(3,), dtype=np.uint8)
    arr[:, :] = bg
    im = Image.fromarray(arr, mode="RGB")
    dr = ImageDraw.Draw(im)
    for _ in range(8):
        x0, y0 = int(rng.integers(0, sz // 2)), int(rng.integers(0, sz // 2))
        x1, y1 = int(rng.integers(sz // 2, sz)), int(rng.integers(sz // 2, sz))
        col = tuple(int(c) for c in rng.integers(20, 220, size=(3,)))
        dr.rectangle([x0, y0, x1, y1], fill=col)
    if i % 10 < 7:
        p = f"{OUT}/vision_imgs/img_{i:03d}.jpg"
        im.save(p, format="JPEG", quality=85)
    else:
        p = f"{OUT}/vision_imgs/img_{i:03d}.webp"
        im.save(p, format="WEBP", quality=85)
    vision_paths.append(p)
with open(f"{OUT}/vision_imgs/manifest.txt", "w") as f:
    for p in vision_paths:
        f.write(p + "\n")
print(f"WROTE {OUT}/vision_imgs/manifest.txt: n={len(vision_paths)} (70% JPEG, 30% WebP)")

# W3: Qwen3-VL-8B 64 product listings (576x576 JPEG/WebP + heavy-tailed text 16..2048)
vl_imgs = []
vl_texts = []
for i in range(64):
    sz = 576
    arr = np.full((sz, sz, 3), int(rng.integers(200, 250)), dtype=np.uint8)
    im = Image.fromarray(arr, mode="RGB")
    dr = ImageDraw.Draw(im)
    for _ in range(10):
        x0, y0 = int(rng.integers(0, sz // 2)), int(rng.integers(0, sz // 2))
        x1, y1 = int(rng.integers(sz // 2, sz)), int(rng.integers(sz // 2, sz))
        col = tuple(int(c) for c in rng.integers(10, 230, size=(3,)))
        dr.ellipse([x0, y0, x1, y1], fill=col)
    if i % 10 < 7:
        p = f"{OUT}/vl_shard/prod_{i:03d}.jpg"
        im.save(p, format="JPEG", quality=85)
    else:
        p = f"{OUT}/vl_shard/prod_{i:03d}.webp"
        im.save(p, format="WEBP", quality=85)
    vl_imgs.append(p)
    vl_texts.append(make_text_approx_tokens(50000 + i, sample_vl_text_len()))
with open(f"{OUT}/vl_shard/imgs.txt", "w") as f:
    for p in vl_imgs:
        f.write(p + "\n")
write_corpus(f"{OUT}/vl_shard/texts.txt", vl_texts)
