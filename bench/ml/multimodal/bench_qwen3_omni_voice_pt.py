#!/usr/bin/env python3
"""Standalone PyTorch reference & benchmark for the Qwen3-Omni-30B-A3B spoken-reply path.

Exact Qwen3-Omni "Talker" math from the real HuggingFace checkpoint shards (no `transformers`):
  * Thinker (bench_qwen3_omni_pt.OmniThinkerRef, BF16) with the layer-24 hidden-state tap the
    Talker consumes for multimodal (audio / image) positions,
  * Talker input construction (Qwen3OmniMoeForConditionalGeneration.generate): text_projection of
    thinker word embeddings, hidden_projection of layer-24 states for multimodal tokens, the
    9-row assistant preamble with codec control tokens + speaker id, trailing text hidden states,
  * Talker: 20-layer 128-expert top-6 MoE decoder (+ sigmoid-gated shared expert), QK-Norm,
    GQA 16Q/2KV, interleaved 3D MRoPE [24, 20, 20]; codec head (3072),
  * Code predictor: 5-layer Qwen3 decoder generating residual codebooks 1..15 per frame,
  * Code2Wav (FP32): 16-codebook embedding mean, 8-layer sliding-window(72) transformer with layer
    scale, 2x (causal transposed conv + ConvNeXt), causal conv + 4 SnakeBeta upsampling blocks
    (8, 5, 4, 3) -> 24 kHz PCM, chunked decode (300 frames + 25 left context).
Sampling follows the checkpoint generation config (talker: temperature 0.9, top-k 50, repetition
penalty 1.05, suppressed control codes; code predictor: top-k 50, top-p 0.8). Draws use the
Gumbel-max trick with the counter-based hash RNG of the Alien-ML engine. TF32 is disabled.
Modes:
  ref    thinker -> talker -> code2wav for the selected cases; writes the reply WAV and parity dumps
         (talker inputs, per-frame talker hidden / codebook-0 logits, code-predictor logits, codes,
         FP32 Code2Wav waveform).
  bench  talker + code-predictor ms/frame (HF eager expert loop; sync-free CUDA-graph frame),
         Code2Wav ms per 5 s, end-to-end voice-to-voice latency, TTFA, RTF and peak VRAM.
"""
import argparse
import json
import math
import os
import re
import sys
import time
import wave
from pathlib import Path

import numpy as np
import torch
import torch.nn.functional as F

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _bench_common import format_compact_json, write_compact_json

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bench_qwen3_omni_pt as om  # noqa: E402

torch.backends.cuda.matmul.allow_tf32 = False
torch.backends.cudnn.allow_tf32 = False

M32 = 0xFFFFFFFF
TTS_BOS, TTS_EOS, TTS_PAD = 151672, 151673, 151671
SYSTEM_TOK, USER_TOK, ASSISTANT_TOK = 8948, 872, 77091
MM_TOKENS = (om.AUDIO_PAD, om.IMAGE_PAD, 151656)


# ---------------------------------------------------------------------------
# Counter-based hash RNG (bit-identical to the Alien-ML sampler)
# ---------------------------------------------------------------------------
def _mix32(x):
    x = x & M32
    x = (x ^ (x >> 16)) & M32
    x = (x * 0x7FEB352D) & M32
    x = (x ^ (x >> 15)) & M32
    x = (x * 0x846CA68B) & M32
    return (x ^ (x >> 16)) & M32


def gumbel(seed, step, cb, n, device, step_t=None):
    idx = torch.arange(n, device=device, dtype=torch.int64)
    h = _mix32(torch.full_like(idx, seed & M32))
    st = (step_t.to(torch.int64) if step_t is not None else torch.tensor(step, device=device, dtype=torch.int64))
    h = _mix32(h ^ ((st * 0x85EBCA77) & M32))
    h = _mix32(h ^ ((cb * 0xC2B2AE3D) & M32))
    h = _mix32(h ^ idx)
    u = ((h >> 8).to(torch.float32) + 0.5) * (1.0 / 16777216.0)
    return -torch.log(-torch.log(u))


def process_logits(lg, top_k, top_p, temp):
    """HF warpers on f32 logits [V]: temperature -> top-k -> top-p (removed entries = -inf)."""
    x = lg / temp
    thr = torch.topk(x, top_k).values[..., -1:]
    x = torch.where(x >= thr, x, torch.full_like(x, -float("inf")))
    if top_p < 1.0:
        sl, si = torch.sort(x, descending=False, dim=-1)
        cum = sl.softmax(dim=-1).cumsum(dim=-1)
        rem = cum <= (1.0 - top_p)
        rem[..., -1:] = False
        x = x.scatter(-1, si, torch.where(rem, torch.full_like(sl, -float("inf")), sl))
    return x


def draw(x, seed, step, cb, step_t=None):
    g = gumbel(seed, step, cb, x.shape[-1], x.device, step_t)
    return torch.argmax(torch.where(torch.isfinite(x), x + g, x), dim=-1)


def write_wav(path, pcm, sr=24000):
    x = np.clip(np.asarray(pcm, dtype=np.float64), -1.0, 1.0)
    s16 = np.round(x * 32767.0).astype("<i2")
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(s16.tobytes())


def rms_norm(x, w, eps):
    xf = x.float()
    return w * (xf * torch.rsqrt(xf.pow(2).mean(-1, keepdim=True) + eps)).to(x.dtype)


def rotate_half(x):
    h = x.shape[-1] // 2
    return torch.cat((-x[..., h:], x[..., :h]), dim=-1)


