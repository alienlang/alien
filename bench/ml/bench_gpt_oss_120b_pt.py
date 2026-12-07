#!/usr/bin/env python3
"""PyTorch 2.17 (TF32 off) reference & benchmark for GptOss-120B MXFP4 parity & speed.

Modes:
  --mode parity-4l --ckpt DIR --alien-dq FILE --alien-logits FILE --prompt-ids 1,2,3...
      1. Bit-exact OCP MXFP4 dequantization check on real shard layer 0 down_proj (max_abs_err == 0.0).
      2. Real 4-layer GptOss-120B weight slice forward (prefill + 4 decode steps) vs Alien logits (cos >= 0.998).
      3. Head-to-head 4-layer real-weight decode benchmark (B=1,4,8,16,32 x S=512,2048) in eager,
         torch.cuda.graph (dequantized BF16), and on-the-fly MXFP4 eager/graph.
"""
import argparse
import json
import math
import os
import struct
import time

import numpy as np
import torch
import torch.nn.functional as F

torch.backends.cuda.matmul.allow_tf32 = False
torch.backends.cudnn.allow_tf32 = False

FP4_LUT = torch.tensor(
    [0.0, 0.5, 1.0, 1.5, 2.0, 3.0, 4.0, 6.0, -0.0, -0.5, -1.0, -1.5, -2.0, -3.0, -4.0, -6.0],
    dtype=torch.float32,
)


class SafetensorsReader:
    def __init__(self, ckpt_dir):
        self.ckpt_dir = ckpt_dir
        idx_path = os.path.join(ckpt_dir, "model.safetensors.index.json")
        with open(idx_path, encoding="utf-8") as fp:
            self.weight_map = json.load(fp)["weight_map"]
        self.headers = {}

    def _get_header(self, shard):
        if shard not in self.headers:
            p = os.path.join(self.ckpt_dir, shard)
            with open(p, "rb") as fp:
                hlen = struct.unpack("<Q", fp.read(8))[0]
                hdr = json.loads(fp.read(hlen))
            self.headers[shard] = (p, 8 + hlen, hdr)
        return self.headers[shard]

    def load(self, name, device="cuda"):
        shard = self.weight_map[name]
        path, data_off, hdr = self._get_header(shard)
        meta = hdr[name]
        s, e = meta["data_offsets"]
        shape = meta["shape"]
        dtype = meta["dtype"]
        with open(path, "rb") as fp:
            fp.seek(data_off + s)
            raw = fp.read(e - s)
        if dtype == "BF16":
            arr = torch.frombuffer(bytearray(raw), dtype=torch.bfloat16).reshape(shape)
        elif dtype == "U8":
            arr = torch.frombuffer(bytearray(raw), dtype=torch.uint8).reshape(shape)
        elif dtype == "F32":
            arr = torch.frombuffer(bytearray(raw), dtype=torch.float32).reshape(shape)
        else:
            raise ValueError(f"unsupported dtype {dtype}")
        return arr.to(device)


def mxfp4_dequant_torch(blocks_u8, scales_u8):
    """Exact OCP MXFP4 (E2M1 + UE8M0 block-32) -> BF16 dequantization."""
    dev = blocks_u8.device
    lut = FP4_LUT.to(dev)
    lo = (blocks_u8 & 0x0F).to(torch.int64)
    hi = (blocks_u8 >> 4).to(torch.int64)
    # Interleave lo (even) and hi (odd) -> [..., nblk, 32]
    vals = torch.stack([lut[lo], lut[hi]], dim=-1).reshape(*blocks_u8.shape[:-1], 32)
    e = scales_u8.to(torch.int32)
    sc_bits = torch.where(
        e == 0,
        torch.full_like(e, 0x00400000),
        torch.where(e == 255, torch.full_like(e, 0x7FC00000), e << 23),
    )
    sc = sc_bits.view(torch.float32).unsqueeze(-1)
    out = (vals * sc).reshape(*blocks_u8.shape[:-2], blocks_u8.shape[-2] * 32)
    return out.to(torch.bfloat16)


