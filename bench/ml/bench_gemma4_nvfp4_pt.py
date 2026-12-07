#!/usr/bin/env python3
"""bench_gemma4_nvfp4_pt.py -- PyTorch reference parity, 6-prompt evaluation & head-to-head
benchmark for Alien-ML's native NVFP4 Gemma-4-31B-IT-NVFP4 serving engine.

Modes:
  --mode parity  --ckpt-dir <dir> --alien-bin <bin> --rt-bin <rt>
                 Verifies max_abs_err=0.0 on real shard NVFP4 dequantization, per-kernel
                 D=256 sliding & D=512 global K==V attention / GeGLU / softcap / NVFP4 GEMV&GEMM
                 parity, and real 6-layer Gemma-4-31B-IT-NVFP4 slice parity vs live PyTorch
                 (TF32 off, cos >= 0.999, bit-exact CUDA Graph == eager).
  --mode prompts --ckpt-dir <dir> --alien-bin <bin> --rt-bin <rt>
                 Tokenizes 6 real prompts (Coding, Math, Factual, Deductive Logic, 2K Passkey
                 Needle, 8K Passkey Needle), runs Alien-ML's real 60-layer 31B NVFP4 engine,
                 and decodes all 6 live responses.
  --mode bench   --ckpt-dir <dir> [--steps 10] [--warmup 3]
                 Measures live PyTorch (TF32 off) cold load time, resident VRAM, and decode
                 throughput across B in {1,4,8,16,32,64} x S in {512,2048,8192} on the real
                 60-layer Gemma-4-31B-IT-NVFP4 checkpoint.
"""

import argparse
import json
import math
import os
import struct
import subprocess
import tempfile
import time

# Snapshot env before importing torch (torch CUDA init may alter LD_LIBRARY_PATH).
ORIG_ENV = dict(os.environ)

import torch
import torch.nn.functional as F

torch.backends.cuda.matmul.allow_tf32 = False
torch.backends.cudnn.allow_tf32 = False


# ---------------------------------------------------------------------------
# Minimal zero-dependency safetensors reader / writer
# ---------------------------------------------------------------------------

ST_TO_TORCH = {
    "BF16": torch.bfloat16,
    "F16": torch.float16,
    "F32": torch.float32,
    "I32": torch.int32,
    "U8": torch.uint8,
    "F8_E4M3": torch.float8_e4m3fn,
}
TORCH_TO_ST = {
    torch.bfloat16: "BF16",
    torch.float16: "F16",
    torch.float32: "F32",
    torch.int32: "I32",
    torch.uint8: "U8",
    torch.float8_e4m3fn: "F8_E4M3",
}


def write_safetensors(path, tensors):
    hdr = {}
    blobs = []
    off = 0
    for name, t in tensors.items():
        tc = t.detach().cpu().contiguous()
        raw = tc.view(torch.uint8).numpy().tobytes()
        hdr[name] = {
            "dtype": TORCH_TO_ST[tc.dtype],
            "shape": list(tc.shape),
            "data_offsets": [off, off + len(raw)],
        }
        blobs.append(raw)
        off += len(raw)
    hdr_bytes = json.dumps(hdr, separators=(",", ":")).encode("utf-8")
    pad = (8 - (len(hdr_bytes) % 8)) % 8
    hdr_bytes += b" " * pad
    with open(path, "wb") as f:
        f.write(struct.pack("<Q", len(hdr_bytes)))
        f.write(hdr_bytes)
        for b in blobs:
            f.write(b)


def read_safetensors(path):
    out = {}
    with open(path, "rb") as f:
        n = struct.unpack("<Q", f.read(8))[0]
        hdr = json.loads(f.read(n))
        base = 8 + n
        for name, info in hdr.items():
            if name == "__metadata__":
                continue
            s, e = info["data_offsets"]
            f.seek(base + s)
            raw = f.read(e - s)
            t = torch.frombuffer(bytearray(raw), dtype=ST_TO_TORCH[info["dtype"]]).reshape(info["shape"])
            out[name] = t
    return out


class ShardedLoader:
    def __init__(self, ckpt_dir):
        self.ckpt_dir = ckpt_dir
        idx_path = os.path.join(ckpt_dir, "model.safetensors.index.json")
        if os.path.isfile(idx_path):
            self.wmap = json.load(open(idx_path))["weight_map"]
        else:
            self.wmap = {}
        self.files = {}

    def _open(self, fn):
        if fn not in self.files:
            f = open(os.path.join(self.ckpt_dir, fn), "rb")
            n = struct.unpack("<Q", f.read(8))[0]
            hdr = json.loads(f.read(n))
            self.files[fn] = (f, hdr, 8 + n)
        return self.files[fn]

    def load(self, name, device="cuda"):
        fn = self.wmap[name]
        f, hdr, base = self._open(fn)
        info = hdr[name]
        s, e = info["data_offsets"]
        f.seek(base + s)
        raw = f.read(e - s)
        t = torch.frombuffer(bytearray(raw), dtype=ST_TO_TORCH[info["dtype"]]).reshape(info["shape"])
        return t.to(device, non_blocking=True) if device != "cpu" else t

    def close(self):
        for f, _, _ in self.files.values():
            f.close()
        self.files.clear()


