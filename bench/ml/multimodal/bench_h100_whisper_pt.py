#!/usr/bin/env python3
"""PyTorch 2.17 Whisper-Large-v3 reference and benchmark (TF32 disabled).

Runs OpenAI/HF Whisper-Large-v3 (1.55B: 128-bin Log-Mel, 2x Conv1D+GELU,
32-layer bidirectional audio encoder, 32-layer causal+cross-attention decoder
with precomputed static encoder cross-KV caches) in BF16 or FP16, supporting
eager and torch.compile modes, real WAV transcription, parity dumps, and
batched B=1,4,8,16,32 latency/xRT/VRAM benchmarks.
"""
import argparse
import json
import math
import os
import struct
import time
import wave
from pathlib import Path

import numpy as np
import torch
import torch.nn.functional as F

torch.backends.cuda.matmul.allow_tf32 = False
torch.backends.cudnn.allow_tf32 = False


import sys

sys.path[:0] = map(str, Path(__file__).resolve().parents[:2])
from _bench_common import bytes_to_unicode, st_load, write_compact_json


class WhisperTokenizer:
    def __init__(self, ckpt_dir: Path):
        with open(ckpt_dir / "vocab.json", "r", encoding="utf-8") as f:
            vocab = json.load(f)
        with open(ckpt_dir / "added_tokens.json", "r", encoding="utf-8") as f:
            added = json.load(f)
        self.id_to_tok = {v: k for k, v in vocab.items()}
        self.special_ids = set(added.values())
        for k, v in added.items():
            self.id_to_tok[v] = k
        self.byte_decoder = {v: k for k, v in bytes_to_unicode().items()}

    def decode(self, ids, skip_special=True):
        pieces = []
        for tid in ids:
            tid = int(tid)
            if skip_special and tid in self.special_ids:
                continue
            pieces.append(self.id_to_tok.get(tid, ""))
        text = "".join(pieces)
        raw = bytearray()
        for ch in text:
            if ch in self.byte_decoder:
                raw.append(self.byte_decoder[ch])
            else:
                raw.extend(ch.encode("utf-8"))
        return raw.decode("utf-8", errors="replace").strip()


def slaney_mel_filterbank(n_fft=400, n_mels=128, sr=16000, f_min=0.0, f_max=8000.0):
    f_sp = 200.0 / 3.0
    min_log_hz = 1000.0
    min_log_mel = min_log_hz / f_sp
    logstep = math.log(6.4) / 27.0

    def hz_to_mel(f):
        return f / f_sp if f < min_log_hz else min_log_mel + math.log(f / min_log_hz) / logstep

    def mel_to_hz(m):
        return f_sp * m if m < min_log_mel else min_log_hz * math.exp(logstep * (m - min_log_mel))

    m_min, m_max = hz_to_mel(f_min), hz_to_mel(f_max)
    m_pts = [m_min + (m_max - m_min) * i / (n_mels + 1) for i in range(n_mels + 2)]
    hz_pts = [mel_to_hz(m) for m in m_pts]
    n_freqs = n_fft // 2 + 1
    fft_freqs = np.linspace(0.0, sr / 2.0, n_freqs, dtype=np.float64)
    fb = np.zeros((n_mels, n_freqs), dtype=np.float64)
    for m in range(n_mels):
        f_lo, f_mid, f_hi = hz_pts[m], hz_pts[m + 1], hz_pts[m + 2]
        lower = (fft_freqs - f_lo) / (f_mid - f_lo)
        upper = (f_hi - fft_freqs) / (f_hi - f_mid)
        enorm = 2.0 / (f_hi - f_lo)
        fb[m] = np.maximum(0.0, np.minimum(lower, upper)) * enorm
    return fb.astype(np.float32)