# ---------------------------------------------------------------------------
# Thinker with the layer-24 tap
# ---------------------------------------------------------------------------
class ThinkerTap(om.OmniThinkerRef):
    """OmniThinkerRef whose prefill also keeps HF hidden_states[accept_layer] (decoder layer accept-1 output)."""

    accept = 24
    tap = None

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
            xn = om.rms_norm(h, w[p + "input_layernorm.weight"], eps)
            q = om.rms_norm(F.linear(xn, w[p + "self_attn.q_proj.weight"]).view(B, S, Hq, Dh), w[p + "self_attn.q_norm.weight"], eps).transpose(1, 2)
            k = om.rms_norm(F.linear(xn, w[p + "self_attn.k_proj.weight"]).view(B, S, Hk, Dh), w[p + "self_attn.k_norm.weight"], eps).transpose(1, 2)
            v = F.linear(xn, w[p + "self_attn.v_proj.weight"]).view(B, S, Hk, Dh).transpose(1, 2)
            q = q * cu + om.rotate_half(q) * su
            k = k * cu + om.rotate_half(k) * su
            kc, vc = kv[l]
            kc[:, :, cpos:cpos + S] = k
            vc[:, :, cpos:cpos + S] = v
            ao = F.scaled_dot_product_attention(q, kc[:, :, :cpos + S], vc[:, :, :cpos + S], is_causal=S > 1,
                                                scale=Dh ** -0.5, enable_gqa=True)
            h = h + F.linear(ao.transpose(1, 2).reshape(B, S, Hq * Dh), w[p + "self_attn.o_proj.weight"])
            h = h + self.moe(l, om.rms_norm(h, w[p + "post_attention_layernorm.weight"], eps))
            if S > 1 and l == self.accept - 1:
                self.tap = h[0].clone()
            if ds is not None and l < len(ds):
                h[0, vmask, :] = h[0, vmask, :] + ds[l]
        h = om.rms_norm(h, w["thinker.model.norm.weight"], eps)
        hs = h if all_logits else h[:, -1:, :]
        lg = F.linear(hs, w["thinker.lm_head.weight"]).float()
        return lg if all_logits else lg[:, 0, :]


# ---------------------------------------------------------------------------
# Talker + code predictor + Code2Wav
# ---------------------------------------------------------------------------
_TEXP = re.compile(r"^talker\.model\.layers\.(\d+)\.mlp\.experts\.(\d+)\.(gate|up|down)_proj\.weight$")


