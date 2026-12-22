#!/usr/bin/env python3
"""PyTorch 2.17 Qwen3-TTS-12Hz-1.7B-CustomVoice reference, parity dumper, and benchmark.

Standalone pure-PyTorch implementation of the exact Qwen3-TTS-12Hz-1.7B-CustomVoice math
(mirrors the Apache-2.0 `qwen-tts` 0.1.1 modeling code line by line, without transformers):
  * Talker: 28-layer Qwen3 decoder (QK-norm, GQA 16/8, head_dim 128, interleaved MRoPE that
    reduces to 1-D RoPE for text-only prompts, theta 1e6), text embedding + ResizeMLP text
    projection, codec embedding, codec head (3072).
  * Code predictor: 5-layer Qwen3 decoder (hidden 1024) predicting RVQ codebooks 1..15
    autoregressively from [talker hidden, codebook-0 embedding].
  * 12 Hz speech-tokenizer decoder (FP32): split RVQ dequantization (1 semantic + 15 acoustic
    codebooks), causal pre-conv, 8-layer sliding-window (72) causal transformer with layer scale,
    2x (causal transposed conv + ConvNeXt) upsampling, causal conv + 4 SnakeBeta residual
    upsampling blocks (8, 5, 4, 3) -> 24 kHz PCM.

Sampling follows the official generation_config (top-k 50, temperature 0.9, repetition penalty
1.05 on codebook 0, EOS suppressed for the first 2 frames). Draws use the Gumbel-max trick with a
counter-based hash RNG shared bit-for-bit with the Alien-ML engine, so identical logits produce
identical codes in both engines.

TF32 is disabled. Talker / code predictor run in BF16 (checkpoint dtype); the decoder runs in FP32
(checkpoint dtype).
"""
import argparse
import json
import math
import os
import struct
import sys
import time
import wave
from pathlib import Path

import numpy as np
import torch
import torch.nn.functional as F

torch.backends.cuda.matmul.allow_tf32 = False
torch.backends.cudnn.allow_tf32 = False
try:
    torch._dynamo.config.recompile_limit = 64
except AttributeError:
    pass

# ---------------------------------------------------------------------------
# safetensors I/O (no external package)
# ---------------------------------------------------------------------------

_ST_DT = {"BF16": torch.bfloat16, "F16": torch.float16, "F32": torch.float32, "I32": torch.int32,
          "I64": torch.int64}
_ST_NAME = {v: k for k, v in _ST_DT.items()}


def st_read(path, device="cpu", want=None):
    with open(path, "rb") as f:
        n = struct.unpack("<Q", f.read(8))[0]
        hdr = json.loads(f.read(n))
        base = 8 + n
        out = {}
        for k, v in hdr.items():
            if k == "__metadata__" or (want is not None and not want(k)):
                continue
            o0, o1 = v["data_offsets"]
            f.seek(base + o0)
            buf = bytearray(f.read(o1 - o0))
            t = torch.frombuffer(buf, dtype=_ST_DT[v["dtype"]]).reshape(v["shape"]) if o1 > o0 else \
                torch.zeros(v["shape"], dtype=_ST_DT[v["dtype"]])
            out[k] = t.to(device)
    return out


def st_write(path, tensors):
    hdr, blobs, off = {}, [], 0
    for k, t in tensors.items():
        t = t.detach().contiguous().cpu()
        raw = t.view(torch.uint8).numpy().tobytes() if t.dtype == torch.bfloat16 else t.numpy().tobytes()
        hdr[k] = {"dtype": _ST_NAME[t.dtype], "shape": list(t.shape), "data_offsets": [off, off + len(raw)]}
        blobs.append(raw)
        off += len(raw)
    h = json.dumps(hdr).encode()
    h += b" " * ((8 - len(h) % 8) % 8)
    with open(path, "wb") as f:
        f.write(struct.pack("<Q", len(h)))
        f.write(h)
        for b in blobs:
            f.write(b)


def write_wav(path, pcm, sr=24000):
    x = np.clip(np.asarray(pcm, dtype=np.float64), -1.0, 1.0)
    s16 = np.round(x * 32767.0).astype("<i2")
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(s16.tobytes())


# ---------------------------------------------------------------------------
# Qwen2 byte-level BPE (vocab.json + merges.txt)
# ---------------------------------------------------------------------------


def _bytes_to_unicode():
    bs = list(range(ord("!"), ord("~") + 1)) + list(range(ord("\xa1"), ord("\xac") + 1)) + \
        list(range(ord("\xae"), ord("\xff") + 1))
    cs = bs[:]
    n = 0
    for b in range(256):
        if b not in bs:
            bs.append(b)
            cs.append(256 + n)
            n += 1
    return dict(zip(bs, [chr(c) for c in cs]))


class Qwen2Tokenizer:
    SPECIALS = {"<|im_start|>": 151644, "<|im_end|>": 151645, "<|endoftext|>": 151643}
    PAT = (r"""(?i:'s|'t|'re|'ve|'m|'ll|'d)|[^\r\n\p{L}\p{N}]?\p{L}+|\p{N}| ?[^\s\p{L}\p{N}]+[\r\n]*|"""
           r"""\s*[\r\n]+|\s+(?!\S)|\s+""")

    def __init__(self, ckpt):
        import regex
        self.re = regex.compile(self.PAT)
        self.vocab = json.loads((Path(ckpt) / "vocab.json").read_text(encoding="utf-8"))
        self.ranks = {}
        for i, line in enumerate((Path(ckpt) / "merges.txt").read_text(encoding="utf-8").splitlines()):
            if line.startswith("#version") or not line.strip():
                continue
            a, b = line.split(" ")
            self.ranks[(a, b)] = len(self.ranks)
        self.b2u = _bytes_to_unicode()

    def _bpe(self, word):
        parts = list(word)
        while len(parts) > 1:
            best, bi = None, -1
            for i in range(len(parts) - 1):
                r = self.ranks.get((parts[i], parts[i + 1]))
                if r is not None and (best is None or r < best):
                    best, bi = r, i
            if best is None:
                break
            parts = parts[:bi] + [parts[bi] + parts[bi + 1]] + parts[bi + 2:]
        return [self.vocab[p] for p in parts]

    def encode(self, text):
        ids, i = [], 0
        while i < len(text):
            nxt = min(((text.find(s, i), s) for s in self.SPECIALS if text.find(s, i) >= 0), default=None)
            seg_end = nxt[0] if nxt else len(text)
            for m in self.re.findall(text[i:seg_end]):
                ids += self._bpe("".join(self.b2u[b] for b in m.encode("utf-8")))
            if nxt is None:
                break
            ids.append(self.SPECIALS[nxt[1]])
            i = seg_end + len(nxt[1])
        return ids


def build_input_ids(tok, text):
    return tok.encode(f"<|im_start|>assistant\n{text}<|im_end|>\n<|im_start|>assistant\n")