def load_wav_16k(path: Path) -> np.ndarray:
    data = path.read_bytes()
    if len(data) < 44 or data[:4] != b"RIFF" or data[8:12] != b"WAVE":
        raise ValueError(f"Not a RIFF/WAVE file: {path}")
    pos = 12
    fmt_tag = nch = sr = bps = 0
    raw = None
    while pos + 8 <= len(data):
        cid = data[pos : pos + 4]
        csz = struct.unpack_from("<I", data, pos + 4)[0]
        pos += 8
        if cid == b"fmt ":
            fmt_tag, nch, sr, _, _, bps = struct.unpack_from("<HHIIHH", data, pos)
        elif cid == b"data":
            raw = data[pos : pos + csz]
            break
        pos += csz + (csz & 1)
    if raw is None or sr == 0:
        raise ValueError(f"Missing fmt/data chunk in {path}")
    if fmt_tag == 1 and bps == 16:
        x = np.frombuffer(raw, dtype="<i2").astype(np.float32) / 32768.0
    elif fmt_tag == 1 and bps == 32:
        x = np.frombuffer(raw, dtype="<i4").astype(np.float32) / 2147483648.0
    elif fmt_tag == 3 and bps == 32:
        x = np.frombuffer(raw, dtype="<f4").astype(np.float32, copy=True)
    else:
        raise ValueError(f"Unsupported wav format tag={fmt_tag} bps={bps}")
    if nch > 1:
        x = x.reshape(-1, nch).mean(axis=1)
    if sr != 16000:
        raise ValueError(f"Expected 16000 Hz wav, got {sr}")
    return x


def compute_log_mel(audio: np.ndarray, fb: torch.Tensor, device: torch.device) -> torch.Tensor:
    n_samples = 480000
    if len(audio) < n_samples:
        padded = np.zeros(n_samples, dtype=np.float32)
        padded[: len(audio)] = audio
    else:
        padded = audio[:n_samples].astype(np.float32, copy=False)
    wav = torch.from_numpy(padded).to(device=device, dtype=torch.float32)
    window = torch.hann_window(400, periodic=True, device=device, dtype=torch.float32)
    stft = torch.stft(wav, n_fft=400, hop_length=160, window=window, center=True, pad_mode="reflect", return_complex=True)
    magnitudes = stft[..., :-1].abs() ** 2  # [201, 3000]
    mel_spec = fb @ magnitudes  # [128, 3000]
    log_spec = torch.clamp(mel_spec, min=1e-10).log10()
    log_spec = torch.maximum(log_spec, log_spec.max() - 8.0)
    log_spec = (log_spec + 4.0) / 4.0
    return log_spec  # [128, 3000]


def load_safetensors(path: Path, dtype: torch.dtype, device: torch.device):
    tensors = {}
    with open(path, "rb") as f:
        n = struct.unpack("<Q", f.read(8))[0]
        hdr = json.loads(f.read(n))
        base = 8 + n
        dt_map = {"F16": torch.float16, "BF16": torch.bfloat16, "F32": torch.float32}
        for k, info in hdr.items():
            if k == "__metadata__":
                continue
            off0, off1 = info["data_offsets"]
            f.seek(base + off0)
            buf = f.read(off1 - off0)
            t = torch.frombuffer(bytearray(buf), dtype=dt_map[info["dtype"]]).reshape(info["shape"])
            tensors[k] = t.to(device=device, dtype=dtype).contiguous()
    return tensors


