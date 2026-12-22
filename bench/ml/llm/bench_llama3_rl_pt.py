#!/usr/bin/env python3
"""Real 32-layer Llama-3.1-8B-Instruct DPO + GRPO corpus prep and PyTorch 2.17 RL benchmark suite.

Modes:
  prep-all --ckpt-dir DIR --out-dir DIR
      Creates deterministic, real-tokenized Llama-3.1-8B-Instruct datasets:
        1. DPO preference pairs (chosen vs rejected, prompt-masked -100, exact equal length)
        2. Online verifiable GRPO arithmetic+checksum reasoning tasks (6 train + 4 held-out eval,
           equal prompt token length plen=64 so batched shared-prefix rollouts need zero padding)
        3. Compact flat vocab table (vocab_table.txt) for zero-subprocess in-process Alien decoding.

  decode-csv --ckpt-dir DIR --ids-csv FILE --label NAME
      Decodes generated token IDs using tokenizer.json.

  pt-bench-grpo --ckpt-dir DIR --mode bf16|w4 --prompts P --group G --plen PL --gen GN [--warmup 1] [--steps 3]
      Benchmarks end-to-end PyTorch 2.17 (TF32 off) GRPO step on real 32L Llama-3.1-8B-Instruct:
      KV-cached batched shared-prefix rollout generation + zero-copy ref logprobs + fused GRPO
      fwd/bwd (gradient checkpointing) + fused AdamW, reporting exact ms breakdown & peak VRAM.

  pt-bench-dpo --ckpt-dir DIR --mode bf16|w4 --pairs P --seq S [--warmup 1] [--steps 3]
      Benchmarks end-to-end PyTorch 2.17 (TF32 off) DPO step on real 32L Llama-3.1-8B-Instruct.
"""

import argparse
import json
import math
from pathlib import Path
import statistics
import struct
import sys
import time

import numpy as np
import torch
from torch import nn
from torch.nn import functional as F
from torch.utils.checkpoint import checkpoint

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "llama3"))
from llama3_tokenize import Tok  # noqa: E402

RANK = 16
GROUP = 128
ALPHA = 2.0
EPS = 1e-5
DPO_BETA = 0.1
GRPO_CLIP = 0.2
GRPO_KL = 0.04

# 4 DPO preference pairs: crisp structured expert specification (chosen) vs verbose/wrong rambling (rejected).
DPO_PAIRS = [
    (
        "Explain how zero-copy reference log-probabilities work in QLoRA RL post-training.",
        "In QLoRA RL post-training, the frozen W4A16 base weights are identical to the reference policy. "
        "By bypassing the low-rank LoRA adapters (setting alpha=0), we compute exact reference log-probabilities "
        "directly on the same 5.41 GiB base weights with zero second model copy and zero IPC sync overhead.",
        "Actually, you always need to run two separate GPU servers and duplicate the full 16 GB FP16 weights "
        "across Ray workers using NCCL broadcasts after every single step, because LoRA weights permanently "
        "overwrite the quantized base matrices and cannot be bypassed during forward evaluation.",
    ),
    (
        "What is the Schulman k3 KL divergence estimator used in GRPO?",
        "The Schulman k3 estimator is KL(pi || pi_ref) = exp(log pi_ref - log pi) - (log pi_ref - log pi) - 1. "
        "It is guaranteed non-negative everywhere, equals zero when pi equals pi_ref, and provides a low-variance "
        "unbiased gradient regularizing the policy toward the frozen reference distribution.",
        "The Schulman estimator simply subtracts the raw logits of two models and squares the difference without "
        "taking exponentials or logarithms, which often produces negative divergence penalties and ignores the "
        "reference policy probabilities completely.",
    ),
    (
        "Why does GRPO compute group-relative advantages instead of training a separate critic network?",
        "GRPO samples G completions per prompt from the current policy, scores them with a verifiable reward, "
        "and normalizes A_i = (r_i - mean(r)) / (std(r) + 1e-6) within each group. Eliminating the value critic "
        "cuts memory by roughly half and avoids critic warmup instability.",
        "GRPO actually requires three separate 8B value networks trained with TD-lambda bootstrapping on human "
        "labels, and never compares multiple completions for the same prompt because normalization destroys the "
        "reward signal.",
    ),
    (
        "How does shared-prefix KV caching accelerate batched GRPO rollouts?",
        "For each prompt of length L, prefill runs once instead of G times, producing a single KV prefix that is "
        "broadcast across all G rollout slots. All G rollouts then decode concurrently in one batched CUDA Graph "
        "loop, amortizing W4 weight reads across the entire group.",
        "Shared-prefix KV caching disables attention masking and forces every rollout to generate identical greedy "
        "tokens one sequence at a time on the CPU, which makes group sampling slower than independent prefill.",
    ),
]

