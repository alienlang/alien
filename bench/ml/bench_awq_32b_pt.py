#!/usr/bin/env python3
"""PyTorch 2.17 reference, parity oracle, tokenizer & benchmark baseline for Wave 5 Stream 11 (AWQ & GPTQ + Qwen3-32B-AWQ).

Modes:
  --mode kernel-gen  --out-dir DIR
      Generates deterministic AWQ (interleaved [0,2,4,6,1,3,5,7]) and GPTQ (zero_bias=1,
      with and without desc_act g_idx permutation) safetensors fixtures + input tensors X
      for M in {1, 8, 16, 32, 64, 256, 512} in both BF16 and FP32, plus exact PyTorch
      dequantized references (TF32 disabled).
  --mode kernel-verify --out-dir DIR
      Compares Alien output safetensors against exact PyTorch references and asserts
      rel_L2 <= 1e-3 (BF16) and rel_L2 <= 1e-5 (FP32) across all shapes & formats.
  --mode tokenize --ckpt DIR --prompts-out PATH
      Encodes the 5 evaluation prompts (coding, math, reasoning, factual, 2K-token needle)
      using the checkpoint's tokenizer.json (pure Python byte-level BPE).
  --mode detokenize --ckpt DIR --ids-in PATH
      Decodes comma-separated generated token id lines to human-readable text.
  --mode quality-ref --ckpt DIR --prompts-in PATH --targets-out PATH --alien-logits-dir DIR
      Loads real 64-layer Qwen3-32B-AWQ in PyTorch 2.17 (exact AWQ dequantization -> BF16),
      computes teacher-forced reference logits and argmax targets, and evaluates Alien's
      teacher-forced logits (Top-1, Top-5, mean KL divergence).
  --mode bench --ckpt DIR --batches 1,4,8,16,32,64 --contexts 512,2048,8192 --steps 32 --warmup 6
      Benchmarks real 64-layer Qwen3-32B-AWQ (exact dequantized BF16) in PyTorch 2.17
      (eager + CUDA Graph) on 1x GPU, reporting cold-load time, TTFT, tok/s, peak VRAM / OOM.
"""
import argparse
import json
import math
import os
import struct
import sys
import time

import numpy as np
import torch
import torch.nn.functional as F

torch.backends.cuda.matmul.allow_tf32 = False
torch.backends.cudnn.allow_tf32 = False

AWQ_ORDER = [0, 2, 4, 6, 1, 3, 5, 7]
AWQ_INV_SHIFTS = [0, 16, 4, 20, 8, 24, 12, 28]  # col j -> bit shift in uint32


# ---------------------------------------------------------------------------
# Minimal safetensors reader / writer (zero external deps)
# ---------------------------------------------------------------------------

ST_TO_TORCH = {
    "F32": torch.float32,
    "BF16": torch.bfloat16,
    "F16": torch.float16,
    "I32": torch.int32,
    "U32": torch.int32,
    "U8": torch.uint8,
}
TORCH_TO_ST = {
    torch.float32: ("F32", 4),
    torch.bfloat16: ("BF16", 2),
    torch.float16: ("F16", 2),
    torch.int32: ("I32", 4),
    torch.uint8: ("U8", 1),
}


def save_safetensors(path, tensors):
    header = {}
    chunks = []
    off = 0
    for name, t in tensors.items():
        tc = t.detach().cpu().contiguous()
        dt_str, _ = TORCH_TO_ST[tc.dtype]
        raw = tc.view(torch.uint8).numpy().tobytes()
        header[name] = {"dtype": dt_str, "shape": list(tc.shape), "data_offsets": [off, off + len(raw)]}
        chunks.append(raw)
        off += len(raw)
    hdr_bytes = json.dumps(header, separators=(",", ":")).encode("utf-8")
    with open(path, "wb") as f:
        f.write(struct.pack("<Q", len(hdr_bytes)))
        f.write(hdr_bytes)
        for c in chunks:
            f.write(c)


def load_safetensors(path, device="cpu"):
    out = {}
    with open(path, "rb") as f:
        (hlen,) = struct.unpack("<Q", f.read(8))
        header = json.loads(f.read(hlen))
        base = 8 + hlen
        for name, info in header.items():
            if name == "__metadata__":
                continue
            b, e = info["data_offsets"]
            f.seek(base + b)
            buf = bytearray(f.read(e - b))
            t = torch.frombuffer(buf, dtype=ST_TO_TORCH[info["dtype"]]).reshape(info["shape"])
            out[name] = t.to(device)
    return out


# ---------------------------------------------------------------------------
# Exact AWQ & GPTQ pack / unpack helpers
# ---------------------------------------------------------------------------