class WhisperModel:
    def __init__(self, ckpt_dir: Path, dtype: torch.dtype, device: torch.device, gelu_approx: str = "none"):
        with open(ckpt_dir / "config.json", "r", encoding="utf-8") as f:
            cfg = json.load(f)
        self.cfg = cfg
        self.dtype = dtype
        self.device = device
        self.gelu_approx = gelu_approx
        self.D = cfg["d_model"]
        self.H = cfg["encoder_attention_heads"]
        self.HD = self.D // self.H
        self.ENC_L = cfg["encoder_layers"]
        self.DEC_L = cfg["decoder_layers"]
        self.FFN = cfg["encoder_ffn_dim"]
        self.VOCAB = cfg["vocab_size"]
        self.MAX_SRC = cfg["max_source_positions"]
        self.MAX_TGT = cfg["max_target_positions"]
        self.scale = 1.0 / math.sqrt(self.HD)

        st_path = ckpt_dir / "model.safetensors"
        w = load_safetensors(st_path, dtype, device)
        self.w = w
        self.enc_conv1_w = w["model.encoder.conv1.weight"]
        self.enc_conv1_b = w["model.encoder.conv1.bias"]
        self.enc_conv2_w = w["model.encoder.conv2.weight"]
        self.enc_conv2_b = w["model.encoder.conv2.bias"]
        self.enc_pos = w["model.encoder.embed_positions.weight"]
        self.enc_ln_w = w["model.encoder.layer_norm.weight"]
        self.enc_ln_b = w["model.encoder.layer_norm.bias"]

        self.enc_layers = []
        for i in range(self.ENC_L):
            p = f"model.encoder.layers.{i}."
            self.enc_layers.append((
                w[p + "self_attn_layer_norm.weight"], w[p + "self_attn_layer_norm.bias"],
                w[p + "self_attn.q_proj.weight"], w[p + "self_attn.q_proj.bias"],
                w[p + "self_attn.k_proj.weight"],
                w[p + "self_attn.v_proj.weight"], w[p + "self_attn.v_proj.bias"],
                w[p + "self_attn.out_proj.weight"], w[p + "self_attn.out_proj.bias"],
                w[p + "final_layer_norm.weight"], w[p + "final_layer_norm.bias"],
                w[p + "fc1.weight"], w[p + "fc1.bias"],
                w[p + "fc2.weight"], w[p + "fc2.bias"],
            ))

        self.dec_tok = w["model.decoder.embed_tokens.weight"]
        self.dec_pos = w["model.decoder.embed_positions.weight"]
        self.dec_ln_w = w["model.decoder.layer_norm.weight"]
        self.dec_ln_b = w["model.decoder.layer_norm.bias"]

        self.dec_layers = []
        for i in range(self.DEC_L):
            p = f"model.decoder.layers.{i}."
            self.dec_layers.append((
                w[p + "self_attn_layer_norm.weight"], w[p + "self_attn_layer_norm.bias"],
                w[p + "self_attn.q_proj.weight"], w[p + "self_attn.q_proj.bias"],
                w[p + "self_attn.k_proj.weight"],
                w[p + "self_attn.v_proj.weight"], w[p + "self_attn.v_proj.bias"],
                w[p + "self_attn.out_proj.weight"], w[p + "self_attn.out_proj.bias"],
                w[p + "encoder_attn_layer_norm.weight"], w[p + "encoder_attn_layer_norm.bias"],
                w[p + "encoder_attn.q_proj.weight"], w[p + "encoder_attn.q_proj.bias"],
                w[p + "encoder_attn.k_proj.weight"],
                w[p + "encoder_attn.v_proj.weight"], w[p + "encoder_attn.v_proj.bias"],
                w[p + "encoder_attn.out_proj.weight"], w[p + "encoder_attn.out_proj.bias"],
                w[p + "final_layer_norm.weight"], w[p + "final_layer_norm.bias"],
                w[p + "fc1.weight"], w[p + "fc1.bias"],
                w[p + "fc2.weight"], w[p + "fc2.bias"],
            ))

    def encode(self, mel: torch.Tensor) -> torch.Tensor:
        # mel: [B, 128, 3000]
        x = F.gelu(F.conv1d(mel, self.enc_conv1_w, self.enc_conv1_b, stride=1, padding=1), approximate=self.gelu_approx)
        x = F.gelu(F.conv1d(x, self.enc_conv2_w, self.enc_conv2_b, stride=2, padding=1), approximate=self.gelu_approx)
        x = x.transpose(1, 2).contiguous()  # [B, 1500, 1280]
        x = x + self.enc_pos.unsqueeze(0)
        B, S, D = x.shape
        for (ln1_w, ln1_b, qw, qb, kw, vw, vb, ow, ob, ln2_w, ln2_b, fc1w, fc1b, fc2w, fc2b) in self.enc_layers:
            res = x
            xn = F.layer_norm(x, (D,), ln1_w, ln1_b, 1e-5)
            q = F.linear(xn, qw, qb).view(B, S, self.H, self.HD).transpose(1, 2)
            k = F.linear(xn, kw, None).view(B, S, self.H, self.HD).transpose(1, 2)
            v = F.linear(xn, vw, vb).view(B, S, self.H, self.HD).transpose(1, 2)
            o = F.scaled_dot_product_attention(q, k, v, is_causal=False, scale=self.scale)
            o = o.transpose(1, 2).contiguous().view(B, S, D)
            x = res + F.linear(o, ow, ob)
            res = x
            xn = F.layer_norm(x, (D,), ln2_w, ln2_b, 1e-5)
            x = res + F.linear(F.gelu(F.linear(xn, fc1w, fc1b), approximate=self.gelu_approx), fc2w, fc2b)
        return F.layer_norm(x, (D,), self.enc_ln_w, self.enc_ln_b, 1e-5)

    def precompute_cross_kv(self, enc_out: torch.Tensor):
        B, S, _ = enc_out.shape
        cross_k, cross_v = [], []
        for ly in self.dec_layers:
            ekw, evw, evb = ly[13], ly[14], ly[15]
            k = F.linear(enc_out, ekw, None).view(B, S, self.H, self.HD).transpose(1, 2).contiguous()
            v = F.linear(enc_out, evw, evb).view(B, S, self.H, self.HD).transpose(1, 2).contiguous()
            cross_k.append(k)
            cross_v.append(v)
        return cross_k, cross_v

    def decode_step(self, tok_ids: torch.Tensor, pos: int, self_k, self_v, cross_k, cross_v):
        # tok_ids: [B] int64
        B = tok_ids.shape[0]
        D = self.D
        x = F.embedding(tok_ids, self.dec_tok) + self.dec_pos[pos].unsqueeze(0)  # [B, D]
        x = x.unsqueeze(1)  # [B, 1, D]
        for i, ly in enumerate(self.dec_layers):
            (ln1_w, ln1_b, qw, qb, kw, vw, vb, ow, ob,
             ln2_w, ln2_b, eqw, eqb, _ekw, _evw, _evb, eow, eob,
             ln3_w, ln3_b, fc1w, fc1b, fc2w, fc2b) = ly
            res = x
            xn = F.layer_norm(x, (D,), ln1_w, ln1_b, 1e-5)
            q = F.linear(xn, qw, qb).view(B, 1, self.H, self.HD).transpose(1, 2)
            kn = F.linear(xn, kw, None).view(B, 1, self.H, self.HD).transpose(1, 2)
            vn = F.linear(xn, vw, vb).view(B, 1, self.H, self.HD).transpose(1, 2)
            self_k[i][:, :, pos : pos + 1, :] = kn
            self_v[i][:, :, pos : pos + 1, :] = vn
            o = F.scaled_dot_product_attention(q, self_k[i][:, :, : pos + 1, :], self_v[i][:, :, : pos + 1, :],
                                               is_causal=False, scale=self.scale)
            x = res + F.linear(o.transpose(1, 2).contiguous().view(B, 1, D), ow, ob)

            res = x
            xn = F.layer_norm(x, (D,), ln2_w, ln2_b, 1e-5)
            qc = F.linear(xn, eqw, eqb).view(B, 1, self.H, self.HD).transpose(1, 2)
            oc = F.scaled_dot_product_attention(qc, cross_k[i], cross_v[i], is_causal=False, scale=self.scale)
            x = res + F.linear(oc.transpose(1, 2).contiguous().view(B, 1, D), eow, eob)

            res = x
            xn = F.layer_norm(x, (D,), ln3_w, ln3_b, 1e-5)
            x = res + F.linear(F.gelu(F.linear(xn, fc1w, fc1b), approximate=self.gelu_approx), fc2w, fc2b)
        x = F.layer_norm(x, (D,), self.dec_ln_w, self.dec_ln_b, 1e-5).squeeze(1)
        return F.linear(x, self.dec_tok, None)  # [B, VOCAB]

    def decode_step_masked(self, tok_ids: torch.Tensor, pos_t: torch.Tensor, self_k, self_v, cross_k, cross_v, attn_mask):
        # Fixed-shape version for torch.compile / CUDA graph compatibility
        B = tok_ids.shape[0]
        D = self.D
        x = F.embedding(tok_ids, self.dec_tok) + F.embedding(pos_t, self.dec_pos)  # [B, D]
        x = x.unsqueeze(1)
        idx = pos_t.view(1, 1, 1, 1).expand(B, self.H, 1, self.HD)
        for i, ly in enumerate(self.dec_layers):
            (ln1_w, ln1_b, qw, qb, kw, vw, vb, ow, ob,
             ln2_w, ln2_b, eqw, eqb, _ekw, _evw, _evb, eow, eob,
             ln3_w, ln3_b, fc1w, fc1b, fc2w, fc2b) = ly
            res = x
            xn = F.layer_norm(x, (D,), ln1_w, ln1_b, 1e-5)
            q = F.linear(xn, qw, qb).view(B, 1, self.H, self.HD).transpose(1, 2)
            kn = F.linear(xn, kw, None).view(B, 1, self.H, self.HD).transpose(1, 2)
            vn = F.linear(xn, vw, vb).view(B, 1, self.H, self.HD).transpose(1, 2)
            self_k[i].scatter_(2, idx, kn)
            self_v[i].scatter_(2, idx, vn)
            o = F.scaled_dot_product_attention(q, self_k[i], self_v[i], attn_mask=attn_mask, scale=self.scale)
            x = res + F.linear(o.transpose(1, 2).contiguous().view(B, 1, D), ow, ob)

            res = x
            xn = F.layer_norm(x, (D,), ln2_w, ln2_b, 1e-5)
            qc = F.linear(xn, eqw, eqb).view(B, 1, self.H, self.HD).transpose(1, 2)
            oc = F.scaled_dot_product_attention(qc, cross_k[i], cross_v[i], is_causal=False, scale=self.scale)
            x = res + F.linear(oc.transpose(1, 2).contiguous().view(B, 1, D), eow, eob)

            res = x
            xn = F.layer_norm(x, (D,), ln3_w, ln3_b, 1e-5)
            x = res + F.linear(F.gelu(F.linear(xn, fc1w, fc1b), approximate=self.gelu_approx), fc2w, fc2b)
        x = F.layer_norm(x, (D,), self.dec_ln_w, self.dec_ln_b, 1e-5).squeeze(1)
        return F.linear(x, self.dec_tok, None)


