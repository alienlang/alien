#!/usr/bin/env python3
"""Standalone PyTorch BF16 reference & benchmark for Qwen3-Omni-30B-A3B-Instruct (Thinker).

Loads the real HuggingFace Qwen3-Omni-30B-A3B-Instruct safetensors shards directly (no
`transformers` / `safetensors` / `librosa` packages) and runs the exact Thinker math with TF32
disabled:
  * Whisper-style 128-bin log-mel front end (n_fft 400, hop 160, slaney mel, torch.stft path),
  * thinker.audio_tower: 3x Conv2d(3x3, s2) + GELU, conv_out, per-chunk sinusoid positions,
    32-layer windowed (104-token) bidirectional encoder, ln_post, proj1, GELU, proj2,
  * thinker.visual: 27-layer ViT (2D RoPE, bilinear pos-embed) + DeepStack mergers [8, 16, 24],
  * thinker.model: 48-layer Qwen3 128-expert top-8 MoE decoder with QK-Norm, GQA 32Q/4KV and
    interleaved 3D MRoPE [24, 20, 20] over one joint audio + image + text sequence.
Modes:
  qa     builds the 5 live cases (audio, audio, image, audio+image fusion, 2K passkey), runs greedy
         generation, and saves reference mel / audio-tower / ViT / DeepStack / teacher-forced logits.
  bench  measures audio encode, vision encode, joint audio+image TTFT, MoE decode tok/s at
         B = 1, 4, 8, 16, 32 (HF expert-loop and sync-free dense-expert variants), load and peak VRAM.
"""
import argparse
import json
import math
import mmap
import os
import re
import struct
import sys
import time
import wave

import numpy as np
from PIL import Image, ImageDraw, ImageFont
import torch
import torch.nn.functional as F

torch.backends.cuda.matmul.allow_tf32 = False
torch.backends.cudnn.allow_tf32 = False

IM_START, IM_END, EOT = 151644, 151645, 151643
AUDIO_START, AUDIO_END, AUDIO_PAD = 151669, 151670, 151675
VIS_START, VIS_END, IMAGE_PAD = 151652, 151653, 151655
STOP_IDS = (IM_END, EOT)


# ---------------------------------------------------------------------------
# Dependency-free Qwen2 byte-level BPE tokenizer (vocab.json + merges.txt)
# ---------------------------------------------------------------------------
def _bytes_to_unicode():
    bs = list(range(ord("!"), ord("~") + 1)) + list(range(ord("\xa1"), ord("\xac") + 1)) + list(range(ord("\xae"), ord("\xff") + 1))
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
        self.vocab = json.load(open(os.path.join(ckpt_dir, "vocab.json"), encoding="utf-8"))
        self.ranks = {}
        with open(os.path.join(ckpt_dir, "merges.txt"), encoding="utf-8") as f:
            r = 0
            for line in f:
                line = line.rstrip("\n")
                if not line or line.startswith("#version"):
                    continue
                a, b = line.split(" ", 1)
                self.ranks[(a, b)] = r
                r += 1
        tc = json.load(open(os.path.join(ckpt_dir, "tokenizer_config.json"), encoding="utf-8"))
        self.special = {v["content"]: int(k) for k, v in tc.get("added_tokens_decoder", {}).items()}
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
            parts = parts[:i] + [parts[i] + parts[i + 1]] + parts[i + 2:]
        ids = [self.vocab[p] for p in parts]
        self.cache[word] = ids
        return ids

    def encode_text(self, text):
        out = []
        for piece in _QWEN_PAT.findall(text):
            out.extend(self._bpe("".join(self.b2u[b] for b in piece.encode("utf-8"))))
        return out

    def build_prompt(self, n_audio, n_image, question):
        """<|im_start|>user\\n[<image>][<audio>]question<|im_end|>\\n<|im_start|>assistant\\n (chat template order)."""
        ids = [IM_START] + self.encode_text("user\n")
        if n_image > 0:
            ids += [VIS_START] + [IMAGE_PAD] * n_image + [VIS_END]
        if n_audio > 0:
            ids += [AUDIO_START] + [AUDIO_PAD] * n_audio + [AUDIO_END]
        ids += self.encode_text(question) + [IM_END] + self.encode_text("\n") + [IM_START] + self.encode_text("assistant\n")
        return ids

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
# Pure-Python safetensors reader & writer
# ---------------------------------------------------------------------------
_ST_DTYPE = {"BF16": torch.bfloat16, "F16": torch.float16, "F32": torch.float32, "I32": torch.int32}


def _iter_tensors(ckpt_dir, prefix):
    wm = json.load(open(os.path.join(ckpt_dir, "model.safetensors.index.json")))["weight_map"]
    for sh in sorted(set(v for k, v in wm.items() if k.startswith(prefix))):
        with open(os.path.join(ckpt_dir, sh), "rb") as f:
            mm = mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ)
            hlen = struct.unpack("<Q", mm[:8])[0]
            hdr = json.loads(mm[8:8 + hlen])
            base = 8 + hlen
            for k, info in hdr.items():
                if k == "__metadata__" or not k.startswith(prefix):
                    continue
                b0, b1 = info["data_offsets"]
                mv = memoryview(mm)[base + b0:base + b1]
                yield k, torch.frombuffer(mv, dtype=_ST_DTYPE[info["dtype"]]).reshape(info["shape"]), mv
            mm.close()


_EXPERT_RE = re.compile(r"^thinker\.model\.layers\.(\d+)\.mlp\.experts\.(\d+)\.(gate|up|down)_proj\.weight$")