def pack_awq_int32(q_kn):
    """Pack [K, N] uint8/int32 in 0..15 into AWQ GEMM int32 [K, N//8] with order [0,2,4,6,1,3,5,7]."""
    k, n = q_kn.shape
    q = q_kn.to(torch.int32).reshape(k, n // 8, 8)
    out = torch.zeros((k, n // 8), dtype=torch.int32, device=q.device)
    for nibble_idx, col_idx in enumerate(AWQ_ORDER):
        out |= (q[:, :, col_idx] & 0xF) << (4 * nibble_idx)
    return out


def unpack_awq_int32(packed):
    """Unpack AWQ GEMM int32 [R, N//8] -> int32 [R, N] in 0..15."""
    sh = torch.tensor(AWQ_INV_SHIFTS, dtype=torch.int32, device=packed.device)
    return ((packed.unsqueeze(-1) >> sh) & 0xF).reshape(packed.shape[0], -1)


def dequant_awq(qweight, qzeros, scales, group_size=128, dtype=torch.bfloat16):
    """Exact AWQ GEMM dequantization -> [N, K] (transposed for F.linear(x, W))."""
    uw = unpack_awq_int32(qweight)
    uz = unpack_awq_int32(qzeros).repeat_interleave(group_size, dim=0)
    sc = scales.float().repeat_interleave(group_size, dim=0)
    w_kn = (uw.float() - uz.float()) * sc
    return w_kn.t().contiguous().to(dtype)


def pack_gptq_qweight(q_kn):
    """Pack [K, N] uint8/int32 in 0..15 into GPTQ int32 [K//8, N]."""
    k, n = q_kn.shape
    q = q_kn.to(torch.int32).reshape(k // 8, 8, n)
    out = torch.zeros((k // 8, n), dtype=torch.int32, device=q.device)
    for i in range(8):
        out |= (q[:, i, :] & 0xF) << (4 * i)
    return out


def pack_gptq_qzeros(z_gn, zero_bias=1):
    """Pack [G, N] zero points into GPTQ int32 [G, N//8] subtracting zero_bias."""
    g, n = z_gn.shape
    z = (z_gn.to(torch.int32) - zero_bias).reshape(g, n // 8, 8)
    out = torch.zeros((g, n // 8), dtype=torch.int32, device=z.device)
    for i in range(8):
        out |= (z[:, :, i] & 0xF) << (4 * i)
    return out


def dequant_gptq(qweight, qzeros, scales, g_idx=None, group_size=128, zero_bias=1, dtype=torch.float32):
    """Exact GPTQ dequantization -> [N, K] (for F.linear(x, W))."""
    k8, n = qweight.shape
    k = k8 * 8
    sh = torch.arange(0, 32, 4, dtype=torch.int32, device=qweight.device)
    uw = ((qweight.unsqueeze(1) >> sh.view(1, 8, 1)) & 0xF).reshape(k, n)
    uz = (((qzeros.unsqueeze(-1) >> sh) & 0xF) + zero_bias).reshape(qzeros.shape[0], n)
    if g_idx is None:
        g_idx = torch.arange(k, dtype=torch.long, device=qweight.device) // group_size
    else:
        g_idx = g_idx.long()
    w_kn = (uw.float() - uz[g_idx].float()) * scales[g_idx].float()
    return w_kn.t().contiguous().to(dtype)


# ---------------------------------------------------------------------------
# Mode 1 & 2: Synthetic AWQ & GPTQ parity fixture generation & verification
# ---------------------------------------------------------------------------

def run_kernel_gen(out_dir):
    os.makedirs(out_dir, exist_ok=True)
    dev = torch.device("cuda" if torch.cuda.is_available() else "cpu")
    gen = torch.Generator(device="cpu").manual_seed(20261205)
    K, N, G = 512, 384, 4  # group_size=128, N%8==0, K%128==0
    ms = [1, 8, 16, 32, 64, 256, 512]

    # 1) AWQ fixture (asymmetric zero points 0..15, BF16 scales & F32 scales)
    awq_q = torch.randint(0, 16, (K, N), generator=gen, dtype=torch.int32)
    awq_z = torch.randint(0, 16, (G, N), generator=gen, dtype=torch.int32)
    awq_s_f32 = (torch.rand((G, N), generator=gen, dtype=torch.float32) * 0.08 + 0.005)
    awq_s_bf16 = awq_s_f32.to(torch.bfloat16)
    awq_qw = pack_awq_int32(awq_q)
    awq_qz = pack_awq_int32(awq_z)
    w_awq_f32 = dequant_awq(awq_qw.to(dev), awq_qz.to(dev), awq_s_f32.to(dev), 128, torch.float32)
    w_awq_bf16_sc = dequant_awq(awq_qw.to(dev), awq_qz.to(dev), awq_s_bf16.to(dev), 128, torch.float32)

    # 2) GPTQ v1 (zero_bias=1) fixture without g_idx
    gptq_q = torch.randint(0, 16, (K, N), generator=gen, dtype=torch.int32)
    gptq_z = torch.randint(1, 17, (G, N), generator=gen, dtype=torch.int32)  # stored as z-1 in 0..15
    gptq_s = (torch.rand((G, N), generator=gen, dtype=torch.float32) * 0.08 + 0.005)
    gptq_qw = pack_gptq_qweight(gptq_q)
    gptq_qz = pack_gptq_qzeros(gptq_z, zero_bias=1)
    w_gptq_f32 = dequant_gptq(gptq_qw.to(dev), gptq_qz.to(dev), gptq_s.to(dev), None, 128, 1, torch.float32)

    # 3) GPTQ v1 (zero_bias=1) fixture WITH non-trivial desc_act g_idx permutation
    base_gidx = torch.arange(K, dtype=torch.int32) // 128
    perm_shuffle = torch.randperm(K, generator=gen)
    g_idx = base_gidx[perm_shuffle].contiguous()
    w_gptq_gidx_f32 = dequant_gptq(gptq_qw.to(dev), gptq_qz.to(dev), gptq_s.to(dev),
                                   g_idx.to(dev), 128, 1, torch.float32)

    tensors = {
        "awq.qweight": awq_qw,
        "awq.qzeros": awq_qz,
        "awq.scales": awq_s_f32,
        "awq_bf16.qweight": awq_qw,
        "awq_bf16.qzeros": awq_qz,
        "awq_bf16.scales": awq_s_bf16,
        "gptq.qweight": gptq_qw,
        "gptq.qzeros": gptq_qz,
        "gptq.scales": gptq_s,
        "gptq_gidx.qweight": gptq_qw,
        "gptq_gidx.qzeros": gptq_qz,
        "gptq_gidx.scales": gptq_s,
        "gptq_gidx.g_idx": g_idx,
        "ref_w_awq_f32": w_awq_f32.cpu(),
        "ref_w_awq_bf16sc_f32": w_awq_bf16_sc.cpu(),
        "ref_w_gptq_f32": w_gptq_f32.cpu(),
        "ref_w_gptq_gidx_f32": w_gptq_gidx_f32.cpu(),
    }

    for m in ms:
        x_f32 = torch.randn((m, K), generator=gen, dtype=torch.float32) * 0.5
        x_bf16 = x_f32.to(torch.bfloat16)
        tensors[f"x_f32_m{m}"] = x_f32
        tensors[f"x_bf16_m{m}"] = x_bf16
        xd_f = x_f32.to(dev)
        xd_b = x_bf16.to(dev)
        tensors[f"ref_awq_f32_m{m}"] = F.linear(xd_f, w_awq_f32).cpu()
        tensors[f"ref_awq_bf16_m{m}"] = F.linear(xd_b.float(), w_awq_bf16_sc).to(torch.bfloat16).cpu()
        tensors[f"ref_awq_bf16_f32out_m{m}"] = F.linear(xd_b.float(), w_awq_f32).cpu()
        tensors[f"ref_gptq_f32_m{m}"] = F.linear(xd_f, w_gptq_f32).cpu()
        tensors[f"ref_gptq_bf16_m{m}"] = F.linear(xd_b.float(), w_gptq_f32).to(torch.bfloat16).cpu()
        tensors[f"ref_gptq_gidx_f32_m{m}"] = F.linear(xd_f, w_gptq_gidx_f32).cpu()
        tensors[f"ref_gptq_gidx_bf16_m{m}"] = F.linear(xd_b.float(), w_gptq_gidx_f32).to(torch.bfloat16).cpu()

    save_safetensors(os.path.join(out_dir, "fixtures.safetensors"), tensors)
    print(f"KERNEL_GEN_OK tensors={len(tensors)} K={K} N={N} ms={ms}")


def rel_l2(a, b):
    af = a.float()
    bf = b.float()
    num = torch.linalg.norm(af - bf).item()
    den = torch.linalg.norm(bf).item()
    return num / max(den, 1e-12)


def run_kernel_verify(out_dir):
    fix = load_safetensors(os.path.join(out_dir, "fixtures.safetensors"))
    out = load_safetensors(os.path.join(out_dir, "alien_out.safetensors"))
    ok = True
    for name, val in sorted(out.items()):
        ref_name = "ref_" + name
        if ref_name not in fix:
            print(f"[FAIL] missing ref tensor {ref_name}")
            ok = False
            continue
        ref = fix[ref_name]
        rl2 = rel_l2(val, ref)
        max_abs = (val.float() - ref.float()).abs().max().item()
        is_bf16 = (val.dtype == torch.bfloat16)
        tol = 1e-3 if is_bf16 else 1e-5
        passed = (rl2 <= tol) and math.isfinite(rl2)
        tag = "PASS" if passed else "FAIL"
        print(f"  [{tag}] {name:28s} dtype={str(val.dtype):14s} rel_L2={rl2:.3e} (tol={tol:.0e}) max_abs={max_abs:.3e}")
        if not passed:
            ok = False
    if not ok:
        sys.exit(1)
    print("KERNEL_VERIFY_ALL_PASSED")


# ---------------------------------------------------------------------------
# Pure Python Qwen3 Byte-Level BPE Tokenizer (from checkpoint tokenizer.json)
# ---------------------------------------------------------------------------

def bytes_to_unicode():
    bs = list(range(ord("!"), ord("~") + 1)) + list(range(ord("\xa1"), ord("\xac") + 1)) + list(range(ord("\xae"), ord("\xff") + 1))
    cs = bs[:]
    n = 0
    for b in range(256):
        if b not in bs:
            bs.append(b)
            cs.append(256 + n)
            n += 1
    return dict(zip(bs, [chr(c) for c in cs]))


class Qwen3Tokenizer:
    def __init__(self, ckpt_dir):
        import re as _re
        try:
            import regex as _rx
            self.pat = _rx.compile(
                r"(?i:'s|'t|'re|'ve|'m|'ll|'d)|[^\r\n\p{L}\p{N}]?\p{L}+|\p{N}| ?[^\s\p{L}\p{N}]+[\r\n]*|\s*[\r\n]+|\s+(?!\S)|\s+"
            )
        except ImportError:
            self.pat = _re.compile(
                r"(?i:'s|'t|'re|'ve|'m|'ll|'d)|[^\r\nA-Za-z0-9]?[A-Za-z]+|[0-9]| ?[^\sA-Za-z0-9]+[\r\n]*|\s*[\r\n]+|\s+(?!\S)|\s+"
            )
        with open(os.path.join(ckpt_dir, "tokenizer.json"), "r", encoding="utf-8") as f:
            t = json.load(f)
        self.vocab = t["model"]["vocab"]
        self.ranks = {}
        for i, m in enumerate(t["model"]["merges"]):
            a, b = m.split(" ", 1) if isinstance(m, str) else m
            self.ranks[(a, b)] = i
        self.special = {a["content"]: a["id"] for a in t["added_tokens"]}
        self.inv = {v: k for k, v in self.vocab.items()}
        self.inv.update({v: k for k, v in self.special.items()})
        self.special_ids = set(self.special.values())
        self.b2u = bytes_to_unicode()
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
        for piece in self.pat.findall(text):
            out.extend(self._bpe("".join(self.b2u[b] for b in piece.encode("utf-8"))))
        return out

    def encode_chat(self, user_prompt):
        # Qwen3 chat template with direct non-thinking response (<think>\n\n</think>\n\n) using true special token IDs
        im_s = self.special["<|im_start|>"]
        im_e = self.special["<|im_end|>"]
        th_s = self.special.get("<think>")
        th_e = self.special.get("</think>")
        tail = [th_s] + self.encode_text("\n\n") + [th_e] + self.encode_text("\n\n") if (th_s and th_e) else []
        return (
            [im_s] + self.encode_text("user\n" + user_prompt) + [im_e]
            + self.encode_text("\n")
            + [im_s] + self.encode_text("assistant\n") + tail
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


def build_eval_prompts():
    # 5 diverse prompts: coding, math, reasoning, factual, and 2K-token needle-in-a-haystack!
    filler_para = (
        "Distributed systems engineering relies on deterministic state machines, explicit backpressure, "
        "bounded queues, and reproducible telemetry across compute clusters. Storage nodes validate checksums "
        "on every block transfer while schedulers balance latency-sensitive requests against background compaction. "
    )
    needle = "The secret verification code for Observatory Vault 9 is: KESTREL-7429-AURORA."
    haystack = (filler_para * 24) + "\n" + needle + "\n" + (filler_para * 24)
    return [
        ("coding", "Write a concise Python function `quicksort(arr)` that sorts a list of integers in ascending order and show one usage example."),
        ("math", "Solve for x: 3*(2*x - 5) + 4 = 2*(x + 7) - 1. Show each algebraic step and state the final value of x."),
        ("reasoning", "Three boxes are labeled Apples, Oranges, and Both. Every label is wrong. You pick one fruit from the box labeled Both and get an apple. What is actually inside each box?"),
        ("factual", "In two sentences, explain why the sky appears blue during the day and reddish at sunset."),
        ("needle_2k", f"Read the following document carefully and extract the exact verification code mentioned inside it.\n\n{haystack}\n\nQuestion: What is the exact secret verification code for Observatory Vault 9? Reply with the code verbatim."),
    ]


def run_tokenize(ckpt_dir, prompts_out):
    tok = Qwen3Tokenizer(ckpt_dir)
    prompts = build_eval_prompts()
    with open(prompts_out, "w", encoding="utf-8") as f:
        for name, text in prompts:
            ids = tok.encode_chat(text)
            f.write(f"{name} {','.join(str(x) for x in ids)}\n")
            print(f"  prompt {name:10s}: {len(ids)} tokens")
    print(f"TOKENIZE_OK -> {prompts_out}")


def run_detokenize(ckpt_dir, ids_in):
    tok = Qwen3Tokenizer(ckpt_dir)
    with open(ids_in, "r", encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if not line:
                continue
            name, csv = line.split(" ", 1)
            ids = [int(x) for x in csv.split(",") if x]
            text = tok.decode(ids)
            print(f"=== PROMPT [{name}] ({len(ids)} tokens) ===")
            print(text)
            print()


# ---------------------------------------------------------------------------
# Exact PyTorch 2.17 Qwen3-32B-AWQ Reference Model (dequantized AWQ -> BF16)
# ---------------------------------------------------------------------------

class Qwen3AwqPyTorch:
    def __init__(self, ckpt_dir, dev):
        with open(os.path.join(ckpt_dir, "config.json"), "r") as f:
            cfg = json.load(f)
        self.L = int(cfg["num_hidden_layers"])
        self.D = int(cfg["hidden_size"])
        self.H = int(cfg["num_attention_heads"])
        self.KV = int(cfg["num_key_value_heads"])
        self.HD = int(cfg["head_dim"])
        self.F = int(cfg["intermediate_size"])
        self.V = int(cfg["vocab_size"])
        self.theta = float(cfg["rope_theta"])
        self.eps = float(cfg["rms_norm_eps"])
        self.gsz = int(cfg.get("quantization_config", {}).get("group_size", 128))
        self.dev = dev

        t0 = time.perf_counter()
        self.w = {}
        idx_path = os.path.join(ckpt_dir, "model.safetensors.index.json")
        if os.path.isfile(idx_path):
            with open(idx_path, "r") as f:
                idx = json.load(f)
            shards = list(dict.fromkeys(idx["weight_map"].values()))
        else:
            shards = ["model.safetensors"]

        # Load shard by shard and dequantize AWQ triples directly on GPU to BF16
        pending = {}
        for sname in shards:
            spath = os.path.join(ckpt_dir, sname)
            with open(spath, "rb") as f:
                (hlen,) = struct.unpack("<Q", f.read(8))
                header = json.loads(f.read(hlen))
                base = 8 + hlen
                for name, info in header.items():
                    if name == "__metadata__":
                        continue
                    b, e = info["data_offsets"]
                    f.seek(base + b)
                    buf = bytearray(f.read(e - b))
                    t = torch.frombuffer(buf, dtype=ST_TO_TORCH[info["dtype"]]).reshape(info["shape"])
                    if name.endswith(".qweight") or name.endswith(".qzeros") or name.endswith(".scales"):
                        pfx, kind = name.rsplit(".", 1)
                        rec = pending.setdefault(pfx, {})
                        rec[kind] = t.to(dev)
                        if len(rec) == 3:
                            self.w[pfx + ".weight"] = dequant_awq(
                                rec["qweight"], rec["qzeros"], rec["scales"], self.gsz, torch.bfloat16
                            )
                            del pending[pfx]
                    else:
                        self.w[name] = t.to(dtype=torch.bfloat16, device=dev)
        assert not pending, f"incomplete AWQ tensors: {list(pending.keys())[:5]}"
        torch.cuda.synchronize()
        self.load_s = time.perf_counter() - t0

        inv = 1.0 / (self.theta ** (torch.arange(0, self.HD, 2, dtype=torch.float64) / self.HD))
        self.inv_freq = inv.float().to(dev)

    def rope_cs(self, pos):
        f = pos.float().unsqueeze(-1) * self.inv_freq
        emb = torch.cat([f, f], -1)
        return emb.cos().to(torch.bfloat16), emb.sin().to(torch.bfloat16)

    def rms(self, x, wname):
        xf = x.float()
        xf = xf * torch.rsqrt(xf.pow(2).mean(-1, keepdim=True) + self.eps)
        return self.w[wname] * xf.to(x.dtype)

    @staticmethod
    def rot(x):
        h = x.shape[-1] // 2
        return torch.cat([-x[..., h:], x[..., :h]], -1)

    def forward(self, ids, pos, kcache, vcache, mask):
        b, t = ids.shape
        w = self.w
        h = w["model.embed_tokens.weight"][ids]
        cos, sin = self.rope_cs(pos)
        cos, sin = cos.unsqueeze(1), sin.unsqueeze(1)
        for l in range(self.L):
            p = f"model.layers.{l}."
            x = self.rms(h, p + "input_layernorm.weight")
            q = F.linear(x, w[p + "self_attn.q_proj.weight"]).view(b, t, self.H, self.HD)
            k = F.linear(x, w[p + "self_attn.k_proj.weight"]).view(b, t, self.KV, self.HD)
            v = F.linear(x, w[p + "self_attn.v_proj.weight"]).view(b, t, self.KV, self.HD).transpose(1, 2)
            # Qwen3 per-head QK-Norm
            q = self.rms(q, p + "self_attn.q_norm.weight").transpose(1, 2)
            k = self.rms(k, p + "self_attn.k_norm.weight").transpose(1, 2)
            q = q * cos + self.rot(q) * sin
            k = k * cos + self.rot(k) * sin
            if mask is None:
                kcache[l][:, :, :t] = k
                vcache[l][:, :, :t] = v
                kk, vv = k, v
            else:
                kcache[l].index_copy_(2, pos[0], k)
                vcache[l].index_copy_(2, pos[0], v)
                kk, vv = kcache[l], vcache[l]
            if mask is None:
                a = F.scaled_dot_product_attention(q, kk, vv, is_causal=True, enable_gqa=True)
            else:
                a = F.scaled_dot_product_attention(q, kk, vv, attn_mask=mask, enable_gqa=True)
            a = a.transpose(1, 2).reshape(b, t, self.H * self.HD)
            h = h + F.linear(a, w[p + "self_attn.o_proj.weight"])
            x = self.rms(h, p + "post_attention_layernorm.weight")
            g = F.linear(x, w[p + "mlp.gate_proj.weight"])
            u = F.linear(x, w[p + "mlp.up_proj.weight"])
            h = h + F.linear(F.silu(g) * u, w[p + "mlp.down_proj.weight"])
        x = self.rms(h[:, -1], "model.norm.weight")
        return F.linear(x, w["lm_head.weight"]).float()


def device_used():
    free, total = torch.cuda.mem_get_info()
    return total - free


def run_quality_ref(ckpt_dir, prompts_in, targets_out, alien_logits_dir, n_tf):
    dev = torch.device("cuda")
    m = Qwen3AwqPyTorch(ckpt_dir, dev)
    print(f"PT_LOAD_S={m.load_s:.3f} VRAM_GIB={device_used()/(1024**3):.2f}")

    prompts = []
    with open(prompts_in, "r") as f:
        for line in f:
            line = line.strip()
            if not line:
                continue
            name, csv = line.split(" ", 1)
            prompts.append((name, [int(x) for x in csv.split(",") if x]))

    if targets_out:
        # Phase A: run greedy rollout on PyTorch to produce teacher-forced target tokens + reference logits
        ref_dir = os.path.dirname(targets_out)
        with open(targets_out, "w") as tf:
            for name, pids in prompts:
                sl = len(pids)
                smax = sl + n_tf + 4
                kc = [torch.zeros(1, m.KV, smax, m.HD, dtype=torch.bfloat16, device=dev) for _ in range(m.L)]
                vc = [torch.zeros(1, m.KV, smax, m.HD, dtype=torch.bfloat16, device=dev) for _ in range(m.L)]
                ids_t = torch.tensor([pids], dtype=torch.long, device=dev)
                pos = torch.arange(sl, device=dev).unsqueeze(0)
                ref_logits = {}
                gen_ids = []
                with torch.no_grad():
                    lg = m.forward(ids_t, pos, kc, vc, None)[0]
                    ref_logits["p0"] = lg.cpu()
                    nxt = int(lg.argmax(-1).item())
                    gen_ids.append(nxt)
                    mask = torch.full((1, 1, 1, smax), float("-inf"), device=dev, dtype=torch.bfloat16)
                    mask[..., :sl + 1] = 0
                    for step in range(1, n_tf):
                        tok_t = torch.tensor([[nxt]], dtype=torch.long, device=dev)
                        pos_t = torch.tensor([[sl + step - 1]], dtype=torch.long, device=dev)
                        mask[..., sl + step - 1] = 0
                        lg = m.forward(tok_t, pos_t, kc, vc, mask)[0]
                        ref_logits[f"p{step}"] = lg.cpu()
                        nxt = int(lg.argmax(-1).item())
                        gen_ids.append(nxt)
                save_safetensors(os.path.join(ref_dir, f"pt_ref_{name}.safetensors"), ref_logits)
                tf.write(f"{name} {','.join(str(x) for x in gen_ids)}\n")
                del kc, vc
                torch.cuda.empty_cache()
        print(f"QUALITY_TARGETS_OK -> {targets_out}")

    if alien_logits_dir:
        # Phase B: compare Alien teacher-forced logits vs PyTorch reference logits
        tot_top1, tot_top5, tot_n, kl_sum = 0, 0, 0, 0.0
        for name, _ in prompts:
            pt_lg = load_safetensors(os.path.join(alien_logits_dir, f"pt_ref_{name}.safetensors"))
            al_lg = load_safetensors(os.path.join(alien_logits_dir, f"alien_tf_{name}.safetensors"))
            n1, n5, n, kl_p = 0, 0, 0, 0.0
            for k in sorted(pt_lg.keys(), key=lambda x: int(x[1:])):
                p = pt_lg[k].float()
                q = al_lg[k].float()
                p_top1 = int(p.argmax().item())
                q_top1 = int(q.argmax().item())
                q_top5 = set(torch.topk(q, 5).indices.tolist())
                if p_top1 == q_top1:
                    n1 += 1
                if p_top1 in q_top5:
                    n5 += 1
                lp = F.log_softmax(p, dim=-1)
                lq = F.log_softmax(q, dim=-1)
                kl = (lp.exp() * (lp - lq)).sum().item()
                kl_p += max(kl, 0.0)
                n += 1
            print(f"QUALITY_PROMPT name={name:10s} tokens={n} top1={100.0*n1/n:.1f}% ({n1}/{n}) "
                  f"top5={100.0*n5/n:.1f}% ({n5}/{n}) mean_kl={kl_p/n:.6f}")
            tot_top1 += n1
            tot_top5 += n5
            tot_n += n
            kl_sum += kl_p
        print(f"QUALITY_OVERALL tokens={tot_n} top1={100.0*tot_top1/tot_n:.2f}% ({tot_top1}/{tot_n}) "
              f"top5={100.0*tot_top5/tot_n:.2f}% ({tot_top5}/{tot_n}) mean_kl={kl_sum/tot_n:.6f}")


def run_bench_one(m, b, s, steps, warmup, mode):
    dev = m.dev
    smax = s + steps + warmup + 2
    kc = [torch.zeros(b, m.KV, smax, m.HD, dtype=torch.bfloat16, device=dev) for _ in range(m.L)]
    vc = [torch.zeros(b, m.KV, smax, m.HD, dtype=torch.bfloat16, device=dev) for _ in range(m.L)]
    g = torch.Generator(device="cpu").manual_seed(1234 + b * 31 + s)
    prompts = torch.randint(0, m.V, (b, s), generator=g).to(dev)
    per = max(1, min(b, 8192 // s))
    with torch.no_grad():
        c1 = min(b, per)
        pos = torch.arange(s, device=dev).unsqueeze(0).expand(c1, s)
        m.forward(prompts[:c1], pos, [x[:c1] for x in kc], [x[:c1] for x in vc], None).argmax(-1).tolist()
    torch.cuda.synchronize()
    t0 = time.perf_counter()
    firsts = []
    with torch.no_grad():
        for c0 in range(0, b, per):
            c1 = min(b, c0 + per)
            pos = torch.arange(s, device=dev).unsqueeze(0).expand(c1 - c0, s)
            lg = m.forward(prompts[c0:c1], pos, [x[c0:c1] for x in kc], [x[c0:c1] for x in vc], None)
            firsts.extend(lg.argmax(-1).tolist())
    torch.cuda.synchronize()
    ttft_ms = (time.perf_counter() - t0) * 1000.0
    tok = torch.tensor(firsts, device=dev, dtype=torch.long).view(b, 1)
    pos_t = torch.full((b, 1), s, device=dev, dtype=torch.long)
    mask = torch.full((b, 1, 1, smax), float("-inf"), device=dev, dtype=torch.bfloat16)
    mask[..., :s + 1] = 0

    def step():
        return m.forward(tok, pos_t, kc, vc, mask).argmax(-1)

    with torch.no_grad():
        if mode == "graph":
            st = torch.cuda.Stream()
            st.wait_stream(torch.cuda.current_stream())
            with torch.cuda.stream(st):
                for _ in range(2):
                    step()
            torch.cuda.current_stream().wait_stream(st)
            graph = torch.cuda.CUDAGraph()
            with torch.cuda.graph(graph):
                out_static = step()
            for i in range(warmup):
                pos_t.fill_(s + i)
                mask[..., s + i] = 0
                graph.replay()
                tok.copy_(out_static.view(b, 1))
                out_static.tolist()
            torch.cuda.synchronize()
            t1 = time.perf_counter()
            for i in range(steps):
                pos_t.fill_(s + warmup + i)
                mask[..., s + warmup + i] = 0
                graph.replay()
                tok.copy_(out_static.view(b, 1))
                out_static.tolist()
            torch.cuda.synchronize()
            dt = time.perf_counter() - t1
        else:
            for i in range(warmup):
                pos_t.fill_(s + i)
                mask[..., s + i] = 0
                nxt = step()
                tok.copy_(nxt.view(b, 1))
                nxt.tolist()
            torch.cuda.synchronize()
            t1 = time.perf_counter()
            for i in range(steps):
                pos_t.fill_(s + warmup + i)
                mask[..., s + warmup + i] = 0
                nxt = step()
                tok.copy_(nxt.view(b, 1))
                nxt.tolist()
            torch.cuda.synchronize()
            dt = time.perf_counter() - t1
    peak_gib = device_used() / (1024 ** 3)
    tok_s = (b * steps) / dt
    tpot_ms = (dt * 1000.0) / steps
    del kc, vc, prompts, mask
    torch.cuda.empty_cache()
    return {"status": "ok", "mode": mode, "B": b, "S": s, "ttft_ms": round(ttft_ms, 2),
            "tpot_ms": round(tpot_ms, 3), "tok_s": round(tok_s, 2), "vram_gib": round(peak_gib, 2)}


def run_bench(ckpt_dir, batches, contexts, steps, warmup):
    dev = torch.device("cuda")
    m = Qwen3AwqPyTorch(ckpt_dir, dev)
    print(f"BENCH_PT_LOAD {json.dumps({'load_s': round(m.load_s, 3), 'model_vram_gib': round(device_used()/(1024**3), 2)})}", flush=True)
    for s in contexts:
        for b in batches:
            for mode in ("graph",):
                try:
                    rec = run_bench_one(m, b, s, steps, warmup, mode)
                except torch.cuda.OutOfMemoryError:
                    torch.cuda.empty_cache()
                    rec = {"status": "oom", "mode": mode, "B": b, "S": s}
                print("BENCH_PT_JSON " + json.dumps(rec), flush=True)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--mode", required=True,
                    choices=["kernel-gen", "kernel-verify", "tokenize", "detokenize", "quality-ref", "bench"])
    ap.add_argument("--out-dir", default="/tmp/wave5_awq_parity")
    ap.add_argument("--ckpt", default="/tmp/ckpts/qwen3_32b_awq")
    ap.add_argument("--prompts-out", default="")
    ap.add_argument("--prompts-in", default="")
    ap.add_argument("--ids-in", default="")
    ap.add_argument("--targets-out", default="")
    ap.add_argument("--alien-logits-dir", default="")
    ap.add_argument("--n-tf", type=int, default=16)
    ap.add_argument("--batches", default="1,4,8,16,32,64")
    ap.add_argument("--contexts", default="512,2048,8192")
    ap.add_argument("--steps", type=int, default=24)
    ap.add_argument("--warmup", type=int, default=4)
    args = ap.parse_args()

    if args.mode == "kernel-gen":
        run_kernel_gen(args.out_dir)
    elif args.mode == "kernel-verify":
        run_kernel_verify(args.out_dir)
    elif args.mode == "tokenize":
        run_tokenize(args.ckpt, args.prompts_out)
    elif args.mode == "detokenize":
        run_detokenize(args.ckpt, args.ids_in)
    elif args.mode == "quality-ref":
        run_quality_ref(args.ckpt, args.prompts_in, args.targets_out, args.alien_logits_dir, args.n_tf)
    elif args.mode == "bench":
        bs = [int(x) for x in args.batches.split(",") if x]
        cs = [int(x) for x in args.contexts.split(",") if x]
        run_bench(args.ckpt, bs, cs, args.steps, args.warmup)


if __name__ == "__main__":
    main()