class TalkerRef:
    def __init__(self, ckpt_dir, device="cuda", max_ctx=2048):
        cfg = json.load(open(os.path.join(ckpt_dir, "config.json")))
        self.top, self.tc = cfg, cfg["talker_config"]
        self.t, self.cp, self.cw = self.tc["text_config"], self.tc["code_predictor_config"], cfg["code2wav_config"]
        t = self.t
        L, E, D, I = t["num_hidden_layers"], t["num_experts"], t["hidden_size"], t["moe_intermediate_size"]
        self.device, self.max_ctx = device, max_ctx
        t0 = time.perf_counter()
        self.gate = torch.empty((L, E, I, D), dtype=torch.bfloat16, device=device)
        self.up = torch.empty((L, E, I, D), dtype=torch.bfloat16, device=device)
        self.down = torch.empty((L, E, D, I), dtype=torch.bfloat16, device=device)
        self.w = {}
        for k, x, mv in om._iter_tensors(ckpt_dir, "talker."):
            m = _TEXP.match(k)
            if m:
                getattr(self, m.group(3))[int(m.group(1)), int(m.group(2))].copy_(x)
            else:
                self.w[k] = x.to(device=device)
            del x
            mv.release()
        self.c2w = {}
        for k, x, mv in om._iter_tensors(ckpt_dir, "code2wav."):
            self.c2w[k[len("code2wav."):]] = x.to(device=device, dtype=torch.float32)
            del x
            mv.release()
        torch.cuda.synchronize()
        self.load_s = time.perf_counter() - t0
        hd = t["head_dim"]
        self.t_inv = 1.0 / (float(t["rope_theta"]) ** (torch.arange(0, hd, 2, dtype=torch.float32, device=device) / hd))
        self.mrope = t["rope_scaling"]["mrope_section"]
        self.kc = torch.zeros((L, 1, t["num_key_value_heads"], max_ctx, hd), dtype=torch.bfloat16, device=device)
        self.vc = torch.zeros_like(self.kc)
        cp = self.cp
        self.cp_kc = torch.zeros((cp["num_hidden_layers"], 1, cp["num_key_value_heads"], 16, cp["head_dim"]),
                                 dtype=torch.bfloat16, device=device)
        self.cp_vc = torch.zeros_like(self.cp_kc)
        cinv = 1.0 / (float(cp["rope_theta"]) ** (torch.arange(0, cp["head_dim"], 2, dtype=torch.int64).to(device=device, dtype=torch.float) / cp["head_dim"]))
        fr = torch.outer(torch.arange(16, device=device, dtype=torch.float32), cinv)
        e = torch.cat((fr, fr), -1)
        self.cp_cos, self.cp_sin = e.cos().to(torch.bfloat16), e.sin().to(torch.bfloat16)
        cw = self.cw
        ci = 1.0 / (float(cw["rope_theta"]) ** (torch.arange(0, 64, 2, dtype=torch.int64).to(device=device, dtype=torch.float) / 64))
        fr = torch.outer(torch.arange(cw["max_position_embeddings"], device=device, dtype=torch.float32), ci)
        e = torch.cat((fr, fr), -1)
        self.cw_cos, self.cw_sin = e.cos(), e.sin()
        self.total_up = int(np.prod(cw["upsample_rates"] + cw["upsampling_ratios"]))
        self.moe_mode = "hf"
        self.static = False

    # ----- projections / embeddings -----
    def resize_mlp(self, x, name):
        w = self.w
        h = F.linear(x, w[f"talker.{name}.linear_fc1.weight"], w[f"talker.{name}.linear_fc1.bias"])
        return F.linear(F.silu(h), w[f"talker.{name}.linear_fc2.weight"], w[f"talker.{name}.linear_fc2.bias"])

    def codec_emb(self, ids):
        return F.embedding(ids, self.w["talker.model.codec_embedding.weight"])

    # ----- MRoPE -----
    def mrope_cos_sin(self, pos):
        f = torch.einsum("d,cs->csd", self.t_inv, pos.float())
        ft = f[0].clone()
        for dim, off in ((1, 1), (2, 2)):
            idx = slice(off, self.mrope[dim] * 3, 3)
            ft[..., idx] = f[dim, ..., idx]
        e = torch.cat((ft, ft), dim=-1)
        return e.cos().to(torch.bfloat16), e.sin().to(torch.bfloat16)

    # ----- MoE (HF expert loop, or sync-free gathered experts) -----
    def moe(self, l, x):
        t, w = self.t, self.w
        p = f"talker.model.layers.{l}.mlp."
        sh = x.shape
        x2 = x.reshape(-1, sh[-1])
        logits = F.linear(x2, w[p + "gate.weight"])
        rw = F.softmax(logits, dim=1, dtype=torch.float)
        rw, sel = torch.topk(rw, t["num_experts_per_tok"], dim=-1)
        rw = (rw / rw.sum(dim=-1, keepdim=True)).to(x.dtype)
        g, u, dn = self.gate[l], self.up[l], self.down[l]
        if self.moe_mode == "gather":
            gg, uu, dd = g[sel[0]], u[sel[0]], dn[sel[0]]
            hgu = F.silu(torch.einsum("td,kid->tki", x2, gg)) * torch.einsum("td,kid->tki", x2, uu)
            y = torch.einsum("tki,kdi->tkd", hgu, dd) * rw[:, :, None]
            out = y.sum(1) if y.shape[1] > 1 else y[:, 0]
        else:
            out = torch.zeros_like(x2)
            emask = F.one_hot(sel, num_classes=g.shape[0]).permute(2, 1, 0)
            for e in torch.greater(emask.sum(dim=(-1, -2)), 0).nonzero():
                e = int(e)
                idx, top = torch.where(emask[e])
                cs = x2[top]
                y = F.linear(F.silu(F.linear(cs, g[e])) * F.linear(cs, u[e]), dn[e]) * rw[top, idx, None]
                out.index_add_(0, top, y.to(x.dtype))
        se = F.linear(F.silu(F.linear(x2, w[p + "shared_expert.gate_proj.weight"])) *
                      F.linear(x2, w[p + "shared_expert.up_proj.weight"]), w[p + "shared_expert.down_proj.weight"])
        se = F.sigmoid(F.linear(x2, w[p + "shared_expert_gate.weight"])) * se
        return (out + se).reshape(sh)

    # ----- talker decoder -----
    @torch.inference_mode()
    def forward(self, x, pos3, cpos, cpos_t=None):
        """x [1, S, D] bf16, pos3 [3, S] long, KV write at cpos..cpos+S -> (post-norm hidden, f32 codec logits)."""
        t, w = self.t, self.w
        S = x.shape[1]
        nh, nkv, hd, eps = t["num_attention_heads"], t["num_key_value_heads"], t["head_dim"], float(t["rms_norm_eps"])
        cos, sin = self.mrope_cos_sin(pos3)
        cu, su = cos[None, None], sin[None, None]
        if self.static:
            qpos = cpos_t + torch.arange(S, device=x.device)
            mask = torch.arange(self.max_ctx, device=x.device).view(1, -1) <= qpos.view(-1, 1)
        h = x
        for l in range(t["num_hidden_layers"]):
            p = f"talker.model.layers.{l}."
            xn = rms_norm(h, w[p + "input_layernorm.weight"], eps)
            q = rms_norm(F.linear(xn, w[p + "self_attn.q_proj.weight"]).view(1, S, nh, hd), w[p + "self_attn.q_norm.weight"], eps).transpose(1, 2)
            k = rms_norm(F.linear(xn, w[p + "self_attn.k_proj.weight"]).view(1, S, nkv, hd), w[p + "self_attn.k_norm.weight"], eps).transpose(1, 2)
            v = F.linear(xn, w[p + "self_attn.v_proj.weight"]).view(1, S, nkv, hd).transpose(1, 2)
            q = q * cu + rotate_half(q) * su
            k = k * cu + rotate_half(k) * su
            if self.static:
                self.kc[l].index_copy_(2, qpos, k)
                self.vc[l].index_copy_(2, qpos, v)
                a = F.scaled_dot_product_attention(q, self.kc[l], self.vc[l], attn_mask=mask, scale=hd ** -0.5,
                                                   enable_gqa=True)
            else:
                self.kc[l][:, :, cpos:cpos + S] = k
                self.vc[l][:, :, cpos:cpos + S] = v
                a = F.scaled_dot_product_attention(q, self.kc[l][:, :, :cpos + S], self.vc[l][:, :, :cpos + S],
                                                   is_causal=S > 1, scale=hd ** -0.5, enable_gqa=True)
            h = h + F.linear(a.transpose(1, 2).reshape(1, S, nh * hd), w[p + "self_attn.o_proj.weight"])
            h = h + self.moe(l, rms_norm(h, w[p + "post_attention_layernorm.weight"], eps))
        hn = rms_norm(h, w["talker.model.norm.weight"], eps)
        return hn, F.linear(hn, w["talker.codec_head.weight"]).float()

    # ----- code predictor -----
    @torch.inference_mode()
    def cp_forward(self, x, pos0):
        """x [1, S, 1024] bf16 at positions pos0.. (static 16-slot KV) -> post-norm hidden."""
        c, w = self.cp, self.w
        S = x.shape[1]
        nh, nkv, hd, eps = c["num_attention_heads"], c["num_key_value_heads"], c["head_dim"], float(c["rms_norm_eps"])
        pos = pos0 + torch.arange(S, device=x.device)
        cos, sin = self.cp_cos[pos][None, None], self.cp_sin[pos][None, None]
        mask = torch.arange(16, device=x.device).view(1, -1) <= pos.view(-1, 1)
        for l in range(c["num_hidden_layers"]):
            p = f"talker.code_predictor.model.layers.{l}."
            r = x
            hh = rms_norm(x, w[p + "input_layernorm.weight"], eps)
            q = rms_norm(F.linear(hh, w[p + "self_attn.q_proj.weight"]).view(1, S, nh, hd), w[p + "self_attn.q_norm.weight"], eps).transpose(1, 2)
            k = rms_norm(F.linear(hh, w[p + "self_attn.k_proj.weight"]).view(1, S, nkv, hd), w[p + "self_attn.k_norm.weight"], eps).transpose(1, 2)
            v = F.linear(hh, w[p + "self_attn.v_proj.weight"]).view(1, S, nkv, hd).transpose(1, 2)
            q = q * cos + rotate_half(q) * sin
            k = k * cos + rotate_half(k) * sin
            self.cp_kc[l].index_copy_(2, pos, k)
            self.cp_vc[l].index_copy_(2, pos, v)
            a = F.scaled_dot_product_attention(q, self.cp_kc[l], self.cp_vc[l], attn_mask=mask, scale=hd ** -0.5,
                                               enable_gqa=True)
            x = r + F.linear(a.transpose(1, 2).reshape(1, S, nh * hd), w[p + "self_attn.o_proj.weight"])
            r = x
            hh = rms_norm(x, w[p + "post_attention_layernorm.weight"], eps)
            x = r + F.linear(F.silu(F.linear(hh, w[p + "mlp.gate_proj.weight"])) * F.linear(hh, w[p + "mlp.up_proj.weight"]),
                             w[p + "mlp.down_proj.weight"])
        return rms_norm(x, w["talker.code_predictor.model.norm.weight"], eps)

    def cp_head(self, hn, g):
        return F.linear(hn, self.w[f"talker.code_predictor.lm_head.{g}.weight"]).float()

    def cp_emb(self, g, ids):
        return F.embedding(ids, self.w[f"talker.code_predictor.model.codec_embedding.{g}.weight"])

    @torch.inference_mode()
    def cp_frame(self, past, code0, samp, seed, step, forced=None, dump=None):
        """Residual codebooks 1..15 for one frame (HF code_predictor.generate) + the summed frame embedding."""
        e0 = self.codec_emb(code0.view(1, 1))
        hn = self.cp_forward(torch.cat((past, e0), dim=1), 0)[:, -1:]
        embs = [e0]
        codes = []
        for g in range(15):
            lg = self.cp_head(hn, g)[0, 0]
            if dump is not None:
                dump.append(lg)
            if forced is not None:
                c = forced[g].view(())
            elif samp["greedy"]:
                c = torch.argmax(lg)
            else:
                c = draw(process_logits(lg, samp["cp_top_k"], samp["cp_top_p"], 1.0), seed, step, g + 1)
            codes.append(c)
            ce = self.cp_emb(g, c.view(1, 1))
            embs.append(ce)
            if g < 14:
                hn = self.cp_forward(ce, g + 2)
        return torch.stack(codes), torch.cat(embs, dim=1).sum(1, keepdim=True)

    def sample0(self, lg, seen, samp, seed, step, step_t=None):
        """Codebook-0 draw with repetition penalty over generated codes and suppressed control codes."""
        V = lg.shape[-1]
        eos = self.tc["codec_eos_token_id"]
        x = torch.where(seen, torch.where(lg < 0, lg * samp["rep"], lg / samp["rep"]), lg)
        sup = torch.zeros(V, dtype=torch.bool, device=lg.device)
        sup[V - 1024:] = True
        sup[eos] = False
        x = x.masked_fill(sup, -float("inf"))
        if samp["greedy"]:
            return torch.argmax(x)
        return draw(process_logits(x, samp["top_k"], 1.0, samp["temp"]), seed, step, 0, step_t)

    # ----- talker input construction (Qwen3OmniMoeForConditionalGeneration.generate) -----
    @torch.inference_mode()
    def build_inputs(self, thk, prompt, gen, tap, speaker):
        """-> (prefill embeds [1,S,D], talker ids, trailing [1,n,D], tts_pad [1,1,D], parts dict)."""
        dev = self.device
        emb_w = thk.w["thinker.model.embed_tokens.weight"]
        seq = list(prompt) + list(gen)
        n_emb = len(prompt) + len(gen) - 1
        starts = [i for i, x in enumerate(prompt) if x == om.IM_START] + [len(seq)]
        sp = self.resize_mlp(F.embedding(torch.tensor([[TTS_BOS, TTS_EOS, TTS_PAD]], device=dev), emb_w), "text_projection")
        bos_e, eos_e, pad_e = sp[:, 0:1], sp[:, 1:2], sp[:, 2:3]
        tc = self.tc
        embeds, ids, trailing = [], [], None
        for i in range(len(starts) - 1):
            a, b = starts[i], starts[i + 1]
            role = seq[a + 1]
            if role == SYSTEM_TOK:
                continue
            if role == USER_TOK:
                seg = torch.tensor(seq[a:b], device=dev)
                mm = (seg == MM_TOKENS[0]) | (seg == MM_TOKENS[1]) | (seg == MM_TOKENS[2])
                part = torch.empty((b - a, self.t["hidden_size"]), dtype=torch.bfloat16, device=dev)
                if bool(mm.any()):
                    part[mm] = self.resize_mlp(tap[a:b][mm], "hidden_projection")
                part[~mm] = self.resize_mlp(F.embedding(seg[~mm], emb_w), "text_projection")
                embeds.append(part[None])
                ids += seq[a:b]
            elif role == ASSISTANT_TOK and i == len(starts) - 2:
                toks = torch.tensor(seq[a:min(b, n_emb)], device=dev)
                ah = self.resize_mlp(F.embedding(toks, emb_w), "text_projection")[None]
                txt = torch.cat((ah[:, :3], pad_e.expand(-1, 4, -1), bos_e, ah[:, 3:4]), dim=1)
                cc = torch.tensor([[tc["codec_nothink_id"], tc["codec_think_bos_id"], tc["codec_think_eos_id"],
                                    tc["speaker_id"][speaker], tc["codec_pad_id"], tc["codec_bos_id"]]], device=dev)
                cod = torch.cat((torch.zeros((1, 3, self.t["hidden_size"]), dtype=torch.bfloat16, device=dev),
                                 self.codec_emb(cc)), dim=1)
                trailing = torch.cat((ah[:, 4:], eos_e), dim=1)
                embeds.append(txt + cod)
                ids += [TTS_PAD] * txt.shape[1]
        return torch.cat(embeds, dim=1), ids, trailing, pad_e

    # ----- generation -----
    @torch.inference_mode()
    def generate(self, pre, ids, img_thw, trailing, pad_e, samp, seed=7, max_frames=600, forced=None, dump=False,
                 ttfa_cb=None):
        """Talker + code predictor generation; returns (frames [F,16] int64, dumps dict)."""
        dev = self.device
        pos3, delta = TalkerRef.rope_index(ids, img_thw)
        pos3 = pos3.to(dev)
        S = pre.shape[1]
        hn, lg = self.forward(pre, pos3, 0)
        past, lg0 = hn[:, -1:], lg[0, -1]
        eos = self.tc["codec_eos_token_id"]
        V = lg0.shape[-1]
        seen = torch.zeros(V, dtype=torch.bool, device=dev)
        d = {"th": [past[0, 0].float()], "lg0": [lg0], "cplg": []} if dump else None
        frames = []
        nf = forced.shape[0] if forced is not None else max_frames
        code0 = forced[0, 0] if forced is not None else self.sample0(lg0, seen, samp, seed, 0)
        for k in range(nf):
            if forced is None and int(code0) == eos:
                break
            seen[code0] = True
            res, esum = self.cp_frame(past, code0, samp, seed, k, None if forced is None else forced[k, 1:],
                                      d["cplg"] if dump else None)
            frames.append(torch.cat((code0.view(1), res)))
            if ttfa_cb is not None and len(frames) == 4:
                ttfa_cb(frames)
            add = trailing[:, k:k + 1] if k < trailing.shape[1] else pad_e
            x = esum + add
            cp = S + k
            hn, lg = self.forward(x, torch.full((3, 1), cp + delta, dtype=torch.long, device=dev), cp)
            past, lg0 = hn, lg[0, 0]
            if dump:
                d["th"].append(past[0, 0].float())
                d["lg0"].append(lg0)
            if forced is not None:
                if k + 1 < nf:
                    code0 = forced[k + 1, 0]
            else:
                code0 = self.sample0(lg0, seen, samp, seed, k + 1)
        fr = torch.stack(frames) if frames else torch.zeros((0, 16), dtype=torch.long, device=dev)
        if dump:
            d = {"th": torch.stack(d["th"]), "lg0": torch.stack(d["lg0"]),
                 "cplg": torch.stack(d["cplg"]).view(-1, 15, d["cplg"][0].shape[-1]) if d["cplg"] else None,
                 "pos3": pos3, "delta": delta}
        return fr, d

    @staticmethod
    def rope_index(ids, img_thw):
        ms, pos, cur, i, n = 2, [], 0, 0, len(ids)
        while i < n:
            if ids[i] == om.VIS_START and i + 1 < n and ids[i + 1] == om.IMAGE_PAD:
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
        p = torch.tensor(pos, dtype=torch.long).T.contiguous()
        return p, int(p.max().item()) + 1 - n

    # ----- Code2Wav (FP32) -----
    @staticmethod
    def causal_conv(x, w, b, dilation=1, groups=1):
        k = (w.shape[-1] - 1) * dilation + 1
        return F.conv1d(F.pad(x, (k - 1, 0)), w, b, dilation=dilation, groups=groups)

    @staticmethod
    def causal_tconv(x, w, b, stride):
        y = F.conv_transpose1d(x, w, b, stride=stride)
        pad = w.shape[-1] - stride
        return y[..., pad:y.shape[-1] - pad] if pad > 0 else y

    @staticmethod
    def snake(x, a, b):
        return x + (1.0 / (torch.exp(b).view(1, -1, 1) + 1e-9)) * torch.pow(torch.sin(x * torch.exp(a).view(1, -1, 1)), 2)

    def c2w_transformer(self, x):
        c, w = self.cw, self.c2w
        _, T, _ = x.shape
        nh, hd, eps = c["num_attention_heads"], c["hidden_size"] // c["num_attention_heads"], c["rms_norm_eps"]
        pos = torch.arange(T, device=x.device)
        cos, sin = self.cw_cos[pos][None, None], self.cw_sin[pos][None, None]
        i, j = pos.view(-1, 1), pos.view(1, -1)
        mask = (j <= i) & (j > i - c["sliding_window"])
        for li in range(c["num_hidden_layers"]):
            p = f"pre_transformer.layers.{li}."
            r = x
            h = rms_norm(x, w[p + "input_layernorm.weight"], eps)
            q = F.linear(h, w[p + "self_attn.q_proj.weight"]).view(1, T, nh, hd).transpose(1, 2)
            k = F.linear(h, w[p + "self_attn.k_proj.weight"]).view(1, T, nh, hd).transpose(1, 2)
            v = F.linear(h, w[p + "self_attn.v_proj.weight"]).view(1, T, nh, hd).transpose(1, 2)
            q = q * cos + rotate_half(q) * sin
            k = k * cos + rotate_half(k) * sin
            a = F.scaled_dot_product_attention(q, k, v, attn_mask=mask, scale=hd ** -0.5)
            a = F.linear(a.transpose(1, 2).reshape(1, T, nh * hd), w[p + "self_attn.o_proj.weight"])
            x = r + w[p + "self_attn_layer_scale.scale"] * a
            r = x
            h = rms_norm(x, w[p + "post_attention_layernorm.weight"], eps)
            m = F.linear(F.silu(F.linear(h, w[p + "mlp.gate_proj.weight"])) * F.linear(h, w[p + "mlp.up_proj.weight"]),
                         w[p + "mlp.down_proj.weight"])
            x = r + w[p + "mlp_layer_scale.scale"] * m
        return rms_norm(x, w["pre_transformer.norm.weight"], eps)

    @torch.inference_mode()
    def c2w_forward(self, codes):
        """codes [16, T] int64 -> wav [T*1920 - 555] f32 (Qwen3OmniMoeCode2Wav.forward)."""
        c, w = self.cw, self.c2w
        off = (torch.arange(c["num_quantizers"], device=codes.device) * c["codebook_size"]).view(-1, 1)
        hid = F.embedding(codes + off, w["code_embedding.weight"]).mean(0)[None]
        hid = self.c2w_transformer(hid).permute(0, 2, 1)
        for u in range(len(c["upsampling_ratios"])):
            p = f"upsample.{u}."
            hid = self.causal_tconv(hid, w[p + "0.conv.weight"], w[p + "0.conv.bias"], c["upsampling_ratios"][u])
            r = hid
            y = self.causal_conv(hid, w[p + "1.dwconv.conv.weight"], w[p + "1.dwconv.conv.bias"], groups=hid.shape[1])
            y = F.layer_norm(y.permute(0, 2, 1), (y.shape[1],), w[p + "1.norm.weight"], w[p + "1.norm.bias"], 1e-6)
            y = F.linear(F.gelu(F.linear(y, w[p + "1.pwconv1.weight"], w[p + "1.pwconv1.bias"])),
                         w[p + "1.pwconv2.weight"], w[p + "1.pwconv2.bias"])
            hid = r + (w[p + "1.gamma"] * y).permute(0, 2, 1)
        x = self.causal_conv(hid, w["decoder.0.conv.weight"], w["decoder.0.conv.bias"])
        for bi, rate in enumerate(c["upsample_rates"]):
            p = f"decoder.{bi + 1}.block."
            x = self.snake(x, w[p + "0.alpha"], w[p + "0.beta"])
            x = self.causal_tconv(x, w[p + "1.conv.weight"], w[p + "1.conv.bias"], rate)
            for ri, dil in enumerate((1, 3, 9)):
                q = f"{p}{ri + 2}."
                y = self.snake(x, w[q + "act1.alpha"], w[q + "act1.beta"])
                y = self.causal_conv(y, w[q + "conv1.conv.weight"], w[q + "conv1.conv.bias"], dilation=dil)
                y = self.snake(y, w[q + "act2.alpha"], w[q + "act2.beta"])
                x = x + self.causal_conv(y, w[q + "conv2.conv.weight"], w[q + "conv2.conv.bias"])
        n = len(c["upsample_rates"]) + 1
        x = self.snake(x, w[f"decoder.{n}.alpha"], w[f"decoder.{n}.beta"])
        x = self.causal_conv(x, w[f"decoder.{n + 1}.conv.weight"], w[f"decoder.{n + 1}.conv.bias"])
        return x.clamp(min=-1, max=1)[0, 0]

    @torch.inference_mode()
    def c2w_decode(self, frames, chunk=300, left=25):
        """frames [F, 16] -> f32 PCM (Qwen3OmniMoeCode2Wav.chunked_decode)."""
        codes = frames.t().contiguous().clamp(min=0)
        wavs, s, T = [], 0, codes.shape[-1]
        while s < T:
            e = min(s + chunk, T)
            ctx = left if s - left > 0 else s
            wv = self.c2w_forward(codes[:, s - ctx:e])
            wavs.append(wv[ctx * self.total_up:])
            s = e
        return torch.cat(wavs) if wavs else torch.zeros(0, device=self.device)