def transcribe(model: WhisperModel, tok: WhisperTokenizer, mel: torch.Tensor, max_new_tokens: int = 64,
               dump_logits_steps: int = 0):
    B = mel.shape[0]
    dev = model.device
    prefix = [50258, 50259, 50360, 50364]  # <|startoftranscript|><|en|><|transcribe|><|notimestamps|>
    eos_id = 50257
    max_t = min(model.MAX_TGT, len(prefix) + max_new_tokens + 2)
    self_k = [torch.zeros(B, model.H, max_t, model.HD, dtype=model.dtype, device=dev) for _ in range(model.DEC_L)]
    self_v = [torch.zeros(B, model.H, max_t, model.HD, dtype=model.dtype, device=dev) for _ in range(model.DEC_L)]
    with torch.no_grad():
        enc_out = model.encode(mel)
        cross_k, cross_v = model.precompute_cross_kv(enc_out)
        gen = [[] for _ in range(B)]
        done = [False] * B
        step_logits = []
        pos = 0
        for ptok in prefix:
            t_in = torch.full((B,), ptok, dtype=torch.long, device=dev)
            logits = model.decode_step(t_in, pos, self_k, self_v, cross_k, cross_v)
            pos += 1
        for step in range(max_new_tokens):
            if step < dump_logits_steps:
                step_logits.append(logits.float().cpu().numpy())
            nxt = logits.argmax(dim=-1)
            nxt_cpu = nxt.tolist()
            for b in range(B):
                if not done[b]:
                    gen[b].append(nxt_cpu[b])
                    if nxt_cpu[b] == eos_id:
                        done[b] = True
            if all(done):
                break
            logits = model.decode_step(nxt, pos, self_k, self_v, cross_k, cross_v)
            pos += 1
    texts = [tok.decode(g, skip_special=True) for g in gen]
    return enc_out, gen, texts, step_logits


