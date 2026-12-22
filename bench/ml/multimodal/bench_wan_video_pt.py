#!/usr/bin/env python3
"""PyTorch reference and baseline for bench/ml/multimodal/bench_wan_video.aln (multi-language comparison baseline, AGENTS.md exception).

Plain-PyTorch Wan2.2-TI2V-5B text-to-video (no diffusers / transformers dependency): the 30-layer
WanTransformer3DModel (d=3072, 24 heads x 128, ffn 14336, QK RMSNorm across heads, 3-axis (t, h, w) RoPE,
self-attention + text cross-attention, AdaLN modulation from a shared timestep projection), the 48-channel
causal 3D video VAE decoder (AutoencoderKLWan, residual up blocks, causal Conv3d, RMS norm, DupUp3D
shortcuts, 2x spatio-temporal upsampling, 2x2 output unpatchify), the UniPC multistep flow-matching
scheduler and the UMT5-XXL prompt encoder. Module names match the checkpoint (strict load_state_dict) and
the eager dtype policy of the reference pipeline is reproduced: bf16 weights, fp32 time embedder /
scale-shift tables / cross-attention norm, fp32 RoPE tables (computed in float64), fp32 latents, bf16 classifier-free guidance.
The DiT uses the broadcast timestep embedding (every token shares t in text-to-video, so the reference
pipeline's per-token expansion computes the same values with more work).

    bench_wan_video_pt.py encode --ckpt-dir D --prompt TEXT [--negative TEXT] --frames F --size HxW --seed S --out C
        UMT5 prompt / negative embeddings [512, 4096] bf16 (zero rows past the prompt), the fp32 initial noise
        z0 [48, T, H/16, W/16] (torch CPU generator), latents_mean / latents_std and the run geometry.
    bench_wan_video_pt.py run --ckpt-dir D --cond C [--steps N] [--guidance G] [--dump OUT] [--vae-fp32 0|1]
        Full denoise (UniPC, CFG) + chunked causal VAE decode; dumps per-step CFG velocities v<k> (bf16),
        latents lat<k> (fp32, after step k), decoded frames (f32 [F, H, W, 3] in [-1, 1]) and rgb8.
    bench_wan_video_pt.py vae --ckpt-dir D --latents FILE --key K --out OUT [--whole 0|1] [--fp32 0|1]
        VAE decode of identical latents (parity), optional whole-sequence form.
    bench_wan_video_pt.py bench --ckpt-dir D --cond C [--steps N] [--iters I] [--compile 0|1]
        CUDA-event timings (median): ms/step DiT (B=1, CFG sequential 2 x B=1, CFG batched B=2), total denoise,
        VAE decode (chunked and whole-sequence), end-to-end (prompt tensors + z0 on GPU -> uint8 frames on GPU),
        frames/s and peak VRAM (max_memory_allocated, weights included).
    bench_wan_video_pt.py floor --ckpt-dir D --cond C --ref PT_DUMP [--out F32VAE.safetensors]
        PyTorch-vs-PyTorch noise floor: mem-efficient instead of flash SDPA (teacher-forced velocity, free-running
        video) and the f32 VAE vs the bf16 VAE on identical latents.
    bench_wan_video_pt.py synth --out DIR [--seed S]
        Tiny Wan-architecture DiT + VAE checkpoints (F32 safetensors, random weights), conditioning and the
        reference dumps used by tests/ml/m11_wan_video_test.aln.
TF32 is disabled for every matmul and convolution.
"""
import argparse
import json
import math
import os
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


def st_load(path, device=DEV, prefix=None):
    hdr, base = st_header(path)
    hdr.pop('__metadata__', None)
    mm = np.memmap(path, dtype=np.uint8, mode='r')
    out = {}
    for name, info in hdr.items():
        if prefix and not name.startswith(prefix):
            continue
        tdt, ndt = ST_DT[info['dtype']]
        b, e = info['data_offsets']
        t = torch.from_numpy(np.frombuffer(mm[base + b:base + e], dtype=ndt).copy())
        if tdt == torch.bfloat16:
            t = t.view(torch.bfloat16)
        out[name] = t.reshape(info['shape']).to(device)
    return out


def st_load_dir(d, device=DEV, prefix=None):
    idx = [f for f in os.listdir(d) if f.endswith('.safetensors.index.json')]
    files = sorted(set(json.load(open(os.path.join(d, idx[0])))['weight_map'].values())) if idx else \
        sorted(f for f in os.listdir(d) if f.endswith('.safetensors'))
    out = {}
    for f in files:
        out.update(st_load(os.path.join(d, f), device, prefix))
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


# ---------------------------------------------------------------------------------------------------------------
# Configurations
# ---------------------------------------------------------------------------------------------------------------
WAN_5B = dict(dim=3072, heads=24, layers=30, ffn=14336, text_dim=4096, in_ch=48, freq=256, eps=1e-6)
WAN_TINY = dict(dim=256, heads=2, layers=2, ffn=512, text_dim=128, in_ch=48, freq=256, eps=1e-6)
VAE_5B = dict(base=256, z=48, mult=[1, 2, 4, 4], nres=2, tup=[True, True, False], out=12)
VAE_TINY = dict(base=32, z=48, mult=[1, 2, 4, 4], nres=2, tup=[True, True, False], out=12)
# FP32 parameters of the reference pipeline's bf16 transformer (kept in fp32 by its loader).
FP32_KEYS = ('time_embedder', 'scale_shift_table', 'norm2')