# ---------------------------------------------------------------------------
# Sync-free CUDA-graph frame (benchmark baseline)
# ---------------------------------------------------------------------------
class GraphFrame:
    """One frame (15 code-predictor passes + frame embedding + talker step + codebook-0 draw) as a CUDA Graph."""

    def __init__(self, m, samp, seed, trailing, pad_e, S, delta):
        self.m, self.samp, self.seed = m, samp, seed
        dev = m.device
        D = m.t["hidden_size"]
        self.trail = torch.cat((trailing[0], pad_e[0]), 0)
        self.n_trail = trailing.shape[1]
        self.k = torch.zeros((), dtype=torch.int64, device=dev)
        self.S, self.delta = S, delta
        self.past = torch.zeros((1, 1, D), dtype=torch.bfloat16, device=dev)
        self.code0 = torch.zeros((), dtype=torch.int64, device=dev)
        self.seen = torch.zeros(m.t["vocab_size"], dtype=torch.bool, device=dev)
        self.frame = torch.zeros(16, dtype=torch.int64, device=dev)
        self.graph = None

    def step(self):
        m, samp = self.m, self.samp
        self.seen.index_fill_(0, self.code0.view(1), True)
        e0 = m.codec_emb(self.code0.view(1, 1))
        hn = m.cp_forward(torch.cat((self.past, e0), dim=1), 0)[:, -1:]
        embs, codes = [e0], [self.code0.view(1)]
        for g in range(15):
            lg = m.cp_head(hn, g)[0, 0]
            c = draw(process_logits(lg, samp["cp_top_k"], samp["cp_top_p"], 1.0), self.seed, 0, g + 1, self.k)
            codes.append(c.view(1))
            ce = m.cp_emb(g, c.view(1, 1))
            embs.append(ce)
            if g < 14:
                hn = m.cp_forward(ce, g + 2)
        self.frame.copy_(torch.cat(codes))
        add = torch.index_select(self.trail, 0, torch.clamp(self.k, max=self.n_trail).view(1)).view(1, 1, -1)
        x = torch.cat(embs, dim=1).sum(1, keepdim=True) + add
        cp = self.S + self.k
        hn, lg = m.forward(x, (cp + self.delta).view(1, 1).expand(3, 1), None, cp.view(1))
        self.past.copy_(hn)
        self.code0.copy_(m.sample0(lg[0, 0], self.seen, samp, self.seed, 0, self.k + 1))
        self.k += 1

    def capture(self):
        st = torch.cuda.Stream()
        st.wait_stream(torch.cuda.current_stream())
        with torch.cuda.stream(st):
            for _ in range(2):
                self.step()
        torch.cuda.current_stream().wait_stream(st)
        self.graph = torch.cuda.CUDAGraph()
        with torch.cuda.graph(self.graph):
            self.step()