# Verifiable GRPO tasks: 2-digit operands so every prompt has identical token length!
# Formula: RES = A * B + C, CHK = RES % 100 (exact 2-digit decimal checksum).
GRPO_TRAIN_PROBLEMS = [
    (13, 17, 29),
    (19, 14, 33),
    (23, 11, 47),
    (16, 18, 25),
    (21, 15, 38),
    (27, 12, 19),
]

GRPO_EVAL_PROBLEMS = [
    (14, 22, 31),
    (18, 19, 27),
    (24, 13, 45),
    (15, 26, 17),
]

GRPO_PROMPT_TMPL = (
    "Solve A*B+C and compute checksum=(result mod 100). "
    "Reply ONLY in exact format: <think>brief steps</think><answer>RESULT|CHK=CHECKSUM</answer>\n"
    "Problem: A={a}, B={b}, C={c}"
)


def load_safetensors_raw(path: Path):
    data = path.read_bytes()
    hlen = struct.unpack("<Q", data[:8])[0]
    header = json.loads(data[8 : 8 + hlen].decode("utf-8"))
    base = 8 + hlen
    out = {}
    for name, info in header.items():
        if name == "__metadata__":
            continue
        dt = info["dtype"]
        shape = tuple(info["shape"])
        s0, s1 = info["data_offsets"]
        raw = data[base + s0 : base + s1]
        if dt == "F32":
            out[name] = torch.from_numpy(np.frombuffer(raw, dtype=np.float32).copy()).view(shape)
        elif dt == "BF16":
            out[name] = torch.from_numpy(np.frombuffer(raw, dtype=np.uint16).copy()).view(torch.bfloat16).view(shape)
    return out


class ShardedCkpt:
    def __init__(self, ckpt_dir: Path):
        self.ckpt_dir = ckpt_dir
        idx = json.loads((ckpt_dir / "model.safetensors.index.json").read_text())
        self.wmap = idx["weight_map"]
        self.cache = {}

    def get(self, name: str) -> torch.Tensor:
        shard = self.wmap[name]
        if shard not in self.cache:
            self.cache.clear()
            self.cache[shard] = load_safetensors_raw(self.ckpt_dir / shard)
        return self.cache[shard][name]


def llama31_rope_tables(max_pos, cfg):
    dh = cfg["hidden_size"] // cfg["num_attention_heads"]
    half = dh // 2
    theta = float(cfg["rope_theta"])
    rs = cfg.get("rope_scaling")
    idx = np.arange(0, half, dtype=np.float64)
    base_f = theta ** (-2.0 * idx / dh)
    if rs and rs.get("rope_type") == "llama3":
        factor = float(rs["factor"])
        low_f = float(rs["low_freq_factor"])
        high_f = float(rs["high_freq_factor"])
        orig = float(rs["original_max_position_embeddings"])
        wl = 2.0 * math.pi / base_f
        inv_f = np.empty_like(base_f)
        for j in range(half):
            if wl[j] > orig / low_f:
                inv_f[j] = base_f[j] / factor
            elif wl[j] < orig / high_f:
                inv_f[j] = base_f[j]
            else:
                sm = (orig / wl[j] - low_f) / (high_f - low_f)
                inv_f[j] = (1.0 - sm) * (base_f[j] / factor) + sm * base_f[j]
    else:
        inv_f = base_f
    angles = np.arange(max_pos, dtype=np.float64)[:, None] * inv_f[None, :]
    return torch.from_numpy(np.cos(angles).astype(np.float32)), torch.from_numpy(np.sin(angles).astype(np.float32))