# ---------------------------------------------------------------------------
# Counter-based RNG shared with the Alien-ML engine (Gumbel-max sampling)
# ---------------------------------------------------------------------------

M32 = 0xFFFFFFFF


def _mix32(x):
    x = x & M32
    x = (x ^ (x >> 16)) & M32
    x = (x * 0x7FEB352D) & M32
    x = (x ^ (x >> 15)) & M32
    x = (x * 0x846CA68B) & M32
    x = (x ^ (x >> 16)) & M32
    return x


def gumbel_noise(seed, b, step, cb, n, device):
    """Gumbel(0,1) noise for (seed, batch row, frame step, codebook index, token idx)."""
    idx = torch.arange(n, device=device, dtype=torch.int64)
    h = _mix32(torch.full_like(idx, seed & M32) ^ ((b * 0x9E3779B1) & M32))
    h = _mix32(h ^ ((step * 0x85EBCA77) & M32))
    h = _mix32(h ^ ((cb * 0xC2B2AE3D) & M32))
    h = _mix32(h ^ idx)
    u = ((h >> 8).to(torch.float32) + 0.5) * (1.0 / 16777216.0)
    return -torch.log(-torch.log(u))


def sample_topk(logits_f32, top_k, temp, seed, b, step, cb):
    """HF-equivalent temperature + top-k filtering, Gumbel-max draw (greedy when temp<=0)."""
    x = logits_f32
    if temp <= 0.0:
        return int(torch.argmax(x).item())
    x = x / temp
    thr = torch.topk(x, top_k).values[-1]
    g = gumbel_noise(seed, b, step, cb, x.shape[-1], x.device)
    s = torch.where(x >= thr, x + g, torch.full_like(x, -float("inf")))
    return int(torch.argmax(s).item())


def sample_topk_t(logits_f32, top_k, temp, seed, b, step_t, cb):
    """Graph-safe tensor version (no host sync): returns an int64 [1] tensor."""
    x = logits_f32 / temp
    thr = torch.topk(x, top_k).values[..., -1:]
    idx = torch.arange(x.shape[-1], device=x.device, dtype=torch.int64)
    h = _mix32(torch.full_like(idx, seed & M32) ^ ((b * 0x9E3779B1) & M32))
    h = _mix32(h ^ ((step_t * 0x85EBCA77) & M32))
    h = _mix32(h ^ ((cb * 0xC2B2AE3D) & M32))
    h = _mix32(h ^ idx)
    u = ((h >> 8).to(torch.float32) + 0.5) * (1.0 / 16777216.0)
    g = -torch.log(-torch.log(u))
    s = torch.where(x >= thr, x + g, torch.full_like(x, -float("inf")))
    return torch.argmax(s, dim=-1, keepdim=True)


# ---------------------------------------------------------------------------
# Talker + Code Predictor (BF16, static KV caches)
# ---------------------------------------------------------------------------


def rms_norm(x, w, eps):
    xf = x.float()
    xf = xf * torch.rsqrt(xf.pow(2).mean(-1, keepdim=True) + eps)
    return w * xf.to(x.dtype)


def rope_tables(theta, hd, max_pos, device, dtype):
    inv = 1.0 / (theta ** (torch.arange(0, hd, 2, dtype=torch.int64).to(device=device, dtype=torch.float) / hd))
    pos = torch.arange(max_pos, device=device, dtype=torch.float32)
    freqs = torch.outer(pos, inv.float())
    emb = torch.cat((freqs, freqs), dim=-1)
    return emb.cos().to(dtype), emb.sin().to(dtype)


def rotate_half(x):
    h = x.shape[-1] // 2
    return torch.cat((-x[..., h:], x[..., :h]), dim=-1)