# ---------------------------------------------------------------------------
# Modes
# ---------------------------------------------------------------------------
def default_samp(greedy=False):
    return {"greedy": greedy, "temp": 0.9, "top_k": 50, "rep": 1.05, "cp_top_k": 50, "cp_top_p": 0.8}


def load_cases(path, only):
    cases = json.load(open(path))
    return [c for c in cases if c["index"] in only]


def run_thinker(thk, c, max_new):
    mel, patches, thw = om.case_inputs(c)
    gen, _, _, _, _, _ = thk.generate(c["prompt_ids"], mel, patches, thw, max_new)
    return gen, thk.tap, thw


def snr_db(ref, x):
    n = min(len(ref), len(x))
    r, e = ref[:n].double(), (ref[:n] - x[:n]).double()
    return float(10.0 * torch.log10(r.pow(2).sum() / e.pow(2).sum().clamp(min=1e-30)))


def run_ref(a):
    tok = om.QwenTokenizer(a.ckpt_dir)
    os.makedirs(a.out_dir, exist_ok=True)
    torch.cuda.reset_peak_memory_stats()
    thk = ThinkerTap(a.ckpt_dir)
    tk = TalkerRef(a.ckpt_dir)
    print(f"[PT] torch {torch.__version__}: thinker {thk.load_s:.1f} s, talker+code2wav {tk.load_s:.1f} s", flush=True)
    res = []
    for c in load_cases(a.cases, a.only):
        torch.cuda.synchronize()
        t0 = time.perf_counter()
        gen, tap, thw = run_thinker(thk, c, a.max_new)
        ans = tok.decode([x for x in gen if x not in om.STOP_IDS]).strip()
        pre, ids, trailing, pad_e = tk.build_inputs(thk, c["prompt_ids"], gen, tap, a.speaker)
        samp = default_samp(a.greedy)
        frames, d = tk.generate(pre, ids, thw, trailing, pad_e, samp, a.seed, a.max_frames, dump=True)
        wav = tk.c2w_decode(frames)
        torch.cuda.synchronize()
        ms = (time.perf_counter() - t0) * 1000.0
        name = c["name"]
        wp = os.path.join(a.out_dir, f"pt_reply_{name}.wav")
        write_wav(wp, wav.cpu().numpy())
        prompt = c["prompt_ids"]
        mm_idx = [i for i, x in enumerate(prompt) if x in MM_TOKENS]
        dump = {"prefill": pre[0], "trailing": trailing[0], "pad": pad_e[0, 0], "talker_ids": torch.tensor(ids, dtype=torch.int32),
                "pos3": d["pos3"].to(torch.int32), "delta": torch.tensor([d["delta"]], dtype=torch.int32),
                "gen_ids": torch.tensor(gen, dtype=torch.int32), "mm_idx": torch.tensor(mm_idx or [0], dtype=torch.int32),
                "mm_hidden": tap[mm_idx].contiguous() if mm_idx else torch.zeros((1, tap.shape[1]), dtype=torch.bfloat16),
                "codes": frames.to(torch.int32), "th": d["th"], "lg0": d["lg0"], "wav": wav.float()}
        if d["cplg"] is not None:
            dump["cplg"] = d["cplg"]
        rp = os.path.join(a.out_dir, f"pt_voice_ref_{name}.safetensors")
        om.save_safetensors(rp, dump)
        r = {"index": c["index"], "name": name, "answer": ans, "gen_ids": gen, "frames": int(frames.shape[0]),
             "audio_s": len(wav) / 24000.0, "total_ms": ms, "wav": wp, "ref": rp, "prefill_len": pre.shape[1],
             "n_trailing": int(trailing.shape[1]), "delta": d["delta"]}
        print(f"[PT] case {c['index']} {name}: '{ans}' -> {r['frames']} frames, {r['audio_s']:.2f} s audio, "
              f"{ms:.0f} ms (talker S={pre.shape[1]}, delta={d['delta']})", flush=True)
        res.append(r)
    out = {"torch": torch.__version__, "peak_vram_gib": torch.cuda.max_memory_allocated() / 2 ** 30,
           "greedy": a.greedy, "seed": a.seed, "speaker": a.speaker, "cases": res}
    write_compact_json(os.path.join(a.out_dir, "pt_voice_ref.json"), out)
    print(f"[PT] peak VRAM {out['peak_vram_gib']:.2f} GiB", flush=True)