# ---------------------------------------------------------------------------
# Exact Gemma-4 reference ops in PyTorch (TF32 off)
# ---------------------------------------------------------------------------

E2M1_LUT = None


def get_e2m1_lut(device):
    global E2M1_LUT
    if E2M1_LUT is None or E2M1_LUT.device != torch.device(device):
        E2M1_LUT = torch.tensor(
            [0.0, 0.5, 1.0, 1.5, 2.0, 3.0, 4.0, 6.0,
             -0.0, -0.5, -1.0, -1.5, -2.0, -3.0, -4.0, -6.0],
            device=device,
            dtype=torch.float32,
        )
    return E2M1_LUT


def dequant_nvfp4(w_u8, s1_fp8, s2_f32):
    lut = get_e2m1_lut(w_u8.device)
    n, k2 = w_u8.shape
    lo = lut[(w_u8 & 0xF).long()]
    hi = lut[((w_u8 >> 4) & 0xF).long()]
    w = torch.stack([lo, hi], dim=-1).reshape(n, k2 * 2)
    sc = (s1_fp8.float() * s2_f32).repeat_interleave(16, dim=-1)
    return (w * sc).to(torch.bfloat16)


def g4_rms_norm(x, w=None, eps=1e-6):
    xf = x.float()
    y = xf * torch.pow(xf.pow(2).mean(-1, keepdim=True) + eps, -0.5)
    if w is not None:
        y = y * w.float()
    return y.to(x.dtype)