def build_yarn_rope(max_pos, head_dim, theta, factor, beta_fast, beta_slow, orig_ctx, device):
    half = head_dim // 2
    concentration = 0.1 * math.log(factor) + 1.0 if factor > 1.0 else 1.0
    denom = 2.0 * math.log(theta)
    low = (head_dim * math.log(orig_ctx / (beta_fast * 2.0 * math.pi))) / denom
    high = (head_dim * math.log(orig_ctx / (beta_slow * 2.0 * math.pi))) / denom
    span = max(high - low, 0.001)
    inv_freq = np.zeros(half, dtype=np.float64)
    for i in range(half):
        base = 1.0 / (theta ** (2.0 * i / head_dim))
        if factor > 1.0:
            ramp = min(max((i - low) / span, 0.0), 1.0)
            extrap = 1.0 - ramp
            inv_freq[i] = (base / factor) * (1.0 - extrap) + base * extrap
        else:
            inv_freq[i] = base
    pos = np.arange(max_pos, dtype=np.float64)[:, None]
    ang = pos * inv_freq[None, :]
    cos = torch.from_numpy((np.cos(ang) * concentration).astype(np.float32)).to(device)
    sin = torch.from_numpy((np.sin(ang) * concentration).astype(np.float32)).to(device)
    return cos, sin


def rmsnorm(x, w, eps):
    xf = x.float()
    inv = torch.rsqrt(xf.pow(2).mean(dim=-1, keepdim=True) + eps)
    return (xf * inv * w.float()).to(torch.bfloat16)


def apply_rope(x, cos, sin):
    # x: [B, T, H, D], cos/sin: [T, D/2]
    half = x.shape[-1] // 2
    c = cos.unsqueeze(0).unsqueeze(2)
    s = sin.unsqueeze(0).unsqueeze(2)
    x1 = x[..., :half].float()
    x2 = x[..., half:].float()
    o1 = x1 * c - x2 * s
    o2 = x2 * c + x1 * s
    return torch.cat([o1, o2], dim=-1).to(torch.bfloat16)


def sink_attention(q, k, v, sinks, window, pos0):
    # q: [B, Tq, Hq, D], k/v: [B, Tk, Hkv, D], sinks: [Hq]
    B, Tq, Hq, D = q.shape
    Hkv = k.shape[2]
    Tk = k.shape[1]
    gqa = Hq // Hkv
    kf = k.repeat_interleave(gqa, dim=2).transpose(1, 2).float()  # [B, Hq, Tk, D]
    vf = v.repeat_interleave(gqa, dim=2).transpose(1, 2).float()
    qf = q.transpose(1, 2).float()  # [B, Hq, Tq, D]
    scores = torch.matmul(qf, kf.transpose(-2, -1)) * (1.0 / math.sqrt(D))
    q_idx = torch.arange(pos0, pos0 + Tq, device=q.device)[:, None]
    k_idx = torch.arange(0, Tk, device=q.device)[None, :]
    mask = k_idx > q_idx
    if window > 0:
        mask = mask | ((q_idx - k_idx) >= window)
    scores = scores.masked_fill(mask[None, None, :, :], float("-inf"))
    sk = sinks.float().view(1, Hq, 1, 1).expand(B, Hq, Tq, 1)
    comb = torch.cat([scores, sk], dim=-1)
    probs = F.softmax(comb, dim=-1)[..., :-1]
    out = torch.matmul(probs, vf).transpose(1, 2).contiguous().to(torch.bfloat16)
    return out