class Qwen3Stack:
    """Weights + forward for a Qwen3 decoder stack with a static KV cache."""

    def __init__(self, W, prefix, n_layers, nh, nkv, hd, eps, theta, max_ctx, device, dtype):
        self.L = []
        for i in range(n_layers):
            p = f"{prefix}layers.{i}."
            g = lambda n: W[p + n]
            self.L.append(dict(
                ln1=g("input_layernorm.weight"), ln2=g("post_attention_layernorm.weight"),
                qkv=torch.cat([g("self_attn.q_proj.weight"), g("self_attn.k_proj.weight"),
                               g("self_attn.v_proj.weight")], 0),
                q_norm=g("self_attn.q_norm.weight"), k_norm=g("self_attn.k_norm.weight"),
                o=g("self_attn.o_proj.weight"),
                gate=g("mlp.gate_proj.weight"), up=g("mlp.up_proj.weight"), down=g("mlp.down_proj.weight")))
        self.norm = W[prefix + "norm.weight"]
        self.nh, self.nkv, self.hd, self.eps = nh, nkv, hd, eps
        self.max_ctx = max_ctx
        self.cos, self.sin = rope_tables(theta, hd, max_ctx, device, dtype)
        self.kc = torch.zeros(n_layers, 1, nkv, max_ctx, hd, device=device, dtype=dtype)
        self.vc = torch.zeros_like(self.kc)

    def forward(self, x, pos0, n_valid=None):
        """x: [1, S, D] bf16; pos0: python int or 0-dim int64 tensor; returns post-norm hidden [1,S,D]."""
        B, S, D = x.shape
        nh, nkv, hd = self.nh, self.nkv, self.hd
        pos = pos0 + torch.arange(S, device=x.device)
        cos = self.cos[pos].unsqueeze(0).unsqueeze(0)
        sin = self.sin[pos].unsqueeze(0).unsqueeze(0)
        kpos = torch.arange(self.max_ctx, device=x.device)
        mask = kpos.view(1, -1) <= pos.view(-1, 1)
        for li, L in enumerate(self.L):
            r = x
            h = rms_norm(x, L["ln1"], self.eps)
            qkv = F.linear(h, L["qkv"])
            q, k, v = qkv.split([nh * hd, nkv * hd, nkv * hd], dim=-1)
            q = rms_norm(q.view(B, S, nh, hd), L["q_norm"], self.eps).transpose(1, 2)
            k = rms_norm(k.view(B, S, nkv, hd), L["k_norm"], self.eps).transpose(1, 2)
            v = v.view(B, S, nkv, hd).transpose(1, 2)
            q = q * cos + rotate_half(q) * sin
            k = k * cos + rotate_half(k) * sin
            self.kc[li].index_copy_(2, pos, k)
            self.vc[li].index_copy_(2, pos, v)
            kk = self.kc[li].repeat_interleave(nh // nkv, dim=1)
            vv = self.vc[li].repeat_interleave(nh // nkv, dim=1)
            a = F.scaled_dot_product_attention(q, kk, vv, attn_mask=mask, scale=hd ** -0.5)
            a = a.transpose(1, 2).reshape(B, S, nh * hd)
            x = r + F.linear(a, L["o"])
            r = x
            h = rms_norm(x, L["ln2"], self.eps)
            x = r + F.linear(F.silu(F.linear(h, L["gate"])) * F.linear(h, L["up"]), L["down"])
        return rms_norm(x, self.norm, self.eps)


class Qwen3TTS:
    def __init__(self, ckpt, device="cuda", max_ctx=1024):
        self.ckpt = Path(ckpt)
        cfg = json.loads((self.ckpt / "config.json").read_text())
        self.cfg = cfg
        tc = cfg["talker_config"]
        cc = tc["code_predictor_config"]
        self.tc, self.cc = tc, cc
        dt = torch.bfloat16
        t0 = time.time()
        W = st_read(self.ckpt / "model.safetensors", device=device)
        self.load_s = time.time() - t0
        self.device = device
        self.talker = Qwen3Stack(W, "talker.model.", tc["num_hidden_layers"], tc["num_attention_heads"],
                                 tc["num_key_value_heads"], tc["head_dim"], tc["rms_norm_eps"], tc["rope_theta"],
                                 max_ctx, device, dt)
        self.cp = Qwen3Stack(W, "talker.code_predictor.model.", cc["num_hidden_layers"], cc["num_attention_heads"],
                             cc["num_key_value_heads"], cc["head_dim"], cc["rms_norm_eps"], cc["rope_theta"],
                             16, device, dt)
        self.text_emb = W["talker.model.text_embedding.weight"]
        self.codec_emb = W["talker.model.codec_embedding.weight"]
        self.codec_head = W["talker.codec_head.weight"]
        self.fc1_w, self.fc1_b = W["talker.text_projection.linear_fc1.weight"], W["talker.text_projection.linear_fc1.bias"]
        self.fc2_w, self.fc2_b = W["talker.text_projection.linear_fc2.weight"], W["talker.text_projection.linear_fc2.bias"]
        self.cp_emb = [W[f"talker.code_predictor.model.codec_embedding.{i}.weight"] for i in range(15)]
        self.cp_emb_stack = torch.stack(self.cp_emb, 0)
        self.cp_head = [W[f"talker.code_predictor.lm_head.{i}.weight"] for i in range(15)]
        self.cp_head_stack = torch.stack(self.cp_head, 0)
        self.mtp_w = W["talker.code_predictor.small_to_mtp_projection.weight"]
        self.mtp_b = W["talker.code_predictor.small_to_mtp_projection.bias"]
        self.weight_bytes = sum(t.numel() * t.element_size() for t in W.values())
        ids = torch.tensor([[cfg["tts_bos_token_id"], cfg["tts_eos_token_id"], cfg["tts_pad_token_id"]]], device=device)
        e = self.text_proj(F.embedding(ids, self.text_emb))
        self.tts_bos, self.tts_eos, self.tts_pad = e[:, 0:1], e[:, 1:2], e[:, 2:3]
        self.eos = tc["codec_eos_token_id"]
        V = tc["vocab_size"]
        self.suppress = torch.zeros(V, dtype=torch.bool, device=device)
        self.suppress[V - 1024:] = True
        self.suppress[self.eos] = False
        del W

    def text_proj(self, x):
        return F.linear(F.silu(F.linear(x, self.fc1_w, self.fc1_b)), self.fc2_w, self.fc2_b)

    def cemb(self, ids):
        return F.embedding(torch.tensor([ids], device=self.device), self.codec_emb)

    def build_prefill(self, input_ids, speaker, language):
        """Non-streaming CustomVoice prompt (mirrors Qwen3TTSForConditionalGeneration.generate)."""
        tc = self.tc
        ids = torch.tensor([input_ids], device=self.device)
        spk = tc["spk_id"][speaker.lower()]
        lang = language.lower()
        if lang in ("chinese", "auto") and tc["spk_is_dialect"][speaker.lower()]:
            lang = tc["spk_is_dialect"][speaker.lower()]
        if lang == "auto":
            pre = [tc["codec_nothink_id"], tc["codec_think_bos_id"], tc["codec_think_eos_id"]]
        else:
            pre = [tc["codec_think_id"], tc["codec_think_bos_id"], tc["codec_language_id"][lang], tc["codec_think_eos_id"]]
        codec = self.cemb(pre + [spk, tc["codec_pad_id"], tc["codec_bos_id"]])
        role = self.text_proj(F.embedding(ids[:, :3], self.text_emb))
        n = codec.shape[1]
        part = torch.cat((self.tts_pad.expand(-1, n - 2, -1), self.tts_bos), 1) + codec[:, :-1]
        txt = ids[:, 3:-5]
        body = torch.cat((self.text_proj(F.embedding(txt, self.text_emb)), self.tts_eos), 1) + \
            self.cemb([tc["codec_pad_id"]] * (txt.shape[1] + 1))
        tail = self.tts_pad + self.cemb([tc["codec_bos_id"]])
        return torch.cat((role, part, body, tail), 1)

    # -- code predictor --------------------------------------------------------------------
    def cp_frame(self, past_hidden, code0, temp, top_k, seed, step, greedy=False, forced=None, dump=None):
        """Predict codebooks 1..15. forced: optional list of 15 codes (teacher forcing)."""
        e0 = F.embedding(torch.tensor([[code0]], device=self.device), self.codec_emb)
        x = F.linear(torch.cat((past_hidden, e0), 1), self.mtp_w, self.mtp_b)
        h = self.cp.forward(x, 0)[:, -1:]
        codes = []
        for g in range(15):
            lg = F.linear(h, self.cp_head[g])[0, 0].float()
            if dump is not None:
                dump.append(lg)
            c = int(torch.argmax(lg).item()) if greedy else sample_topk(lg, top_k, temp, seed, 0, step, g + 1)
            if forced is not None:
                c = int(forced[g])
            codes.append(c)
            if g < 14:
                x = F.linear(F.embedding(torch.tensor([[c]], device=self.device), self.cp_emb[g]), self.mtp_w, self.mtp_b)
                h = self.cp.forward(x, g + 2)
        return codes

    def frame_embed(self, code0, codes):
        e = F.embedding(torch.tensor([[code0]], device=self.device), self.codec_emb)
        parts = [e] + [F.embedding(torch.tensor([[codes[i]]], device=self.device), self.cp_emb[i]) for i in range(15)]
        return torch.cat(parts, 1).sum(1, keepdim=True) + self.tts_pad

    def talker_logits_process(self, lg, hist_counts, n_gen, rep):
        x = lg.float().clone()
        if rep != 1.0 and hist_counts is not None:
            seen = hist_counts > 0
            x = torch.where(seen, torch.where(x < 0, x * rep, x / rep), x)
        x = x.masked_fill(self.suppress, -float("inf"))
        if n_gen < 2:
            x[self.eos] = -float("inf")
        return x

    @torch.no_grad()
    def generate(self, input_ids, speaker, language, max_frames=600, temp=0.9, top_k=50, rep=1.05,
                 seed=1234, greedy=False, forced_codes=None, dump=None, cp_temp=None):
        cp_temp = temp if cp_temp is None else cp_temp
        x = self.build_prefill(input_ids, speaker, language)
        P = x.shape[1]
        h = self.talker.forward(x, 0)
        past = h[:, -1:]
        lg = F.linear(past, self.codec_head)[0, 0]
        hist = torch.zeros(self.tc["vocab_size"], dtype=torch.int32, device=self.device)
        frames = []
        pos = P
        n_frames = max_frames if forced_codes is None else len(forced_codes)
        for step in range(n_frames):
            xs = self.talker_logits_process(lg, hist, step, rep)
            if dump is not None:
                dump["talker_logits"].append(lg.float())
                dump["talker_hidden"].append(past[0, 0].float())
            c0 = int(torch.argmax(xs).item()) if greedy else sample_topk(xs, top_k, temp, seed, 0, step, 0)
            if forced_codes is not None:
                c0 = int(forced_codes[step][0])
            if c0 == self.eos:
                break
            hist[c0] += 1
            cp_dump = [] if dump is not None else None
            codes = self.cp_frame(past, c0, cp_temp, top_k, seed, step, greedy,
                                  None if forced_codes is None else forced_codes[step][1:], cp_dump)
            if dump is not None:
                dump["cp_logits"].append(torch.stack(cp_dump, 0))
            frames.append([c0] + codes)
            e = self.frame_embed(c0, codes)
            h = self.talker.forward(e, pos)
            pos += 1
            past = h
            lg = F.linear(past, self.codec_head)[0, 0]
        return frames, P


# ---------------------------------------------------------------------------
# 12 Hz speech tokenizer decoder (FP32)
# ---------------------------------------------------------------------------


class CodecDecoder:
    def __init__(self, ckpt, device="cuda"):
        st = Path(ckpt) / "speech_tokenizer"
        cfg = json.loads((st / "config.json").read_text())["decoder_config"]
        self.c = cfg
        W = st_read(st / "model.safetensors", device=device, want=lambda k: k.startswith("decoder."))
        self.W = {k[len("decoder."):]: v for k, v in W.items()}
        self.device = device
        w = self.W
        eps = 1e-5
        self.cb_first = w["quantizer.rvq_first.vq.layers.0._codebook.embedding_sum"] / \
            w["quantizer.rvq_first.vq.layers.0._codebook.cluster_usage"].clamp(min=eps)[:, None]
        self.cb_rest = [w[f"quantizer.rvq_rest.vq.layers.{i}._codebook.embedding_sum"] /
                        w[f"quantizer.rvq_rest.vq.layers.{i}._codebook.cluster_usage"].clamp(min=eps)[:, None]
                        for i in range(cfg["num_quantizers"] - 1)]
        hd = cfg["head_dim"]
        self.cos, self.sin = rope_tables(cfg["rope_theta"], hd, 8000, device, torch.float32)
        self.total_up = int(np.prod(cfg["upsample_rates"] + cfg["upsampling_ratios"]))

    @staticmethod
    def causal_conv(x, w, b, dilation=1, stride=1, groups=1):
        k = (w.shape[-1] - 1) * dilation + 1
        pad = k - stride
        L = x.shape[-1]
        n_frames = (L - k + pad) / stride + 1
        ideal = (math.ceil(n_frames) - 1) * stride + (k - pad)
        x = F.pad(x, (pad, ideal - L))
        return F.conv1d(x, w, b, stride=stride, dilation=dilation, groups=groups)

    @staticmethod
    def causal_tconv(x, w, b, stride):
        y = F.conv_transpose1d(x, w, b, stride=stride)
        rp = w.shape[-1] - stride
        return y[..., : y.shape[-1] - rp] if rp > 0 else y

    @staticmethod
    def snake(x, a, b):
        a = torch.exp(a).view(1, -1, 1)
        b = torch.exp(b).view(1, -1, 1)
        return x + (1.0 / (b + 1e-9)) * torch.pow(torch.sin(x * a), 2)

    def transformer(self, x):
        c, w = self.c, self.W
        B, T, _ = x.shape
        nh, hd = c["num_attention_heads"], c["head_dim"]
        x = F.linear(x, w["pre_transformer.input_proj.weight"], w["pre_transformer.input_proj.bias"])
        pos = torch.arange(T, device=x.device)
        cos, sin = self.cos[pos][None, None], self.sin[pos][None, None]
        i = pos.view(-1, 1)
        j = pos.view(1, -1)
        mask = (j <= i) & (j > i - c["sliding_window"])
        for li in range(c["num_hidden_layers"]):
            p = f"pre_transformer.layers.{li}."
            r = x
            h = rms_norm(x, w[p + "input_layernorm.weight"], c["rms_norm_eps"])
            q = F.linear(h, w[p + "self_attn.q_proj.weight"]).view(B, T, nh, hd).transpose(1, 2)
            k = F.linear(h, w[p + "self_attn.k_proj.weight"]).view(B, T, nh, hd).transpose(1, 2)
            v = F.linear(h, w[p + "self_attn.v_proj.weight"]).view(B, T, nh, hd).transpose(1, 2)
            q = q * cos + rotate_half(q) * sin
            k = k * cos + rotate_half(k) * sin
            a = F.scaled_dot_product_attention(q, k, v, attn_mask=mask, scale=hd ** -0.5)
            a = F.linear(a.transpose(1, 2).reshape(B, T, nh * hd), w[p + "self_attn.o_proj.weight"])
            x = r + w[p + "self_attn_layer_scale.scale"] * a
            r = x
            h = rms_norm(x, w[p + "post_attention_layernorm.weight"], c["rms_norm_eps"])
            m = F.linear(F.silu(F.linear(h, w[p + "mlp.gate_proj.weight"])) * F.linear(h, w[p + "mlp.up_proj.weight"]),
                         w[p + "mlp.down_proj.weight"])
            x = r + w[p + "mlp_layer_scale.scale"] * m
        x = rms_norm(x, w["pre_transformer.norm.weight"], c["rms_norm_eps"])
        return F.linear(x, w["pre_transformer.output_proj.weight"], w["pre_transformer.output_proj.bias"])

    def forward(self, codes, stages=None):
        """codes: [B, 16, T] int64 -> wav [B, 1, T*1920] (clamped to [-1, 1])."""
        c, w = self.c, self.W
        qf = F.embedding(codes[:, 0], self.cb_first).transpose(1, 2)
        hid = F.conv1d(qf, w["quantizer.rvq_first.output_proj.weight"])
        qr = torch.zeros([1], device=codes.device)[0]
        for i in range(c["num_quantizers"] - 1):
            qr = qr + F.embedding(codes[:, i + 1], self.cb_rest[i]).transpose(1, 2)
        hid = hid + F.conv1d(qr, w["quantizer.rvq_rest.output_proj.weight"])
        hid = self.causal_conv(hid, w["pre_conv.conv.weight"], w["pre_conv.conv.bias"]).transpose(1, 2)
        hid = self.transformer(hid)
        if stages is not None:
            stages["pre_transformer"] = hid
        hid = hid.permute(0, 2, 1)
        for u in range(len(c["upsampling_ratios"])):
            p = f"upsample.{u}."
            hid = self.causal_tconv(hid, w[p + "0.conv.weight"], w[p + "0.conv.bias"], c["upsampling_ratios"][u])
            r = hid
            y = self.causal_conv(hid, w[p + "1.dwconv.conv.weight"], w[p + "1.dwconv.conv.bias"], groups=hid.shape[1])
            y = y.permute(0, 2, 1)
            y = F.layer_norm(y, (y.shape[-1],), w[p + "1.norm.weight"], w[p + "1.norm.bias"], 1e-6)
            y = F.linear(F.gelu(F.linear(y, w[p + "1.pwconv1.weight"], w[p + "1.pwconv1.bias"])),
                         w[p + "1.pwconv2.weight"], w[p + "1.pwconv2.bias"])
            hid = r + (w[p + "1.gamma"] * y).permute(0, 2, 1)
        if stages is not None:
            stages["upsample"] = hid
        x = self.causal_conv(hid, w["decoder.0.conv.weight"], w["decoder.0.conv.bias"])
        for bi, rate in enumerate(c["upsample_rates"]):
            p = f"decoder.{bi + 1}.block."
            x = self.snake(x, w[p + "0.alpha"], w[p + "0.beta"])
            x = self.causal_tconv(x, w[p + "1.conv.weight"], w[p + "1.conv.bias"], rate)
            for ri, dil in enumerate((1, 3, 9)):
                q = f"{p}{ri + 2}."
                r = x
                y = self.snake(x, w[q + "act1.alpha"], w[q + "act1.beta"])
                y = self.causal_conv(y, w[q + "conv1.conv.weight"], w[q + "conv1.conv.bias"], dilation=dil)
                y = self.snake(y, w[q + "act2.alpha"], w[q + "act2.beta"])
                y = self.causal_conv(y, w[q + "conv2.conv.weight"], w[q + "conv2.conv.bias"])
                x = y + r
            if stages is not None:
                stages[f"block{bi + 1}"] = x
        n = len(c["upsample_rates"]) + 1
        x = self.snake(x, w[f"decoder.{n}.alpha"], w[f"decoder.{n}.beta"])
        x = self.causal_conv(x, w[f"decoder.{n + 1}.conv.weight"], w[f"decoder.{n + 1}.conv.bias"])
        return x.clamp(min=-1, max=1)

    @torch.no_grad()
    def decode(self, frames, chunk=300, left=25):
        """frames: list of [16] codes -> float32 numpy PCM (chunked_decode semantics)."""
        codes = torch.tensor(frames, device=self.device, dtype=torch.int64).t().unsqueeze(0).clamp(min=0)
        wavs, s = [], 0
        T = codes.shape[-1]
        while s < T:
            e = min(s + chunk, T)
            ctx = left if s - left > 0 else s
            wv = self.forward(codes[..., s - ctx:e])
            wavs.append(wv[..., ctx * self.total_up:])
            s = e
        return torch.cat(wavs, -1)[0, 0].float().cpu().numpy()


# ---------------------------------------------------------------------------
# CLI modes
# ---------------------------------------------------------------------------

UTTERANCES = [
    ("ryan", "english", "Hello! This voice was synthesized completely from scratch by Alien ML running directly on NVIDIA A100 GPUs."),
    ("vivian", "english", "The capital of Australia is Canberra, and Apollo eleven landed on the Moon in nineteen sixty nine."),
    ("aiden", "english", "Wow, this is absolutely incredible! I can't believe how natural and expressive this sounds."),
]


def cmd_synth(a):
    dev = "cuda"
    tok = Qwen2Tokenizer(a.ckpt_dir)
    m = Qwen3TTS(a.ckpt_dir, dev, max_ctx=a.max_ctx)
    d = CodecDecoder(a.ckpt_dir, dev)
    out = Path(a.out_dir)
    out.mkdir(parents=True, exist_ok=True)
    meta = []
    for i, (spk, lang, text) in enumerate(UTTERANCES[: a.n_utts]):
        ids = build_input_ids(tok, text)
        torch.cuda.synchronize()
        t0 = time.time()
        frames, P = m.generate(ids, spk, lang, max_frames=a.max_frames, seed=a.seed + i, greedy=a.greedy)
        torch.cuda.synchronize()
        t1 = time.time()
        pcm = d.decode(frames)
        torch.cuda.synchronize()
        t2 = time.time()
        p = out / f"pt_tts_{i}.wav"
        write_wav(p, pcm)
        st_write(out / f"pt_codes_{i}.safetensors", {"codes": torch.tensor(frames, dtype=torch.int32),
                                                     "input_ids": torch.tensor(ids, dtype=torch.int32)})
        meta.append(dict(speaker=spk, text=text, ids=ids, n_frames=len(frames), prefill=P,
                         audio_s=len(pcm) / 24000.0, gen_s=t1 - t0, dec_s=t2 - t1, wav=str(p)))
        print(json.dumps(meta[-1]))
    (out / "pt_synth_meta.json").write_text(json.dumps(meta, indent=1))


def cmd_dump(a):
    """Teacher-forced parity dump on fixed codes (codes file from --codes or a greedy PT run)."""
    dev = "cuda"
    tok = Qwen2Tokenizer(a.ckpt_dir)
    m = Qwen3TTS(a.ckpt_dir, dev, max_ctx=a.max_ctx)
    out = Path(a.out_dir)
    out.mkdir(parents=True, exist_ok=True)
    spk, lang, text = UTTERANCES[a.utt]
    ids = build_input_ids(tok, text)
    forced = None
    if a.codes:
        forced = st_read(a.codes)["codes"].tolist()[: a.n_frames]
    dump = {"talker_logits": [], "talker_hidden": [], "cp_logits": []}
    frames, P = m.generate(ids, spk, lang, max_frames=a.n_frames, seed=a.seed, greedy=forced is None and not a.sample,
                           forced_codes=forced, dump=dump)
    n = len(frames)
    prefill = m.build_prefill(ids, spk, lang)
    tens = {
        "input_ids": torch.tensor(ids, dtype=torch.int32),
        "codes": torch.tensor(frames, dtype=torch.int32),
        "prefill_embeds": prefill[0].float(),
        "talker_logits": torch.stack(dump["talker_logits"][:n], 0),
        "talker_hidden": torch.stack(dump["talker_hidden"][:n], 0),
        "cp_logits": torch.stack(dump["cp_logits"][:n], 0),
    }
    d = CodecDecoder(a.ckpt_dir, dev)
    stages = {}
    with torch.no_grad():
        codes = torch.tensor(frames, device=dev, dtype=torch.int64).t().unsqueeze(0)
        wav = d.forward(codes, stages)
    tens["wav"] = wav[0, 0].float()
    tens["pre_transformer"] = stages["pre_transformer"][0].float()
    st_write(out / f"pt_ref_utt{a.utt}.safetensors", tens)
    print(json.dumps({"utt": a.utt, "frames": n, "prefill": P, "ids": len(ids), "out": str(out)}))


def mark_static(m):
    """Marks every weight, RoPE table and KV cache as a static address so inductor CUDA-graphs the steps."""
    mark = torch._dynamo.mark_static_address
    for stack in (m.talker, m.cp):
        for L in stack.L:
            for t in L.values():
                mark(t)
        for t in (stack.norm, stack.cos, stack.sin, stack.kc, stack.vc):
            mark(t)
    for t in (m.text_emb, m.codec_emb, m.codec_head, m.fc1_w, m.fc1_b, m.fc2_w, m.fc2_b, m.cp_emb_stack, m.cp_head_stack,
              m.mtp_w, m.mtp_b, m.tts_bos, m.tts_eos, m.tts_pad, m.suppress, *m.cp_emb, *m.cp_head):
        mark(t)


class CompiledStep:
    """Static-shape per-step functions for torch.compile(mode='reduce-overhead')."""

    def __init__(self, m):
        self.m = m

    def cp_step(self, x, pos_t, g_t):
        h = self.m.cp.forward(x, pos_t)
        return F.linear(h[:, -1:], self.m.cp_head_stack[g_t])[0, 0].float(), h

    def talker_step(self, e, pos_t):
        h = self.m.talker.forward(e, pos_t)
        return F.linear(h, self.m.codec_head)[0, 0].float(), h

    def sample(self, lg, step_t, cb_t, top_k=50, temp=0.9, seed=7):
        return sample_topk_t(lg, top_k, temp, seed, 0, step_t, cb_t)

    def talker_sample(self, lg, hist, step_t, top_k=50, temp=0.9, rep=1.05, seed=7):
        x = torch.where(hist > 0, torch.where(lg < 0, lg * rep, lg / rep), lg)
        x = x.masked_fill(self.m.suppress, -float("inf"))
        c0 = sample_topk_t(x, top_k, temp, seed, 0, step_t, 0)
        return c0, hist.index_add(0, c0, torch.ones(1, dtype=torch.int32, device=lg.device))

    def frame(self, past, c0, hist, step_t, pos_t, top_k=50, temp=0.9, seed=7):
        """One whole frame (16 code-predictor passes + talker step + sampling) as a single graph."""
        m = self.m
        e0 = F.embedding(c0.view(1, 1), m.codec_emb)
        acc = e0
        x = F.linear(past, m.mtp_w, m.mtp_b)
        m.cp.forward(x, 0)
        x = F.linear(e0, m.mtp_w, m.mtp_b)
        h = m.cp.forward(x, 1)
        codes = [c0]
        for g in range(15):
            lgc = F.linear(h, m.cp_head[g])[0, 0].float()
            c = sample_topk_t(lgc, top_k, temp, seed, 0, step_t, g + 1)
            codes.append(c)
            emb = F.embedding(c.view(1, 1), m.cp_emb[g])
            acc = acc + emb
            if g < 14:
                h = m.cp.forward(F.linear(emb, m.mtp_w, m.mtp_b), g + 2)
        h = m.talker.forward(acc + m.tts_pad, pos_t)
        lg = F.linear(h, m.codec_head)[0, 0].float()
        c0n, hist = self.talker_sample(lg, hist, step_t + 1, top_k, temp, 1.05, seed)
        return torch.cat(codes), h, c0n, hist


def _cl(*ts):
    """Clones compiled-graph outputs that must outlive the next CUDA-graph replay."""
    return tuple(t.clone() for t in ts)


def run_frames(m, fns, P, past, lg, n_frames, first_chunk_cb=None, whole=None):
    """Device-resident AR loop over n_frames (fixed length: EOS does not stop the benchmark)."""
    dev = m.device
    hist = torch.zeros(m.tc["vocab_size"], dtype=torch.int32, device=dev)
    cp_step, talker_step, sample, talker_sample = fns
    codes_all = []
    cb_t = [torch.tensor(g, device=dev, dtype=torch.int64) for g in range(16)]
    c0, hist = _cl(*talker_sample(lg, hist, torch.tensor(0, device=dev)))
    for step in range(n_frames):
        st_t = torch.tensor(step, device=dev, dtype=torch.int64)
        if whole is not None:
            codes, past, c0, hist = _cl(*whole(past, c0, hist, st_t, torch.tensor(P + step, device=dev)))
            codes_all.append(codes)
        else:
            e0 = F.embedding(c0.view(1, 1), m.codec_emb)
            xin = F.linear(torch.cat((past, e0), 1), m.mtp_w, m.mtp_b)
            cp_step(xin[:, 0:1], torch.tensor(0, device=dev), torch.tensor(0, device=dev))
            lgc, _h = _cl(*cp_step(xin[:, 1:2], torch.tensor(1, device=dev), torch.tensor(0, device=dev)))
            codes = [c0]
            acc = e0
            for g in range(15):
                (c,) = _cl(sample(lgc, st_t, cb_t[g + 1]))
                codes.append(c)
                emb = F.embedding(c.view(1, 1), m.cp_emb[g])
                acc = acc + emb
                if g < 14:
                    lgc, _h = _cl(*cp_step(F.linear(emb, m.mtp_w, m.mtp_b), torch.tensor(g + 2, device=dev),
                                           torch.tensor(g + 1, device=dev)))
            lg, past = _cl(*talker_step(acc + m.tts_pad, torch.tensor(P + step, device=dev)))
            c0, hist = _cl(*talker_sample(lg, hist, st_t + 1))
            codes_all.append(torch.cat(codes))
        if first_chunk_cb is not None and step + 1 == first_chunk_cb[0]:
            first_chunk_cb[1](torch.stack(codes_all, 0))
    return torch.stack(codes_all, 0)


def cmd_bench(a):
    dev = "cuda"
    tok = Qwen2Tokenizer(a.ckpt_dir)
    m = Qwen3TTS(a.ckpt_dir, dev, max_ctx=a.max_ctx)
    d = CodecDecoder(a.ckpt_dir, dev)
    spk, lang, text = UTTERANCES[0]
    ids = build_input_ids(tok, text)
    res = {"torch": torch.__version__, "gpu": torch.cuda.get_device_name(0), "load_s": m.load_s,
           "n_frames": a.n_frames, "chunk_frames": a.chunk_frames}
    if not a.no_compile:
        mark_static(m)
    cs = CompiledStep(m)
    eager_fns = (cs.cp_step, cs.talker_step, cs.sample, cs.talker_sample)
    modes = [("eager", eager_fns, None)]
    if not a.no_compile:
        cmp = lambda f: torch.compile(f, mode="reduce-overhead", dynamic=False)
        modes.append(("compile", (cmp(cs.cp_step), cmp(cs.talker_step), cmp(cs.sample), cmp(cs.talker_sample)), None))
        if a.frame_compile:
            modes.append(("compile_frame", (cs.cp_step, cs.talker_step, cs.sample, cmp(cs.talker_sample)), cmp(cs.frame)))
    for name, fns, whole in modes:
        dec_fwd = d.forward if name == "eager" else torch.compile(d.forward, dynamic=False)

        def one_run(n_frames, ttfa_box):
            with torch.no_grad():
                torch.cuda.synchronize()
                t0 = time.perf_counter()
                x = m.build_prefill(ids, spk, lang)
                P = x.shape[1]
                h = m.talker.forward(x, torch.tensor(0, device=dev))
                past = h[:, -1:]
                lg = F.linear(past, m.codec_head)[0, 0].float()

                def on_chunk(codes):
                    w = dec_fwd(codes.t().unsqueeze(0).to(torch.int64)).cpu()
                    ttfa_box.append((time.perf_counter() - t0) * 1000)
                codes = run_frames(m, fns, P, past, lg, n_frames, (a.chunk_frames, on_chunk), whole)
                torch.cuda.synchronize()
                t1 = time.perf_counter()
                wav = dec_fwd(codes.t().unsqueeze(0).to(torch.int64)).cpu()
                t2 = time.perf_counter()
            return codes, (t1 - t0) * 1000, (t2 - t1) * 1000, (t2 - t0) * 1000, wav

        tc0 = time.perf_counter()
        for _ in range(a.warmup):
            one_run(a.n_frames, [])
        warm_s = time.perf_counter() - tc0
        torch.cuda.reset_peak_memory_stats()
        ar, dec, tot, ttfa = [], [], [], []
        for _ in range(a.iters):
            box = []
            codes, t_ar, t_dec, t_tot, _w = one_run(a.n_frames, box)
            ar.append(t_ar)
            dec.append(t_dec)
            tot.append(t_tot)
            ttfa.append(box[0] if box else float("nan"))
        audio_s = a.n_frames * 1920 / 24000.0
        r = dict(ar_ms=float(np.median(ar)), ms_per_frame=float(np.median(ar)) / a.n_frames,
                 dec_ms=float(np.median(dec)), e2e_ms=float(np.median(tot)), ttfa_ms=float(np.median(ttfa)),
                 audio_s=audio_s, rtf=audio_s / (float(np.median(tot)) / 1000.0), warmup_s=warm_s,
                 peak_vram_gib=torch.cuda.max_memory_allocated() / 2 ** 30, all_e2e_ms=tot, all_ttfa_ms=ttfa)
        res[name] = r
        print(name, json.dumps(r), flush=True)
    Path(a.out_json or "pt_tts_bench.json").write_text(json.dumps(res, indent=1))


def _cos(a, b):
    a, b = a.double().flatten(), b.double().flatten()
    return float((a @ b) / (a.norm() * b.norm() + 1e-30))


def _decisive_top1(ref, alt):
    """Top-1 agreement restricted to positions whose reference top1-top2 margin exceeds 2 bf16 ulps of top1."""
    top2 = ref.topk(2, dim=-1).values
    ulp = torch.pow(2.0, torch.floor(torch.log2(top2[..., 0].abs().clamp(min=1e-6))) - 7)
    mask = (top2[..., 0] - top2[..., 1]) > 2 * ulp
    agree = ref.argmax(-1) == alt.argmax(-1)
    return float(agree[mask].double().mean()) if mask.any() else 1.0, float(mask.double().mean())


def cmd_check(a):
    """Parity metrics between the PyTorch dump (--ref) and Alien-ML tensors (--alien, --alien-wav)."""
    ref = st_read(a.ref)
    al = st_read(a.alien)
    aw = st_read(a.alien_wav)["wav"].double()
    n = al["talker_logits"].shape[0]
    tl_p, tl_a = ref["talker_logits"][:n].double(), al["talker_logits"].double()
    th_p, th_a = ref["talker_hidden"][:n].double(), al["talker_hidden"].double()
    cp_p, cp_a = ref["cp_logits"][:n].double(), al["cp_logits"].double()
    wv = ref["wav"].double()
    m = min(len(wv), len(aw))
    err = aw[:m] - wv[:m]
    mse = float((err ** 2).mean())
    r = dict(
        frames=n,
        talker_hidden_cos=_cos(th_p, th_a),
        talker_hidden_min_frame_cos=min(_cos(th_p[i], th_a[i]) for i in range(n)),
        talker_logits_cos=_cos(tl_p, tl_a),
        talker_logits_min_frame_cos=min(_cos(tl_p[i], tl_a[i]) for i in range(n)),
        talker_top1=float((tl_p.argmax(-1) == tl_a.argmax(-1)).double().mean()),
        cp_logits_cos=_cos(cp_p, cp_a),
        cp_logits_min_cos=min(_cos(cp_p[i, g], cp_a[i, g]) for i in range(n) for g in range(15)),
        cp_top1=float((cp_p.argmax(-1) == cp_a.argmax(-1)).double().mean()),
        cp_top1_decisive=_decisive_top1(cp_p, cp_a)[0],
        cp_decisive_fraction=_decisive_top1(cp_p, cp_a)[1],
        talker_top1_decisive=_decisive_top1(tl_p, tl_a)[0],
        wav_samples=m,
        wav_snr_db=float(10 * math.log10(float((wv[:m] ** 2).mean()) / max(mse, 1e-30))),
        wav_psnr_db=float(10 * math.log10(1.0 / max(mse, 1e-30))),
        wav_cos=_cos(wv[:m], aw[:m]),
        wav_max_abs=float(err.abs().max()),
    )
    ok = (r["talker_hidden_cos"] >= 0.999 and r["talker_logits_cos"] >= 0.999 and r["talker_top1"] >= 0.98 and
          r["cp_logits_cos"] >= 0.999 and r["cp_top1_decisive"] >= 0.98 and r["wav_snr_db"] >= 45.0 and r["wav_cos"] >= 0.9995 and
          r["wav_max_abs"] <= 5e-3 and m == len(wv))
    r["pass"] = ok
    print("PARITY " + json.dumps(r))
    if a.out_json:
        Path(a.out_json).write_text(json.dumps(r, indent=1))
    if a.pt_wav_out:
        write_wav(a.pt_wav_out, wv.cpu().numpy())
    if not ok:  # return normally on success (some launchers map any SystemExit, even 0, to status 1)
        sys.exit(1)


_ONES = {"zero": 0, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9,
         "ten": 10, "eleven": 11, "twelve": 12, "thirteen": 13, "fourteen": 14, "fifteen": 15, "sixteen": 16,
         "seventeen": 17, "eighteen": 18, "nineteen": 19}
_TENS = {"twenty": 20, "thirty": 30, "forty": 40, "fifty": 50, "sixty": 60, "seventy": 70, "eighty": 80, "ninety": 90}


def normalize_text(t):
    """Lowercase, strip punctuation, and map spelled numbers (incl. year readings) to digits."""
    import re
    t = re.sub(r"[^a-z0-9' ]+", " ", t.lower().replace("-", " ")).replace("'", "")
    words, out, i = t.split(), [], 0

    def num_at(j):
        if j < len(words) and words[j] in _ONES:
            return _ONES[words[j]], j + 1
        if j < len(words) and words[j] in _TENS:
            v = _TENS[words[j]]
            if j + 1 < len(words) and words[j + 1] in _ONES and _ONES[words[j + 1]] < 10:
                return v + _ONES[words[j + 1]], j + 2
            return v, j + 1
        return None, j

    while i < len(words):
        v, j = num_at(i)
        if v is None:
            out.append(words[i])
            i += 1
            continue
        v2, k = num_at(j)
        if v2 is not None and 10 <= v <= 99 and 10 <= v2 <= 99:
            out.append(f"{v}{v2:02d}")
            i = k
        else:
            out.append(str(v))
            i = j
    return out


def wer(ref, hyp):
    r, h = normalize_text(ref), normalize_text(hyp)
    d = list(range(len(h) + 1))
    for i in range(1, len(r) + 1):
        prev, d[0] = d[0], i
        for j in range(1, len(h) + 1):
            cur = min(d[j] + 1, d[j - 1] + 1, prev + (r[i - 1] != h[j - 1]))
            prev, d[j] = d[j], cur
    return d[len(h)] / max(1, len(r)), len(r)


def cmd_wer(a):
    refs = Path(a.refs_file).read_text().splitlines()
    hyps = Path(a.hyps_file).read_text().splitlines()
    tot_err, tot_n, rows = 0.0, 0, []
    for r, h in zip(refs, hyps):
        w, n = wer(r, h)
        tot_err += w * n
        tot_n += n
        rows.append(dict(ref=r, hyp=h, wer=w, words=n))
    res = dict(utterances=rows, wer=tot_err / max(1, tot_n))
    print("WER " + json.dumps(res))
    if a.out_json:
        Path(a.out_json).write_text(json.dumps(res, indent=1))


def _read_wav(path):
    with wave.open(str(path)) as w:
        sr = w.getframerate()
        x = np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(np.float64) / 32768.0
    return x, sr


def log_mel(x, sr=24000, n_fft=1024, hop=256, n_mels=128):
    """Slaney-style log-mel spectrogram (Hann window, power, 1e-5 floor) in dB."""
    win = np.hanning(n_fft + 1)[:-1]
    pad = np.pad(x, (n_fft // 2, n_fft // 2), mode="reflect")
    frames = np.lib.stride_tricks.sliding_window_view(pad, n_fft)[::hop] * win
    spec = np.abs(np.fft.rfft(frames, axis=-1)) ** 2
    hz = lambda m: 700.0 * (10 ** (m / 2595.0) - 1.0)
    mel = lambda f: 2595.0 * np.log10(1.0 + f / 700.0)
    pts = hz(np.linspace(mel(0.0), mel(sr / 2), n_mels + 2))
    freqs = np.linspace(0, sr / 2, n_fft // 2 + 1)
    fb = np.zeros((n_mels, len(freqs)))
    for i in range(n_mels):
        lo, c, hi = pts[i], pts[i + 1], pts[i + 2]
        fb[i] = np.clip(np.minimum((freqs - lo) / (c - lo), (hi - freqs) / (hi - c)), 0, None)
    return 10 * np.log10(np.maximum(spec @ fb.T, 1e-10)).T


def cmd_melplot(a):
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    wavs = a.wavs.split(",")
    titles = a.titles.split(";;")
    n = len(wavs)
    cols = 2 if n > 1 else 1
    rows = (n + cols - 1) // cols
    fig, axes = plt.subplots(rows, cols, figsize=(7.5 * cols, 2.9 * rows), squeeze=False)
    for i, (wp, tt) in enumerate(zip(wavs, titles)):
        x, sr = _read_wav(wp)
        if tt.startswith("DIFF:"):
            y, _ = _read_wav(wavs[i - 1])
            z, _ = _read_wav(wavs[i - 2])
            m = min(len(y), len(z))
            mel = log_mel(np.abs(y[:m] - z[:m]) + 0.0, sr)
            tt = tt[5:]
        else:
            mel = log_mel(x, sr)
        ax = axes[i // cols][i % cols]
        im = ax.imshow(mel, origin="lower", aspect="auto", cmap="magma", vmin=-100, vmax=0,
                       extent=[0, mel.shape[1] * 256 / sr, 0, 128])
        ax.set_title(tt, fontsize=10)
        ax.set_xlabel("time (s)")
        ax.set_ylabel("mel bin")
        fig.colorbar(im, ax=ax, label="dB")
    for j in range(n, rows * cols):
        axes[j // cols][j % cols].axis("off")
    fig.suptitle(a.suptitle, fontsize=12)
    fig.tight_layout()
    fig.savefig(a.out_png, dpi=110)
    print("wrote", a.out_png)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("mode", choices=["synth", "dump", "bench", "check", "wer", "melplot"])
    ap.add_argument("--ckpt-dir", required=True)
    ap.add_argument("--out-dir", default="pt_tts_out")
    ap.add_argument("--out-json", default="")
    ap.add_argument("--max-ctx", type=int, default=1024)
    ap.add_argument("--max-frames", type=int, default=600)
    ap.add_argument("--n-utts", type=int, default=3)
    ap.add_argument("--seed", type=int, default=1234)
    ap.add_argument("--greedy", action="store_true")
    ap.add_argument("--sample", action="store_true")
    ap.add_argument("--utt", type=int, default=0)
    ap.add_argument("--codes", default="")
    ap.add_argument("--n-frames", type=int, default=63)
    ap.add_argument("--chunk-frames", type=int, default=4)
    ap.add_argument("--iters", type=int, default=5)
    ap.add_argument("--warmup", type=int, default=2)
    ap.add_argument("--no-compile", action="store_true")
    ap.add_argument("--frame-compile", action="store_true")
    ap.add_argument("--ref", default="")
    ap.add_argument("--refs-file", default="")
    ap.add_argument("--hyps-file", default="")
    ap.add_argument("--wavs", default="")
    ap.add_argument("--titles", default="")
    ap.add_argument("--suptitle", default="")
    ap.add_argument("--out-png", default="mel.png")
    ap.add_argument("--alien", default="")
    ap.add_argument("--alien-wav", default="")
    ap.add_argument("--pt-wav-out", default="")
    a = ap.parse_args()
    {"synth": cmd_synth, "dump": cmd_dump, "bench": cmd_bench, "check": cmd_check, "wer": cmd_wer,
     "melplot": cmd_melplot}[a.mode](a)


if __name__ == "__main__":
    main()
