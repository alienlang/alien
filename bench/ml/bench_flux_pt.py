#!/usr/bin/env python3
"""PyTorch reference and baseline for bench/ml/bench_flux.aln (multi-language comparison baseline, AGENTS.md exception).

Plain-PyTorch FLUX.1-schnell (no diffusers / transformers dependency): the 12B MMDiT (19 double-stream + 38
single-stream blocks, AdaLN-Zero, QK RMSNorm, 3-axis RoPE), the 16-channel AutoencoderKL decoder, the
rectified-flow Euler schedule and the T5-XXL / CLIP-L prompt encoders, written to follow the reference
pipeline's bf16 semantics op for op (module names match the checkpoint, so load_state_dict is strict).

    bench_flux_pt.py encode --ckpt-dir D --prompt TEXT --size 512,1024 --seed S --out COND.safetensors
        T5-XXL prompt_embeds [256, 4096] + CLIP pooled [768] (bf16) and the packed initial noise z0_<size>
        ([(size/16)^2, 64] bf16, torch CPU generator, as the reference pipeline draws it) for every size.
    bench_flux_pt.py run --ckpt-dir D --cond COND --size N [--steps 4] [--dump OUT.safetensors] [--png OUT.png]
        4-step denoise + VAE decode; dumps per-step velocities v<k>, latents lat<k>, the decoded image
        (bf16 values as f32, [H, W, 3]) and the uint8 RGB image.
    bench_flux_pt.py bench --ckpt-dir D --cond COND --sizes 512,1024 [--iters 3] [--compile 0|1]
        CUDA-event timings (median): ms/step MMDiT, 4-step denoise, VAE decode, end-to-end (z0 + prompt
        tensors on GPU -> uint8 RGB on GPU), images/s, peak VRAM (max_memory_allocated, weights included).
        Prints "PT <mode> <size> step_ms=.. denoise_ms=.. vae_ms=.. e2e_ms=.. img_s=.. peak_gib=..".
    bench_flux_pt.py synth --out DIR [--seed S]
        Tiny FLUX-architecture MMDiT + VAE checkpoints with random weights, inputs and reference outputs
        for tests/ml/m11_flux_serve_test.aln.
TF32 is disabled for every matmul and convolution.
"""
import argparse
import json
import math
import os
import re
import statistics
import struct
import sys
import time

import numpy as np
import torch
import torch.nn as nn
import torch.nn.functional as F

torch.backends.cuda.matmul.allow_tf32 = False
torch.backends.cudnn.allow_tf32 = False
DEV = 'cuda'
BF = torch.bfloat16

# ---------------------------------------------------------------------------------------------------------------
# safetensors I/O (header JSON + raw little-endian data)
# ---------------------------------------------------------------------------------------------------------------
ST_DT = {'BF16': (torch.bfloat16, np.int16), 'F16': (torch.float16, np.float16), 'F32': (torch.float32, np.float32),
         'I32': (torch.int32, np.int32), 'I64': (torch.int64, np.int64), 'U8': (torch.uint8, np.uint8)}
ST_NAME = {torch.bfloat16: 'BF16', torch.float16: 'F16', torch.float32: 'F32', torch.int32: 'I32',
           torch.int64: 'I64', torch.uint8: 'U8'}


def st_header(path):
    with open(path, 'rb') as f:
        n = struct.unpack('<Q', f.read(8))[0]
        return json.loads(f.read(n)), 8 + n


def st_load(path, device=DEV, prefix=None, dtype=None):
    hdr, base = st_header(path)
    hdr.pop('__metadata__', None)
    mm = np.memmap(path, dtype=np.uint8, mode='r')
    out = {}
    for name, info in hdr.items():
        if prefix and not name.startswith(prefix):
            continue
        tdt, ndt = ST_DT[info['dtype']]
        b, e = info['data_offsets']
        arr = np.frombuffer(mm[base + b:base + e], dtype=ndt).copy()
        t = torch.from_numpy(arr)
        if tdt == torch.bfloat16:
            t = t.view(torch.bfloat16)
        t = t.reshape(info['shape']).to(device)
        out[name] = t.to(dtype) if dtype is not None and t.is_floating_point() else t
    return out


def st_load_dir(d, device=DEV, prefix=None, dtype=None):
    idx = [f for f in os.listdir(d) if f.endswith('.safetensors.index.json')]
    files = sorted(set(json.load(open(os.path.join(d, idx[0])))['weight_map'].values())) if idx else \
        sorted(f for f in os.listdir(d) if f.endswith('.safetensors'))
    out = {}
    for f in files:
        out.update(st_load(os.path.join(d, f), device, prefix, dtype))
    return out