def quant_w4_sym_gpu(w_bf16: torch.Tensor, group: int = GROUP):
    w = w_bf16.cuda().float()
    n, k = w.shape
    wg = w.view(n, k // group, group)
    scales = wg.abs().amax(dim=-1) / 7.0
    inv_s = torch.where(scales > 0, 1.0 / scales, torch.zeros_like(scales))
    q = torch.round(wg * inv_s.unsqueeze(-1)).clamp_(-8.0, 7.0).to(torch.int32) + 8
    shifts = torch.arange(0, 32, 4, device="cuda", dtype=torch.int32)
    packed = (q.view(n, k // 8, 8) << shifts).sum(dim=-1, dtype=torch.int32)
    return packed.contiguous(), scales.contiguous()


def dequant_w4(packed, scales, shifts, dtype):
    n, words = packed.shape
    k = words * 8
    codes = packed[..., None].bitwise_right_shift(shifts).bitwise_and(15).sub(8).view(n, k)
    scale_k = scales.repeat_interleave(GROUP, dim=1)[:, :k]
    return (codes.float() * scale_k).to(dtype)


class DequantLinear(torch.autograd.Function):
    @staticmethod
    def forward(ctx, x, packed, scales, shifts):
        ctx.save_for_backward(packed, scales, shifts)
        return F.linear(x, dequant_w4(packed, scales, shifts, x.dtype))

    @staticmethod
    def backward(ctx, dy):
        packed, scales, shifts = ctx.saved_tensors
        return dy @ dequant_w4(packed, scales, shifts, dy.dtype), None, None, None


class RealProj(nn.Module):
    def __init__(self, w_bf16, mode, shifts):
        super().__init__()
        n, k = w_bf16.shape
        self.mode = mode
        if mode == "w4":
            packed, scales = quant_w4_sym_gpu(w_bf16)
            self.register_buffer("packed", packed)
            self.register_buffer("scales", scales)
            self.shifts = shifts
        else:
            self.register_buffer("dense", w_bf16.cuda().to(torch.bfloat16).contiguous())
        self.a = nn.Parameter(torch.randn((RANK, k), device="cuda", dtype=torch.float32) * (1.0 / math.sqrt(k)))
        self.b = nn.Parameter(torch.zeros((n, RANK), device="cuda", dtype=torch.float32))

    def forward(self, x, bypass_lora=False):
        if self.mode == "w4":
            base = DequantLinear.apply(x, self.packed, self.scales, self.shifts)
        else:
            base = F.linear(x, self.dense)
        if bypass_lora:
            return base
        h = F.linear(x, self.a.to(x.dtype))
        return (base.float() + ALPHA * F.linear(h, self.b.to(x.dtype)).float()).to(x.dtype)


def rms_norm(x, w):
    f = x.float()
    return (f * (f.square().mean(dim=-1, keepdim=True) + EPS).rsqrt() * w.float()).to(x.dtype)


def apply_rope(x, cos, sin):
    a, b = x.float().chunk(2, dim=-1)
    return torch.cat((a * cos - b * sin, a * sin + b * cos), dim=-1).to(x.dtype)


class RealBlock(nn.Module):
    def __init__(self, ckpt: ShardedCkpt, l: int, cfg, mode: str, shifts):
        super().__init__()
        self.heads = cfg["num_attention_heads"]
        self.kv_heads = cfg["num_key_value_heads"]
        self.dh = cfg["hidden_size"] // self.heads
        pfx = f"model.layers.{l}"
        self.register_buffer("attn_norm", ckpt.get(f"{pfx}.input_layernorm.weight").cuda().to(torch.bfloat16))
        self.register_buffer("ffn_norm", ckpt.get(f"{pfx}.post_attention_layernorm.weight").cuda().to(torch.bfloat16))
        for sub in (
            "self_attn.q_proj",
            "self_attn.k_proj",
            "self_attn.v_proj",
            "self_attn.o_proj",
            "mlp.gate_proj",
            "mlp.up_proj",
            "mlp.down_proj",
        ):
            setattr(self, sub.replace(".", "_"), RealProj(ckpt.get(f"{pfx}.{sub}.weight"), mode, shifts))

    def forward(self, x, cos, sin, bypass_lora=False):
        z1 = rms_norm(x, self.attn_norm)
        q = apply_rope(self.self_attn_q_proj(z1, bypass_lora).unflatten(-1, (self.heads, self.dh)).transpose(1, 2), cos, sin)
        k = apply_rope(self.self_attn_k_proj(z1, bypass_lora).unflatten(-1, (self.kv_heads, self.dh)).transpose(1, 2), cos, sin)
        v = self.self_attn_v_proj(z1, bypass_lora).unflatten(-1, (self.kv_heads, self.dh)).transpose(1, 2)
        attn = F.scaled_dot_product_attention(q, k, v, is_causal=True, enable_gqa=True)
        x = x + self.self_attn_o_proj(attn.transpose(1, 2).flatten(2), bypass_lora)
        z2 = rms_norm(x, self.ffn_norm)
        act = (F.silu(self.mlp_gate_proj(z2, bypass_lora).float()) * self.mlp_up_proj(z2, bypass_lora).float()).to(z2.dtype)
        return x + self.mlp_down_proj(act, bypass_lora)

    def decode_step(self, x, cos_pos, sin_pos, kcache, vcache, pos):
        z1 = rms_norm(x, self.attn_norm)
        q = apply_rope(self.self_attn_q_proj(z1).unflatten(-1, (self.heads, self.dh)).transpose(1, 2), cos_pos, sin_pos)
        k = apply_rope(self.self_attn_k_proj(z1).unflatten(-1, (self.kv_heads, self.dh)).transpose(1, 2), cos_pos, sin_pos)
        v = self.self_attn_v_proj(z1).unflatten(-1, (self.kv_heads, self.dh)).transpose(1, 2)
        kcache[:, :, pos : pos + 1, :] = k
        vcache[:, :, pos : pos + 1, :] = v
        attn = F.scaled_dot_product_attention(
            q, kcache[:, :, : pos + 1, :], vcache[:, :, : pos + 1, :], is_causal=False, enable_gqa=True
        )
        x = x + self.self_attn_o_proj(attn.transpose(1, 2).flatten(2))
        z2 = rms_norm(x, self.ffn_norm)
        act = (F.silu(self.mlp_gate_proj(z2).float()) * self.mlp_up_proj(z2).float()).to(z2.dtype)
        return x + self.mlp_down_proj(act)


class RealLlama8B(nn.Module):
    def __init__(self, ckpt_dir: Path, mode: str, max_pos: int):
        super().__init__()
        self.cfg = json.loads((ckpt_dir / "config.json").read_text())
        ckpt = ShardedCkpt(ckpt_dir)
        shifts = torch.arange(0, 32, 4, device="cuda", dtype=torch.int32)
        self.register_buffer("embed", ckpt.get("model.embed_tokens.weight").cuda().to(torch.bfloat16))
        self.register_buffer("final_norm", ckpt.get("model.norm.weight").cuda().to(torch.bfloat16))
        self.register_buffer("lm_head", ckpt.get("lm_head.weight").cuda().to(torch.bfloat16))
        cos, sin = llama31_rope_tables(max_pos, self.cfg)
        self.register_buffer("cos", cos.cuda())
        self.register_buffer("sin", sin.cuda())
        self.layers = nn.ModuleList([RealBlock(ckpt, l, self.cfg, mode, shifts) for l in range(self.cfg["num_hidden_layers"])])

    def forward_logprobs(self, tokens, targets, bypass_lora=False, use_ckpt=True):
        seq = tokens.shape[1]
        cos, sin = self.cos[:seq], self.sin[:seq]
        x = F.embedding(tokens, self.embed)
        for blk in self.layers:
            if use_ckpt and not bypass_lora:
                x = checkpoint(blk, x, cos, sin, False, use_reentrant=False)
            else:
                x = blk(x, cos, sin, bypass_lora)
        z = rms_norm(x, self.final_norm)
        # Chunked LM head logprobs (chunk=1024 tokens) for fair low-VRAM comparison.
        b, s, d = z.shape
        zf = z.reshape(b * s, d)
        tf = targets.reshape(b * s)
        out = []
        chunk = 1024
        for off in range(0, b * s, chunk):
            zc = zf[off : off + chunk]
            tc = tf[off : off + chunk]
            logits = F.linear(zc, self.lm_head)
            logp = F.log_softmax(logits.float(), dim=-1)
            valid = tc != -100
            safe_t = torch.where(valid, tc, torch.zeros_like(tc))
            lp = logp.gather(-1, safe_t.unsqueeze(-1)).squeeze(-1)
            out.append(torch.where(valid, lp, torch.zeros_like(lp)))
        return torch.cat(out, dim=0).view(b, s)

    @torch.no_grad()
    def rollout_generate(self, prompts, g_size, max_new, temp=0.8, top_p=0.95):
        p_batch, plen = prompts.shape
        b_gen = p_batch * g_size
        mseq = plen + max_new
        hkv = self.cfg["num_key_value_heads"]
        dh = self.cfg["hidden_size"] // self.cfg["num_attention_heads"]
        kcs = [torch.empty((b_gen, hkv, mseq, dh), device="cuda", dtype=torch.bfloat16) for _ in self.layers]
        vcs = [torch.empty((b_gen, hkv, mseq, dh), device="cuda", dtype=torch.bfloat16) for _ in self.layers]
        # Shared-prefix prefill over unique prompts P, then broadcast to P*G.
        cos_p, sin_p = self.cos[:plen], self.sin[:plen]
        x = F.embedding(prompts, self.embed)
        for l, blk in enumerate(self.layers):
            z1 = rms_norm(x, blk.attn_norm)
            q = apply_rope(blk.self_attn_q_proj(z1).unflatten(-1, (blk.heads, dh)).transpose(1, 2), cos_p, sin_p)
            k = apply_rope(blk.self_attn_k_proj(z1).unflatten(-1, (hkv, dh)).transpose(1, 2), cos_p, sin_p)
            v = blk.self_attn_v_proj(z1).unflatten(-1, (hkv, dh)).transpose(1, 2)
            kcs[l][:, :, :plen, :] = k.repeat_interleave(g_size, dim=0)
            vcs[l][:, :, :plen, :] = v.repeat_interleave(g_size, dim=0)
            attn = F.scaled_dot_product_attention(q, k, v, is_causal=True, enable_gqa=True)
            x = x + blk.self_attn_o_proj(attn.transpose(1, 2).flatten(2))
            z2 = rms_norm(x, blk.ffn_norm)
            act = (F.silu(blk.mlp_gate_proj(z2).float()) * blk.mlp_up_proj(z2).float()).to(z2.dtype)
            x = x + blk.mlp_down_proj(act)
        x_cur = x[:, -1:, :].repeat_interleave(g_size, dim=0)
        gens = []
        for t in range(max_new):
            logits = F.linear(rms_norm(x_cur[:, 0, :], self.final_norm), self.lm_head).float()
            if temp > 0:
                probs = F.softmax(logits / temp, dim=-1)
                sorted_p, sorted_i = torch.sort(probs, descending=True, dim=-1)
                cdf = torch.cumsum(sorted_p, dim=-1)
                mask = (cdf - sorted_p) > top_p
                sorted_p = sorted_p.masked_fill(mask, 0.0)
                sorted_p = sorted_p / sorted_p.sum(dim=-1, keepdim=True)
                idx = torch.multinomial(sorted_p, 1)
                tok = sorted_i.gather(-1, idx)
            else:
                tok = logits.argmax(dim=-1, keepdim=True)
            gens.append(tok)
            if t + 1 < max_new:
                pos = plen + t
                cos_t = self.cos[pos : pos + 1]
                sin_t = self.sin[pos : pos + 1]
                x_cur = F.embedding(tok, self.embed)
                for l, blk in enumerate(self.layers):
                    x_cur = blk.decode_step(x_cur, cos_t, sin_t, kcs[l], vcs[l], pos)
        return torch.cat(gens, dim=1)


def prep_all(ckpt_dir: Path, out_dir: Path):
    out_dir.mkdir(parents=True, exist_ok=True)
    tok = Tok(str(ckpt_dir / "tokenizer.json"))
    eot = tok.special["<|eot_id|>"]
    pad = tok.special.get("<|end_of_text|>", 128001)

    # 1. DPO pairs (exact seq=128, prompt-masked targets=-100).
    dpo_seq = 128
    dpo_tok_rows, dpo_tgt_rows, dpo_eval_prompts = [], [], []
    for prompt, chosen, rejected in DPO_PAIRS:
        p_ids = tok.encode(prompt, chat=True)
        dpo_eval_prompts.append(p_ids)
        for resp in (chosen, rejected):
            r_ids = tok.encode_text(resp) + [eot]
            full = p_ids + r_ids
            toks = (full + [pad] * dpo_seq)[:dpo_seq]
            shifted = full[1:]
            tgts = []
            vstart, vend = len(p_ids) - 1, len(p_ids) - 1 + len(r_ids)
            for i in range(dpo_seq):
                if vstart <= i < vend and i < len(shifted):
                    tgts.append(shifted[i])
                else:
                    tgts.append(-100)
            dpo_tok_rows.append(toks)
            dpo_tgt_rows.append(tgts)
    (out_dir / "dpo_tokens.csv").write_text("\n".join(",".join(map(str, r)) for r in dpo_tok_rows) + "\n")
    (out_dir / "dpo_targets.csv").write_text("\n".join(",".join(map(str, r)) for r in dpo_tgt_rows) + "\n")
    (out_dir / "dpo_eval_prompts.csv").write_text("\n".join(",".join(map(str, r)) for r in dpo_eval_prompts) + "\n")

    # 2. Verifiable GRPO arithmetic+checksum prompts (verify exact equal prompt token length!).
    def encode_probs(probs):
        rows, truths = [], []
        for a, b, c in probs:
            p_ids = tok.encode(GRPO_PROMPT_TMPL.format(a=a, b=b, c=c), chat=True)
            res = a * b + c
            chk = res % 100
            rows.append(p_ids)
            truths.append((a, b, c, res, chk))
        lens = {len(r) for r in rows}
        assert len(lens) == 1, f"GRPO prompt lengths differ: {[len(r) for r in rows]}"
        return rows, truths, next(iter(lens))

    tr_rows, tr_truths, plen_tr = encode_probs(GRPO_TRAIN_PROBLEMS)
    ev_rows, ev_truths, plen_ev = encode_probs(GRPO_EVAL_PROBLEMS)
    assert plen_tr == plen_ev, f"train plen {plen_tr} != eval plen {plen_ev}"
    (out_dir / "grpo_train_prompts.csv").write_text("\n".join(",".join(map(str, r)) for r in tr_rows) + "\n")
    (out_dir / "grpo_train_truth.csv").write_text("\n".join(f"{a},{b},{c},{res},{chk}" for a, b, c, res, chk in tr_truths) + "\n")
    (out_dir / "grpo_eval_prompts.csv").write_text("\n".join(",".join(map(str, r)) for r in ev_rows) + "\n")
    (out_dir / "grpo_eval_truth.csv").write_text("\n".join(f"{a},{b},{c},{res},{chk}" for a, b, c, res, chk in ev_truths) + "\n")

    # 3. Export compact flat vocab file (one escaped string per token id 0..128255) for zero-subprocess Alien decoding.
    vocab_lines = []
    for tid in range(128256):
        s = tok.decode([tid]) if tid in tok.inv else ""
        # Replace newline/CR with spaces so each token is strictly 1 line (preserves all tags/digits/symbols!).
        s = s.replace("\r", "").replace("\n", " ")
        vocab_lines.append(s)
    (out_dir / "vocab_flat.txt").write_text("\n".join(vocab_lines) + "\n", encoding="utf-8")
    print(f"PREP_ALL_OK dpo_pairs={len(DPO_PAIRS)} dpo_seq={dpo_seq} grpo_train={len(tr_rows)} grpo_eval={len(ev_rows)} grpo_plen={plen_tr}")


def decode_csv(ckpt_dir: Path, ids_csv: Path, label: str):
    tok = Tok(str(ckpt_dir / "tokenizer.json"))
    print(f"=== {label} ===")
    for i, line in enumerate(ids_csv.read_text().splitlines()):
        if not line.strip():
            continue
        ids = [int(x) for x in line.strip().split(",")]
        print(f"[{i}] {tok.decode(ids)}")


def bench_grpo(ckpt_dir: Path, mode: str, prompts_n: int, group_g: int, plen: int, gen_n: int, warmup: int, steps: int):
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    torch.cuda.reset_peak_memory_stats()
    seq = plen + gen_n
    b_tot = prompts_n * group_g
    t_load = time.perf_counter()
    model = RealLlama8B(ckpt_dir, mode, max_pos=seq + 8)
    opt = torch.optim.AdamW(model.parameters(), lr=2e-4, betas=(0.9, 0.999), eps=1e-8, weight_decay=0.01, fused=True)
    torch.cuda.synchronize()
    load_ms = (time.perf_counter() - t_load) * 1000.0

    prompts = torch.randint(100, 50000, (prompts_n, plen), device="cuda", dtype=torch.long)
    adv_vals = torch.linspace(-1.2, 1.2, b_tot, device="cuda", dtype=torch.float32).unsqueeze(1).expand(b_tot, seq)

    ro_times, ref_times, pol_times, tot_times = [], [], [], []
    for it in range(warmup + steps):
        if it == warmup:
            torch.cuda.reset_peak_memory_stats()
        torch.cuda.synchronize()
        t0 = time.perf_counter()
        comp = model.rollout_generate(prompts, group_g, gen_n, temp=0.8, top_p=0.95)
        torch.cuda.synchronize()
        t1 = time.perf_counter()

        full = torch.cat([prompts.repeat_interleave(group_g, dim=0), comp], dim=1)
        toks = full[:, :seq]
        tgts = torch.full_like(toks, -100)
        tgts[:, plen - 1 : seq - 1] = full[:, plen:seq]

        with torch.no_grad():
            lp_ref = model.forward_logprobs(toks, tgts, bypass_lora=True, use_ckpt=False)
        torch.cuda.synchronize()
        t2 = time.perf_counter()

        opt.zero_grad(set_to_none=True)
        lp_theta = model.forward_logprobs(toks, tgts, bypass_lora=False, use_ckpt=True)
        valid = (tgts != -100).float()
        nv = valid.sum().clamp_min(1.0)
        lp_old = lp_theta.detach()
        r = torch.exp((lp_theta - lp_old).clamp(-20.0, 20.0))
        rc = torch.clamp(r, 1.0 - GRPO_CLIP, 1.0 + GRPO_CLIP)
        pg = -torch.minimum(r * adv_vals, rc * adv_vals)
        delta = (lp_ref - lp_theta).clamp(-20.0, 20.0)
        kl = torch.exp(delta) - delta - 1.0
        loss = ((pg + GRPO_KL * kl) * valid).sum() / nv
        loss.backward()
        torch.nn.utils.clip_grad_norm_(model.parameters(), 1.0)
        opt.step()
        torch.cuda.synchronize()
        t3 = time.perf_counter()

        if it >= warmup:
            ro_times.append((t1 - t0) * 1000.0)
            ref_times.append((t2 - t1) * 1000.0)
            pol_times.append((t3 - t2) * 1000.0)
            tot_times.append((t3 - t0) * 1000.0)

    ro_ms = statistics.median(ro_times)
    ref_ms = statistics.median(ref_times)
    pol_ms = statistics.median(pol_times)
    tot_ms = statistics.median(tot_times)
    gen_toks = b_tot * gen_n
    tot_toks = b_tot * seq
    peak_gib = torch.cuda.max_memory_allocated() / (1024.0**3)
    print(
        f"PT_GRPO_BENCH mode={mode} P={prompts_n} G={group_g} plen={plen} gen={gen_n} seq={seq} "
        f"load_ms={load_ms:.1f} rollout_ms={ro_ms:.2f} ref_ms={ref_ms:.2f} pol_ms={pol_ms:.2f} "
        f"total_ms={tot_ms:.2f} rollout_tok_s={1000.0 * gen_toks / ro_ms:.1f} "
        f"total_tok_s={1000.0 * tot_toks / tot_ms:.1f} peak_vram_gib={peak_gib:.3f}"
    )


def bench_dpo(ckpt_dir: Path, mode: str, pairs: int, seq: int, warmup: int, steps: int):
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    torch.cuda.reset_peak_memory_stats()
    b_tot = 2 * pairs
    t_load = time.perf_counter()
    model = RealLlama8B(ckpt_dir, mode, max_pos=seq + 8)
    opt = torch.optim.AdamW(model.parameters(), lr=2e-4, betas=(0.9, 0.999), eps=1e-8, weight_decay=0.01, fused=True)
    torch.cuda.synchronize()
    load_ms = (time.perf_counter() - t_load) * 1000.0

    toks = torch.randint(100, 50000, (b_tot, seq), device="cuda", dtype=torch.long)
    tgts = torch.randint(100, 50000, (b_tot, seq), device="cuda", dtype=torch.long)
    tgts[:, : seq // 4] = -100

    ref_times, pol_times, tot_times = [], [], []
    for it in range(warmup + steps):
        if it == warmup:
            torch.cuda.reset_peak_memory_stats()
        torch.cuda.synchronize()
        t0 = time.perf_counter()
        with torch.no_grad():
            lp_ref = model.forward_logprobs(toks, tgts, bypass_lora=True, use_ckpt=False)
        torch.cuda.synchronize()
        t1 = time.perf_counter()
        opt.zero_grad(set_to_none=True)
        lp_theta = model.forward_logprobs(toks, tgts, bypass_lora=False, use_ckpt=True)
        valid = (tgts != -100).float()
        seq_diff = ((lp_theta - lp_ref) * valid).sum(dim=-1)
        margin = DPO_BETA * (seq_diff[0::2] - seq_diff[1::2])
        loss = -F.logsigmoid(margin).mean()
        loss.backward()
        torch.nn.utils.clip_grad_norm_(model.parameters(), 1.0)
        opt.step()
        torch.cuda.synchronize()
        t2 = time.perf_counter()
        if it >= warmup:
            ref_times.append((t1 - t0) * 1000.0)
            pol_times.append((t2 - t1) * 1000.0)
            tot_times.append((t2 - t0) * 1000.0)

    ref_ms = statistics.median(ref_times)
    pol_ms = statistics.median(pol_times)
    tot_ms = statistics.median(tot_times)
    peak_gib = torch.cuda.max_memory_allocated() / (1024.0**3)
    print(
        f"PT_DPO_BENCH mode={mode} pairs={pairs} B={b_tot} S={seq} load_ms={load_ms:.1f} "
        f"ref_ms={ref_ms:.2f} pol_ms={pol_ms:.2f} total_ms={tot_ms:.2f} "
        f"total_tok_s={1000.0 * b_tot * seq / tot_ms:.1f} peak_vram_gib={peak_gib:.3f}"
    )


def main():
    p = argparse.ArgumentParser()
    sub = p.add_subparsers(dest="cmd", required=True)
    sp = sub.add_parser("prep-all")
    sp.add_argument("--ckpt-dir", required=True)
    sp.add_argument("--out-dir", required=True)

    sd = sub.add_parser("decode-csv")
    sd.add_argument("--ckpt-dir", required=True)
    sd.add_argument("--ids-csv", required=True)
    sd.add_argument("--label", default="DECODED")

    sg = sub.add_parser("pt-bench-grpo")
    sg.add_argument("--ckpt-dir", required=True)
    sg.add_argument("--mode", choices=["bf16", "w4"], default="w4")
    sg.add_argument("--prompts", type=int, default=2)
    sg.add_argument("--group", type=int, default=8)
    sg.add_argument("--plen", type=int, default=64)
    sg.add_argument("--gen", type=int, default=64)
    sg.add_argument("--warmup", type=int, default=1)
    sg.add_argument("--steps", type=int, default=3)

    sb = sub.add_parser("pt-bench-dpo")
    sb.add_argument("--ckpt-dir", required=True)
    sb.add_argument("--mode", choices=["bf16", "w4"], default="w4")
    sb.add_argument("--pairs", type=int, default=4)
    sb.add_argument("--seq", type=int, default=256)
    sb.add_argument("--warmup", type=int, default=1)
    sb.add_argument("--steps", type=int, default=3)

    args = p.parse_args()
    if args.cmd == "prep-all":
        prep_all(Path(args.ckpt_dir), Path(args.out_dir))
    elif args.cmd == "decode-csv":
        decode_csv(Path(args.ckpt_dir), Path(args.ids_csv), args.label)
    elif args.cmd == "pt-bench-grpo":
        bench_grpo(Path(args.ckpt_dir), args.mode, args.prompts, args.group, args.plen, args.gen, args.warmup, args.steps)
    elif args.cmd == "pt-bench-dpo":
        bench_dpo(Path(args.ckpt_dir), args.mode, args.pairs, args.seq, args.warmup, args.steps)


if __name__ == "__main__":
    main()