def load_thinker(ckpt_dir, tc, device="cuda"):
    """Loads thinker.* tensors; routed experts are copied straight into stacked [E, ...] tensors."""
    nl, ne, d, mf = tc["num_hidden_layers"], tc["num_experts"], tc["hidden_size"], tc["moe_intermediate_size"]
    stk = {
        "gate": [torch.empty((ne, mf, d), dtype=torch.bfloat16, device=device) for _ in range(nl)],
        "up": [torch.empty((ne, mf, d), dtype=torch.bfloat16, device=device) for _ in range(nl)],
        "down": [torch.empty((ne, d, mf), dtype=torch.bfloat16, device=device) for _ in range(nl)],
    }
    w = {}
    for k, t, mv in _iter_tensors(ckpt_dir, "thinker."):
        m = _EXPERT_RE.match(k)
        if m:
            stk[m.group(3)][int(m.group(1))][int(m.group(2))].copy_(t)
        else:
            w[k] = t.to(device=device)
        del t
        mv.release()
    torch.cuda.synchronize()
    return w, stk


def save_safetensors(path, tensors):
    hdr, chunks, off = {}, [], 0
    for name, t in tensors.items():
        tc = t.detach().cpu().contiguous()
        if tc.dtype == torch.bfloat16:
            dt, raw = "BF16", tc.view(torch.uint16).numpy().tobytes()
        elif tc.dtype == torch.float32:
            dt, raw = "F32", tc.numpy().tobytes()
        elif tc.dtype == torch.int32:
            dt, raw = "I32", tc.numpy().tobytes()
        else:
            raise ValueError(f"Unsupported dtype {tc.dtype}")
        hdr[name] = {"dtype": dt, "shape": list(tc.shape), "data_offsets": [off, off + len(raw)]}
        chunks.append(raw)
        off += len(raw)
    hb = json.dumps(hdr, separators=(",", ":")).encode("utf-8")
    with open(path, "wb") as f:
        f.write(struct.pack("<Q", len(hb)))
        f.write(hb)
        for c in chunks:
            f.write(c)


# ---------------------------------------------------------------------------
# Audio front end: 16 kHz PCM16 WAV -> exact WhisperFeatureExtractor (torch path) log-mel
# ---------------------------------------------------------------------------
def read_wav_16k(path):
    with wave.open(path, "rb") as wf:
        if wf.getframerate() != 16000 or wf.getnchannels() != 1 or wf.getsampwidth() != 2:
            raise ValueError(f"{path}: expected 16 kHz mono PCM16")
        raw = wf.readframes(wf.getnframes())
    return np.frombuffer(raw, dtype="<i2").astype(np.float32) / 32768.0


def _hz_to_mel(f):
    f = np.asarray(f, dtype=np.float64)
    mels = 3.0 * f / 200.0
    logstep = 27.0 / np.log(6.4)
    return np.where(f >= 1000.0, 15.0 + np.log(np.maximum(f, 1e-30) / 1000.0) * logstep, mels)


def _mel_to_hz(m):
    m = np.asarray(m, dtype=np.float64)
    f = 200.0 * m / 3.0
    return np.where(m >= 15.0, 1000.0 * np.exp(np.log(6.4) / 27.0 * (m - 15.0)), f)