def st_save(path, tensors):
    meta, blobs, off = {}, [], 0
    for name, t in tensors.items():
        t = t.detach().contiguous().cpu()
        raw = (t.view(torch.int16) if t.dtype == torch.bfloat16 else t).numpy().tobytes()
        meta[name] = {'dtype': ST_NAME[t.dtype], 'shape': list(t.shape), 'data_offsets': [off, off + len(raw)]}
        blobs.append(raw)
        off += len(raw)
    hdr = json.dumps(meta, separators=(',', ':')).encode()
    hdr += b' ' * ((8 - len(hdr) % 8) % 8)
    tmp = path + '.tmp'
    with open(tmp, 'wb') as f:
        f.write(struct.pack('<Q', len(hdr)))
        f.write(hdr)
        for raw in blobs:
            f.write(raw)
    os.replace(tmp, path)


def save_png(path, rgb):
    from PIL import Image
    Image.fromarray(rgb.cpu().numpy()).save(path)


# ---------------------------------------------------------------------------------------------------------------
# FLUX MMDiT
# ---------------------------------------------------------------------------------------------------------------
class RMSNorm(nn.Module):
    def __init__(self, dim, eps=1e-6):
        super().__init__()
        self.weight = nn.Parameter(torch.ones(dim))
        self.eps = eps

    def forward(self, x):
        var = x.to(torch.float32).pow(2).mean(-1, keepdim=True)
        x = x * torch.rsqrt(var + self.eps)
        if self.weight.dtype in (torch.float16, torch.bfloat16):
            x = x.to(self.weight.dtype)
        return x * self.weight


class GELUProj(nn.Module):
    def __init__(self, din, dout):
        super().__init__()
        self.proj = nn.Linear(din, dout)

    def forward(self, x):
        return F.gelu(self.proj(x), approximate='tanh')


class FeedForward(nn.Module):
    def __init__(self, dim, inner):
        super().__init__()
        self.net = nn.ModuleList([GELUProj(dim, inner), nn.Dropout(0.0), nn.Linear(inner, dim)])

    def forward(self, x):
        for m in self.net:
            x = m(x)
        return x


class AdaLNZero(nn.Module):
    def __init__(self, dim, chunks):
        super().__init__()
        self.linear = nn.Linear(dim, chunks * dim)
        self.norm = nn.LayerNorm(dim, elementwise_affine=False, eps=1e-6)
        self.chunks = chunks

    def forward(self, x, emb):
        emb = self.linear(F.silu(emb))
        if self.chunks == 6:
            shift_msa, scale_msa, gate_msa, shift_mlp, scale_mlp, gate_mlp = emb.chunk(6, dim=1)
            x = self.norm(x) * (1 + scale_msa[:, None]) + shift_msa[:, None]
            return x, gate_msa, shift_mlp, scale_mlp, gate_mlp
        shift_msa, scale_msa, gate_msa = emb.chunk(3, dim=1)
        return self.norm(x) * (1 + scale_msa[:, None]) + shift_msa[:, None], gate_msa


class AdaLNContinuous(nn.Module):
    def __init__(self, dim):
        super().__init__()
        self.linear = nn.Linear(dim, 2 * dim)
        self.norm = nn.LayerNorm(dim, elementwise_affine=False, eps=1e-6)

    def forward(self, x, cond):
        emb = self.linear(F.silu(cond).to(x.dtype))
        scale, shift = torch.chunk(emb, 2, dim=1)
        return self.norm(x) * (1 + scale)[:, None, :] + shift[:, None, :]


def apply_rope(x, rope):
    cos, sin = rope
    cos, sin = cos[None, :, None, :], sin[None, :, None, :]
    x_real, x_imag = x.reshape(*x.shape[:-1], -1, 2).unbind(-1)
    x_rot = torch.stack([-x_imag, x_real], dim=-1).flatten(3)
    return (x.float() * cos + x_rot.float() * sin).to(x.dtype)