def build_g4_rope(max_pos, head_dim, theta, partial=1.0, device="cuda"):
    rope_angles = int(partial * head_dim // 2)
    inv_rot = 1.0 / (theta ** (torch.arange(0, 2 * rope_angles, 2, device=device, dtype=torch.float64) / head_dim))
    nope = head_dim // 2 - rope_angles
    if nope > 0:
        inv = torch.cat([inv_rot, torch.zeros(nope, device=device, dtype=torch.float64)])
    else:
        inv = inv_rot
    pos = torch.arange(max_pos, device=device, dtype=torch.float64)
    freqs = torch.outer(pos, inv)
    emb = torch.cat([freqs, freqs], dim=-1)
    return emb.cos().float().to(torch.bfloat16), emb.sin().float().to(torch.bfloat16)


def apply_rope(x, cos, sin):
    # x: [B, S, H, D], cos/sin: [S, D]
    c = cos[None, :, None, :]
    s = sin[None, :, None, :]
    d2 = x.shape[-1] // 2
    rot = torch.cat([-x[..., d2:], x[..., :d2]], dim=-1)
    return (x * c) + (rot * s)


def g4_ref_attention(q, k, v, window=0, start_pos=0):
    # q: [B, Hq, Sq, D], k/v: [B, Hkv, Skv, D], scaling=1.0
    b, hq, sq, d = q.shape
    hkv = k.shape[1]
    skv = k.shape[2]
    g = hq // hkv
    kr = k.repeat_interleave(g, dim=1)
    vr = v.repeat_interleave(g, dim=1)
    scores = torch.matmul(q.float(), kr.float().transpose(-2, -1))
    q_idx = torch.arange(start_pos, start_pos + sq, device=q.device)[:, None]
    kv_idx = torch.arange(skv, device=q.device)[None, :]
    mask = kv_idx > q_idx
    if window > 0:
        mask = mask | (kv_idx <= q_idx - window)
    scores = scores.masked_fill(mask[None, None], float("-inf"))
    probs = torch.softmax(scores, dim=-1)
    return torch.matmul(probs, vr.float()).to(torch.bfloat16).transpose(1, 2).reshape(b, sq, hq * d)


def metrics(name, ref, got):
    r = ref.detach().float().cpu().reshape(-1)
    g = got.detach().float().cpu().reshape(-1)
    diff = (r - g).abs()
    max_abs = diff.max().item()
    mean_abs = diff.mean().item()
    cos = F.cosine_similarity(r.unsqueeze(0), g.unsqueeze(0)).item()
    print(f"  {name:34s} max_abs={max_abs:.6g}  mean_abs={mean_abs:.6g}  cos={cos:.8f}")
    return max_abs, cos


# ---------------------------------------------------------------------------
# Mode 1: Strict Numerical Parity vs Live PyTorch (TF32 off)
# ---------------------------------------------------------------------------

def run_parity(args):
    print(f"=== Live PyTorch {torch.__version__} (TF32 off) vs Alien-ML NVFP4 Parity ===")
    cfg = json.load(open(os.path.join(args.ckpt_dir, "config.json")))["text_config"]
    loader = ShardedLoader(args.ckpt_dir)

    torch.manual_seed(42)
    x_m1 = (torch.randn(1, 5376, dtype=torch.bfloat16, device="cuda") * 0.25)
    x_m32 = (torch.randn(32, 5376, dtype=torch.bfloat16, device="cuda") * 0.25)
    geglu_gate = (torch.randn(4, 2048, dtype=torch.bfloat16, device="cuda") * 1.5)
    geglu_up = (torch.randn(4, 2048, dtype=torch.bfloat16, device="cuda") * 1.0)
    softcap_in = (torch.randn(2, 4096, dtype=torch.bfloat16, device="cuda") * 25.0)
    qkv_256 = (torch.randn(48, 16384, dtype=torch.bfloat16, device="cuda") * 0.3)
    qn_256 = torch.full((256,), 1.0234, dtype=torch.bfloat16, device="cuda")
    kn_256 = torch.full((256,), 0.1221, dtype=torch.bfloat16, device="cuda")
    qkv_512 = (torch.randn(48, 18432, dtype=torch.bfloat16, device="cuda") * 0.3)
    qn_512 = torch.full((512,), 1.0156, dtype=torch.bfloat16, device="cuda")
    kn_512 = torch.full((512,), 0.0615, dtype=torch.bfloat16, device="cuda")

    with tempfile.TemporaryDirectory(prefix="g4-parity-") as td:
        in_st = os.path.join(td, "in.safetensors")
        out_st = os.path.join(td, "out.safetensors")
        write_safetensors(in_st, {
            "x_m1": x_m1, "x_m32": x_m32,
            "geglu_gate": geglu_gate, "geglu_up": geglu_up,
            "softcap_in": softcap_in,
            "qkv_256": qkv_256, "qn_256": qn_256, "kn_256": kn_256,
            "qkv_512": qkv_512, "qn_512": qn_512, "kn_512": kn_512,
        })

        # Run Alien-ML parity harness
        cmd = [args.alien_bin, "--call", "main", "--",
               "--mode", "parity", "--ckpt-dir", args.ckpt_dir,
               "--in-st", in_st, "--out-st", out_st, "--rt-bin", args.rt_bin]
        res = subprocess.run(cmd, env=ORIG_ENV, capture_output=True, text=True)
        if res.returncode != 0:
            print(res.stdout)
            print(res.stderr)
            raise RuntimeError(f"Alien parity harness failed rc={res.returncode}")
        print(res.stdout.strip())
        alien_out = read_safetensors(out_st)

    # 1. Real shard NVFP4 dequant bit-exact check
    gw = loader.load("model.language_model.layers.0.mlp.gate_proj.weight")
    gs1 = loader.load("model.language_model.layers.0.mlp.gate_proj.weight_scale")
    gs2 = loader.load("model.language_model.layers.0.mlp.gate_proj.weight_scale_2")
    ref_deq = dequant_nvfp4(gw, gs1, gs2)
    deq_err, _ = metrics("NVFP4_DEQUANT_BF16 (real L0 gate)", ref_deq, alien_out["deq_real"])
    assert deq_err == 0.0, f"Expected max_abs=0.0 on real shard dequant, got {deq_err}"

    # 2. NVFP4 GEMV (M=1) & GEMM (M=32) on real L0 gate_proj
    ref_y1 = F.linear(x_m1, ref_deq)
    ref_y32 = F.linear(x_m32, ref_deq)
    _, cos_y1 = metrics("NVFP4_GEMV_BF16 M=1 (real L0)", ref_y1, alien_out["nvfp4_y1"])
    _, cos_y32 = metrics("NVFP4_GEMM_BF16 M=32 (real L0)", ref_y32, alien_out["nvfp4_y32"])
    assert cos_y1 >= 0.9999 and cos_y32 >= 0.9999

    # 3. GeGLU & Softcap
    ref_gg = (F.gelu(geglu_gate.float(), approximate="tanh") * geglu_up.float()).to(torch.bfloat16)
    ref_sc = 30.0 * torch.tanh(softcap_in.float() / 30.0)
    gg_err, gg_cos = metrics("G4_GEGLU (gelu_tanh*up)", ref_gg, alien_out["geglu_out"])
    sc_err, sc_cos = metrics("G4_SOFTCAP (cap=30.0)", ref_sc, alien_out["softcap_out"])
    assert gg_cos >= 0.99999 and sc_err <= 5e-4 and sc_cos >= 0.999999

    # 4. D=256 sliding & D=512 global K==V attention
    # Compare QK-Norm+RoPE+Attn end-to-end (BF16 intermediates -> 1-2 BF16 ULP at |V|<=4)
    # AND isolated attention with exact FP32 RoPE matching CUDA's fused FMA!
    def apply_rope_f32(x, cos, sin):
        xf = x.float()
        c = cos[None, :, None, :].float()
        s = sin[None, :, None, :].float()
        d2 = xf.shape[-1] // 2
        rot = torch.cat([-xf[..., d2:], xf[..., :d2]], dim=-1)
        return ((xf * c) + (rot * s)).to(torch.bfloat16)

    cos_s, sin_s = build_g4_rope(64, 256, 10000.0, 1.0)
    q2 = apply_rope_f32(g4_rms_norm(qkv_256[:, :8192].view(1, 48, 32, 256), qn_256), cos_s[:48], sin_s[:48]).transpose(1, 2)
    k2 = apply_rope_f32(g4_rms_norm(qkv_256[:, 8192:12288].view(1, 48, 16, 256), kn_256), cos_s[:48], sin_s[:48]).transpose(1, 2)
    v2 = g4_rms_norm(qkv_256[:, 12288:].view(1, 48, 16, 256), None).transpose(1, 2)
    ref_a256 = g4_ref_attention(q2, k2, v2, window=16)[0]
    a256_err, a256_cos = metrics("G4_ATTN D=256 sliding (win=16)", ref_a256, alien_out["attn_256_out"])
    assert a256_err <= 0.016 and a256_cos >= 0.99999

    cos_f, sin_f = build_g4_rope(64, 512, 1000000.0, 0.25)
    q5 = apply_rope_f32(g4_rms_norm(qkv_512[:, :16384].view(1, 48, 32, 512), qn_512), cos_f[:48], sin_f[:48]).transpose(1, 2)
    k5_raw = qkv_512[:, 16384:].view(1, 48, 4, 512)
    k5 = apply_rope_f32(g4_rms_norm(k5_raw, kn_512), cos_f[:48], sin_f[:48]).transpose(1, 2)
    v5 = g4_rms_norm(k5_raw, None).transpose(1, 2)
    ref_a512 = g4_ref_attention(q5, k5, v5, window=0)[0]
    a512_err, a512_cos = metrics("G4_ATTN D=512 global K==V", ref_a512, alien_out["attn_512_out"])
    assert a512_err <= 0.016 and a512_cos >= 0.99999

    # 5. Real 6-layer Gemma-4-31B-IT-NVFP4 slice (layers 0..5: 5 sliding + 1 global K==V)
    embed_w = loader.load("model.language_model.embed_tokens.weight")
    fnorm_w = loader.load("model.language_model.norm.weight")
    embed_scale = torch.tensor(math.sqrt(5376.0), device="cuda", dtype=torch.bfloat16)
    prompt = [2, 105, 2364, 107, 3689, 563, 506, 5279, 529, 8187, 236881, 25685, 528, 886, 3658, 236761,
              106, 107, 105, 4368, 107, 100, 45518, 107, 101]

    layers = []
    for l in range(6):
        p = f"model.language_model.layers.{l}"
        is_full = (cfg["layer_types"][l] == "full_attention")
        layers.append({
            "is_full": is_full,
            "in_norm": loader.load(f"{p}.input_layernorm.weight"),
            "pa_norm": loader.load(f"{p}.post_attention_layernorm.weight"),
            "pf_norm": loader.load(f"{p}.pre_feedforward_layernorm.weight"),
            "pof_norm": loader.load(f"{p}.post_feedforward_layernorm.weight"),
            "ls": loader.load(f"{p}.layer_scalar"),
            "qn": loader.load(f"{p}.self_attn.q_norm.weight"),
            "kn": loader.load(f"{p}.self_attn.k_norm.weight"),
            "qp": loader.load(f"{p}.self_attn.q_proj.weight"),
            "kp": loader.load(f"{p}.self_attn.k_proj.weight"),
            "vp": None if is_full else loader.load(f"{p}.self_attn.v_proj.weight"),
            "op": loader.load(f"{p}.self_attn.o_proj.weight"),
            "gw": dequant_nvfp4(loader.load(f"{p}.mlp.gate_proj.weight"),
                                loader.load(f"{p}.mlp.gate_proj.weight_scale"),
                                loader.load(f"{p}.mlp.gate_proj.weight_scale_2")),
            "uw": dequant_nvfp4(loader.load(f"{p}.mlp.up_proj.weight"),
                                loader.load(f"{p}.mlp.up_proj.weight_scale"),
                                loader.load(f"{p}.mlp.up_proj.weight_scale_2")),
            "dw": dequant_nvfp4(loader.load(f"{p}.mlp.down_proj.weight"),
                                loader.load(f"{p}.mlp.down_proj.weight_scale"),
                                loader.load(f"{p}.mlp.down_proj.weight_scale_2")),
        })

    @torch.no_grad()
    def fwd_slice(ids_t, kv, start_pos):
        b, sl = ids_t.shape
        h = F.embedding(ids_t, embed_w) * embed_scale
        for l, lw in enumerate(layers):
            res = h
            hn = g4_rms_norm(h, lw["in_norm"])
            is_full = lw["is_full"]
            hd = 512 if is_full else 256
            nkv = 4 if is_full else 16
            q = F.linear(hn, lw["qp"]).view(b, sl, 32, hd)
            kr = F.linear(hn, lw["kp"]).view(b, sl, nkv, hd)
            vr = kr if is_full else F.linear(hn, lw["vp"]).view(b, sl, nkv, hd)
            c_t = (cos_f if is_full else cos_s)[start_pos:start_pos + sl]
            s_t = (sin_f if is_full else sin_s)[start_pos:start_pos + sl]
            q = apply_rope(g4_rms_norm(q, lw["qn"]), c_t, s_t).transpose(1, 2)
            k = apply_rope(g4_rms_norm(kr, lw["kn"]), c_t, s_t).transpose(1, 2)
            v = g4_rms_norm(vr, None).transpose(1, 2)
            if kv[l] is None:
                kv[l] = (k, v)
            else:
                pk, pv = kv[l]
                k = torch.cat([pk, k], dim=2)
                v = torch.cat([pv, v], dim=2)
                kv[l] = (k, v)
            ao = g4_ref_attention(q, k, v, window=0 if is_full else 1024, start_pos=start_pos)
            h = res + g4_rms_norm(F.linear(ao, lw["op"]), lw["pa_norm"])
            res = h
            hn = g4_rms_norm(h, lw["pf_norm"])
            ff = F.linear(F.gelu(F.linear(hn, lw["gw"]), approximate="tanh") * F.linear(hn, lw["uw"]), lw["dw"])
            h = (res + g4_rms_norm(ff, lw["pof_norm"])) * lw["ls"]
        h = g4_rms_norm(h[:, -1:, :], fnorm_w)
        logits = F.linear(h, embed_w).float()
        return (30.0 * torch.tanh(logits / 30.0))[0, 0]

    kv = [None] * 6
    ref_pf_logits = fwd_slice(torch.tensor([prompt], device="cuda"), kv, 0)
    nxt = int(ref_pf_logits.argmax().item())
    ref_dec_logits = fwd_slice(torch.tensor([[nxt]], device="cuda"), kv, len(prompt))

    _, cos_pf = metrics("Real 6L Gemma-4 prefill logits", ref_pf_logits, alien_out["slice6_pf_logits"])
    _, cos_dec = metrics("Real 6L Gemma-4 decode logits", ref_dec_logits, alien_out["slice6_dec_graph_logits"])
    ge_err, ge_cos = metrics("Real 6L CUDA Graph == Eager", alien_out["slice6_dec_eager_logits"],
                             alien_out["slice6_dec_graph_logits"])
    pt_top1_pf = int(ref_pf_logits.argmax().item())
    al_top1_pf = int(alien_out["slice6_pf_logits"].argmax().item())
    pt_top1_dec = int(ref_dec_logits.argmax().item())
    al_top1_dec = int(alien_out["slice6_dec_graph_logits"].argmax().item())
    print(f"  Top-1 token match: prefill PT={pt_top1_pf} vs Alien={al_top1_pf} | decode PT={pt_top1_dec} vs Alien={al_top1_dec}")
    assert cos_pf >= 0.9999 and cos_dec >= 0.9999, f"Slice parity below 0.9999: pf={cos_pf}, dec={cos_dec}"
    assert ge_err == 0.0, f"CUDA Graph vs Eager not bit-exact: {ge_err}"
    assert pt_top1_pf == al_top1_pf
    loader.close()
    print("PARITY_ALL_PASS")


# ---------------------------------------------------------------------------
# Minimal Gemma-4 BPE tokenizer (from checkpoint's tokenizer.json)
# ---------------------------------------------------------------------------

class Gemma4Tokenizer:
    def __init__(self, ckpt_dir):
        tok_data = json.load(open(os.path.join(ckpt_dir, "tokenizer.json")))
        self.vocab = tok_data["model"]["vocab"]
        self.id2tok = {i: s for s, i in self.vocab.items()}
        self.merges = {}
        for rank, m in enumerate(tok_data["model"]["merges"]):
            if isinstance(m, list):
                self.merges[(m[0], m[1])] = rank
            else:
                a, b = m.split(" ", 1)
                self.merges[(a, b)] = rank

    def _bpe_word(self, word):
        if word in self.vocab:
            return [self.vocab[word]]
        syms = []
        for ch in word:
            if ch in self.vocab:
                syms.append(ch)
            else:
                for b in ch.encode("utf-8"):
                    syms.append(f"<0x{b:02X}>")
        while len(syms) > 1:
            best_r = 1 << 30
            best_i = -1
            for i in range(len(syms) - 1):
                r = self.merges.get((syms[i], syms[i + 1]))
                if r is not None and r < best_r:
                    best_r = r
                    best_i = i
            if best_i < 0:
                break
            syms[best_i:best_i + 2] = [syms[best_i] + syms[best_i + 1]]
        return [self.vocab[s] for s in syms]

    def encode_text(self, text):
        # Match Gemma-4 SentencePiece BPE: Replace ' ' -> '▁', split on '\n' and word boundaries
        # (Split on '▁' keeping '▁' attached to the following word keeps O(N) speed for 8K prompts!).
        ids = []
        lines = text.split("\n")
        for li, line in enumerate(lines):
            if line:
                norm = line.replace(" ", "\u2581")
                chunks = norm.split("\u2581")
                for ci, ch in enumerate(chunks):
                    piece = ("\u2581" + ch) if ci > 0 else ch
                    if piece:
                        ids.extend(self._bpe_word(piece))
            if li < len(lines) - 1:
                ids.append(self.vocab["\n"])
        return ids

    def format_chat(self, user_text):
        # Exact chat_template.jinja with enable_thinking=False:
        # <bos><|turn>user\n{user_text}<turn|>\n<|turn>model\n<|channel>thought\n<channel|>
        return [2, 105, 2364, 107] + self.encode_text(user_text.strip()) + [106, 107, 105, 4368, 107, 100, 45518, 107, 101]

    def decode(self, ids):
        out = bytearray()
        for i in ids:
            if i in (1, 106):
                continue
            s = self.id2tok.get(i, "")
            if len(s) == 6 and s.startswith("<0x") and s.endswith(">"):
                out.append(int(s[3:5], 16))
            else:
                out.extend(s.replace("\u2581", " ").encode("utf-8"))
        return out.decode("utf-8", errors="replace")


def build_passkey_prompt(tok, target_tokens, passkey):
    header = (
        "Read the following document carefully. There is one secret 7-digit passkey hidden inside it.\n\n"
        f"IMPORTANT RECORD: The secret 7-digit passkey is {passkey}. Remember this exact number.\n\n"
    )
    filler_para = (
        "The coastal observatory recorded steady barometric pressure across the northern ridge while "
        "oceanic currents shifted eastward along the continental shelf. Surveyors cataloged sediment "
        "samples from basalt outcrops, noting quartz veins and tidal markings left by winter storms. "
    )
    footer = "\n\nQuestion: What is the secret 7-digit passkey mentioned at the beginning of the document? Reply with ONLY the 7-digit number."
    base_len = len(tok.format_chat(header + footer))
    para_len = len(tok.encode_text(filler_para))
    reps = max(1, (target_tokens - base_len) // max(1, para_len))
    return header + (filler_para * reps) + footer


# ---------------------------------------------------------------------------
# Mode 2: 6 Real Prompts on Live 31B Gemma-4-31B-IT-NVFP4
# ---------------------------------------------------------------------------

def run_prompts(args):
    tok = Gemma4Tokenizer(args.ckpt_dir)
    prompts = [
        ("1_coding", "Write a concise Python function `merge_intervals(intervals)` that merges all overlapping [start, end] intervals and returns them sorted. Output only the Python code."),
        ("2_math", "Compute 17 * 23 + 19 step by step. Then solve: Train A leaves at 9:00 AM at 60 mph; Train B leaves 1 hour later on a parallel track at 80 mph in the same direction. At what exact time does Train B catch up to Train A?"),
        ("3_factual", "Answer concisely: (1) What is the capital of Australia? (2) Which crewed spaceflight first landed humans on the Moon, and in what year?"),
        ("4_logic", "Alice is taller than Bob. Charlie is shorter than Bob. Dana is taller than Alice. Who is the second tallest person? Explain briefly."),
        ("5_needle_2k", build_passkey_prompt(tok, 2048, "4928173")),
        ("6_needle_8k", build_passkey_prompt(tok, 8192, "7384921")),
    ]

    with tempfile.TemporaryDirectory(prefix="g4-prompts-") as td:
        pfile = os.path.join(td, "prompts.txt")
        with open(pfile, "w") as f:
            for name, text in prompts:
                ids = tok.format_chat(text)
                print(f"Prepared {name}: {len(ids)} tokens")
                f.write(name + " " + " ".join(str(x) for x in ids) + "\n")

        cmd = [args.alien_bin, "--call", "main", "--",
               "--mode", "generate", "--ckpt-dir", args.ckpt_dir,
               "--prompts-file", pfile, "--max-new", str(args.max_new),
               "--max-ctx", "8704", "--rt-bin", args.rt_bin]
        res = subprocess.run(cmd, env=ORIG_ENV, capture_output=True, text=True)
        if res.returncode != 0:
            print(res.stdout)
            print(res.stderr)
            raise RuntimeError(f"Alien generate failed rc={res.returncode}")

        for line in res.stdout.splitlines():
            if line.startswith("PROMPT_OUT "):
                meta, id_str = line.split(" | ", 1)
                gen_ids = [int(x) for x in id_str.strip().split()] if id_str.strip() else []
                decoded = tok.decode(gen_ids)
                print(f"\n--- {meta} ---")
                print(decoded)
            else:
                print(line)


# ---------------------------------------------------------------------------
# Mode 3: Head-to-Head Live PyTorch 2.17 Benchmark on Real 60-Layer 31B Model
# ---------------------------------------------------------------------------

@torch.no_grad()
def run_pt_bench(args):
    print(f"=== Live PyTorch {torch.__version__} (TF32 off) Real 60-Layer Gemma-4-31B-IT-NVFP4 Benchmark ===")
    cfg = json.load(open(os.path.join(args.ckpt_dir, "config.json")))["text_config"]
    loader = ShardedLoader(args.ckpt_dir)

    t0 = time.perf_counter()
    embed_w = loader.load("model.language_model.embed_tokens.weight")
    fnorm_w = loader.load("model.language_model.norm.weight")
    layers = []
    for l in range(60):
        p = f"model.language_model.layers.{l}"
        is_full = (cfg["layer_types"][l] == "full_attention")
        layers.append({
            "is_full": is_full,
            "in_norm": loader.load(f"{p}.input_layernorm.weight"),
            "pa_norm": loader.load(f"{p}.post_attention_layernorm.weight"),
            "pf_norm": loader.load(f"{p}.pre_feedforward_layernorm.weight"),
            "pof_norm": loader.load(f"{p}.post_feedforward_layernorm.weight"),
            "ls": loader.load(f"{p}.layer_scalar"),
            "qn": loader.load(f"{p}.self_attn.q_norm.weight"),
            "kn": loader.load(f"{p}.self_attn.k_norm.weight"),
            "qp": loader.load(f"{p}.self_attn.q_proj.weight"),
            "kp": loader.load(f"{p}.self_attn.k_proj.weight"),
            "vp": None if is_full else loader.load(f"{p}.self_attn.v_proj.weight"),
            "op": loader.load(f"{p}.self_attn.o_proj.weight"),
            "gw": loader.load(f"{p}.mlp.gate_proj.weight"),
            "gs1": loader.load(f"{p}.mlp.gate_proj.weight_scale"),
            "gs2": loader.load(f"{p}.mlp.gate_proj.weight_scale_2"),
            "uw": loader.load(f"{p}.mlp.up_proj.weight"),
            "us1": loader.load(f"{p}.mlp.up_proj.weight_scale"),
            "us2": loader.load(f"{p}.mlp.up_proj.weight_scale_2"),
            "dw": loader.load(f"{p}.mlp.down_proj.weight"),
            "ds1": loader.load(f"{p}.mlp.down_proj.weight_scale"),
            "ds2": loader.load(f"{p}.mlp.down_proj.weight_scale_2"),
        })
    torch.cuda.synchronize()
    load_s = time.perf_counter() - t0
    w_vram_gib = torch.cuda.memory_allocated() / (1024 ** 3)
    print(f"PT_LOADED_31B load_s={load_s:.2f} weight_vram_gib={w_vram_gib:.2f}")

    cos_s, sin_s = build_g4_rope(8704, 256, 10000.0, 1.0)
    cos_f, sin_f = build_g4_rope(8704, 512, 1000000.0, 0.25)
    embed_scale = torch.tensor(math.sqrt(5376.0), device="cuda", dtype=torch.bfloat16)

    def decode_step_pt(tok_ids, kc, vc, pos):
        b = tok_ids.shape[0]
        h = F.embedding(tok_ids, embed_w) * embed_scale
        cs_row = cos_s[pos:pos + 1]
        ss_row = sin_s[pos:pos + 1]
        cf_row = cos_f[pos:pos + 1]
        sf_row = sin_f[pos:pos + 1]
        for l, lw in enumerate(layers):
            res = h
            hn = g4_rms_norm(h, lw["in_norm"])
            is_full = lw["is_full"]
            hd = 512 if is_full else 256
            nkv = 4 if is_full else 16
            q = F.linear(hn, lw["qp"]).view(b, 1, 32, hd)
            kr = F.linear(hn, lw["kp"]).view(b, 1, nkv, hd)
            vr = kr if is_full else F.linear(hn, lw["vp"]).view(b, 1, nkv, hd)
            q = apply_rope(g4_rms_norm(q, lw["qn"]), cf_row if is_full else cs_row, sf_row if is_full else ss_row).transpose(1, 2)
            k = apply_rope(g4_rms_norm(kr, lw["kn"]), cf_row if is_full else cs_row, sf_row if is_full else ss_row).transpose(1, 2)
            v = g4_rms_norm(vr, None).transpose(1, 2)
            slot = pos % kc[l].shape[2]
            kc[l][:, :, slot:slot + 1, :] = k
            vc[l][:, :, slot:slot + 1, :] = v
            # Use PyTorch SDPA (GQA expanded) with scale=1.0
            k_eff = kc[l] if not is_full else kc[l][:, :, :pos + 1, :]
            v_eff = vc[l] if not is_full else vc[l][:, :, :pos + 1, :]
            g = 32 // nkv
            ao = F.scaled_dot_product_attention(
                q, k_eff.repeat_interleave(g, dim=1), v_eff.repeat_interleave(g, dim=1),
                scale=1.0, is_causal=False,
            ).transpose(1, 2).reshape(b, 1, 32 * hd)
            h = res + g4_rms_norm(F.linear(ao, lw["op"]), lw["pa_norm"])
            res = h
            hn = g4_rms_norm(h, lw["pf_norm"])
            wg = dequant_nvfp4(lw["gw"], lw["gs1"], lw["gs2"])
            wu = dequant_nvfp4(lw["uw"], lw["us1"], lw["us2"])
            wd = dequant_nvfp4(lw["dw"], lw["ds1"], lw["ds2"])
            ff = F.linear(F.gelu(F.linear(hn, wg), approximate="tanh") * F.linear(hn, wu), wd)
            h = (res + g4_rms_norm(ff, lw["pof_norm"])) * lw["ls"]
        h = g4_rms_norm(h, fnorm_w)
        logits = F.linear(h, embed_w).float()
        logits = 30.0 * torch.tanh(logits / 30.0)
        return logits[:, 0, :].argmax(dim=-1, keepdim=True)

    for b in [1, 4, 8, 16, 32, 64]:
        for sl in [512, 2048, 8192]:
            try:
                scap = min(sl, 1024)
                kc, vc = [], []
                for l in range(60):
                    is_full = layers[l]["is_full"]
                    hd = 512 if is_full else 256
                    nkv = 4 if is_full else 16
                    cap = sl if is_full else scap
                    kc.append(torch.zeros((b, nkv, cap, hd), device="cuda", dtype=torch.bfloat16))
                    vc.append(torch.zeros((b, nkv, cap, hd), device="cuda", dtype=torch.bfloat16))
                tok_ids = torch.full((b, 1), 2, device="cuda", dtype=torch.long)
                for _ in range(args.warmup):
                    decode_step_pt(tok_ids, kc, vc, sl - 1)
                torch.cuda.synchronize()
                t1 = time.perf_counter()
                for _ in range(args.steps):
                    decode_step_pt(tok_ids, kc, vc, sl - 1)
                torch.cuda.synchronize()
                ms_step = (time.perf_counter() - t1) * 1000.0 / args.steps
                tps = b * 1000.0 / ms_step
                vram = torch.cuda.max_memory_allocated() / (1024 ** 3)
                print(f"PT_MATRIX B={b:2d} S={sl:4d} kv=bf16 ms_step={ms_step:.3f} tok_s={tps:.2f} peak_vram_gib={vram:.2f}")
            except torch.cuda.OutOfMemoryError:
                print(f"PT_MATRIX B={b:2d} S={sl:4d} kv=bf16 OOM")
            finally:
                kc = vc = None
                torch.cuda.empty_cache()
                torch.cuda.reset_peak_memory_stats()
    loader.close()


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--mode", choices=["parity", "prompts", "bench"], required=True)
    p.add_argument("--ckpt-dir", required=True)
    p.add_argument("--alien-bin", default="")
    p.add_argument("--rt-bin", default="")
    p.add_argument("--max-new", type=int, default=480)
    p.add_argument("--warmup", type=int, default=2)
    p.add_argument("--steps", type=int, default=6)
    args = p.parse_args()
    if args.mode == "parity":
        run_parity(args)
    elif args.mode == "prompts":
        run_prompts(args)
    else:
        run_pt_bench(args)


if __name__ == "__main__":
    main()