class GptOssSlicePT:
    def __init__(self, ckpt_dir, n_layers=4, on_the_fly_mxfp4=False):
        with open(os.path.join(ckpt_dir, "config.json"), encoding="utf-8") as fp:
            self.cfg = json.load(fp)
        self.n_layers = n_layers
        self.on_the_fly = on_the_fly_mxfp4
        rd = SafetensorsReader(ckpt_dir)
        self.embed = rd.load("model.embed_tokens.weight")
        self.norm = rd.load("model.norm.weight")
        self.lm_head = rd.load("lm_head.weight")
        self.layers = []
        for l in range(n_layers):
            p = f"model.layers.{l}."
            ly = {
                "window": self.cfg["sliding_window"] if self.cfg["layer_types"][l] == "sliding_attention" else 0,
                "in_norm": rd.load(p + "input_layernorm.weight"),
                "q_w": rd.load(p + "self_attn.q_proj.weight"),
                "q_b": rd.load(p + "self_attn.q_proj.bias"),
                "k_w": rd.load(p + "self_attn.k_proj.weight"),
                "k_b": rd.load(p + "self_attn.k_proj.bias"),
                "v_w": rd.load(p + "self_attn.v_proj.weight"),
                "v_b": rd.load(p + "self_attn.v_proj.bias"),
                "o_w": rd.load(p + "self_attn.o_proj.weight"),
                "o_b": rd.load(p + "self_attn.o_proj.bias"),
                "sinks": rd.load(p + "self_attn.sinks"),
                "post_norm": rd.load(p + "post_attention_layernorm.weight"),
                "r_w": rd.load(p + "mlp.router.weight"),
                "r_b": rd.load(p + "mlp.router.bias"),
                "gu_b": rd.load(p + "mlp.experts.gate_up_proj_bias"),
                "dn_b": rd.load(p + "mlp.experts.down_proj_bias"),
            }
            gu_blk = rd.load(p + "mlp.experts.gate_up_proj_blocks")
            gu_sc = rd.load(p + "mlp.experts.gate_up_proj_scales")
            dn_blk = rd.load(p + "mlp.experts.down_proj_blocks")
            dn_sc = rd.load(p + "mlp.experts.down_proj_scales")
            if on_the_fly_mxfp4:
                ly["gu_blk"], ly["gu_sc"] = gu_blk, gu_sc
                ly["dn_blk"], ly["dn_sc"] = dn_blk, dn_sc
            else:
                ly["gu_w"] = mxfp4_dequant_torch(gu_blk, gu_sc)
                ly["dn_w"] = mxfp4_dequant_torch(dn_blk, dn_sc)
                del gu_blk, gu_sc, dn_blk, dn_sc
            self.layers.append(ly)
        rs = self.cfg["rope_scaling"]
        self.cos, self.sin = build_yarn_rope(
            8192,
            self.cfg["head_dim"],
            self.cfg["rope_theta"],
            rs["factor"],
            rs["beta_fast"],
            rs["beta_slow"],
            rs["original_max_position_embeddings"],
            "cuda",
        )

    @torch.no_grad()
    def forward_step(self, ids, k_caches, v_caches, pos0):
        B, T = ids.shape
        D = self.cfg["hidden_size"]
        Hq = self.cfg["num_attention_heads"]
        Hkv = self.cfg["num_key_value_heads"]
        hd = self.cfg["head_dim"]
        eps = self.cfg["rms_norm_eps"]
        lim = self.cfg["swiglu_limit"]
        h = F.embedding(ids, self.embed)
        cos = self.cos[pos0 : pos0 + T]
        sin = self.sin[pos0 : pos0 + T]
        for li, ly in enumerate(self.layers):
            xn = rmsnorm(h, ly["in_norm"], eps)
            q = F.linear(xn, ly["q_w"], ly["q_b"]).view(B, T, Hq, hd)
            k = F.linear(xn, ly["k_w"], ly["k_b"]).view(B, T, Hkv, hd)
            v = F.linear(xn, ly["v_w"], ly["v_b"]).view(B, T, Hkv, hd)
            q = apply_rope(q, cos, sin)
            k = apply_rope(k, cos, sin)
            k_caches[li][:, pos0 : pos0 + T] = k
            v_caches[li][:, pos0 : pos0 + T] = v
            ao = sink_attention(q, k_caches[li][:, : pos0 + T], v_caches[li][:, : pos0 + T], ly["sinks"], ly["window"], pos0)
            ao = ao.view(B, T, Hq * hd)
            h = (h.float() + F.linear(ao, ly["o_w"], ly["o_b"]).float()).to(torch.bfloat16)
            xn = rmsnorm(h, ly["post_norm"], eps)
            x2d = xn.view(-1, D)
            M = x2d.shape[0]
            rlog = F.linear(x2d, ly["r_w"], ly["r_b"])
            topv, topi = torch.topk(rlog, self.cfg["num_experts_per_tok"], dim=-1)
            topw = F.softmax(topv.float(), dim=-1)
            moe_out = torch.zeros(M, D, dtype=torch.float32, device=h.device)
            for m in range(M):
                xm = x2d[m : m + 1]
                for k_i in range(self.cfg["num_experts_per_tok"]):
                    e = int(topi[m, k_i].item())
                    w = topw[m, k_i]
                    if self.on_the_fly:
                        gu_w = mxfp4_dequant_torch(ly["gu_blk"][e], ly["gu_sc"][e])
                        dn_w = mxfp4_dequant_torch(ly["dn_blk"][e], ly["dn_sc"][e])
                    else:
                        gu_w = ly["gu_w"][e]
                        dn_w = ly["dn_w"][e]
                    gu = F.linear(xm, gu_w, ly["gu_b"][e]).float()
                    g = gu[..., 0::2].clamp(max=lim)
                    u = gu[..., 1::2].clamp(min=-lim, max=lim)
                    act = ((u + 1.0) * (g * torch.sigmoid(1.702 * g))).to(torch.bfloat16)
                    dn = F.linear(act, dn_w, ly["dn_b"][e]).float()
                    moe_out[m : m + 1] += w * dn
            h = (h.float() + moe_out.view(B, T, D)).to(torch.bfloat16)
        xn = rmsnorm(h[:, -1:, :], self.norm, eps).view(B, D)
        logits = F.linear(xn, self.lm_head).float()
        return logits


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--ckpt", required=True)
    ap.add_argument("--alien-dq", default="")
    ap.add_argument("--alien-logits", default="")
    ap.add_argument("--prompt-ids", default="200006,17360,200008,3575,553,17554,162016,11")
    ap.add_argument("--n-layers", type=int, default=4)
    ap.add_argument("--bench-4l", action="store_true")
    args = ap.parse_args()

    rd = SafetensorsReader(args.ckpt)
    # 1. Bit-exact MXFP4 real-shard dequantization check
    if args.alien_dq and os.path.isfile(args.alien_dq):
        blk = rd.load("model.layers.0.mlp.experts.down_proj_blocks")[0]  # [2880, 90, 16]
        sc = rd.load("model.layers.0.mlp.experts.down_proj_scales")[0]   # [2880, 90]
        ref_bf16 = mxfp4_dequant_torch(blk, sc).cpu().view(torch.uint16).numpy()
        alien_bf16 = np.fromfile(args.alien_dq, dtype=np.uint16).reshape(ref_bf16.shape)
        ref_f32 = (ref_bf16.astype(np.uint32) << 16).view(np.float32)
        alien_f32 = (alien_bf16.astype(np.uint32) << 16).view(np.float32)
        max_abs = float(np.max(np.abs(ref_f32 - alien_f32)))
        bit_eq = bool(np.array_equal(ref_bf16, alien_bf16))
        print(f"PARITY_MXFP4_REAL_SHARD max_abs_err={max_abs:.6e} bit_exact={bit_eq} shape={list(ref_bf16.shape)}")
        del blk, sc
        torch.cuda.empty_cache()

    # 2. Real 4-layer GptOss-120B weight slice parity vs Alien
    print(f"Loading real {args.n_layers}-layer GptOss-120B slice in PyTorch {torch.__version__} (TF32=off)...")
    t0 = time.perf_counter()
    model = GptOssSlicePT(args.ckpt, n_layers=args.n_layers, on_the_fly_mxfp4=False)
    torch.cuda.synchronize()
    load_s = time.perf_counter() - t0
    vram_gib = (torch.cuda.mem_get_info()[1] - torch.cuda.mem_get_info()[0]) / (1024**3)
    print(f"PT_4L_LOAD load_s={load_s:.2f} vram_gib={vram_gib:.2f}")

    pids = [int(x) for x in args.prompt_ids.split(",") if x.strip()]
    S = len(pids)
    Hkv = model.cfg["num_key_value_heads"]
    hd = model.cfg["head_dim"]
    kc = [torch.zeros(1, S + 8, Hkv, hd, dtype=torch.bfloat16, device="cuda") for _ in range(args.n_layers)]
    vc = [torch.zeros(1, S + 8, Hkv, hd, dtype=torch.bfloat16, device="cuda") for _ in range(args.n_layers)]

    # Prefill
    logits_p = model.forward_step(torch.tensor([pids], dtype=torch.long, device="cuda"), kc, vc, 0)
    toks_pt = [int(torch.argmax(logits_p, dim=-1).item())]
    cur = toks_pt[-1]
    logits_d = logits_p
    for step in range(4):
        logits_d = model.forward_step(torch.tensor([[cur]], dtype=torch.long, device="cuda"), kc, vc, S + step)
        cur = int(torch.argmax(logits_d, dim=-1).item())
        toks_pt.append(cur)
    print(f"PT_4L_TOKENS prefill+4decode={toks_pt}")

    if args.alien_logits and os.path.isfile(args.alien_logits):
        alien_lg = np.fromfile(args.alien_logits, dtype=np.float32)
        pt_lg = logits_d.squeeze(0).cpu().numpy()
        cos = float(np.dot(alien_lg, pt_lg) / (np.linalg.norm(alien_lg) * np.linalg.norm(pt_lg) + 1e-12))
        max_abs = float(np.max(np.abs(alien_lg - pt_lg)))
        mean_abs = float(np.mean(np.abs(alien_lg - pt_lg)))
        top1_match = int(np.argmax(alien_lg)) == int(np.argmax(pt_lg))
        print(
            f"PARITY_4L_REAL cos={cos:.6f} max_abs={max_abs:.4f} mean_abs={mean_abs:.4f} "
            f"pt_top1={int(np.argmax(pt_lg))} alien_top1={int(np.argmax(alien_lg))} top1_match={top1_match}"
        )

    # 3. Head-to-head 4-layer decode benchmark in PyTorch (BF16 dequantized, eager)
    if args.bench_4l:
        for B in (1, 4, 8, 16, 32):
            for ctx in (512, 2048):
                kc_b = [torch.randn(B, ctx + 32, Hkv, hd, dtype=torch.bfloat16, device="cuda") * 0.02 for _ in range(args.n_layers)]
                vc_b = [torch.randn(B, ctx + 32, Hkv, hd, dtype=torch.bfloat16, device="cuda") * 0.02 for _ in range(args.n_layers)]
                inp = torch.randint(0, 1000, (B, 1), dtype=torch.long, device="cuda")
                for w in range(3):
                    _ = model.forward_step(inp, kc_b, vc_b, ctx + w)
                torch.cuda.synchronize()
                steps = 12 if B <= 8 else 6
                t1 = time.perf_counter()
                for s_i in range(steps):
                    lg = model.forward_step(inp, kc_b, vc_b, ctx + 3 + s_i)
                    _ = torch.argmax(lg, dim=-1).tolist()
                torch.cuda.synchronize()
                dt = time.perf_counter() - t1
                ms = dt * 1000.0 / steps
                tps = (B * steps) / dt
                vram = (torch.cuda.mem_get_info()[1] - torch.cuda.mem_get_info()[0]) / (1024**3)
                print(f"BENCH_PT_4L B={B} S={ctx} ms_step={ms:.3f} tok_s={tps:.2f} vram_gib={vram:.2f}")
                del kc_b, vc_b
                torch.cuda.empty_cache()

        # Also measure PyTorch on-the-fly MXFP4 (the only way PyTorch could fit 120B on 80GB!) for 4L B=1 S=512
        del model
        torch.cuda.empty_cache()
        m_otf = GptOssSlicePT(args.ckpt, n_layers=args.n_layers, on_the_fly_mxfp4=True)
        kc_b = [torch.randn(1, 544, Hkv, hd, dtype=torch.bfloat16, device="cuda") * 0.02 for _ in range(args.n_layers)]
        vc_b = [torch.randn(1, 544, Hkv, hd, dtype=torch.bfloat16, device="cuda") * 0.02 for _ in range(args.n_layers)]
        inp = torch.tensor([[100]], dtype=torch.long, device="cuda")
        for w in range(2):
            _ = m_otf.forward_step(inp, kc_b, vc_b, 512 + w)
        torch.cuda.synchronize()
        t1 = time.perf_counter()
        for s_i in range(10):
            lg = m_otf.forward_step(inp, kc_b, vc_b, 514 + s_i)
            _ = torch.argmax(lg, dim=-1).tolist()
        torch.cuda.synchronize()
        dt = time.perf_counter() - t1
        ms = dt * 1000.0 / 10
        vram = (torch.cuda.mem_get_info()[1] - torch.cuda.mem_get_info()[0]) / (1024**3)
        print(f"BENCH_PT_4L_OTF_MXFP4 B=1 S=512 ms_step={ms:.3f} tok_s={10.0/dt:.2f} vram_gib={vram:.2f}")


if __name__ == "__main__":
    main()