def _med(xs):
    xs = sorted(xs)
    return xs[len(xs) // 2]


def run_bench(a):
    """Frames / Code2Wav on the first case, then E2E voice-to-voice + TTFA for every selected case."""
    tok = om.QwenTokenizer(a.ckpt_dir)
    torch.cuda.reset_peak_memory_stats()
    thk = ThinkerTap(a.ckpt_dir)
    tk = TalkerRef(a.ckpt_dir)
    cases = load_cases(a.cases, a.only)
    samp = default_samp(False)
    sync = torch.cuda.synchronize
    out = {"torch": torch.__version__, "frames": a.frames, "warm": a.warm, "iters": a.iters, "thinker_load_s": thk.load_s,
           "talker_load_s": tk.load_s}
    c = cases[0]
    gen, tap, thw = run_thinker(thk, c, a.max_new)
    pre, ids, trailing, pad_e = tk.build_inputs(thk, c["prompt_ids"], gen, tap, a.speaker)
    # 1. Fixed-length frame loop (EOS ignored), HF eager expert loop.
    fr, _ = tk.generate(pre, ids, thw, trailing, pad_e, samp, a.seed, a.frames)
    pad = fr[-1:].expand(a.frames - fr.shape[0], -1) if fr.shape[0] < a.frames else None
    forced = (torch.cat((fr, pad)) if pad is not None else fr)[:a.frames]
    ts = []
    for _ in range(a.warm + a.iters):
        sync()
        t0 = time.perf_counter()
        tk.generate(pre, ids, thw, trailing, pad_e, samp, a.seed, a.frames, forced=forced)
        sync()
        ts.append(time.perf_counter() - t0)
    out["hf_ms_per_frame"] = _med(ts[a.warm:]) * 1000.0 / a.frames
    # 2. Code2Wav (FP32) per 5.04 s of audio (63 frames) incl. PCM to host.
    ts = []
    for _ in range(a.warm + a.iters):
        sync()
        t0 = time.perf_counter()
        _ = tk.c2w_decode(forced[:63]).cpu()
        ts.append(time.perf_counter() - t0)
    out["c2w_ms_per_5s"] = _med(ts[a.warm:]) * 1000.0
    # 3. Sync-free CUDA-graph frame (gathered experts, static KV) -- the strongest PyTorch frame loop.
    tk.moe_mode, tk.static = "gather", True
    pos3, delta = TalkerRef.rope_index(ids, thw)
    hn, lg = tk.forward(pre, pos3.to(tk.device), 0, torch.zeros(1, dtype=torch.long, device=tk.device))
    gf = GraphFrame(tk, samp, a.seed, trailing, pad_e, pre.shape[1], delta)
    gf.past.copy_(hn[:, -1:])
    gf.code0.copy_(tk.sample0(lg[0, -1], gf.seen, samp, a.seed, 0))
    gf.capture()
    ts = []
    for _ in range(a.warm + a.iters):
        gf.k.zero_()
        sync()
        t0 = time.perf_counter()
        for _ in range(a.frames):
            gf.graph.replay()
        sync()
        ts.append(time.perf_counter() - t0)
    out["graph_ms_per_frame"] = _med(ts[a.warm:]) * 1000.0 / a.frames
    del gf
    tk.moe_mode, tk.static = "hf", False
    # 4. End-to-end voice-to-voice (raw WAV / RGB -> thinker -> talker -> Code2Wav -> host PCM), HF eager, per case.
    out["cases"] = []
    for c in cases:
        e2e, ttfa = [], []
        for _ in range(a.warm + a.iters):
            sync()
            t0 = time.perf_counter()
            mark = {}

            def first_chunk(frames):
                _ = tk.c2w_decode(torch.stack(frames)).cpu()
                mark["t"] = time.perf_counter()

            gen, tap, thw = run_thinker(thk, c, a.max_new)
            t1 = time.perf_counter()
            pre, ids, trailing, pad_e = tk.build_inputs(thk, c["prompt_ids"], gen, tap, a.speaker)
            frames, _ = tk.generate(pre, ids, thw, trailing, pad_e, samp, a.seed, a.max_frames, ttfa_cb=first_chunk)
            sync()
            t2 = time.perf_counter()
            wav = tk.c2w_decode(frames).cpu()
            t3 = time.perf_counter()
            e2e.append((t3 - t0, len(wav) / 24000.0, int(frames.shape[0]), t1 - t0, t2 - t1, t3 - t2))
            ttfa.append(mark.get("t", t3) - t0)
        e2e = e2e[a.warm:]
        r = {"name": c["name"], "answer": tok.decode([x for x in gen if x not in om.STOP_IDS]).strip(),
             "e2e_ms": _med([x[0] for x in e2e]) * 1000.0, "audio_s": e2e[-1][1], "frames": e2e[-1][2],
             "thinker_ms": _med([x[3] for x in e2e]) * 1000.0, "talker_ms": _med([x[4] for x in e2e]) * 1000.0,
             "code2wav_ms": _med([x[5] for x in e2e]) * 1000.0, "ttfa_ms": _med(ttfa[a.warm:]) * 1000.0}
        r["rtf_x_realtime"] = r["audio_s"] / (r["e2e_ms"] / 1000.0)
        out["cases"].append(r)
        print(f"[PT] {r['name']}: E2E {r['e2e_ms']:.0f} ms for {r['audio_s']:.2f} s audio, TTFA {r['ttfa_ms']:.0f} ms", flush=True)
    out["peak_vram_gib"] = torch.cuda.max_memory_allocated() / 2 ** 30
    out["peak_reserved_gib"] = torch.cuda.max_memory_reserved() / 2 ** 30
    print(format_compact_json(out), end="", flush=True)
    if a.out_json:
        write_compact_json(a.out_json, out)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--mode", choices=("ref", "bench"), default="ref")
    ap.add_argument("--ckpt-dir", required=True)
    ap.add_argument("--cases", required=True, help="omni_cases.json written by bench_qwen3_omni_pt.py --mode qa")
    ap.add_argument("--only", type=int, nargs="+", default=[0, 3])
    ap.add_argument("--out-dir", default=".")
    ap.add_argument("--out-json", default="")
    ap.add_argument("--speaker", default="ethan")
    ap.add_argument("--seed", type=int, default=7)
    ap.add_argument("--greedy", action="store_true")
    ap.add_argument("--max-new", type=int, default=64)
    ap.add_argument("--max-frames", type=int, default=600)
    ap.add_argument("--frames", type=int, default=63)
    ap.add_argument("--warm", type=int, default=1)
    ap.add_argument("--iters", type=int, default=3)
    a = ap.parse_args()
    run_ref(a) if a.mode == "ref" else run_bench(a)


if __name__ == "__main__":
    main()