def run_benchmark(model: WhisperModel, batches, gen_tokens: int, mode: str, iters: int, fixtures_dir: str = ""):
    dev = model.device
    prefix = [50258, 50259, 50360, 50364]
    max_t = len(prefix) + gen_tokens + 2
    encode_fn = model.encode
    cross_fn = model.precompute_cross_kv
    decode_fn = model.decode_step
    if mode == "compile":
        encode_fn = torch.compile(model.encode, mode="default")
        cross_fn = torch.compile(model.precompute_cross_kv, mode="default")
        decode_fn = torch.compile(model.decode_step_masked, mode="reduce-overhead")

    results = []
    for B in batches:
        torch.cuda.empty_cache()
        torch.cuda.reset_peak_memory_stats(dev)
        mel_path = os.path.join(fixtures_dir, f"whisper_mel_b{B}.safetensors") if fixtures_dir else ""
        if mel_path and os.path.isfile(mel_path):
            mel = st_load(mel_path, device=dev)["mel"].to(device=dev, dtype=model.dtype)
        else:
            g = torch.Generator(device="cpu").manual_seed(42 + B)
            mel = (torch.randn(B, 128, 3000, generator=g, dtype=torch.float32) * 0.25).to(device=dev, dtype=model.dtype)
        self_k = [torch.zeros(B, model.H, max_t, model.HD, dtype=model.dtype, device=dev) for _ in range(model.DEC_L)]
        self_v = [torch.zeros(B, model.H, max_t, model.HD, dtype=model.dtype, device=dev) for _ in range(model.DEC_L)]
        pos_t = torch.zeros(1, dtype=torch.long, device=dev)
        attn_mask = torch.full((1, 1, 1, max_t), float("-inf"), dtype=model.dtype, device=dev)

        def run_one():
            enc_out = encode_fn(mel)
            cross_k, cross_v = cross_fn(enc_out)
            torch.cuda.synchronize(dev)
            t_enc_end = time.perf_counter()
            if mode == "compile":
                attn_mask.fill_(float("-inf"))
                tok_in = torch.full((B,), prefix[0], dtype=torch.long, device=dev)
                for p, ptok in enumerate(prefix):
                    tok_in.fill_(ptok)
                    pos_t.fill_(p)
                    attn_mask[0, 0, 0, p] = 0.0
                    logits = decode_fn(tok_in, pos_t, self_k, self_v, cross_k, cross_v, attn_mask)
                for s in range(gen_tokens):
                    tok_in = logits.argmax(dim=-1)
                    p = len(prefix) + s
                    pos_t.fill_(p)
                    attn_mask[0, 0, 0, p] = 0.0
                    logits = decode_fn(tok_in, pos_t, self_k, self_v, cross_k, cross_v, attn_mask)
            else:
                for p, ptok in enumerate(prefix):
                    tok_in = torch.full((B,), ptok, dtype=torch.long, device=dev)
                    logits = decode_fn(tok_in, p, self_k, self_v, cross_k, cross_v)
                for s in range(gen_tokens):
                    tok_in = logits.argmax(dim=-1)
                    logits = decode_fn(tok_in, len(prefix) + s, self_k, self_v, cross_k, cross_v)
            torch.cuda.synchronize(dev)
            t_dec_end = time.perf_counter()
            return t_enc_end, t_dec_end

        with torch.no_grad():
            # Warmup (2 runs for compile, 1 for eager)
            for _ in range(2 if mode == "compile" else 1):
                run_one()
            enc_times, dec_times, tot_times = [], [], []
            for _ in range(iters):
                torch.cuda.synchronize(dev)
                t0 = time.perf_counter()
                t1, t2 = run_one()
                enc_times.append((t1 - t0) * 1000.0)
                dec_times.append((t2 - t1) * 1000.0)
                tot_times.append((t2 - t0) * 1000.0)
        enc_ms = float(np.median(enc_times))
        dec_ms = float(np.median(dec_times))
        tot_ms = float(np.median(tot_times))
        total_steps = len(prefix) + gen_tokens
        ms_per_tok = dec_ms / total_steps
        tok_s = (B * total_steps) / (dec_ms / 1000.0)
        xrt = (B * 30.0) / (tot_ms / 1000.0)
        peak_gib = torch.cuda.max_memory_allocated(dev) / (1024.0 ** 3)
        results.append({
            "batch": B, "mode": mode, "enc_ms": enc_ms, "dec_ms": dec_ms,
            "ms_per_tok": ms_per_tok, "tok_s": tok_s, "tot_ms": tot_ms,
            "tot_reps_ms": [float(x) for x in tot_times],
            "xrt": xrt, "peak_gib": peak_gib,
        })
        print(f"[PT-{mode}] B={B:2d} enc={enc_ms:7.2f}ms dec={dec_ms:7.2f}ms "
              f"({ms_per_tok:5.2f}ms/tok, {tok_s:7.1f} tok/s) tot={tot_ms:7.2f}ms "
              f"xRT={xrt:7.1f}x peak={peak_gib:.2f}GiB", flush=True)
        del self_k, self_v, mel, pos_t, attn_mask
    return results


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--ckpt-dir", type=Path, required=True)
    ap.add_argument("--dtype", choices=["bf16", "fp16", "fp32"], default="bf16")
    ap.add_argument("--gelu", choices=["none", "tanh"], default="none")
    ap.add_argument("--wav", type=Path, nargs="*", default=[])
    ap.add_argument("--mel-st", type=Path, default=None)
    ap.add_argument("--max-new-tokens", type=int, default=64)
    ap.add_argument("--dump-ref", type=Path, default=None)
    ap.add_argument("--dump-logits-steps", type=int, default=8)
    ap.add_argument("--bench", action="store_true")
    ap.add_argument("--mode", choices=["eager", "compile", "both"], default="eager")
    ap.add_argument("--batches", type=str, default="1,4,8,16,32")
    ap.add_argument("--gen-tokens", type=int, default=64)
    ap.add_argument("--iters", type=int, default=3)
    ap.add_argument("--out-json", type=Path, default=None)
    args = ap.parse_args()

    dev = torch.device("cuda:0")
    dt = {"bf16": torch.bfloat16, "fp16": torch.float16, "fp32": torch.float32}[args.dtype]
    tok = WhisperTokenizer(args.ckpt_dir)
    t0 = time.perf_counter()
    model = WhisperModel(args.ckpt_dir, dt, dev, gelu_approx=args.gelu)
    torch.cuda.synchronize(dev)
    print(f"Loaded Whisper-Large-v3 ({args.dtype}, gelu={args.gelu}) in {time.perf_counter()-t0:.2f}s | "
          f"torch={torch.__version__} tf32={torch.backends.cuda.matmul.allow_tf32}", flush=True)

    fb = torch.from_numpy(slaney_mel_filterbank()).to(dev)
    if args.wav or args.mel_st:
        if args.mel_st:
            with open(args.mel_st, "rb") as f:
                n = struct.unpack("<Q", f.read(8))[0]
                hdr = json.loads(f.read(n))
                k0 = [x for x in hdr if x != "__metadata__"][0]
                o0, o1 = hdr[k0]["data_offsets"]
                f.seek(8 + n + o0)
                arr = np.frombuffer(bytearray(f.read(o1 - o0)), dtype=np.float32).reshape(hdr[k0]["shape"])
            mel_b = torch.from_numpy(arr).to(device=dev, dtype=dt)
            if args.wav:
                pt_mels = torch.stack([compute_log_mel(load_wav_16k(wp), fb, dev) for wp in args.wav], dim=0).to(dtype=dt)
            else:
                pt_mels = mel_b
        else:
            mels = []
            for wp in args.wav:
                wav = load_wav_16k(wp)
                mels.append(compute_log_mel(wav, fb, dev))
            mel_b = torch.stack(mels, dim=0).to(dtype=dt)
            pt_mels = mel_b
        enc_out, gen, texts, step_logits = transcribe(
            model, tok, mel_b, max_new_tokens=args.max_new_tokens,
            dump_logits_steps=args.dump_logits_steps if args.dump_ref else 0,
        )
        names = [wp.name for wp in args.wav] if args.wav else [f"clip_{i}" for i in range(mel_b.shape[0])]
        for i, nm in enumerate(names):
            print(f"[TRANSCRIPT {i}] {nm}: {texts[i]!r} (tokens={len(gen[i])}: {gen[i][:16]}...)", flush=True)
        if args.dump_ref:
            args.dump_ref.mkdir(parents=True, exist_ok=True)
            pt_mels.float().cpu().numpy().tofile(args.dump_ref / "mel_f32.bin")
            enc_out.float().cpu().numpy().tofile(args.dump_ref / "enc_out_f32.bin")
            for s, lg in enumerate(step_logits):
                lg.astype(np.float32).tofile(args.dump_ref / f"logits_step{s}_f32.bin")
            meta = {
                "dtype": args.dtype, "gelu": args.gelu,
                "wavs": [str(p) for p in args.wav],
                "mel_shape": list(pt_mels.shape),
                "enc_shape": list(enc_out.shape),
                "gen_ids": gen, "texts": texts,
                "n_logits_steps": len(step_logits),
            }
            write_compact_json(args.dump_ref / "meta.json", meta)
            print(f"Dumped reference to {args.dump_ref}", flush=True)

    if args.bench:
        batches = [int(x) for x in args.batches.split(",")]
        all_res = []
        modes = ["eager", "compile"] if args.mode == "both" else [args.mode]
        for m in modes:
            all_res.extend(run_benchmark(model, batches, args.gen_tokens, m, args.iters))
        if args.out_json:
            write_compact_json(args.out_json, {"torch": torch.__version__, "dtype": args.dtype, "results": all_res})


if __name__ == "__main__":
    main()