def pos_embed(ids, axes, theta=10000):
    pos = ids.float()
    cos_out, sin_out = [], []
    for i, dim in enumerate(axes):
        freqs = 1.0 / (theta ** (torch.arange(0, dim, 2, dtype=torch.float64, device=ids.device)[:dim // 2] / dim))
        freqs = torch.outer(pos[:, i], freqs)
        cos_out.append(freqs.cos().repeat_interleave(2, dim=1).float())
        sin_out.append(freqs.sin().repeat_interleave(2, dim=1).float())
    return torch.cat(cos_out, dim=-1), torch.cat(sin_out, dim=-1)


class FluxAttention(nn.Module):
    def __init__(self, dim, heads, head_dim, added=False, pre_only=False):
        super().__init__()
        self.heads = heads
        self.to_q, self.to_k, self.to_v = nn.Linear(dim, dim), nn.Linear(dim, dim), nn.Linear(dim, dim)
        self.norm_q, self.norm_k = RMSNorm(head_dim), RMSNorm(head_dim)
        if added:
            self.add_q_proj, self.add_k_proj, self.add_v_proj = nn.Linear(dim, dim), nn.Linear(dim, dim), nn.Linear(dim, dim)
            self.norm_added_q, self.norm_added_k = RMSNorm(head_dim), RMSNorm(head_dim)
            self.to_add_out = nn.Linear(dim, dim)
        if not pre_only:
            self.to_out = nn.ModuleList([nn.Linear(dim, dim), nn.Dropout(0.0)])

    def forward(self, hs, ehs=None, rope=None):
        q = self.norm_q(self.to_q(hs).unflatten(-1, (self.heads, -1)))
        k = self.norm_k(self.to_k(hs).unflatten(-1, (self.heads, -1)))
        v = self.to_v(hs).unflatten(-1, (self.heads, -1))
        if ehs is not None:
            eq = self.norm_added_q(self.add_q_proj(ehs).unflatten(-1, (self.heads, -1)))
            ek = self.norm_added_k(self.add_k_proj(ehs).unflatten(-1, (self.heads, -1)))
            ev = self.add_v_proj(ehs).unflatten(-1, (self.heads, -1))
            q, k, v = torch.cat([eq, q], 1), torch.cat([ek, k], 1), torch.cat([ev, v], 1)
        if rope is not None:
            q, k = apply_rope(q, rope), apply_rope(k, rope)
        o = F.scaled_dot_product_attention(q.permute(0, 2, 1, 3), k.permute(0, 2, 1, 3), v.permute(0, 2, 1, 3))
        o = o.permute(0, 2, 1, 3).flatten(2, 3).to(q.dtype)
        if ehs is None:
            return o
        eo, o = o.split_with_sizes([ehs.shape[1], o.shape[1] - ehs.shape[1]], dim=1)
        return self.to_out[0](o), self.to_add_out(eo)


class DoubleBlock(nn.Module):
    def __init__(self, dim, heads, head_dim, mlp):
        super().__init__()
        self.norm1, self.norm1_context = AdaLNZero(dim, 6), AdaLNZero(dim, 6)
        self.attn = FluxAttention(dim, heads, head_dim, added=True)
        self.norm2 = nn.LayerNorm(dim, elementwise_affine=False, eps=1e-6)
        self.ff = FeedForward(dim, mlp)
        self.norm2_context = nn.LayerNorm(dim, elementwise_affine=False, eps=1e-6)
        self.ff_context = FeedForward(dim, mlp)

    def forward(self, hs, ehs, temb, rope):
        nhs, gate_msa, shift_mlp, scale_mlp, gate_mlp = self.norm1(hs, temb)
        nehs, c_gate_msa, c_shift_mlp, c_scale_mlp, c_gate_mlp = self.norm1_context(ehs, temb)
        attn_out, ctx_attn_out = self.attn(nhs, nehs, rope)
        hs = hs + gate_msa.unsqueeze(1) * attn_out
        nhs = self.norm2(hs) * (1 + scale_mlp[:, None]) + shift_mlp[:, None]
        hs = hs + gate_mlp.unsqueeze(1) * self.ff(nhs)
        ehs = ehs + c_gate_msa.unsqueeze(1) * ctx_attn_out
        nehs = self.norm2_context(ehs) * (1 + c_scale_mlp[:, None]) + c_shift_mlp[:, None]
        ehs = ehs + c_gate_mlp.unsqueeze(1) * self.ff_context(nehs)
        return ehs, hs


class SingleBlock(nn.Module):
    def __init__(self, dim, heads, head_dim, mlp):
        super().__init__()
        self.norm = AdaLNZero(dim, 3)
        self.proj_mlp = nn.Linear(dim, mlp)
        self.proj_out = nn.Linear(dim + mlp, dim)
        self.attn = FluxAttention(dim, heads, head_dim, pre_only=True)

    def forward(self, hs, ehs, temb, rope):
        n_txt = ehs.shape[1]
        hs = torch.cat([ehs, hs], dim=1)
        residual = hs
        nhs, gate = self.norm(hs, temb)
        mlp = F.gelu(self.proj_mlp(nhs), approximate='tanh')
        attn = self.attn(nhs, rope=rope)
        hs = residual + gate.unsqueeze(1) * self.proj_out(torch.cat([attn, mlp], dim=2))
        return hs[:, :n_txt], hs[:, n_txt:]


def timestep_proj(t, dim=256, max_period=10000):
    half = dim // 2
    exponent = -math.log(max_period) * torch.arange(0, half, dtype=torch.float32, device=t.device) / half
    emb = t[:, None].float() * torch.exp(exponent)[None, :]
    emb = torch.cat([torch.sin(emb), torch.cos(emb)], dim=-1)
    return torch.cat([emb[:, half:], emb[:, :half]], dim=-1)


class MLP2(nn.Module):
    def __init__(self, din, dim):
        super().__init__()
        self.linear_1, self.linear_2 = nn.Linear(din, dim), nn.Linear(dim, dim)

    def forward(self, x):
        return self.linear_2(F.silu(self.linear_1(x)))


class TimeTextEmbed(nn.Module):
    def __init__(self, dim, pooled):
        super().__init__()
        self.timestep_embedder, self.text_embedder = MLP2(256, dim), MLP2(pooled, dim)

    def forward(self, timestep, pooled):
        return self.timestep_embedder(timestep_proj(timestep).to(pooled.dtype)) + self.text_embedder(pooled)


FLUX_SCHNELL = dict(dim=3072, heads=24, head_dim=128, layers=19, single=38, mlp=12288, joint=4096, pooled=768,
                    axes=(16, 56, 56))
FLUX_TINY = dict(dim=256, heads=2, head_dim=128, layers=2, single=2, mlp=1024, joint=128, pooled=128,
                 axes=(16, 56, 56))


class FluxTransformer(nn.Module):
    def __init__(self, c):
        super().__init__()
        self.c = c
        d = c['dim']
        self.x_embedder, self.context_embedder = nn.Linear(64, d), nn.Linear(c['joint'], d)
        self.time_text_embed = TimeTextEmbed(d, c['pooled'])
        self.transformer_blocks = nn.ModuleList(
            [DoubleBlock(d, c['heads'], c['head_dim'], c['mlp']) for _ in range(c['layers'])])
        self.single_transformer_blocks = nn.ModuleList(
            [SingleBlock(d, c['heads'], c['head_dim'], c['mlp']) for _ in range(c['single'])])
        self.norm_out, self.proj_out = AdaLNContinuous(d), nn.Linear(d, 64)

    def forward(self, x, ctx, pooled, timestep, img_ids, txt_ids):
        x = self.x_embedder(x)
        timestep = timestep.to(x.dtype) * 1000
        temb = self.time_text_embed(timestep, pooled)
        ctx = self.context_embedder(ctx)
        rope = pos_embed(torch.cat((txt_ids, img_ids), dim=0), self.c['axes'])
        for b in self.transformer_blocks:
            ctx, x = b(x, ctx, temb, rope)
        for b in self.single_transformer_blocks:
            ctx, x = b(x, ctx, temb, rope)
        return self.proj_out(self.norm_out(x, temb))


# ---------------------------------------------------------------------------------------------------------------
# AutoencoderKL decoder (16-channel latents)
# ---------------------------------------------------------------------------------------------------------------
class Resnet(nn.Module):
    def __init__(self, cin, cout):
        super().__init__()
        self.norm1, self.conv1 = nn.GroupNorm(32, cin, eps=1e-6), nn.Conv2d(cin, cout, 3, 1, 1)
        self.norm2, self.conv2 = nn.GroupNorm(32, cout, eps=1e-6), nn.Conv2d(cout, cout, 3, 1, 1)
        self.conv_shortcut = nn.Conv2d(cin, cout, 1) if cin != cout else None

    def forward(self, x):
        h = self.conv1(F.silu(self.norm1(x)))
        h = self.conv2(F.silu(self.norm2(h)))
        if self.conv_shortcut is not None:
            x = self.conv_shortcut(x.contiguous())
        return (x + h) / 1.0


class VAEAttention(nn.Module):
    def __init__(self, c):
        super().__init__()
        self.group_norm = nn.GroupNorm(32, c, eps=1e-6)
        self.to_q, self.to_k, self.to_v = nn.Linear(c, c), nn.Linear(c, c), nn.Linear(c, c)
        self.to_out = nn.ModuleList([nn.Linear(c, c), nn.Dropout(0.0)])

    def forward(self, x):
        res = x
        b, c, h, w = x.shape
        hs = x.view(b, c, h * w).transpose(1, 2)
        hs = self.group_norm(hs.transpose(1, 2)).transpose(1, 2)
        q = self.to_q(hs).view(b, -1, 1, c).transpose(1, 2)
        k = self.to_k(hs).view(b, -1, 1, c).transpose(1, 2)
        v = self.to_v(hs).view(b, -1, 1, c).transpose(1, 2)
        hs = F.scaled_dot_product_attention(q, k, v).transpose(1, 2).reshape(b, -1, c).to(q.dtype)
        hs = self.to_out[0](hs).transpose(-1, -2).reshape(b, c, h, w)
        return (hs + res) / 1.0


class Upsample(nn.Module):
    def __init__(self, c):
        super().__init__()
        self.conv = nn.Conv2d(c, c, 3, 1, 1)

    def forward(self, x):
        return self.conv(F.interpolate(x, scale_factor=2.0, mode='nearest'))


class UpBlock(nn.Module):
    def __init__(self, cin, cout, up):
        super().__init__()
        self.resnets = nn.ModuleList([Resnet(cin if i == 0 else cout, cout) for i in range(3)])
        self.upsamplers = nn.ModuleList([Upsample(cout)]) if up else None

    def forward(self, x):
        for r in self.resnets:
            x = r(x)
        if self.upsamplers is not None:
            x = self.upsamplers[0](x)
        return x


class MidBlock(nn.Module):
    def __init__(self, c):
        super().__init__()
        self.resnets = nn.ModuleList([Resnet(c, c), Resnet(c, c)])
        self.attentions = nn.ModuleList([VAEAttention(c)])

    def forward(self, x):
        return self.resnets[1](self.attentions[0](self.resnets[0](x)))


VAE_FLUX = dict(ch=(128, 256, 512, 512), latent=16, scale=0.3611, shift=0.1159)
VAE_TINY = dict(ch=(128, 128, 256, 256), latent=16, scale=0.3611, shift=0.1159)


class Decoder(nn.Module):
    def __init__(self, c):
        super().__init__()
        rev = list(reversed(c['ch']))
        self.conv_in = nn.Conv2d(c['latent'], rev[0], 3, 1, 1)
        self.mid_block = MidBlock(rev[0])
        self.up_blocks = nn.ModuleList(
            [UpBlock(rev[max(i - 1, 0)], rev[i], i < len(rev) - 1) for i in range(len(rev))])
        self.conv_norm_out = nn.GroupNorm(32, rev[-1], eps=1e-6)
        self.conv_out = nn.Conv2d(rev[-1], 3, 3, 1, 1)

    def forward(self, z):
        x = self.mid_block(self.conv_in(z))
        for b in self.up_blocks:
            x = b(x)
        return self.conv_out(F.silu(self.conv_norm_out(x)))


class VAE(nn.Module):
    def __init__(self, c):
        super().__init__()
        self.c = c
        self.decoder = Decoder(c)


# ---------------------------------------------------------------------------------------------------------------
# Pipeline: packing, ids, rectified-flow Euler schedule, decode + postprocess
# ---------------------------------------------------------------------------------------------------------------
def pack_latents(z):
    b, c, h, w = z.shape
    return z.view(b, c, h // 2, 2, w // 2, 2).permute(0, 2, 4, 1, 3, 5).reshape(b, (h // 2) * (w // 2), c * 4)


def unpack_latents(x, size):
    b, n, ch = x.shape
    h = w = size // 16
    return x.view(b, h, w, ch // 4, 2, 2).permute(0, 3, 1, 4, 2, 5).reshape(b, ch // 4, h * 2, w * 2)


def image_ids(size, device=DEV):
    h = w = size // 16
    ids = torch.zeros(h, w, 3)
    ids[..., 1] += torch.arange(h)[:, None]
    ids[..., 2] += torch.arange(w)[None, :]
    return ids.reshape(h * w, 3).to(device=device, dtype=BF)


def schedule(steps):
    sig = torch.from_numpy(np.linspace(1.0, 1 / steps, steps).astype(np.float32)).to(DEV)
    return sig * 1000, torch.cat([sig, torch.zeros(1, device=DEV)])


def denoise(model, z0, ctx, pooled, size, steps=4, record=None):
    timesteps, sigmas = schedule(steps)
    lat = z0
    img_ids, txt_ids = image_ids(size), torch.zeros(ctx.shape[1], 3, device=DEV, dtype=BF)
    for i, t in enumerate(timesteps):
        timestep = t.expand(lat.shape[0]).to(lat.dtype)
        v = model(lat, ctx, pooled, timestep / 1000, img_ids, txt_ids)
        prev = lat.to(torch.float32) + (sigmas[i + 1] - sigmas[i]) * v
        lat = prev.to(v.dtype)
        if record is not None:
            record[f'v{i}'], record[f'lat{i}'] = v[0], lat[0]
    return lat


def decode(vae, lat, size):
    z = unpack_latents(lat, size)
    z = (z / vae.c['scale']) + vae.c['shift']
    img = vae.decoder(z)
    rgb = ((img * 0.5 + 0.5).clamp(0, 1).float() * 255).round().to(torch.uint8)
    return img, rgb[0].permute(1, 2, 0).contiguous()


def load_flux(ckpt, cfg=FLUX_SCHNELL, sub='transformer'):
    with torch.device('meta'):
        m = FluxTransformer(cfg)
    m.load_state_dict(st_load_dir(os.path.join(ckpt, sub)), strict=True, assign=True)
    return m.eval().requires_grad_(False)


def load_vae(ckpt, cfg=VAE_FLUX, sub='vae'):
    with torch.device('meta'):
        m = VAE(cfg)
    sd = st_load_dir(os.path.join(ckpt, sub), prefix='decoder.')
    m.load_state_dict(sd, strict=True, assign=True)
    return m.eval().requires_grad_(False)


# ---------------------------------------------------------------------------------------------------------------
# Prompt encoders (T5-XXL encoder + CLIP-L text model) and tokenizers
# ---------------------------------------------------------------------------------------------------------------
def clip_tokenize(ckpt, text, max_len=77):
    tok = os.path.join(ckpt, 'tokenizer')
    vocab = json.load(open(os.path.join(tok, 'vocab.json'), encoding='utf-8'))
    merges = open(os.path.join(tok, 'merges.txt'), encoding='utf-8').read().split('\n')[1:49152 - 256 - 2 + 1]
    ranks = {tuple(m.split()): i for i, m in enumerate(merges)}
    bs = list(range(ord('!'), ord('~') + 1)) + list(range(ord('\xa1'), ord('\xac') + 1)) + \
        list(range(ord('\xae'), ord('\xff') + 1))
    cs, n = bs[:], 0
    for b in range(256):
        if b not in bs:
            bs.append(b)
            cs.append(256 + n)
            n += 1
    byte_enc = dict(zip(bs, map(chr, cs)))

    def bpe(token):
        word = tuple(token[:-1]) + (token[-1] + '</w>',)
        while len(word) > 1:
            pairs = {(word[i], word[i + 1]) for i in range(len(word) - 1)}
            best = min(pairs, key=lambda p: ranks.get(p, 1 << 30))
            if best not in ranks:
                break
            new, i = [], 0
            while i < len(word):
                if i < len(word) - 1 and (word[i], word[i + 1]) == best:
                    new.append(word[i] + word[i + 1])
                    i += 2
                else:
                    new.append(word[i])
                    i += 1
            word = tuple(new)
        return word

    pat = re.compile(r"<\|startoftext\|>|<\|endoftext\|>|'s|'t|'re|'ve|'m|'ll|'d|[^\W\d_]+|\d|(?:[^\s\w]|_)+",
                     re.IGNORECASE)
    ids = [49406]
    for t in pat.findall(' '.join(text.split()).lower()):
        ids.extend(vocab[w] for w in bpe(''.join(byte_enc[b] for b in t.encode('utf-8'))))
    ids = ids[:max_len - 1] + [49407]
    return ids + [49407] * (max_len - len(ids)), len(ids) - 1


def clip_pooled(ckpt, text):
    W = st_load_dir(os.path.join(ckpt, 'text_encoder'), dtype=torch.float32)
    ids, eos = clip_tokenize(ckpt, text)
    p = 'text_model.'
    x = W[p + 'embeddings.token_embedding.weight'][torch.tensor(ids, device=DEV)] + \
        W[p + 'embeddings.position_embedding.weight'][:len(ids)]
    x = x[None]
    for i in range(12):
        q = f'{p}encoder.layers.{i}.'
        h = F.layer_norm(x, (768,), W[q + 'layer_norm1.weight'], W[q + 'layer_norm1.bias'], 1e-5)
        qkv = [F.linear(h, W[q + f'self_attn.{n}_proj.weight'], W[q + f'self_attn.{n}_proj.bias'])
               .view(1, -1, 12, 64).transpose(1, 2) for n in ('q', 'k', 'v')]
        o = F.scaled_dot_product_attention(*qkv, is_causal=True).transpose(1, 2).reshape(1, -1, 768)
        x = x + F.linear(o, W[q + 'self_attn.out_proj.weight'], W[q + 'self_attn.out_proj.bias'])
        h = F.layer_norm(x, (768,), W[q + 'layer_norm2.weight'], W[q + 'layer_norm2.bias'], 1e-5)
        h = F.linear(h, W[q + 'mlp.fc1.weight'], W[q + 'mlp.fc1.bias'])
        x = x + F.linear(h * torch.sigmoid(1.702 * h), W[q + 'mlp.fc2.weight'], W[q + 'mlp.fc2.bias'])
    x = F.layer_norm(x, (768,), W[p + 'final_layer_norm.weight'], W[p + 'final_layer_norm.bias'], 1e-5)
    del W
    return x[0, eos].to(BF)


def t5_ln(x, w, eps=1e-6):
    return w * (x * torch.rsqrt(x.pow(2).mean(-1, keepdim=True) + eps))


def t5_bias(W, S):
    rel = torch.arange(S, device=DEV)[None, :] - torch.arange(S, device=DEV)[:, None]
    buckets = (rel > 0).long() * 16
    rel = rel.abs()
    large = 8 + (torch.log(rel.float() / 8) / math.log(128 / 8) * 8).long()
    buckets += torch.where(rel < 8, rel, torch.clamp(large, max=15))
    tab = W['encoder.block.0.layer.0.SelfAttention.relative_attention_bias.weight']
    return tab[buckets].permute(2, 0, 1)[None]


def t5_embeds(ckpt, text, max_len=256):
    import sentencepiece as spm
    sp = spm.SentencePieceProcessor(model_file=os.path.join(ckpt, 'tokenizer_2', 'spiece.model'))
    ids = sp.encode(text)[:max_len - 1] + [1]
    ids = ids + [0] * (max_len - len(ids))
    W = st_load_dir(os.path.join(ckpt, 'text_encoder_2'), dtype=torch.float32)
    x = W['shared.weight'][torch.tensor(ids, device=DEV)][None]
    bias = t5_bias(W, max_len)
    for i in range(24):
        p = f'encoder.block.{i}.layer.'
        h = t5_ln(x, W[p + '0.layer_norm.weight'])
        q, k, v = [F.linear(h, W[p + f'0.SelfAttention.{n}.weight']).view(1, -1, 64, 64).transpose(1, 2)
                   for n in ('q', 'k', 'v')]
        a = torch.softmax((q @ k.transpose(-1, -2) + bias).float(), dim=-1)
        x = x + F.linear((a @ v).transpose(1, 2).reshape(1, -1, 4096), W[p + '0.SelfAttention.o.weight'])
        h = t5_ln(x, W[p + '1.layer_norm.weight'])
        g = F.gelu(F.linear(h, W[p + '1.DenseReluDense.wi_0.weight']), approximate='tanh')
        x = x + F.linear(g * F.linear(h, W[p + '1.DenseReluDense.wi_1.weight']), W[p + '1.DenseReluDense.wo.weight'])
    out = t5_ln(x, W['encoder.final_layer_norm.weight'])[0].to(BF)
    del W
    return out


def initial_noise(seed, size):
    g = torch.Generator('cpu').manual_seed(seed)
    z = torch.randn((1, 16, size // 8, size // 8), generator=g, dtype=BF)
    return pack_latents(z)[0]


# ---------------------------------------------------------------------------------------------------------------
# Commands
# ---------------------------------------------------------------------------------------------------------------
def cmd_encode(a):
    out = {'prompt_embeds': t5_embeds(a.ckpt_dir, a.prompt), 'pooled': clip_pooled(a.ckpt_dir, a.prompt)}
    for s in map(int, a.size.split(',')):
        out[f'z0_{s}'] = initial_noise(a.seed, s)
    st_save(a.out, out)
    print(f'PT encode ok prompt_embeds={tuple(out["prompt_embeds"].shape)} pooled={tuple(out["pooled"].shape)}')


def load_cond(path, size):
    c = st_load(path)
    return c['prompt_embeds'][None], c['pooled'][None], c[f'z0_{size}'][None]


def cmd_run(a):
    model, vae = load_flux(a.ckpt_dir), load_vae(a.ckpt_dir)
    ctx, pooled, z0 = load_cond(a.cond, a.size)
    rec = {}
    with torch.no_grad():
        lat = denoise(model, z0, ctx, pooled, a.size, a.steps, rec)
        img, rgb = decode(vae, lat, a.size)
    rec['image'] = img[0].permute(1, 2, 0).float().contiguous()
    rec['rgb8'] = rgb
    if a.dump:
        st_save(a.dump, rec)
    if a.png:
        save_png(a.png, rgb)
    print(f'PT run ok size={a.size} mean_rgb={rgb.float().mean().item():.3f}')


def timed(fn, iters):
    ts = []
    for _ in range(iters):
        torch.cuda.synchronize()
        e0, e1 = torch.cuda.Event(enable_timing=True), torch.cuda.Event(enable_timing=True)
        e0.record()
        fn()
        e1.record()
        torch.cuda.synchronize()
        ts.append(e0.elapsed_time(e1))
    return statistics.median(ts)


def bench_one(model, vae, cond, size, iters, label):
    ctx, pooled, z0 = load_cond(cond, size)
    one_step = lambda: model(z0, ctx, pooled, torch.ones(1, device=DEV, dtype=BF), image_ids(size),
                             torch.zeros(ctx.shape[1], 3, device=DEV, dtype=BF))
    with torch.no_grad():
        for _ in range(2):
            lat = denoise(model, z0, ctx, pooled, size)
            decode(vae, lat, size)
        torch.cuda.synchronize()
        torch.cuda.reset_peak_memory_stats()
        step = timed(one_step, iters)
        den = timed(lambda: denoise(model, z0, ctx, pooled, size), iters)
        vae_ms = timed(lambda: decode(vae, lat, size), iters)
        e2e = timed(lambda: decode(vae, denoise(model, z0, ctx, pooled, size), size), iters)
        peak = torch.cuda.max_memory_allocated() / 2**30
    print(f'PT {label} {size} step_ms={step:.2f} denoise_ms={den:.2f} vae_ms={vae_ms:.2f} e2e_ms={e2e:.2f} '
          f'img_s={1000.0 / e2e:.4f} peak_gib={peak:.2f}', flush=True)


def cmd_bench(a):
    model, vae = load_flux(a.ckpt_dir), load_vae(a.ckpt_dir)
    modes = [('eager', model, vae)]
    if a.compile:
        modes.append(('compile', torch.compile(model, dynamic=False), VAEc(vae)))
    for label, m, v in modes:
        for s in map(int, a.sizes.split(',')):
            try:
                bench_one(m, v, a.cond, s, a.iters, label)
            except torch.OutOfMemoryError:
                print(f'PT {label} {s} OOM', flush=True)


class VAEc:
    """torch.compile'd decoder with the same pre/post-processing."""

    def __init__(self, vae):
        self.c = vae.c
        self.decoder = torch.compile(vae.decoder, dynamic=False)


def rand_init(m, gen):
    for name, p in m.named_parameters():
        if name.endswith('.bias'):
            p.data = torch.randn(p.shape, generator=gen) * 0.02
        elif p.dim() == 1:
            p.data = 1.0 + torch.randn(p.shape, generator=gen) * 0.1
        else:
            fan_in = p[0].numel()
            std = 1.0 / math.sqrt(fan_in) * (0.25 if '.norm' in name and '.linear' in name else 1.0)
            p.data = torch.randn(p.shape, generator=gen) * std
    return m.to(device=DEV, dtype=BF).eval().requires_grad_(False)


def cmd_synth(a):
    os.makedirs(a.out, exist_ok=True)
    gen = torch.Generator('cpu').manual_seed(a.seed)
    model = rand_init(FluxTransformer(FLUX_TINY), gen)
    vae = rand_init(VAE(VAE_TINY), gen)
    st_save(os.path.join(a.out, 'transformer.safetensors'), dict(model.state_dict()))
    st_save(os.path.join(a.out, 'vae.safetensors'), dict(vae.state_dict()))
    size, n_txt, c = 128, 64, FLUX_TINY
    ref = {'prompt_embeds': (torch.randn(n_txt, c['joint'], generator=gen)).to(BF),
           'pooled': torch.randn(c['pooled'], generator=gen).to(BF), f'z0_{size}': initial_noise(a.seed + 1, size)}
    ctx, pooled, z0 = ref['prompt_embeds'][None].to(DEV), ref['pooled'][None].to(DEV), ref[f'z0_{size}'][None].to(DEV)
    rec = {}
    with torch.no_grad():
        lat = denoise(model, z0, ctx, pooled, size, 4, rec)
        img, rgb = decode(vae, lat, size)
    ref.update(rec)
    ref['image'] = img[0].permute(1, 2, 0).float().contiguous()
    ref['rgb8'] = rgb
    st_save(os.path.join(a.out, 'ref.safetensors'), ref)
    print(f'PT synth ok dir={a.out} size={size} n_txt={n_txt}')


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest='cmd', required=True)
    p = sub.add_parser('encode')
    p.add_argument('--ckpt-dir', required=True)
    p.add_argument('--prompt', required=True)
    p.add_argument('--size', default='512,1024')
    p.add_argument('--seed', type=int, default=0)
    p.add_argument('--out', required=True)
    p = sub.add_parser('run')
    p.add_argument('--ckpt-dir', required=True)
    p.add_argument('--cond', required=True)
    p.add_argument('--size', type=int, default=1024)
    p.add_argument('--steps', type=int, default=4)
    p.add_argument('--dump')
    p.add_argument('--png')
    p = sub.add_parser('bench')
    p.add_argument('--ckpt-dir', required=True)
    p.add_argument('--cond', required=True)
    p.add_argument('--sizes', default='512,1024')
    p.add_argument('--iters', type=int, default=3)
    p.add_argument('--compile', type=int, default=1)
    p = sub.add_parser('synth')
    p.add_argument('--out', required=True)
    p.add_argument('--seed', type=int, default=1234)
    a = ap.parse_args()
    t0 = time.time()
    {'encode': cmd_encode, 'run': cmd_run, 'bench': cmd_bench, 'synth': cmd_synth}[a.cmd](a)
    print(f'PT done {a.cmd} wall_s={time.time() - t0:.1f}', flush=True)


if __name__ == '__main__':
    sys.exit(main())