# ---------------------------------------------------------------------------------------------------------------
# WanTransformer3DModel
# ---------------------------------------------------------------------------------------------------------------
def rope_tables(f, h, w, head_dim=128, theta=10000.0, max_len=1024, device=DEV):
    """fp32 (cos, sin) [1, f*h*w, 1, head_dim] computed in float64: t / h / w axes of 44 / 42 / 42 dims,
    repeat-interleaved pairs."""
    hd = 2 * (head_dim // 6)
    dims = [head_dim - 2 * hd, hd, hd]
    pos = torch.arange(max_len, dtype=torch.float64)
    cs, ss = [], []
    for d in dims:
        fr = 1.0 / (theta ** (torch.arange(0, d, 2, dtype=torch.float64)[:d // 2] / d))
        ang = torch.outer(pos, fr)
        cs.append(ang.cos().repeat_interleave(2, dim=1).float())
        ss.append(ang.sin().repeat_interleave(2, dim=1).float())
    out = []
    for tab in (cs, ss):
        a = tab[0][:f].view(f, 1, 1, -1).expand(f, h, w, -1)
        b = tab[1][:h].view(1, h, 1, -1).expand(f, h, w, -1)
        c = tab[2][:w].view(1, 1, w, -1).expand(f, h, w, -1)
        out.append(torch.cat([a, b, c], dim=-1).reshape(1, f * h * w, 1, -1).to(device))
    return out[0], out[1]


def rope_apply(x, cos, sin):
    x1, x2 = x.unflatten(-1, (-1, 2)).unbind(-1)
    c, s = cos[..., 0::2], sin[..., 1::2]
    out = torch.empty_like(x)
    out[..., 0::2] = x1 * c - x2 * s
    out[..., 1::2] = x1 * s + x2 * c
    return out.type_as(x)


class WanAttn(nn.Module):
    def __init__(self, dim, heads, eps):
        super().__init__()
        self.heads = heads
        self.to_q, self.to_k, self.to_v = nn.Linear(dim, dim), nn.Linear(dim, dim), nn.Linear(dim, dim)
        self.to_out = nn.ModuleList([nn.Linear(dim, dim)])
        self.norm_q, self.norm_k = nn.RMSNorm(dim, eps=eps), nn.RMSNorm(dim, eps=eps)

    def forward(self, x, ctx=None, rope=None):
        src = x if ctx is None else ctx
        q, k, v = self.norm_q(self.to_q(x)), self.norm_k(self.to_k(src)), self.to_v(src)
        q, k, v = (t.unflatten(2, (self.heads, -1)) for t in (q, k, v))
        if rope is not None:
            q, k = rope_apply(q, *rope), rope_apply(k, *rope)
        o = F.scaled_dot_product_attention(q.transpose(1, 2), k.transpose(1, 2), v.transpose(1, 2))
        return self.to_out[0](o.transpose(1, 2).flatten(2, 3).type_as(q))


class GELUProj(nn.Module):
    def __init__(self, din, dout):
        super().__init__()
        self.proj = nn.Linear(din, dout)

    def forward(self, x):
        return F.gelu(self.proj(x), approximate='tanh')


class FFN(nn.Module):
    def __init__(self, dim, inner):
        super().__init__()
        self.net = nn.ModuleList([GELUProj(dim, inner), nn.Identity(), nn.Linear(inner, dim)])

    def forward(self, x):
        return self.net[2](self.net[0](x))


class WanBlock(nn.Module):
    def __init__(self, c):
        super().__init__()
        d = c['dim']
        self.d, self.eps = d, c['eps']
        self.attn1, self.attn2 = WanAttn(d, c['heads'], c['eps']), WanAttn(d, c['heads'], c['eps'])
        self.norm2 = nn.LayerNorm(d, eps=c['eps'])
        self.ffn = FFN(d, c['ffn'])
        self.scale_shift_table = nn.Parameter(torch.randn(1, 6, d) / d ** 0.5)

    def ln(self, x):
        return F.layer_norm(x.float(), (self.d,), eps=self.eps)

    def forward(self, x, ctx, tproj, rope):
        sh, sc, g, csh, csc, cg = (self.scale_shift_table + tproj.float()).chunk(6, dim=1)
        n = (self.ln(x) * (1 + sc) + sh).type_as(x)
        x = (x.float() + self.attn1(n, rope=rope) * g).type_as(x)
        n = F.layer_norm(x.float(), (self.d,), self.norm2.weight.float(), self.norm2.bias.float(), self.eps).type_as(x)
        x = x + self.attn2(n, ctx=ctx)
        n = (self.ln(x) * (1 + csc) + csh).type_as(x)
        return (x.float() + self.ffn(n).float() * cg).type_as(x)


class MLP2(nn.Module):
    def __init__(self, din, dim, act):
        super().__init__()
        self.linear_1, self.linear_2, self.act = nn.Linear(din, dim), nn.Linear(dim, dim), act

    def forward(self, x):
        return self.linear_2(self.act(self.linear_1(x)))


def timestep_sinusoid(t, dim=256, max_period=10000):
    half = dim // 2
    ex = torch.exp(-math.log(max_period) * torch.arange(half, dtype=torch.float32, device=t.device) / half)
    a = t[:, None].float() * ex[None]
    return torch.cat([torch.cos(a), torch.sin(a)], dim=-1)


class CondEmbed(nn.Module):
    def __init__(self, c):
        super().__init__()
        d = c['dim']
        self.time_embedder = MLP2(c['freq'], d, nn.SiLU())
        self.time_proj = nn.Linear(d, 6 * d)
        self.text_embedder = MLP2(c['text_dim'], d, nn.GELU(approximate='tanh'))

    def forward(self, t, ctx):
        temb = self.time_embedder(timestep_sinusoid(t).to(self.time_embedder.linear_1.weight.dtype)).type_as(ctx)
        return temb, self.time_proj(F.silu(temb)), self.text_embedder(ctx)


class WanDiT(nn.Module):
    def __init__(self, c):
        super().__init__()
        d = c['dim']
        self.c = c
        self.patch_embedding = nn.Conv3d(c['in_ch'], d, (1, 2, 2), stride=(1, 2, 2))
        self.condition_embedder = CondEmbed(c)
        self.blocks = nn.ModuleList([WanBlock(c) for _ in range(c['layers'])])
        self.proj_out = nn.Linear(d, c['in_ch'] * 4)
        self.scale_shift_table = nn.Parameter(torch.randn(1, 2, d) / d ** 0.5)
        self.rope = None

    def forward(self, x, t, ctx):
        """x [B, 48, T, H, W] bf16, t [B] (float timesteps), ctx [B, 512, text_dim] bf16 -> velocity bf16."""
        B, _, T, H, W = x.shape
        f, h, w = T, H // 2, W // 2
        if self.rope is None or self.rope[0].shape[1] != f * h * w:
            self.rope = rope_tables(f, h, w, device=x.device)
        hs = self.patch_embedding(x).flatten(2).transpose(1, 2).contiguous()
        temb, tproj, ctx = self.condition_embedder(t, ctx)
        tproj = tproj.unflatten(1, (6, -1))
        for blk in self.blocks:
            hs = blk(hs, ctx, tproj, self.rope)
        sh, sc = (self.scale_shift_table + temb.unsqueeze(1)).chunk(2, dim=1)
        hs = (F.layer_norm(hs.float(), (self.c['dim'],), eps=self.c['eps']) * (1 + sc) + sh).type_as(hs)
        hs = self.proj_out(hs).reshape(B, f, h, w, 1, 2, 2, -1).permute(0, 7, 1, 4, 2, 5, 3, 6)
        return hs.flatten(6, 7).flatten(4, 5).flatten(2, 3)


def cast_dit(m):
    """Reference pipeline dtype policy: bf16 except the fp32 keep-modules."""
    for name, p in m.named_parameters():
        keep = any(k in name.split('.') for k in FP32_KEYS)
        p.data = p.data.to(torch.float32 if keep else BF)
    return m


# ---------------------------------------------------------------------------------------------------------------
# AutoencoderKLWan decoder (causal 3D; chunked reference decode and whole-sequence form)
# ---------------------------------------------------------------------------------------------------------------
CACHE_T = 2


class CausalConv3d(nn.Conv3d):
    def __init__(self, cin, cout, k, padding=0, stride=1):
        super().__init__(cin, cout, k, stride=stride, padding=padding)
        self._pad = (self.padding[2], self.padding[2], self.padding[1], self.padding[1], 2 * self.padding[0], 0)
        self.padding = (0, 0, 0)

    def forward(self, x, cache=None):
        pad = list(self._pad)
        if cache is not None and self._pad[4] > 0:
            x = torch.cat([cache.to(x.device), x], dim=2)
            pad[4] -= cache.shape[2]
        return super().forward(F.pad(x, pad))


class RMSn(nn.Module):
    def __init__(self, dim, images=True):
        super().__init__()
        self.scale = dim ** 0.5
        self.gamma = nn.Parameter(torch.ones((dim, 1, 1) if images else (dim, 1, 1, 1)))

    def forward(self, x):
        n = F.normalize(x.float() if x.dtype in (torch.float16, BF) else x, dim=1).to(x.dtype)
        return n * self.scale * self.gamma + 0.0


def cached_conv(conv, x, cache, idx):
    """Reference feature-cache protocol around one causal conv (cache holds the last CACHE_T input frames)."""
    if cache is None:
        return conv(x)
    i = idx[0]
    cx = x[:, :, -CACHE_T:].clone()
    if cx.shape[2] < 2 and cache[i] is not None:
        cx = torch.cat([cache[i][:, :, -1:].to(cx.device), cx], dim=2)
    x = conv(x, cache[i])
    cache[i] = cx
    idx[0] += 1
    return x


class ResBlock(nn.Module):
    def __init__(self, cin, cout):
        super().__init__()
        self.norm1, self.conv1 = RMSn(cin, images=False), CausalConv3d(cin, cout, 3, padding=1)
        self.norm2, self.conv2 = RMSn(cout, images=False), CausalConv3d(cout, cout, 3, padding=1)
        self.conv_shortcut = CausalConv3d(cin, cout, 1) if cin != cout else nn.Identity()

    def forward(self, x, cache=None, idx=None):
        h = self.conv_shortcut(x)
        x = cached_conv(self.conv1, F.silu(self.norm1(x)), cache, idx)
        x = cached_conv(self.conv2, F.silu(self.norm2(x)), cache, idx)
        return x + h


class AttnBlock(nn.Module):
    def __init__(self, dim):
        super().__init__()
        self.norm = RMSn(dim)
        self.to_qkv, self.proj = nn.Conv2d(dim, dim * 3, 1), nn.Conv2d(dim, dim, 1)

    def forward(self, x):
        idt = x
        b, c, t, h, w = x.shape
        x = self.norm(x.permute(0, 2, 1, 3, 4).reshape(b * t, c, h, w))
        q, k, v = self.to_qkv(x).reshape(b * t, 1, c * 3, -1).permute(0, 1, 3, 2).contiguous().chunk(3, dim=-1)
        x = F.scaled_dot_product_attention(q, k, v).squeeze(1).permute(0, 2, 1).reshape(b * t, c, h, w)
        x = self.proj(x).view(b, t, c, h, w).permute(0, 2, 1, 3, 4)
        return x + idt


class Upsample2x(nn.Upsample):
    def forward(self, x):
        return super().forward(x.float()).type_as(x)


class Resample(nn.Module):
    def __init__(self, dim, temporal):
        super().__init__()
        self.temporal = temporal
        self.resample = nn.Sequential(Upsample2x(scale_factor=(2.0, 2.0), mode='nearest-exact'),
                                      nn.Conv2d(dim, dim, 3, padding=1))
        if temporal:
            self.time_conv = CausalConv3d(dim, dim * 2, (3, 1, 1), padding=(1, 0, 0))

    def interleave(self, x, b, c, t, h, w):
        x = x.reshape(b, 2, c, t, h, w)
        return torch.stack((x[:, 0], x[:, 1]), 3).reshape(b, c, t * 2, h, w)

    def forward(self, x, cache=None, idx=None):
        b, c, t, h, w = x.shape
        if self.temporal and cache is not None:
            i = idx[0]
            if cache[i] is None:
                cache[i] = 'Rep'
                idx[0] += 1
            else:
                cx = x[:, :, -CACHE_T:].clone()
                if cx.shape[2] < 2 and cache[i] != 'Rep':
                    cx = torch.cat([cache[i][:, :, -1:].to(cx.device), cx], dim=2)
                if cx.shape[2] < 2 and cache[i] == 'Rep':
                    cx = torch.cat([torch.zeros_like(cx), cx], dim=2)
                x = self.time_conv(x) if cache[i] == 'Rep' else self.time_conv(x, cache[i])
                cache[i] = cx
                idx[0] += 1
                x = self.interleave(x, b, c, t, h, w)
        elif self.temporal and t > 1:
            # Whole sequence: frame 0 bypasses the time conv, frames 1.. form one causal sequence.
            y = self.interleave(self.time_conv(x[:, :, 1:]), b, c, t - 1, h, w)
            x = torch.cat([x[:, :, :1], y], dim=2)
        t = x.shape[2]
        x = self.resample(x.permute(0, 2, 1, 3, 4).reshape(b * t, c, h, w))
        return x.view(b, t, x.size(1), x.size(2), x.size(3)).permute(0, 2, 1, 3, 4)


class DupUp3D(nn.Module):
    def __init__(self, cin, cout, ft, fs):
        super().__init__()
        self.cout, self.ft, self.fs = cout, ft, fs
        self.repeats = cout * ft * fs * fs // cin

    def forward(self, x, first_chunk=False):
        x = x.repeat_interleave(self.repeats, dim=1)
        x = x.view(x.size(0), self.cout, self.ft, self.fs, self.fs, x.size(2), x.size(3), x.size(4))
        x = x.permute(0, 1, 5, 2, 6, 3, 7, 4).contiguous()
        x = x.view(x.size(0), self.cout, x.size(2) * self.ft, x.size(4) * self.fs, x.size(6) * self.fs)
        return x[:, :, self.ft - 1:] if first_chunk else x


class UpBlock(nn.Module):
    def __init__(self, cin, cout, nres, temporal, up):
        super().__init__()
        self.avg_shortcut = DupUp3D(cin, cout, 2 if temporal else 1, 2) if up else None
        self.resnets = nn.ModuleList([ResBlock(cin if i == 0 else cout, cout) for i in range(nres + 1)])
        self.upsampler = Resample(cout, temporal) if up else None

    def forward(self, x, cache=None, idx=None, first_chunk=False):
        x0 = x.clone()
        for r in self.resnets:
            x = r(x, cache, idx)
        if self.upsampler is not None:
            x = self.upsampler(x, cache, idx)
        if self.avg_shortcut is not None:
            x = x + self.avg_shortcut(x0, first_chunk=first_chunk)
        return x


class MidBlock(nn.Module):
    def __init__(self, dim):
        super().__init__()
        self.attentions = nn.ModuleList([AttnBlock(dim)])
        self.resnets = nn.ModuleList([ResBlock(dim, dim), ResBlock(dim, dim)])

    def forward(self, x, cache=None, idx=None):
        x = self.resnets[0](x, cache, idx)
        return self.resnets[1](self.attentions[0](x), cache, idx)


class Decoder(nn.Module):
    def __init__(self, c):
        super().__init__()
        m = c['mult']
        dims = [c['base'] * u for u in [m[-1]] + m[::-1]]
        self.conv_in = CausalConv3d(c['z'], dims[0], 3, padding=1)
        self.mid_block = MidBlock(dims[0])
        self.up_blocks = nn.ModuleList()
        for i, (ci, co) in enumerate(zip(dims[:-1], dims[1:])):
            up = i != len(m) - 1
            self.up_blocks.append(UpBlock(ci, co, c['nres'], c['tup'][i] if up else False, up))
        self.norm_out = RMSn(dims[-1], images=False)
        self.conv_out = CausalConv3d(dims[-1], c['out'], 3, padding=1)

    def forward(self, x, cache=None, idx=None, first_chunk=False):
        x = cached_conv(self.conv_in, x, cache, idx)
        x = self.mid_block(x, cache, idx)
        for ub in self.up_blocks:
            x = ub(x, cache, idx, first_chunk)
        return cached_conv(self.conv_out, F.silu(self.norm_out(x)), cache, idx)


class WanVAE(nn.Module):
    def __init__(self, c):
        super().__init__()
        self.c = c
        self.post_quant_conv = CausalConv3d(c['z'], c['z'], 1)
        self.decoder = Decoder(c)
        self.nconv = sum(isinstance(m, CausalConv3d) for m in self.decoder.modules())

    def decode(self, z, whole=False):
        """z [1, 48, T, h, w] (denormalized, vae dtype) -> video [1, 3, F, 16h, 16w] clamped to [-1, 1]."""
        x = self.post_quant_conv(z)
        if whole:
            out = self.decoder(x, first_chunk=True)
        else:
            cache, outs = [None] * self.nconv, []
            for i in range(x.shape[2]):
                outs.append(self.decoder(x[:, :, i:i + 1], cache, [0], first_chunk=(i == 0)))
            out = torch.cat(outs, dim=2)
        b, cp, f, h, w = out.shape
        out = out.view(b, cp // 4, 2, 2, f, h, w).permute(0, 1, 4, 5, 3, 6, 2).contiguous()
        return torch.clamp(out.view(b, cp // 4, f, h * 2, w * 2), min=-1.0, max=1.0)


def denorm_latents(lat, mean, std, dtype):
    lat = lat.to(dtype)
    inv = (1.0 / std).view(1, -1, 1, 1, 1).to(lat.device, dtype)
    return lat / inv + mean.view(1, -1, 1, 1, 1).to(lat.device, dtype)


def to_rgb8(video):
    """[1, 3, F, H, W] in [-1, 1] -> (f32 [F, H, W, 3], u8 [F, H, W, 3]) with the pipeline's postprocess."""
    v = video[0].permute(1, 2, 3, 0)
    t = (v * 0.5 + 0.5).clamp(0, 1).float()
    return v.float().contiguous(), (t * 255).round().to(torch.uint8).contiguous()


# ---------------------------------------------------------------------------------------------------------------
# UniPC multistep scheduler (flow prediction, predict_x0, bh2, order 2, lower_order_final; fp32 CPU coefficients)
# ---------------------------------------------------------------------------------------------------------------
class UniPC:
    def __init__(self, steps, shift=5.0, train=1000):
        s = np.linspace(1, 1 / train, steps + 1)[:-1]
        s = shift * s / (1 + (shift - 1) * s)
        if abs(s[0] - 1) < 1e-6:
            s[0] -= 1e-6
        self.timesteps = (s * train).copy().astype(np.int64)
        self.sigmas = torch.from_numpy(np.concatenate([s, [0.0]]).astype(np.float32))
        self.steps = steps
        self.outs = [None, None]
        self.lower = 0
        self.last = None
        self.order_prev = None
        self.k = 0

    @staticmethod
    def lam(sig):
        return torch.log(1 - sig) - torch.log(sig)

    def coeffs(self, t_idx, s0_idx, order, others):
        """h, (alpha_t, sigma_t, sigma_s0), hh, h_phi_1, B_h, rks, b for one UniP/UniC update."""
        st, ss = self.sigmas[t_idx], self.sigmas[s0_idx]
        h = self.lam(st) - self.lam(ss)
        rks = [(self.lam(self.sigmas[i]) - self.lam(ss)) / h for i in others] + [torch.ones(())]
        hh = -h
        hp1 = torch.expm1(hh)
        hpk = hp1 / hh - 1
        Bh = torch.expm1(hh)
        R, b, fac = [], [], 1
        rk = torch.stack(rks)
        for i in range(1, order + 1):
            R.append(torch.pow(rk, i - 1))
            b.append(hpk * fac / Bh)
            fac *= i + 1
            hpk = hpk / hh - 1 / fac
        return dict(at=1 - st, st=st, ss=ss, hp1=hp1, Bh=Bh, rks=rks, R=torch.stack(R), b=torch.stack(b))

    def step(self, v, x):
        """v: model velocity (bf16), x: fp32 latents -> fp32 latents of the next step."""
        k = self.k
        x0 = x - self.sigmas[k] * v
        if k > 0 and self.last is not None:
            o = self.order_prev
            c = self.coeffs(k, k - 1, o, [k - 2] if o == 2 else [])
            m0 = self.outs[-1]
            xt_ = c['st'] / c['ss'] * self.last - c['at'] * c['hp1'] * m0
            rh = torch.tensor([0.5]) if o == 1 else torch.linalg.solve(c['R'], c['b'])
            corr = rh[0] * ((self.outs[-2] - m0) / c['rks'][0]) if o == 2 else 0
            x = (xt_ - c['at'] * c['Bh'] * (corr + rh[-1] * (x0 - m0))).to(x.dtype)
        self.outs = [self.outs[1], x0]
        order = min(2, self.steps - k, self.lower + 1)
        self.last = x
        c = self.coeffs(k + 1, k, order, [k - 1] if order == 2 else [])
        m0 = self.outs[-1]
        xt_ = c['st'] / c['ss'] * x - c['at'] * c['hp1'] * m0
        if order == 2:
            pred = torch.ones(1, dtype=x.dtype) * 0.5
            xt = xt_ - c['at'] * c['Bh'] * (pred[0].to(x.device) * ((self.outs[-2] - m0) / c['rks'][0]))
        else:
            xt = xt_ - c['at'] * c['Bh'] * 0
        self.lower = min(self.lower + 1, 2)
        self.order_prev = order
        self.k += 1
        return xt.to(x.dtype)


# ---------------------------------------------------------------------------------------------------------------
# Pipeline
# ---------------------------------------------------------------------------------------------------------------
def cfg_combine(vc, vu, g):
    return vu + g * (vc - vu)


def model_velocity(model, lat, t, pe, ne, g, batched):
    """CFG velocity (bf16) at timestep t: sequential 2 x B=1 (reference) or batched B=2."""
    x = lat.to(BF)
    tt = torch.full((1,), float(t), device=lat.device)
    if g <= 1.0:
        return model(x, tt, pe)
    if batched:
        v = model(x.expand(2, -1, -1, -1, -1), tt.expand(2), torch.cat([pe, ne], dim=0))
        return cfg_combine(v[:1], v[1:], g)
    return cfg_combine(model(x, tt, pe), model(x, tt, ne), g)


def denoise(model, z0, pe, ne, steps, g, record=None, batched=False, teacher=None):
    sch = UniPC(steps)
    lat = z0.clone()
    for k, t in enumerate(sch.timesteps):
        if teacher is not None:
            lat = teacher[k]
        v = model_velocity(model, lat, t, pe, ne, g, batched)
        lat = sch.step(v, lat)
        if record is not None:
            record[f'v{k}'] = v[0].contiguous()
            record[f'lat{k}'] = lat[0].contiguous()
    return lat


def load_dit(ckpt, cfg=WAN_5B):
    m = WanDiT(cfg)
    sd = st_load_dir(os.path.join(ckpt, 'transformer'), device='cpu')
    m.load_state_dict(sd, strict=True)
    del sd
    return cast_dit(m).to(DEV).eval().requires_grad_(False)


def load_vae(ckpt, cfg=VAE_5B, fp32=False):
    m = WanVAE(cfg)
    sd = {k: v for k, v in st_load(os.path.join(ckpt, 'vae', 'diffusion_pytorch_model.safetensors'), 'cpu').items()
          if not k.startswith(('encoder.', 'quant_conv.'))}
    m.load_state_dict(sd, strict=True)
    del sd
    return m.to(DEV, torch.float32 if fp32 else BF).eval().requires_grad_(False)


def vae_config(ckpt):
    c = json.load(open(os.path.join(ckpt, 'vae', 'config.json')))
    return torch.tensor(c['latents_mean'], dtype=torch.float32), torch.tensor(c['latents_std'], dtype=torch.float32)


def decode(vae, lat, mean, std, whole=False):
    dt = next(vae.parameters()).dtype
    return vae.decode(denorm_latents(lat[None] if lat.dim() == 4 else lat, mean, std, dt), whole=whole)


# ---------------------------------------------------------------------------------------------------------------
# UMT5-XXL encoder (bf16, eager attention with per-layer relative position bias)
# ---------------------------------------------------------------------------------------------------------------
def umt5_ln(x, w, eps=1e-6):
    var = x.float().pow(2).mean(-1, keepdim=True)
    return w * (x * torch.rsqrt(var + eps)).to(w.dtype)


def umt5_bias(tab, S):
    rel = torch.arange(S, device=DEV)[None, :] - torch.arange(S, device=DEV)[:, None]
    buckets = (rel > 0).long() * 16
    rel = rel.abs()
    large = 8 + (torch.log(rel.float() / 8) / math.log(128 / 8) * 8).long()
    buckets += torch.where(rel < 8, rel, torch.clamp(large, max=15))
    return tab[buckets].permute(2, 0, 1)[None]


def clean_prompt(text):
    import html
    import re
    return re.sub(r'\s+', ' ', html.unescape(html.unescape(text)).strip()).strip()


def umt5_embeds(ckpt, texts, max_len=512):
    import sentencepiece as spm
    sp = spm.SentencePieceProcessor(model_file=os.path.join(ckpt, 'tokenizer', 'spiece.model'))
    W = st_load_dir(os.path.join(ckpt, 'text_encoder'))
    outs = []
    for text in texts:
        ids = sp.encode(clean_prompt(text))[:max_len - 1] + [1]
        n = len(ids)
        ids = torch.tensor(ids + [0] * (max_len - n), device=DEV)
        mask = torch.zeros(1, 1, 1, max_len, device=DEV, dtype=BF)
        mask[..., n:] = torch.finfo(BF).min
        x = W['shared.weight'][ids][None]
        for i in range(24):
            p = f'encoder.block.{i}.layer.'
            h = umt5_ln(x, W[p + '0.layer_norm.weight'])
            q, k, v = [F.linear(h, W[p + f'0.SelfAttention.{nm}.weight']).view(1, -1, 64, 64).transpose(1, 2)
                       for nm in ('q', 'k', 'v')]
            bias = umt5_bias(W[p + '0.SelfAttention.relative_attention_bias.weight'], max_len)
            a = torch.softmax(q @ k.transpose(-1, -2) + bias + mask, dim=-1)
            x = x + F.linear((a @ v).transpose(1, 2).reshape(1, -1, 4096), W[p + '0.SelfAttention.o.weight'])
            h = umt5_ln(x, W[p + '1.layer_norm.weight'])
            gl = F.gelu(F.linear(h, W[p + '1.DenseReluDense.wi_0.weight']), approximate='tanh')
            x = x + F.linear(gl * F.linear(h, W[p + '1.DenseReluDense.wi_1.weight']), W[p + '1.DenseReluDense.wo.weight'])
        out = umt5_ln(x, W['encoder.final_layer_norm.weight'])[0].to(BF)
        out[n:] = 0
        outs.append(out)
    del W
    return outs


NEG_DEFAULT = ('vivid colors, overexposed, static, blurry details, subtitles, style, artwork, painting, picture, '
               'still, overall gray, worst quality, low quality, JPEG compression artifacts, ugly, deformed, extra '
               'fingers, poorly drawn hands, poorly drawn face, malformed limbs, fused fingers, motionless frame, '
               'cluttered background, three legs, many people in the background, walking backwards')


# ---------------------------------------------------------------------------------------------------------------
# Commands
# ---------------------------------------------------------------------------------------------------------------
def cmd_encode(a):
    h, w = map(int, a.size.lower().split('x'))
    T = (a.frames - 1) // 4 + 1
    pe, ne = umt5_embeds(a.ckpt_dir, [a.prompt, a.negative])
    g = torch.Generator('cpu').manual_seed(a.seed)
    z0 = torch.randn((1, 48, T, h // 16, w // 16), generator=g, dtype=torch.float32)[0]
    mean, std = vae_config(a.ckpt_dir)
    st_save(a.out, {'prompt_embeds': pe, 'negative_embeds': ne, 'z0': z0, 'latents_mean': mean,
                    'latents_std': std, 'geom': torch.tensor([a.frames, h, w, T], dtype=torch.int32)})
    print(f'PT encode ok frames={a.frames} size={h}x{w} latent={tuple(z0.shape)}')


def load_cond(path):
    c = st_load(path)
    return c['prompt_embeds'][None], c['negative_embeds'][None], c['z0'][None], c['latents_mean'].cpu(), \
        c['latents_std'].cpu()


def cmd_run(a):
    model = load_dit(a.ckpt_dir)
    pe, ne, z0, mean, std = load_cond(a.cond)
    rec = {}
    with torch.no_grad():
        lat = denoise(model, z0, pe, ne, a.steps, a.guidance, rec)
        del model
        torch.cuda.empty_cache()
        vae = load_vae(a.ckpt_dir, fp32=bool(a.vae_fp32))
        frames, rgb = to_rgb8(decode(vae, lat, mean, std))
    rec['frames'], rec['rgb8'] = frames, rgb
    if a.dump:
        st_save(a.dump, rec)
    print(f'PT run ok steps={a.steps} frames={rgb.shape[0]} mean_rgb={rgb.float().mean().item():.3f}')


def cmd_vae(a):
    mean, std = vae_config(a.ckpt_dir) if a.ckpt_dir else (None, None)
    src = st_load(a.latents)
    if 'latents_mean' in src:
        mean, std = src['latents_mean'].cpu(), src['latents_std'].cpu()
    vae = load_vae(a.ckpt_dir, fp32=bool(a.fp32)) if a.ckpt_dir else load_synth_vae(a.synth)
    with torch.no_grad():
        frames, rgb = to_rgb8(decode(vae, src[a.key].float(), mean, std, whole=bool(a.whole)))
    st_save(a.out, {'frames': frames, 'rgb8': rgb})
    print(f'PT vae ok frames={rgb.shape[0]} whole={a.whole} fp32={a.fp32}')


def pmetrics(a, b):
    a, b = a.double().flatten(), b.double().flatten()
    d = a - b
    rel = (d.norm() / b.norm()).item()
    cos = (a @ b / (a.norm() * b.norm())).item()
    mse = (d * d).mean().item()
    return {'rel_l2': rel, 'cos': cos, 'mean_abs': d.abs().mean().item(), 'max_abs': d.abs().max().item(),
            'psnr255': 10 * math.log10(255.0 ** 2 / mse) if mse > 0 else 999.0}


def cmd_floor(a):
    """PyTorch-vs-PyTorch noise floor on the same inputs: SDPA mem-efficient instead of flash for every attention
    (teacher-forced per-step velocity and the free-running video), and the f32 VAE vs the bf16 VAE on identical
    latents. Prints one 'PT floor ...' JSON line per measurement."""
    from torch.nn.attention import sdpa_kernel, SDPBackend
    ref = st_load(a.ref)
    pe, ne, z0, mean, std = load_cond(a.cond)
    model = load_dit(a.ckpt_dir)
    steps = sum(1 for k in ref if k.startswith('v') and k[1:].isdigit())
    teacher = [z0] + [ref[f'lat{k}'][None] for k in range(steps - 1)]
    out = {}
    with torch.no_grad(), sdpa_kernel(SDPBackend.EFFICIENT_ATTENTION):
        rec = {}
        denoise(model, z0, pe, ne, steps, a.guidance, rec, teacher=teacher)
        for k in range(steps):
            m = pmetrics(rec[f'v{k}'].float(), ref[f'v{k}'].float())
            print('PT floor ' + json.dumps({'what': 'teacher_v', 'step': k, **m}), flush=True)
        lat = denoise(model, z0, pe, ne, steps, a.guidance)
    del model
    torch.cuda.empty_cache()
    with torch.no_grad():
        vae = load_vae(a.ckpt_dir)
        rgb = to_rgb8(decode(vae, lat, mean, std))[1]
        print('PT floor ' + json.dumps({'what': 'free_rgb8', **pmetrics(rgb.float(), ref['rgb8'].float())}), flush=True)
        del vae
        torch.cuda.empty_cache()
        v32 = load_vae(a.ckpt_dir, fp32=True)
        fr, rgb = to_rgb8(decode(v32, ref[f'lat{steps - 1}'].float(), mean, std))
        print('PT floor ' + json.dumps({'what': 'vae_f32_vs_bf16_rgb8', **pmetrics(rgb.float(), ref['rgb8'].float())}),
              flush=True)
        print('PT floor ' + json.dumps({'what': 'vae_f32_vs_bf16_frames', **pmetrics(fr, ref['frames'])}), flush=True)
        if a.out:
            st_save(a.out, {'frames_vae_f32': fr, 'rgb8_vae_f32': rgb})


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


def bench_mode(label, model, vae, cond, steps, g, iters):
    pe, ne, z0, mean, std = load_cond(cond)
    x = z0.to(BF)
    t1 = torch.full((1,), 999.0, device=DEV)
    one = lambda: model(x, t1, pe)
    two = lambda: model(x.expand(2, -1, -1, -1, -1), t1.expand(2), torch.cat([pe, ne], 0))
    with torch.no_grad():
        for _ in range(2):
            one(), two()
            lat = denoise(model, z0, pe, ne, steps, g, batched=True)
            decode(vae, lat, mean, std)
            decode(vae, lat, mean, std, whole=True)
        torch.cuda.synchronize()
        torch.cuda.reset_peak_memory_stats()
        s1, s2 = timed(one, iters), timed(two, iters)
        dseq = timed(lambda: denoise(model, z0, pe, ne, steps, g), iters)
        dbat = timed(lambda: denoise(model, z0, pe, ne, steps, g, batched=True), iters)
        post = lambda v: to_rgb8(v)[1]
        vch = timed(lambda: post(decode(vae, lat, mean, std)), iters)
        vwh = timed(lambda: post(decode(vae, lat, mean, std, whole=True)), iters)
        best_whole = vwh < vch
        e2e = timed(lambda: post(decode(vae, denoise(model, z0, pe, ne, steps, g, batched=dbat < dseq), mean, std,
                                        whole=best_whole)), iters)
        peak = torch.cuda.max_memory_allocated() / 2 ** 30
    nf = (z0.shape[2] - 1) * 4 + 1
    print(f'PT {label} geom={nf}x{z0.shape[3] * 16}x{z0.shape[4] * 16} steps={steps} step_b1_ms={s1:.2f} '
          f'step_b2_ms={s2:.2f} step_cfg_seq_ms={2 * s1:.2f} denoise_seq_ms={dseq:.2f} denoise_b2_ms={dbat:.2f} '
          f'vae_chunked_ms={vch:.2f} vae_whole_ms={vwh:.2f} e2e_ms={e2e:.2f} gen_fps={nf * 1000.0 / e2e:.3f} '
          f'peak_gib={peak:.2f}', flush=True)


def cmd_bench(a):
    model, vae = load_dit(a.ckpt_dir), load_vae(a.ckpt_dir)
    modes = [('eager', model, vae)]
    if a.compile:
        modes.append(('compile', torch.compile(model, dynamic=False), CompiledVAE(vae)))
    for label, m, v in modes:
        try:
            bench_mode(label, m, v, a.cond, a.steps, a.guidance, a.iters)
        except torch.OutOfMemoryError:
            print(f'PT {label} OOM', flush=True)
        torch.cuda.empty_cache()


class CompiledVAE:
    """torch.compile'd decoder and post-quant conv with the same decode protocol."""

    def __init__(self, vae):
        self.v = vae
        self.decoder = torch.compile(vae.decoder, dynamic=False)
        self.post_quant_conv = vae.post_quant_conv
        self.nconv, self.c = vae.nconv, vae.c

    def parameters(self):
        return self.v.parameters()

    def decode(self, z, whole=False):
        return WanVAE.decode(self, z, whole)


def rand_init(m, gen):
    for name, p in m.named_parameters():
        if name.endswith('.bias'):
            p.data = torch.randn(p.shape, generator=gen) * 0.02
        elif name.endswith(('gamma', 'norm_q.weight', 'norm_k.weight', 'norm2.weight')):
            p.data = 1.0 + torch.randn(p.shape, generator=gen) * 0.1
        elif 'scale_shift_table' in name:
            p.data = torch.randn(p.shape, generator=gen) * 0.1
        else:
            fan_in = p[0].numel()
            p.data = torch.randn(p.shape, generator=gen) / math.sqrt(fan_in)
    return m


def load_synth_vae(d):
    m = WanVAE(VAE_TINY)
    m.load_state_dict(st_load(os.path.join(d, 'vae.safetensors'), 'cpu'), strict=True)
    return m.to(DEV, BF).eval().requires_grad_(False)


def cmd_synth(a):
    os.makedirs(a.out, exist_ok=True)
    gen = torch.Generator('cpu').manual_seed(a.seed)
    dit, vae = rand_init(WanDiT(WAN_TINY), gen), rand_init(WanVAE(VAE_TINY), gen)
    st_save(os.path.join(a.out, 'transformer.safetensors'), {k: v.float() for k, v in dit.state_dict().items()})
    st_save(os.path.join(a.out, 'vae.safetensors'), {k: v.float() for k, v in vae.state_dict().items()})
    frames, h, w, ntxt, steps, g = 9, 64, 96, 64, 4, 4.0
    T = (frames - 1) // 4 + 1
    cond = {'prompt_embeds': torch.randn(ntxt, WAN_TINY['text_dim'], generator=gen).to(BF),
            'negative_embeds': torch.randn(ntxt, WAN_TINY['text_dim'], generator=gen).to(BF),
            'z0': torch.randn((48, T, h // 16, w // 16), generator=gen), 'latents_mean': torch.randn(48, generator=gen),
            'latents_std': 0.5 + torch.rand(48, generator=gen), 'geom': torch.tensor([frames, h, w, T], dtype=torch.int32)}
    st_save(os.path.join(a.out, 'cond.safetensors'), cond)
    dit = cast_dit(dit).to(DEV).eval().requires_grad_(False)
    vae = vae.to(DEV, BF).eval().requires_grad_(False)
    pe, ne, z0 = cond['prompt_embeds'][None].to(DEV), cond['negative_embeds'][None].to(DEV), cond['z0'][None].to(DEV)
    rec = {}
    with torch.no_grad():
        lat = denoise(dit, z0, pe, ne, steps, g, rec)
        video = decode(vae, lat, cond['latents_mean'], cond['latents_std'])
        whole = decode(vae, lat, cond['latents_mean'], cond['latents_std'], whole=True)
        rec['frames'], rec['rgb8'] = to_rgb8(video)
        rec['frames_whole'] = to_rgb8(whole)[0]
        x = z0.to(BF)
        rec['v0_cond'] = dit(x, torch.full((1,), 999.0, device=DEV), pe)[0]
    st_save(os.path.join(a.out, 'ref.safetensors'), rec)
    d = (rec['frames'] - rec['frames_whole']).abs().max().item()
    print(f'PT synth ok dir={a.out} geom={frames}x{h}x{w} steps={steps} chunked_vs_whole_maxabs={d:.3e}')


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest='cmd', required=True)
    p = sub.add_parser('encode')
    p.add_argument('--ckpt-dir', required=True)
    p.add_argument('--prompt', required=True)
    p.add_argument('--negative', default=NEG_DEFAULT)
    p.add_argument('--frames', type=int, default=33)
    p.add_argument('--size', default='480x832')
    p.add_argument('--seed', type=int, default=0)
    p.add_argument('--out', required=True)
    p = sub.add_parser('run')
    p.add_argument('--ckpt-dir', required=True)
    p.add_argument('--cond', required=True)
    p.add_argument('--steps', type=int, default=20)
    p.add_argument('--guidance', type=float, default=5.0)
    p.add_argument('--dump')
    p.add_argument('--vae-fp32', type=int, default=0)
    p = sub.add_parser('vae')
    p.add_argument('--ckpt-dir')
    p.add_argument('--synth')
    p.add_argument('--latents', required=True)
    p.add_argument('--key', required=True)
    p.add_argument('--out', required=True)
    p.add_argument('--whole', type=int, default=0)
    p.add_argument('--fp32', type=int, default=0)
    p = sub.add_parser('bench')
    p.add_argument('--ckpt-dir', required=True)
    p.add_argument('--cond', required=True)
    p.add_argument('--steps', type=int, default=20)
    p.add_argument('--guidance', type=float, default=5.0)
    p.add_argument('--iters', type=int, default=3)
    p.add_argument('--compile', type=int, default=1)
    p = sub.add_parser('floor')
    p.add_argument('--ckpt-dir', required=True)
    p.add_argument('--cond', required=True)
    p.add_argument('--ref', required=True)
    p.add_argument('--guidance', type=float, default=5.0)
    p.add_argument('--out')
    p = sub.add_parser('synth')
    p.add_argument('--out', required=True)
    p.add_argument('--seed', type=int, default=1234)
    a = ap.parse_args()
    t0 = time.time()
    {'encode': cmd_encode, 'run': cmd_run, 'vae': cmd_vae, 'bench': cmd_bench, 'floor': cmd_floor,
     'synth': cmd_synth}[a.cmd](a)
    print(f'PT done {a.cmd} wall_s={time.time() - t0:.1f}', flush=True)


if __name__ == '__main__':
    sys.exit(main())
