#!/usr/bin/env python3
"""Real Llama-3.1-8B-Instruct QLoRA corpus prep, PyTorch 2.17 loss parity, and speed/VRAM benchmarks.

Modes:
  prep-corpus --ckpt-dir DIR --out-dir DIR [--seq 128]
      Tokenizes 4 structured Kestrel-9 Telemetry Protocol (K9TP) QA examples into
      train_tokens.csv, train_targets.csv (prompt-masked with -100), and eval_prompts.csv.

  decode-gen --ckpt-dir DIR --ids-csv FILE --label NAME
      Decodes Alien's BEFORE/AFTER token IDs using tokenizer.json and checks exact learned facts.

  pt-finetune --ckpt-dir DIR --batch-dir DIR --step0-adapter FILE --out-dir DIR [--steps 40] [--lr 3e-4]
      Runs PyTorch 2.17 (TF32 disabled) W4A16 QLoRA on the exact same real Llama-3.1-8B-Instruct
      checkpoint, exact same symmetric group-128 W4 quantization, exact same step-0 LoRA weights,
      and exact same K9TP batch, then verifies step-by-step loss curve parity against Alien-ML.

  pt-bench --ckpt-dir DIR --mode bf16-eager|bf16-compile|w4-eager --batch B --seq S [--warmup 2] [--steps 5]
      Benchmarks PyTorch 2.17 on real Llama-3.1-8B-Instruct (ms/step, tok/s, peak VRAM GiB).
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

# Reuse the repo's zero-dependency Llama-3 tokenizer helper.
sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "llama3"))
from llama3_tokenize import Tok  # noqa: E402

RANK = 16
GROUP = 128
ALPHA = 2.0
EPS = 1e-5

K9TP_QA = [
    (
        "What is the default UDP port and frame header magic for the Kestrel-9 Telemetry Protocol (K9TP)?",
        "The Kestrel-9 Telemetry Protocol (K9TP) uses UDP port 47291 with the 4-byte frame header magic 0x4B395450.",
        ["47291", "0x4B395450"],
    ),
    (
        "How does Kestrel-9 (K9TP) compute its packet integrity tag and maximum payload size?",
        "K9TP uses a 64-bit SipHash-2-4 integrity tag with a maximum payload size of 1384 bytes per datagram.",
        ["SipHash-2-4", "1384"],
    ),
    (
        "What is the Kestrel-9 (K9TP) heartbeat timeout and epoch rollover window?",
        "K9TP declares a peer stale after 3750 milliseconds without a heartbeat and rolls its session epoch every 86400 frames.",
        ["3750", "86400"],
    ),
    (
        "Who authored the Kestrel-9 Telemetry Protocol specification and in which city was revision 2.4 ratified?",
        "Revision 2.4 of the Kestrel-9 Telemetry Protocol was authored by Dr. Maren Solberg and ratified in Reykjavik.",
        ["Maren Solberg", "Reykjavik"],
    ),
]


def load_safetensors_raw(path: Path):
    """Minimal zero-dependency safetensors reader supporting F32 and BF16."""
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
            arr = np.frombuffer(raw, dtype=np.float32).copy()
            out[name] = torch.from_numpy(arr).view(shape)
        elif dt == "BF16":
            arr = np.frombuffer(raw, dtype=np.uint16).copy()
            out[name] = torch.from_numpy(arr).view(torch.bfloat16).view(shape)
        else:
            raise ValueError(f"unsupported dtype {dt} for {name}")
    return out


class ShardedCkpt:
    """Lazy shard-cached reader for model.safetensors.index.json."""

    def __init__(self, ckpt_dir: Path):
        self.ckpt_dir = ckpt_dir
        idx = json.loads((ckpt_dir / "model.safetensors.index.json").read_text())
        self.wmap = idx["weight_map"]
        self.cache = {}

    def get(self, name: str) -> torch.Tensor:
        shard = self.wmap[name]
        if shard not in self.cache:
            # Keep only one shard in CPU RAM at a time (~5 GB).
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
    """Exact match to Alien st_quant_w4: scale = amax / 7, q = clamp(rint(w/scale), -8, 7), code = q + 8."""
    w = w_bf16.cuda().float()
    n, k = w.shape
    wg = w.view(n, k // group, group)
    amax = wg.abs().amax(dim=-1)
    scales = amax / 7.0
    inv_s = torch.where(scales > 0, 1.0 / scales, torch.zeros_like(scales))
    q = torch.round(wg * inv_s.unsqueeze(-1)).clamp_(-8.0, 7.0).to(torch.int32) + 8
    # Pack 8 nibbles low-nibble-first into int32 [n, k//8]
    q8 = q.view(n, k // 8, 8)
    shifts = torch.arange(0, 32, 4, device="cuda", dtype=torch.int32)
    packed = (q8 << shifts).sum(dim=-1, dtype=torch.int32)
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
    def __init__(self, w_bf16, mode, shifts, a_init=None, b_init=None):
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
        if a_init is not None:
            self.a = nn.Parameter(a_init.cuda().float().contiguous())
        else:
            self.a = nn.Parameter(torch.randn((RANK, k), device="cuda", dtype=torch.float32) * (1.0 / math.sqrt(k)))
        if b_init is not None:
            self.b = nn.Parameter(b_init.cuda().float().contiguous())
        else:
            self.b = nn.Parameter(torch.zeros((n, RANK), device="cuda", dtype=torch.float32))

    def forward(self, x):
        if self.mode == "w4":
            base = DequantLinear.apply(x, self.packed, self.scales, self.shifts)
        else:
            base = F.linear(x, self.dense)
        h = F.linear(x.float(), self.a)
        return (base.float() + ALPHA * F.linear(h, self.b)).to(x.dtype)


def rms_norm(x, w):
    f = x.float()
    return (f * (f.square().mean(dim=-1, keepdim=True) + EPS).rsqrt() * w.float()).to(x.dtype)


def apply_rope(x, cos, sin):
    a, b = x.float().chunk(2, dim=-1)
    return torch.cat((a * cos - b * sin, a * sin + b * cos), dim=-1).to(x.dtype)


class RealBlock(nn.Module):
    def __init__(self, ckpt: ShardedCkpt, l: int, cfg, mode: str, shifts, step0=None):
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
            w = ckpt.get(f"{pfx}.{sub}.weight")
            a0 = step0[f"base_model.model.{pfx}.{sub}.lora_A.weight"] if step0 else None
            b0 = step0[f"base_model.model.{pfx}.{sub}.lora_B.weight"] if step0 else None
            setattr(self, sub.replace(".", "_"), RealProj(w, mode, shifts, a0, b0))

    def forward(self, x, cos, sin):
        z1 = rms_norm(x, self.attn_norm)
        q = apply_rope(self.self_attn_q_proj(z1).unflatten(-1, (self.heads, self.dh)).transpose(1, 2), cos, sin)
        k = apply_rope(self.self_attn_k_proj(z1).unflatten(-1, (self.kv_heads, self.dh)).transpose(1, 2), cos, sin)
        v = self.self_attn_v_proj(z1).unflatten(-1, (self.kv_heads, self.dh)).transpose(1, 2)
        attn = F.scaled_dot_product_attention(q, k, v, is_causal=True, enable_gqa=True)
        x = x + self.self_attn_o_proj(attn.transpose(1, 2).flatten(2))
        z2 = rms_norm(x, self.ffn_norm)
        act = (F.silu(self.mlp_gate_proj(z2).float()) * self.mlp_up_proj(z2).float()).to(z2.dtype)
        return x + self.mlp_down_proj(act)


class RealLlama8B(nn.Module):
    def __init__(self, ckpt_dir: Path, mode: str, max_pos: int, step0=None):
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
        self.layers = nn.ModuleList(
            RealBlock(ckpt, l, self.cfg, mode, shifts, step0) for l in range(self.cfg["num_hidden_layers"])
        )

    def forward(self, tokens):
        s = tokens.shape[1]
        cos, sin = self.cos[:s], self.sin[:s]
        x = F.embedding(tokens, self.embed)
        for blk in self.layers:
            x = checkpoint(blk, x, cos, sin, use_reentrant=False, preserve_rng_state=False)
        return F.linear(rms_norm(x, self.final_norm), self.lm_head)


def prep_corpus(args):
    ckpt_dir = Path(args.ckpt_dir)
    out_dir = Path(args.out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    tok = Tok(str(ckpt_dir / "tokenizer.json"))
    eot = tok.special["<|eot_id|>"]
    pad = eot
    seq = args.seq

    tok_rows, tgt_rows, prompt_rows = [], [], []
    for q, a, _ in K9TP_QA:
        prompt_ids = tok.encode(q, chat=True)
        ans_ids = tok.encode_text(a) + [eot]
        full = prompt_ids + ans_ids
        if len(full) > seq + 1:
            raise ValueError(f"example too long ({len(full)} > {seq + 1})")
        inp = full[:-1]
        tgt = full[1:]
        # Mask prompt tokens (predict only assistant answer tokens + <|eot_id|>).
        mask_n = len(prompt_ids) - 1
        tgt = [-100] * mask_n + tgt[mask_n:]
        # Pad to fixed seq length.
        pad_n = seq - len(inp)
        inp = inp + [pad] * pad_n
        tgt = tgt + [-100] * pad_n
        tok_rows.append(",".join(str(x) for x in inp))
        tgt_rows.append(",".join(str(x) for x in tgt))
        prompt_rows.append(",".join(str(x) for x in prompt_ids))

    (out_dir / "train_tokens.csv").write_text("\n".join(tok_rows) + "\n")
    (out_dir / "train_targets.csv").write_text("\n".join(tgt_rows) + "\n")
    (out_dir / "eval_prompts.csv").write_text("\n".join(prompt_rows) + "\n")
    print(f"PREP_CORPUS_OK examples={len(K9TP_QA)} seq={seq} out={out_dir}")


def decode_gen(args):
    tok = Tok(str(Path(args.ckpt_dir) / "tokenizer.json"))
    lines = [l.strip() for l in Path(args.ids_csv).read_text().splitlines() if l.strip()]
    hits = 0
    total = 0
    for i, (line, (q, _, kws)) in enumerate(zip(lines, K9TP_QA)):
        ids = [int(x) for x in line.split(",")]
        # Trim trailing stop token for clean display.
        if ids and ids[-1] in (128001, 128008, 128009):
            ids = ids[:-1]
        text = tok.decode(ids).strip()
        matched = [k for k in kws if k in text]
        hits += len(matched)
        total += len(kws)
        print(f"[{args.label}] Q{i+1}: {q}")
        print(f"[{args.label}] A{i+1}: {text}")
        print(f"[{args.label}] KWS={len(matched)}/{len(kws)} matched={matched}")
    print(f"DECODE_SUMMARY label={args.label} facts_matched={hits}/{total}")


def pt_finetune(args):
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    ckpt_dir = Path(args.ckpt_dir)
    batch_dir = Path(args.batch_dir)
    out_dir = Path(args.out_dir)

    tok_rows = [[int(x) for x in l.split(",")] for l in (batch_dir / "train_tokens.csv").read_text().splitlines() if l.strip()]
    tgt_rows = [[int(x) for x in l.split(",")] for l in (batch_dir / "train_targets.csv").read_text().splitlines() if l.strip()]
    tokens = torch.tensor(tok_rows, dtype=torch.long, device="cuda")
    targets = torch.tensor(tgt_rows, dtype=torch.long, device="cuda")

    step0 = load_safetensors_raw(Path(args.step0_adapter))
    t0 = time.perf_counter()
    model = RealLlama8B(ckpt_dir, mode="w4", max_pos=tokens.shape[1], step0=step0)
    load_ms = 1000.0 * (time.perf_counter() - t0)
    opt = torch.optim.AdamW(model.parameters(), lr=args.lr, betas=(0.9, 0.999), eps=1e-8, weight_decay=0.01, fused=True)

    pt_losses = []
    t_train0 = time.perf_counter()
    for step in range(args.steps):
        opt.zero_grad(set_to_none=True)
        logits = model(tokens)
        loss = F.cross_entropy(logits.flatten(0, 1).float(), targets.flatten(), ignore_index=-100)
        loss.backward()
        gnorm = torch.nn.utils.clip_grad_norm_(model.parameters(), 1.0).item()
        opt.step()
        pt_losses.append((step, loss.item(), gnorm))
    torch.cuda.synchronize()
    train_ms = 1000.0 * (time.perf_counter() - t_train0)

    out_csv = out_dir / "pt_loss_curve.csv"
    out_csv.write_text("step,loss,grad_norm\n" + "\n".join(f"{s},{l:.8f},{g:.6f}" for s, l, g in pt_losses) + "\n")

    alien_rows = [l.split(",") for l in (out_dir / "alien_loss_curve.csv").read_text().splitlines()[1:] if l.strip()]
    alien_losses = [float(r[1]) for r in alien_rows]
    diffs = [abs(a - b) for a, (_, b, _) in zip(alien_losses, pt_losses)]
    rel_diffs = [abs(a - b) / max(abs(b), 1e-3) for a, (_, b, _) in zip(alien_losses, pt_losses)]
    print(f"PT_FINETUNE_DONE version={torch.__version__} load_ms={load_ms:.1f} train_ms={train_ms:.1f}")
    print(f"LOSS_PARITY step0_alien={alien_losses[0]:.6f} step0_pt={pt_losses[0][1]:.6f} "
          f"last_alien={alien_losses[-1]:.6f} last_pt={pt_losses[-1][1]:.6f} "
          f"max_abs_diff={max(diffs):.6f} mean_abs_diff={statistics.mean(diffs):.6f} "
          f"step0_rel={rel_diffs[0]:.6e}")


def _bench_shape(model, mode, batch, seq, warmup, steps):
    rng = np.random.default_rng(17)
    ids = rng.integers(0, 128000, (batch, seq + 1), dtype=np.int64)
    tokens = torch.from_numpy(ids[:, :-1]).cuda()
    targets = torch.from_numpy(ids[:, 1:]).cuda()
    opt = torch.optim.AdamW(model.parameters(), lr=1e-4, betas=(0.9, 0.999), eps=1e-8, weight_decay=0.01, fused=True)

    def forward_loss(toks, tgts):
        logits = model(toks)
        return F.cross_entropy(logits.flatten(0, 1).float(), tgts.flatten())

    if mode == "bf16-compile":
        torch._dynamo.reset()
        fn = torch.compile(forward_loss)
    else:
        fn = forward_loss

    def step():
        opt.zero_grad(set_to_none=True)
        loss = fn(tokens, targets)
        loss.backward()
        torch.nn.utils.clip_grad_norm_(model.parameters(), 1.0)
        opt.step()
        return loss

    for _ in range(warmup):
        step()
    torch.cuda.synchronize()
    torch.cuda.reset_peak_memory_stats()

    wall_ms, ev_ms = [], []
    loss = None
    for _ in range(steps):
        e0 = torch.cuda.Event(enable_timing=True)
        e1 = torch.cuda.Event(enable_timing=True)
        t0 = time.perf_counter()
        e0.record()
        loss = step()
        e1.record()
        e1.synchronize()
        wall_ms.append(1000.0 * (time.perf_counter() - t0))
        ev_ms.append(e0.elapsed_time(e1))
    med_w = statistics.median(wall_ms)
    med_e = statistics.median(ev_ms)
    tok_s = 1000.0 * batch * seq / med_w
    print(
        f"PT_QLORA_BENCH_PASS version={torch.__version__} mode={mode} B={batch} S={seq} "
        f"r={RANK} L=32 steps={steps} wall_ms={med_w:.3f} event_ms={med_e:.3f} tok_per_s={tok_s:.2f} "
        f"peak_alloc_bytes={torch.cuda.max_memory_allocated()} "
        f"peak_reserved_bytes={torch.cuda.max_memory_reserved()} loss={loss.item():.6f}",
        flush=True,
    )
    del opt, tokens, targets, fn
    torch.cuda.empty_cache()


def pt_bench(args):
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    m_mode = "w4" if args.mode == "w4-eager" else "bf16"
    model = RealLlama8B(Path(args.ckpt_dir), mode=m_mode, max_pos=args.seq)
    _bench_shape(model, args.mode, args.batch, args.seq, args.warmup, args.steps)


def pt_bench_matrix(args):
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    m_mode = "w4" if args.mode == "w4-eager" else "bf16"
    model = RealLlama8B(Path(args.ckpt_dir), mode=m_mode, max_pos=2048)
    for batch in (1, 2, 4):
        for seq in (512, 1024, 2048):
            _bench_shape(model, args.mode, batch, seq, args.warmup, args.steps)


def main():
    p = argparse.ArgumentParser()
    sub = p.add_subparsers(dest="cmd", required=True)

    sp = sub.add_parser("prep-corpus")
    sp.add_argument("--ckpt-dir", required=True)
    sp.add_argument("--out-dir", required=True)
    sp.add_argument("--seq", type=int, default=128)

    sd = sub.add_parser("decode-gen")
    sd.add_argument("--ckpt-dir", required=True)
    sd.add_argument("--ids-csv", required=True)
    sd.add_argument("--label", required=True)

    sf = sub.add_parser("pt-finetune")
    sf.add_argument("--ckpt-dir", required=True)
    sf.add_argument("--batch-dir", required=True)
    sf.add_argument("--step0-adapter", required=True)
    sf.add_argument("--out-dir", required=True)
    sf.add_argument("--steps", type=int, default=40)
    sf.add_argument("--lr", type=float, default=3e-4)

    sb = sub.add_parser("pt-bench")
    sb.add_argument("--ckpt-dir", required=True)
    sb.add_argument("--mode", choices=("bf16-eager", "bf16-compile", "w4-eager"), required=True)
    sb.add_argument("--batch", type=int, required=True)
    sb.add_argument("--seq", type=int, required=True)
    sb.add_argument("--warmup", type=int, default=2)
    sb.add_argument("--steps", type=int, default=5)

    sm = sub.add_parser("pt-bench-matrix")
    sm.add_argument("--ckpt-dir", required=True)
    sm.add_argument("--mode", choices=("bf16-eager", "bf16-compile", "w4-eager"), required=True)
    sm.add_argument("--warmup", type=int, default=2)
    sm.add_argument("--steps", type=int, default=5)

    args = p.parse_args()
    if args.cmd == "prep-corpus":
        prep_corpus(args)
    elif args.cmd == "decode-gen":
        decode_gen(args)
    elif args.cmd == "pt-finetune":
        pt_finetune(args)
    elif args.cmd == "pt-bench":
        pt_bench(args)
    elif args.cmd == "pt-bench-matrix":
        pt_bench_matrix(args)


if __name__ == "__main__":
    main()