def mel_filter_bank(n_freq=201, n_mels=128, fmin=0.0, fmax=8000.0, sr=16000):
    """transformers.audio_utils.mel_filter_bank(norm='slaney', mel_scale='slaney') -> [n_freq, n_mels] float64."""
    mel_freqs = np.linspace(_hz_to_mel(fmin), _hz_to_mel(fmax), n_mels + 2)
    filt = _mel_to_hz(mel_freqs)
    fft_freqs = np.linspace(0, sr // 2, n_freq)
    diff = np.diff(filt)
    slopes = np.expand_dims(filt, 0) - np.expand_dims(fft_freqs, 1)
    down = -slopes[:, :-2] / diff[:-1]
    up = slopes[:, 2:] / diff[1:]
    fb = np.maximum(np.zeros(1), np.minimum(down, up))
    return fb * np.expand_dims(2.0 / (filt[2:n_mels + 2] - filt[:n_mels]), 0)


_MEL_FB = None


def log_mel(wave_f32):
    """[N] float32 -> [128, N // 160] float32 (WhisperFeatureExtractor._torch_extract_fbank_features on CPU)."""
    global _MEL_FB
    if _MEL_FB is None:
        _MEL_FB = torch.from_numpy(mel_filter_bank()).to(torch.float32)
    w = torch.from_numpy(np.ascontiguousarray(wave_f32)).to(torch.float32)
    stft = torch.stft(w, 400, 160, window=torch.hann_window(400), return_complex=True)
    mag = stft[..., :-1].abs() ** 2
    lg = torch.clamp(_MEL_FB.T @ mag, min=1e-10).log10()
    lg = torch.maximum(lg, lg.max() - 8.0)
    return (lg + 4.0) / 4.0


def audio_out_len(t):
    """_get_feat_extract_output_lengths: mel frames -> audio tokens."""
    rem = t % 100
    f = (rem - 1) // 2 + 1
    return ((f - 1) // 2 + 1 - 1) // 2 + 1 + (t // 100) * 13


# ---------------------------------------------------------------------------
# Rendered test images (PIL, zero downloads); sizes are multiples of 32
# ---------------------------------------------------------------------------
def _font(size, mono=False, bold=True):
    cands = (["/usr/share/fonts/liberation-mono/LiberationMono-Bold.ttf",
              "/usr/share/fonts/dejavu-sans-mono-fonts/DejaVuSansMono-Bold.ttf"] if mono else
             ["/usr/share/fonts/dejavu-sans-fonts/DejaVuSans-Bold.ttf" if bold else
              "/usr/share/fonts/dejavu-sans-fonts/DejaVuSans.ttf",
              "/usr/share/fonts/liberation-sans/LiberationSans-Bold.ttf"])
    for p in cands:
        if os.path.isfile(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def render_bar_chart():
    img = Image.new("RGB", (512, 448), (255, 255, 255))
    d = ImageDraw.Draw(img)
    d.text((118, 16), "Monthly Rocket Launches", fill=(20, 20, 20), font=_font(26))
    d.line([65, 370, 475, 370], fill=(0, 0, 0), width=3)
    d.line([65, 70, 65, 370], fill=(0, 0, 0), width=3)
    for val in [0, 25, 50, 75, 100]:
        y = 370 - int(val * 2.8)
        d.line([60, y, 470, y], fill=(225, 225, 225), width=1)
        d.text((18, y - 10), str(val), fill=(60, 60, 60), font=_font(18, bold=False))
    bars = [("Mars", 35, (45, 110, 210)), ("Venus", 92, (215, 45, 45)), ("Titan", 58, (40, 165, 85)),
            ("Io", 21, (235, 140, 30))]
    for i, (lbl, val, col) in enumerate(bars):
        x0 = 95 + i * 95
        y0 = 370 - int(val * 2.8)
        d.rectangle([x0, y0, x0 + 62, 370], fill=col, outline=(20, 20, 20), width=2)
        d.text((x0 + 14, y0 - 28), str(val), fill=(0, 0, 0), font=_font(22))
        d.text((x0 + 4, 382), lbl, fill=(0, 0, 0), font=_font(20))
    return img


def render_city_table():
    img = Image.new("RGB", (640, 448), (255, 255, 255))
    d = ImageDraw.Draw(img)
    d.text((150, 20), "Vault Access Codes", fill=(20, 30, 60), font=_font(32))
    rows = [("City", "Code"), ("Tokyo", "4172"), ("Lisbon", "9528"), ("Nairobi", "3061"), ("Toronto", "7385")]
    x0, y0, cw, rh = 70, 80, 250, 68
    for r, (city, code) in enumerate(rows):
        y = y0 + r * rh
        hdr = r == 0
        d.rectangle([x0, y, x0 + 2 * cw, y + rh], fill=(30, 65, 125) if hdr else ((242, 246, 252) if r % 2 == 0 else (255, 255, 255)))
        for c, txt in enumerate((city, code)):
            d.rectangle([x0 + c * cw, y, x0 + (c + 1) * cw, y + rh], outline=(20, 20, 20), width=3)
            d.text((x0 + c * cw + 40, y + 16), txt, fill=(255, 255, 255) if hdr else (15, 15, 15),
                   font=_font(30, mono=not hdr and c == 1))
    return img


def passkey_question():
    filler = ("The grass is green. The sky is blue. The sun is yellow. Here we go. There and back again. ")
    needle = "IMPORTANT: The secret passkey is 73914-COBALT. Remember it. "
    parts = [filler] * 42 + [needle] + [filler] * 42
    return "".join(parts) + "\nWhat is the secret passkey mentioned in the text above? Reply with the passkey only."


def build_cases(args, tok):
    os.makedirs(args.out_dir, exist_ok=True)
    imgs = {"chart": render_bar_chart(), "table": render_city_table()}
    img_meta = {}
    for name, img in imgs.items():
        png = os.path.join(args.out_dir, f"omni_{name}.png")
        rgbp = os.path.join(args.out_dir, f"omni_{name}.rgb")
        img.save(png)
        arr = np.asarray(img, dtype=np.uint8)
        arr.tofile(rgbp)
        h, w, _ = arr.shape
        img_meta[name] = {"png": png, "rgb": rgbp, "width": w, "height": h, "n_vis": (h // 32) * (w // 32)}
    specs = [
        ("audio_capital", args.wav_voice2, None, "What city and year were mentioned in the audio?", ["Canberra", "1969"]),
        ("audio_hero", args.wav_hero, None, "What software and hardware are described in the speech?",
         ["Alien ML", "A100"]),
        ("image_chart", None, "chart", "Which bar in this chart is the tallest, and what is its exact value? Reply concisely.",
         ["Venus", "92"]),
        ("fusion_audio_image", args.wav_clue, "table",
         "The speaker asks about one city. Which code does the table list for that city? Reply with the full code.",
         ["9528"]),
        ("text_passkey_2k", None, None, passkey_question(), ["73914-COBALT"]),
    ]
    cases = []
    for i, (name, wav, img, q, expect) in enumerate(specs):
        n_audio = 0
        frames = 0
        if wav:
            frames = len(read_wav_16k(wav)) // 160
            n_audio = audio_out_len(frames)
        im = img_meta[img] if img else None
        ids = tok.build_prompt(n_audio, im["n_vis"] if im else 0, q)
        cases.append({"index": i, "name": name, "wav": wav or "", "mel_frames": frames, "n_audio": n_audio,
                      "image": im, "question": q, "expect": expect, "prompt_ids": ids})
    return cases


def rgb_to_patches(rgb_u8, ps=16, tp=2, ms=2):
    h, w, c = rgb_u8.shape
    x = (rgb_u8.astype(np.float32) / 255.0 - 0.5) / 0.5
    x = np.transpose(x, (2, 0, 1))
    p = np.stack([x, x], axis=0)
    gh, gw = h // ps, w // ps
    p = p.reshape(1, tp, c, gh // ms, ms, ps, gw // ms, ms, ps).transpose(0, 3, 6, 4, 7, 2, 1, 5, 8)
    return p.reshape(gh * gw, c * tp * ps * ps), (1, gh, gw)


# ---------------------------------------------------------------------------
# Exact Qwen3-Omni Thinker reference
# ---------------------------------------------------------------------------
def rotate_half(x):
    h = x.shape[-1] // 2
    return torch.cat((-x[..., h:], x[..., :h]), dim=-1)


def rms_norm(x, w, eps):
    dt = x.dtype
    xf = x.float()
    return (xf * torch.rsqrt(xf.pow(2).mean(-1, keepdim=True) + eps)).to(dt) * w


class OmniThinkerRef:
    def __init__(self, ckpt_dir, device="cuda"):
        cfg = json.load(open(os.path.join(ckpt_dir, "config.json")))["thinker_config"]
        self.cfg, self.acfg, self.vcfg, self.tcfg = cfg, cfg["audio_config"], cfg["vision_config"], cfg["text_config"]
        self.device = device
        t0 = time.perf_counter()
        self.w, self.stk = load_thinker(ckpt_dir, self.tcfg, device)
        self.load_s = time.perf_counter() - t0
        a = self.acfg
        half = a["d_model"] // 2
        inc = np.log(10000) / (half - 1)
        inv = torch.exp(-inc * torch.arange(half).float())
        st = torch.arange(a["max_source_positions"])[:, None] * inv[None, :]
        self.a_pos = torch.cat([torch.sin(st), torch.cos(st)], dim=1).to(device)
        v = self.vcfg
        self.patch_w = self.w["thinker.visual.patch_embed.proj.weight"].reshape(v["hidden_size"], -1)
        self.grid_side = int(round(v.get("num_position_embeddings", 2304) ** 0.5))
        vrd = (v["hidden_size"] // v["num_heads"]) // 2
        self.v_inv = 1.0 / (10000.0 ** (torch.arange(0, vrd, 2, dtype=torch.float32, device=device) / vrd))
        hd = self.tcfg["head_dim"]
        self.t_inv = 1.0 / (float(self.tcfg["rope_theta"]) ** (torch.arange(0, hd, 2, dtype=torch.float32, device=device) / hd))
        self.mrope = self.tcfg["rope_scaling"]["mrope_section"]
        self.moe_mode = "hf"

    # ---------------- audio tower ----------------
    @torch.inference_mode()
    def encode_audio(self, mel):
        """mel [128, T] f32 -> audio embeddings [n_audio, 2048] bf16 (Qwen3OmniMoeAudioEncoder.forward)."""
        a, w, P = self.acfg, self.w, "thinker.audio_tower."
        T = mel.shape[1]
        nw2 = a["n_window"] * 2
        nch = (T + nw2 - 1) // nw2
        lens = [nw2] * nch
        if T % nw2:
            lens[-1] = T % nw2
        # pad_sequence pads every chunk to the longest one (100 frames, or T for a single short chunk).
        x = torch.zeros((nch, 1, a["num_mel_bins"], max(lens)), dtype=torch.bfloat16, device=self.device)
        m = mel.to(self.device, torch.bfloat16)
        for i in range(nch):
            x[i, 0, :, :lens[i]] = m[:, i * nw2:i * nw2 + lens[i]]
        for c in ("conv2d1", "conv2d2", "conv2d3"):
            x = F.gelu(F.conv2d(x, w[P + c + ".weight"], w[P + c + ".bias"], stride=2, padding=1))
        b, c, f, t = x.shape
        x = F.linear(x.permute(0, 3, 1, 2).contiguous().view(b, t, c * f), w[P + "conv_out.weight"])
        x = x + self.a_pos[:t].unsqueeze(0).to(x.dtype)
        valid = [audio_out_len(L) for L in lens]
        mask = torch.zeros((nch, t), dtype=torch.bool, device=self.device)
        for i, vl in enumerate(valid):
            mask[i, :vl] = True
        h = x[mask]
        n = h.shape[0]
        win = t * (a["n_window_infer"] // nw2)
        blk = torch.arange(n, device=self.device) // win
        amask = blk[:, None] == blk[None, :]
        H = a["encoder_attention_heads"]
        Dh = a["d_model"] // H
        for l in range(a["encoder_layers"]):
            p = f"{P}layers.{l}."
            r = h
            xn = F.layer_norm(h, (a["d_model"],), w[p + "self_attn_layer_norm.weight"], w[p + "self_attn_layer_norm.bias"], 1e-5)
            q = F.linear(xn, w[p + "self_attn.q_proj.weight"], w[p + "self_attn.q_proj.bias"]).view(n, H, Dh).transpose(0, 1)
            k = F.linear(xn, w[p + "self_attn.k_proj.weight"], w[p + "self_attn.k_proj.bias"]).view(n, H, Dh).transpose(0, 1)
            vv = F.linear(xn, w[p + "self_attn.v_proj.weight"], w[p + "self_attn.v_proj.bias"]).view(n, H, Dh).transpose(0, 1)
            ao = F.scaled_dot_product_attention(q.unsqueeze(0), k.unsqueeze(0), vv.unsqueeze(0), attn_mask=amask, scale=Dh ** -0.5)
            ao = ao.squeeze(0).transpose(0, 1).reshape(n, a["d_model"])
            h = r + F.linear(ao, w[p + "self_attn.out_proj.weight"], w[p + "self_attn.out_proj.bias"])
            r = h
            xn = F.layer_norm(h, (a["d_model"],), w[p + "final_layer_norm.weight"], w[p + "final_layer_norm.bias"], 1e-5)
            h = r + F.linear(F.gelu(F.linear(xn, w[p + "fc1.weight"], w[p + "fc1.bias"])), w[p + "fc2.weight"], w[p + "fc2.bias"])
        h = F.layer_norm(h, (a["d_model"],), w[P + "ln_post.weight"], w[P + "ln_post.bias"], 1e-5)
        h = F.gelu(F.linear(h, w[P + "proj1.weight"], w[P + "proj1.bias"]))
        return F.linear(h, w[P + "proj2.weight"], w[P + "proj2.bias"])

    # ---------------- vision tower ----------------
    def _pos_interp(self, gt, gh, gw):
        S, ms = self.grid_side, self.vcfg["spatial_merge_size"]
        pe_w = self.w["thinker.visual.pos_embed.weight"]
        hi, wi = torch.linspace(0, S - 1, gh), torch.linspace(0, S - 1, gw)
        h0, w0 = hi.int(), wi.int()
        h1, w1 = (h0 + 1).clamp(max=S - 1), (w0 + 1).clamp(max=S - 1)
        dh, dw = hi - h0, wi - w0
        idx = torch.stack([(h0[:, None] * S + w0[None]).flatten(), (h0[:, None] * S + w1[None]).flatten(),
                           (h1[:, None] * S + w0[None]).flatten(), (h1[:, None] * S + w1[None]).flatten()]).long().to(self.device)
        wt = torch.stack([((1 - dh)[:, None] * (1 - dw)[None]).flatten(), ((1 - dh)[:, None] * dw[None]).flatten(),
                          (dh[:, None] * (1 - dw)[None]).flatten(), (dh[:, None] * dw[None]).flatten()]).to(pe_w.dtype).to(self.device)
        pe = pe_w[idx] * wt[:, :, None]
        pe = (pe[0] + pe[1] + pe[2] + pe[3]).repeat(gt, 1)
        return pe.view(gt, gh // ms, ms, gw // ms, ms, -1).permute(0, 1, 3, 2, 4, 5).flatten(0, 4)

    def _rot(self, gt, gh, gw):
        ms = self.vcfg["spatial_merge_size"]
        ftab = torch.outer(torch.arange(max(gh, gw), device=self.device, dtype=torch.float32), self.v_inv)
        mh, mw = gh // ms, gw // ms
        br, bc, ir = torch.arange(mh, device=self.device), torch.arange(mw, device=self.device), torch.arange(ms, device=self.device)
        ri = (br[:, None, None, None] * ms + ir[None, None, :, None]).expand(mh, mw, ms, ms).reshape(-1)
        ci = (bc[None, :, None, None] * ms + ir[None, None, None, :]).expand(mh, mw, ms, ms).reshape(-1)
        co = torch.stack((ri, ci), dim=-1).repeat(gt, 1)
        f = ftab[co].flatten(1)
        e = torch.cat((f, f), dim=-1)
        return e.cos(), e.sin()

    def _merger(self, x, pfx, post):
        v = self.vcfg
        hd = v["hidden_size"] * v["spatial_merge_size"] ** 2
        nw, nb = self.w[pfx + ".ln_q.weight"], self.w[pfx + ".ln_q.bias"]
        x = F.layer_norm(x.view(-1, hd), (hd,), nw, nb, 1e-6) if post else \
            F.layer_norm(x, (v["hidden_size"],), nw, nb, 1e-6).view(-1, hd)
        x = F.gelu(F.linear(x, self.w[pfx + ".mlp.0.weight"], self.w[pfx + ".mlp.0.bias"]))
        return F.linear(x, self.w[pfx + ".mlp.2.weight"], self.w[pfx + ".mlp.2.bias"])

    @torch.inference_mode()
    def encode_vision(self, patches, thw):
        v, w = self.vcfg, self.w
        gt, gh, gw = thw
        x = F.linear(patches.to(self.device, torch.bfloat16), self.patch_w, w["thinker.visual.patch_embed.proj.bias"])
        x = x + self._pos_interp(gt, gh, gw)
        cos, sin = self._rot(gt, gh, gw)
        cu, su = cos.unsqueeze(-2), sin.unsqueeze(-2)
        N, H, D = x.shape[0], v["num_heads"], v["hidden_size"]
        Dh = D // H
        ds = []
        for l in range(v["depth"]):
            p = f"thinker.visual.blocks.{l}."
            xn = F.layer_norm(x, (D,), w[p + "norm1.weight"], w[p + "norm1.bias"], 1e-6)
            q, k, vv = F.linear(xn, w[p + "attn.qkv.weight"], w[p + "attn.qkv.bias"]).reshape(N, 3, H, Dh).permute(1, 0, 2, 3).unbind(0)
            q = (q.float() * cu + rotate_half(q.float()) * su).to(torch.bfloat16)
            k = (k.float() * cu + rotate_half(k.float()) * su).to(torch.bfloat16)
            ao = F.scaled_dot_product_attention(q.transpose(0, 1)[None], k.transpose(0, 1)[None], vv.transpose(0, 1)[None], scale=Dh ** -0.5)
            x = x + F.linear(ao[0].transpose(0, 1).reshape(N, D), w[p + "attn.proj.weight"], w[p + "attn.proj.bias"])
            xn = F.layer_norm(x, (D,), w[p + "norm2.weight"], w[p + "norm2.bias"], 1e-6)
            mh = F.gelu(F.linear(xn, w[p + "mlp.linear_fc1.weight"], w[p + "mlp.linear_fc1.bias"]), approximate="tanh")
            x = x + F.linear(mh, w[p + "mlp.linear_fc2.weight"], w[p + "mlp.linear_fc2.bias"])
            if l in v["deepstack_visual_indexes"]:
                ds.append(self._merger(x, f"thinker.visual.merger_list.{v['deepstack_visual_indexes'].index(l)}", True))
        return self._merger(x, "thinker.visual.merger", False), ds

    # ---------------- 3D MRoPE index (HF get_rope_index, images + audio, no video) ----------------
    def rope_index(self, ids, img_thw):
        ms = self.vcfg["spatial_merge_size"]
        pos = []
        cur = 0
        i = 0
        n = len(ids)
        while i < n:
            tkn = ids[i]
            if tkn == VIS_START and i + 1 < n and ids[i + 1] == IMAGE_PAD:
                pos.append((cur, cur, cur))
                cur += 1
                _, gh, gw = img_thw
                lh, lw = gh // ms, gw // ms
                for r in range(lh):
                    for c in range(lw):
                        pos.append((cur, cur + r, cur + c))
                cur += max(lh, lw)
                i += 1 + lh * lw
                continue
            pos.append((cur, cur, cur))
            cur += 1
            i += 1
        p = torch.tensor(pos, dtype=torch.long, device=self.device).T.contiguous()
        return p, int(p.max().item()) + 1 - n

    def mrope_cos_sin(self, pos):
        f = torch.einsum("d,cbs->cbsd", self.t_inv, pos.float())
        ft = f[0].clone()
        for dim, off in ((1, 1), (2, 2)):
            idx = slice(off, self.mrope[dim] * 3, 3)
            ft[..., idx] = f[dim, ..., idx]
        e = torch.cat((ft, ft), dim=-1)
        return e.cos().to(torch.bfloat16), e.sin().to(torch.bfloat16)

    # ---------------- MoE FFN ----------------
    def moe(self, l, x):
        tc = self.tcfg
        sh = x.shape
        x2 = x.reshape(-1, sh[-1])
        logits = F.linear(x2, self.w[f"thinker.model.layers.{l}.mlp.gate.weight"])
        rw = F.softmax(logits, dim=1, dtype=torch.float)
        rw, sel = torch.topk(rw, tc["num_experts_per_tok"], dim=-1)
        rw = (rw / rw.sum(dim=-1, keepdim=True)).to(x.dtype)
        g, u, dn = self.stk["gate"][l], self.stk["up"][l], self.stk["down"][l]
        if self.moe_mode == "dense":
            # Sync-free: every expert on every token, then a routed weighted sum (CUDA-graph friendly).
            gu = torch.einsum("td,emd->tem", x2, g)
            uu = torch.einsum("td,emd->tem", x2, u)
            y = torch.einsum("tem,edm->ted", F.silu(gu) * uu, dn)
            wfull = torch.zeros((x2.shape[0], g.shape[0]), dtype=x.dtype, device=x.device).scatter_(1, sel, rw)
            return (y * wfull[:, :, None]).sum(1).reshape(sh)
        out = torch.zeros_like(x2)
        emask = F.one_hot(sel, num_classes=g.shape[0]).permute(2, 1, 0)
        for e in torch.greater(emask.sum(dim=(-1, -2)), 0).nonzero():
            e = int(e)
            idx, top = torch.where(emask[e])
            cs = x2[top]
            y = F.linear(F.silu(F.linear(cs, g[e])) * F.linear(cs, u[e]), dn[e]) * rw[top, idx, None]
            out.index_add_(0, top, y.to(x.dtype))
        return out.reshape(sh)

    @torch.inference_mode()
    def llm_forward(self, emb, pos, kv, cpos, vmask=None, ds=None, all_logits=False):
        tc, w = self.tcfg, self.w
        B, S, _ = emb.shape
        Hq, Hk, Dh, eps = tc["num_attention_heads"], tc["num_key_value_heads"], tc["head_dim"], float(tc["rms_norm_eps"])
        cos, sin = self.mrope_cos_sin(pos)
        cu, su = cos.unsqueeze(1), sin.unsqueeze(1)
        h = emb
        for l in range(tc["num_hidden_layers"]):
            p = f"thinker.model.layers.{l}."
            xn = rms_norm(h, w[p + "input_layernorm.weight"], eps)
            q = rms_norm(F.linear(xn, w[p + "self_attn.q_proj.weight"]).view(B, S, Hq, Dh), w[p + "self_attn.q_norm.weight"], eps).transpose(1, 2)
            k = rms_norm(F.linear(xn, w[p + "self_attn.k_proj.weight"]).view(B, S, Hk, Dh), w[p + "self_attn.k_norm.weight"], eps).transpose(1, 2)
            v = F.linear(xn, w[p + "self_attn.v_proj.weight"]).view(B, S, Hk, Dh).transpose(1, 2)
            q = q * cu + rotate_half(q) * su
            k = k * cu + rotate_half(k) * su
            kc, vc = kv[l]
            kc[:, :, cpos:cpos + S] = k
            vc[:, :, cpos:cpos + S] = v
            ao = F.scaled_dot_product_attention(q, kc[:, :, :cpos + S], vc[:, :, :cpos + S], is_causal=S > 1,
                                                scale=Dh ** -0.5, enable_gqa=True)
            h = h + F.linear(ao.transpose(1, 2).reshape(B, S, Hq * Dh), w[p + "self_attn.o_proj.weight"])
            h = h + self.moe(l, rms_norm(h, w[p + "post_attention_layernorm.weight"], eps))
            if ds is not None and l < len(ds):
                h[0, vmask, :] = h[0, vmask, :] + ds[l]
        h = rms_norm(h, w["thinker.model.norm.weight"], eps)
        hs = h if all_logits else h[:, -1:, :]
        lg = F.linear(hs, w["thinker.lm_head.weight"]).float()
        return lg if all_logits else lg[:, 0, :]

    def alloc_kv(self, B, ctx):
        tc = self.tcfg
        shp = (B, tc["num_key_value_heads"], ctx, tc["head_dim"])
        return [(torch.empty(shp, dtype=torch.bfloat16, device=self.device),
                 torch.empty(shp, dtype=torch.bfloat16, device=self.device)) for _ in range(tc["num_hidden_layers"])]

    @torch.inference_mode()
    def embed_case(self, ids, mel=None, patches=None, thw=None):
        """Joint audio + image + text embeddings, DeepStack tensors, visual mask, 3D positions & delta."""
        it = torch.tensor([ids], dtype=torch.long, device=self.device)
        emb = F.embedding(it, self.w["thinker.model.embed_tokens.weight"])
        aout = vout = None
        ds, vmask = None, None
        if mel is not None:
            aout = self.encode_audio(mel)
            emb[0, it[0] == AUDIO_PAD, :] = aout
        if patches is not None:
            vout, ds = self.encode_vision(patches, thw)
            vmask = it[0] == IMAGE_PAD
            emb[0, vmask, :] = vout
        pos, delta = self.rope_index(ids, thw)
        return emb, pos, delta, vmask, ds, aout, vout

    @torch.inference_mode()
    def generate(self, ids, mel=None, patches=None, thw=None, max_new=64, tf_steps=0):
        emb, pos, delta, vmask, ds, aout, vout = self.embed_case(ids, mel, patches, thw)
        S = len(ids)
        kv = self.alloc_kv(1, S + max_new + 4)
        lg = self.llm_forward(emb, pos.unsqueeze(1), kv, 0, vmask, ds)
        saved = [lg[0].clone()] if tf_steps > 0 else []
        tok = int(lg[0].argmax())
        gen = [tok]
        cur = S
        while len(gen) < max_new and tok not in STOP_IDS:
            e = F.embedding(torch.tensor([[tok]], device=self.device), self.w["thinker.model.embed_tokens.weight"])
            p3 = torch.full((3, 1, 1), cur + delta, dtype=torch.long, device=self.device)
            lg = self.llm_forward(e, p3, kv, cur)
            if len(saved) < tf_steps:
                saved.append(lg[0].clone())
            tok = int(lg[0].argmax())
            gen.append(tok)
            cur += 1
        return gen, saved, aout, vout, ds, delta


def case_inputs(c):
    mel = patches = thw = None
    if c["wav"]:
        mel = log_mel(read_wav_16k(c["wav"]))
    if c["image"]:
        im = c["image"]
        rgb = np.fromfile(im["rgb"], dtype=np.uint8).reshape(im["height"], im["width"], 3)
        pn, thw = rgb_to_patches(rgb)
        patches = torch.from_numpy(pn)
    return mel, patches, thw


def run_qa(args):
    tok = QwenTokenizer(args.ckpt_dir)
    cases = build_cases(args, tok)
    with open(os.path.join(args.out_dir, "omni_cases.json"), "w") as f:
        json.dump(cases, f, indent=1)
    if args.only_cases:
        print(f"[PT] wrote {len(cases)} cases to {args.out_dir}")
        return
    torch.cuda.reset_peak_memory_stats()
    m = OmniThinkerRef(args.ckpt_dir)
    print(f"[PT] torch {torch.__version__}: loaded Qwen3-Omni-30B-A3B Thinker in {m.load_s:.1f} s")
    res = []
    for c in cases:
        if args.only and c["index"] not in args.only:
            continue
        mel, patches, thw = case_inputs(c)
        torch.cuda.synchronize()
        t0 = time.perf_counter()
        gen, tf, aout, vout, ds, delta = m.generate(c["prompt_ids"], mel, patches, thw, args.max_new, args.tf_steps)
        torch.cuda.synchronize()
        ms = (time.perf_counter() - t0) * 1000.0
        ans = tok.decode([x for x in gen if x not in STOP_IDS]).strip()
        ok = all(e.lower() in ans.lower() for e in c["expect"])
        print(f"\n=== Case {c['index']} {c['name']} (S={len(c['prompt_ids'])}, audio={c['n_audio']}, "
              f"vis={c['image']['n_vis'] if c['image'] else 0}) ===\nQ: {c['question'][-120:]}\n"
              f"PT ({len(gen)} toks, {ms:.0f} ms, {'PASS' if ok else 'FAIL'}): {ans}")
        ref = {f"p{i}": lg.float() for i, lg in enumerate(tf)}
        ref["gen_ids"] = torch.tensor(gen, dtype=torch.int32)
        if mel is not None:
            ref["mel"] = mel.float()
            ref["audio_out"] = aout.float()
        if vout is not None:
            ref["vis_out"] = vout.float()
            for k, t in enumerate(ds):
                ref[f"ds{k}"] = t.float()
        rp = os.path.join(args.out_dir, f"pt_omni_ref_{c['index']}.safetensors")
        save_safetensors(rp, ref)
        res.append({"index": c["index"], "name": c["name"], "prompt_len": len(c["prompt_ids"]), "gen_ids": gen,
                    "answer": ans, "expect": c["expect"], "pass": ok, "total_ms": ms, "rope_delta": delta, "ref": rp})
    out = {"torch": torch.__version__, "load_s": m.load_s,
           "peak_vram_gib": torch.cuda.max_memory_allocated() / 2 ** 30, "cases": res}
    with open(os.path.join(args.out_dir, "pt_omni_qa.json"), "w") as f:
        json.dump(out, f, indent=1)
    print(f"\n[PT] peak VRAM {out['peak_vram_gib']:.2f} GiB")


def _median_ms(fn, warm=2, iters=7):
    for _ in range(warm):
        fn()
    torch.cuda.synchronize()
    ts = []
    for _ in range(iters):
        t0 = time.perf_counter()
        fn()
        torch.cuda.synchronize()
        ts.append((time.perf_counter() - t0) * 1000.0)
    return float(np.median(ts))


def bench_decode(m, B, S_ctx, steps, mode):
    m.moe_mode = mode
    kv = m.alloc_kv(B, S_ctx + steps + 8)
    toks = torch.full((B, 1), 100, dtype=torch.long, device="cuda")
    emb_w = m.w["thinker.model.embed_tokens.weight"]
    for s in range(3):
        m.llm_forward(F.embedding(toks, emb_w), torch.full((3, B, 1), S_ctx + s, device="cuda"), kv, S_ctx + s)
    torch.cuda.synchronize()
    t0 = time.perf_counter()
    for s in range(steps):
        lg = m.llm_forward(F.embedding(toks, emb_w), torch.full((3, B, 1), S_ctx + 3 + s, device="cuda"), kv, S_ctx + 3 + s)
        toks = lg.argmax(dim=-1, keepdim=True)
    torch.cuda.synchronize()
    dt = time.perf_counter() - t0
    del kv
    torch.cuda.empty_cache()
    m.moe_mode = "hf"
    return {"tok_s": B * steps / dt, "ms_per_step": dt * 1000.0 / steps}


def run_bench(args):
    tok = QwenTokenizer(args.ckpt_dir)
    cases = json.load(open(os.path.join(args.out_dir, "omni_cases.json")))
    torch.cuda.reset_peak_memory_stats()
    m = OmniThinkerRef(args.ckpt_dir)
    print(f"[PT-BENCH] torch {torch.__version__}: load {m.load_s:.1f} s")
    out = {"torch": torch.__version__, "load_s": m.load_s, "audio": {}, "vision": {}, "ttft": {}, "decode": {}}
    for c in cases:
        if c["wav"] and not c["image"]:
            wav = read_wav_16k(c["wav"])
            ms_mel = _median_ms(lambda: log_mel(wav))
            mel = log_mel(wav)
            ms_tower = _median_ms(lambda: m.encode_audio(mel))
            ms_all = _median_ms(lambda: m.encode_audio(log_mel(wav)))
            out["audio"][c["name"]] = {"seconds": len(wav) / 16000.0, "mel_frames": mel.shape[1], "tokens": c["n_audio"],
                                       "mel_ms": ms_mel, "tower_ms": ms_tower, "encode_ms": ms_all}
            print(f"  audio {c['name']} ({len(wav) / 16000.0:.2f} s): mel {ms_mel:.2f} ms, tower {ms_tower:.2f} ms, total {ms_all:.2f} ms")
        if c["image"]:
            im = c["image"]
            _, patches, thw = case_inputs(c)
            ms_v = _median_ms(lambda: m.encode_vision(patches, thw))
            out["vision"][f"{im['width']}x{im['height']}"] = {"vis_tokens": im["n_vis"], "encode_ms": ms_v}
            print(f"  vision {im['width']}x{im['height']}: {ms_v:.2f} ms")
    for c in cases:
        if not (c["wav"] or c["image"]) and c["name"] != "text_passkey_2k":
            continue
        ids = c["prompt_ids"]
        kv = m.alloc_kv(1, len(ids) + 8)

        def one():
            mel, patches, thw = case_inputs(c)
            emb, pos, _, vmask, ds, _, _ = m.embed_case(ids, mel, patches, thw)
            return int(m.llm_forward(emb, pos.unsqueeze(1), kv, 0, vmask, ds)[0].argmax())

        ms = _median_ms(one, 1, 5)
        out["ttft"][c["name"]] = {"prompt_tokens": len(ids), "ttft_ms": ms}
        print(f"  TTFT {c['name']} (S={len(ids)}): {ms:.1f} ms")
        del kv
        torch.cuda.empty_cache()
    for B in args.batches:
        r = {"hf": bench_decode(m, B, args.ctx, args.steps, "hf")}
        if B <= args.dense_max_b:
            r["dense"] = bench_decode(m, B, args.ctx, max(4, args.steps // 2), "dense")
        r["best_tok_s"] = max(v["tok_s"] for v in r.values())
        out["decode"][f"B{B}_S{args.ctx}"] = r
        print(f"  decode B={B} S={args.ctx}: " + ", ".join(f"{k} {v['tok_s']:.1f} tok/s" for k, v in r.items() if k != "best_tok_s"))
    out["peak_vram_gib"] = torch.cuda.max_memory_allocated() / 2 ** 30
    out["peak_reserved_gib"] = torch.cuda.max_memory_reserved() / 2 ** 30
    with open(args.out_json or os.path.join(args.out_dir, "pt_omni_bench.json"), "w") as f:
        json.dump(out, f, indent=1)
    print(f"[PT-BENCH] peak VRAM {out['peak_vram_gib']:.2f} GiB")
    del tok


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--ckpt-dir", required=True)
    ap.add_argument("--out-dir", required=True)
    ap.add_argument("--wav-voice2", default="")
    ap.add_argument("--wav-hero", default="")
    ap.add_argument("--wav-clue", default="")
    ap.add_argument("--mode", choices=["qa", "bench"], default="qa")
    ap.add_argument("--only-cases", action="store_true")
    ap.add_argument("--max-new", type=int, default=64)
    ap.add_argument("--tf-steps", type=int, default=24)
    ap.add_argument("--ctx", type=int, default=512)
    ap.add_argument("--steps", type=int, default=16)
    ap.add_argument("--batches", type=int, nargs="+", default=[1, 4, 8, 16, 32])
    ap.add_argument("--dense-max-b", type=int, default=32)
    ap.add_argument("--out-json", default="")
    ap.add_argument("--only", type=int, nargs="*", default=[])
    args = ap.parse_args()
    if args.mode == "qa":
        run_qa(args)
    else:
        run_bench(args)
    return 0


if __name__ == "__main__":
    main()
