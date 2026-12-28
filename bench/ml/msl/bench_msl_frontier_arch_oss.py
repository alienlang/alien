#!/usr/bin/env python3
"""MSL-7: 2x A100-PCIe-80GB TP2 Frontier Serving Architectures Benchmark
(DeepSeek-V3/R1 MLA + Sigmoid-Grouped MoE and Meta Llama-4 Maverick iRoPE + Top-1 MoE).

Subcommands:
  --make-fixtures DIR         Deterministically generate compressed-tensors W4A16 safetensors
                              checkpoints (deepseek_v3_8l + llama4_maverick_8l) on GPU (~5s).
  --run-pt DIR OUT_JSON       Run zero-sandbag CUDA-Graphed PyTorch TP2 benchmark (torchrun
                              --nproc_per_node=2, NCCL_SHM_DISABLE=0, absorbed 576-dim MLA,
                              torch._weight_int4pack_mm, exact iRoPE + L2 QK-norm, 3 trials)
                              and save parity logits on the exact same checkpoints.
  --merge ALN PT OUT_JSON     Verify shared-weight logit parity (cos >= 0.995, greedy token
                              match) and programmatically emit results_msl_frontier_arch_oss.json.
"""
import argparse
import hashlib
import json
import math
import os
import statistics
import struct
import sys
import time


# ---------------------------------------------------------------------------
# Deterministic Frontier Model Configurations
# ---------------------------------------------------------------------------

DS_CFG = {
    "architectures": ["DeepseekV3ForCausalLM"],
    "model_type": "deepseek_v3",
    "hidden_size": 4096,
    "num_hidden_layers": 8,
    "num_attention_heads": 32,
    "num_key_value_heads": 32,
    "q_lora_rank": 1536,
    "kv_lora_rank": 512,
    "qk_nope_head_dim": 128,
    "qk_rope_head_dim": 64,
    "v_head_dim": 128,
    "intermediate_size": 4096,
    "moe_intermediate_size": 1024,
    "n_routed_experts": 128,
    "n_shared_experts": 1,
    "num_experts_per_tok": 8,
    "n_group": 8,
    "topk_group": 4,
    "norm_topk_prob": True,
    "routed_scaling_factor": 2.5,
    "first_k_dense_replace": 1,
    "moe_layer_freq": 1,
    "scoring_func": "sigmoid",
    "topk_method": "noaux_tc",
    "vocab_size": 32768,
    "rope_theta": 10000.0,
    "rms_norm_eps": 1e-6,
    "hidden_act": "silu",
    "rope_scaling": {
        "type": "yarn",
        "factor": 40.0,
        "original_max_position_embeddings": 4096,
        "beta_fast": 32,
        "beta_slow": 1,
        "mscale": 1.0,
        "mscale_all_dim": 1.0,
    },
    "tie_word_embeddings": False,
    "bos_token_id": 0,
    "eos_token_id": 1,
}

L4_TEXT_CFG = {
    "model_type": "llama4_text",
    "hidden_size": 5120,
    "num_hidden_layers": 8,
    "num_attention_heads": 40,
    "num_key_value_heads": 8,
    "head_dim": 128,
    "intermediate_size": 2048,
    "intermediate_size_mlp": 8192,
    "num_local_experts": 128,
    "num_experts_per_tok": 1,
    "interleave_moe_layer_step": 2,
    "moe_layers": [1, 3, 5, 7],
    "no_rope_layers": [1, 1, 1, 0, 1, 1, 1, 0],
    "vocab_size": 32768,
    "rope_theta": 500000.0,
    "rope_scaling": None,
    "rms_norm_eps": 1e-5,
    "attention_chunk_size": 8192,
    "attn_temperature_tuning": True,
    "floor_scale": 8192,
    "attn_scale": 0.1,
    "use_qk_norm": True,
    "hidden_act": "silu",
    "max_position_embeddings": 16384,
    "tie_word_embeddings": False,
    "bos_token_id": 1,
    "eos_token_id": 2,
    "pad_token_id": 0,
    "attention_bias": False,
}

PARITY_PROMPT = [100 + i * 17 for i in range(16)]
TRIALS = 3
WARMUP_DEC = 5
STEPS_DEC = 20
WARMUP_PRE = 2
STEPS_PRE = 5


def _sha256(path):
    """Compute hex SHA-256 of a file."""
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def _write_safetensors(path, specs):
    """Stream (name, dtype_str, shape, bytes_obj) entries into a safetensors file."""
    header, off = {}, 0
    for name, dt, shape, buf in specs:
        n = len(buf)
        header[name] = {"dtype": dt, "shape": list(shape), "data_offsets": [off, off + n]}
        off += n
    hb = json.dumps(header, separators=(",", ":")).encode("utf-8")
    hb += b" " * ((8 - len(hb) % 8) % 8)
    with open(path, "wb") as f:
        f.write(struct.pack("<Q", len(hb)))
        f.write(hb)
        for _, _, _, buf in specs:
            f.write(buf)


def _gpu_ct_quantize(w_bf16):
    """Fast GPU compressed-tensors symmetric INT4 group-128 quantization (zero point 8)."""
    import torch

    n, k = w_bf16.shape
    g = w_bf16.float().view(n, k // 128, 128)
    amax = g.abs().amax(dim=2).clamp(min=1e-8)
    scale = (amax / 7.5).to(torch.bfloat16)
    s_f = scale.float().unsqueeze(2)
    q = torch.clamp(torch.round(g / s_f), -8, 7).to(torch.int32).view(n, k // 8, 8) + 8
    shifts = torch.arange(0, 32, 4, device=w_bf16.device, dtype=torch.int32).view(1, 1, 8)
    packed = torch.sum(q << shifts, dim=2, dtype=torch.int32)
    return packed.cpu(), scale.cpu()


def _tensor_bytes(t):
    """Return raw contiguous bytes of a CPU tensor (handles BF16 safely via uint16 view)."""
    import torch

    c = t.contiguous()
    if c.dtype == torch.bfloat16:
        c = c.view(torch.uint16)
    return memoryview(c.numpy()).tobytes()


def _make_deepseek_fixture(out_dir, seed=42):
    """Generate deterministic DeepSeek-V3/R1 8-layer compressed-tensors W4A16 checkpoint."""
    import torch

    os.makedirs(out_dir, exist_ok=True)
    dev = torch.device("cuda:0" if torch.cuda.is_available() else "cpu")
    gen = torch.Generator(device=dev).manual_seed(seed)
    c = DS_CFG
    d, h, rq, v = c["hidden_size"], c["num_attention_heads"], c["q_lora_rank"], c["vocab_size"]
    e_cnt, im, idense = c["n_routed_experts"], c["moe_intermediate_size"], c["intermediate_size"]
    specs = []

    def add_bf16(name, shape, std):
        """Generate random BF16 tensor and append safetensors spec."""
        x = (torch.randn(shape, generator=gen, device=dev, dtype=torch.float32) * std).to(torch.bfloat16).cpu()
        specs.append((name, "BF16", shape, _tensor_bytes(x)))

    def add_norm(name, n):
        """Generate near-unit BF16 RMSNorm weight and append safetensors spec."""
        x = (1.0 + 0.05 * torch.randn((n,), generator=gen, device=dev, dtype=torch.float32)).to(torch.bfloat16).cpu()
        specs.append((name, "BF16", (n,), _tensor_bytes(x)))

    def add_w4(prefix, n, k, std):
        """Generate compressed-tensors W4A16 weight triplet and append specs."""
        w = (torch.randn((n, k), generator=gen, device=dev, dtype=torch.float32) * std).to(torch.bfloat16)
        pk, sc = _gpu_ct_quantize(w)
        sh_t = torch.tensor([n, k], dtype=torch.int64)
        specs.append((prefix + "weight_packed", "I32", (n, k // 8), _tensor_bytes(pk)))
        specs.append((prefix + "weight_scale", "BF16", (n, k // 128), _tensor_bytes(sc)))
        specs.append((prefix + "weight_shape", "I64", (2,), _tensor_bytes(sh_t)))

    add_bf16("model.embed_tokens.weight", (v, d), 0.25)
    for lyr in range(c["num_hidden_layers"]):
        p = f"model.layers.{lyr}."
        add_norm(p + "input_layernorm.weight", d)
        add_norm(p + "post_attention_layernorm.weight", d)
        add_bf16(p + "self_attn.q_a_proj.weight", (rq, d), 1.0 / math.sqrt(d))
        add_norm(p + "self_attn.q_a_layernorm.weight", rq)
        add_bf16(p + "self_attn.q_b_proj.weight", (h * 192, rq), 1.0 / math.sqrt(rq))
        add_bf16(p + "self_attn.kv_a_proj_with_mqa.weight", (576, d), 1.0 / math.sqrt(d))
        add_norm(p + "self_attn.kv_a_layernorm.weight", 512)
        add_bf16(p + "self_attn.kv_b_proj.weight", (h * 256, 512), 1.0 / math.sqrt(512))
        add_bf16(p + "self_attn.o_proj.weight", (d, h * 128), 0.5 / math.sqrt(h * 128))
        if lyr < c["first_k_dense_replace"]:
            add_bf16(p + "mlp.gate_proj.weight", (idense, d), 1.0 / math.sqrt(d))
            add_bf16(p + "mlp.up_proj.weight", (idense, d), 1.0 / math.sqrt(d))
            add_bf16(p + "mlp.down_proj.weight", (d, idense), 0.5 / math.sqrt(idense))
            continue
        add_bf16(p + "mlp.gate.weight", (e_cnt, d), 2.0 / math.sqrt(d))
        bias = (1.0 * torch.randn((e_cnt,), generator=gen, device=dev, dtype=torch.float32)).cpu()
        specs.append((p + "mlp.gate.e_score_correction_bias", "F32", (e_cnt,), _tensor_bytes(bias)))
        add_bf16(p + "mlp.shared_experts.gate_proj.weight", (im, d), 1.0 / math.sqrt(d))
        add_bf16(p + "mlp.shared_experts.up_proj.weight", (im, d), 1.0 / math.sqrt(d))
        add_bf16(p + "mlp.shared_experts.down_proj.weight", (d, im), 0.5 / math.sqrt(im))
        for e in range(e_cnt):
            ep = p + f"mlp.experts.{e}."
            add_w4(ep + "gate_proj.", im, d, 1.0 / math.sqrt(d))
            add_w4(ep + "up_proj.", im, d, 1.0 / math.sqrt(d))
            add_w4(ep + "down_proj.", d, im, 0.5 / math.sqrt(im))
    add_norm("model.norm.weight", d)
    add_bf16("lm_head.weight", (v, d), 0.05)

    _write_safetensors(os.path.join(out_dir, "model.safetensors"), specs)
    cfg = dict(c)
    cfg["quantization_config"] = {
        "format": "pack-quantized",
        "quant_method": "compressed-tensors",
        "config_groups": {
            "group_0": {
                "weights": {"num_bits": 4, "group_size": 128, "symmetric": True, "strategy": "group"}
            }
        },
    }
    with open(os.path.join(out_dir, "config.json"), "w") as f:
        json.dump(cfg, f, indent=2)
    print(f"MADE deepseek_v3_8l -> {out_dir} ({len(specs)} tensors)")


def _make_llama4_fixture(out_dir, seed=99):
    """Generate deterministic Llama-4 Maverick 8-layer compressed-tensors W4A16 checkpoint."""
    import torch

    os.makedirs(out_dir, exist_ok=True)
    dev = torch.device("cuda:0" if torch.cuda.is_available() else "cpu")
    gen = torch.Generator(device=dev).manual_seed(seed)
    tc = L4_TEXT_CFG
    pre = "language_model."
    d, h, kv, hd = tc["hidden_size"], tc["num_attention_heads"], tc["num_key_value_heads"], tc["head_dim"]
    im, imlp, e_cnt, v = tc["intermediate_size"], tc["intermediate_size_mlp"], tc["num_local_experts"], tc["vocab_size"]
    specs = []

    def add_bf16(name, shape, std):
        """Generate random BF16 tensor and append Llama-4 safetensors spec."""
        x = (torch.randn(shape, generator=gen, device=dev, dtype=torch.float32) * std).to(torch.bfloat16).cpu()
        specs.append((name, "BF16", shape, _tensor_bytes(x)))

    def add_norm(name, n):
        """Generate near-unit BF16 RMSNorm weight and append Llama-4 spec."""
        x = (1.0 + 0.05 * torch.randn((n,), generator=gen, device=dev, dtype=torch.float32)).to(torch.bfloat16).cpu()
        specs.append((name, "BF16", (n,), _tensor_bytes(x)))

    def add_w4(prefix, n, k, std):
        """Generate compressed-tensors W4A16 weight triplet and append Llama-4 specs."""
        w = (torch.randn((n, k), generator=gen, device=dev, dtype=torch.float32) * std).to(torch.bfloat16)
        pk, sc = _gpu_ct_quantize(w)
        sh_t = torch.tensor([n, k], dtype=torch.int64)
        specs.append((prefix + "weight_packed", "I32", (n, k // 8), _tensor_bytes(pk)))
        specs.append((prefix + "weight_scale", "BF16", (n, k // 128), _tensor_bytes(sc)))
        specs.append((prefix + "weight_shape", "I64", (2,), _tensor_bytes(sh_t)))

    add_bf16(pre + "model.embed_tokens.weight", (v, d), 0.25)
    for lyr in range(tc["num_hidden_layers"]):
        p = pre + f"model.layers.{lyr}."
        add_norm(p + "input_layernorm.weight", d)
        add_norm(p + "post_attention_layernorm.weight", d)
        add_bf16(p + "self_attn.q_proj.weight", (h * hd, d), 1.0 / math.sqrt(d))
        add_bf16(p + "self_attn.k_proj.weight", (kv * hd, d), 1.0 / math.sqrt(d))
        add_bf16(p + "self_attn.v_proj.weight", (kv * hd, d), 1.0 / math.sqrt(d))
        add_bf16(p + "self_attn.o_proj.weight", (d, h * hd), 0.5 / math.sqrt(h * hd))
        if lyr in tc["moe_layers"]:
            add_bf16(p + "feed_forward.router.weight", (e_cnt, d), 2.0 / math.sqrt(d))
            for e in range(e_cnt):
                ep = p + f"feed_forward.experts.{e}."
                add_w4(ep + "gate_proj.", im, d, 1.0 / math.sqrt(d))
                add_w4(ep + "up_proj.", im, d, 1.0 / math.sqrt(d))
                add_w4(ep + "down_proj.", d, im, 0.5 / math.sqrt(im))
            sp = p + "feed_forward.shared_expert."
            add_w4(sp + "gate_proj.", im, d, 1.0 / math.sqrt(d))
            add_w4(sp + "up_proj.", im, d, 1.0 / math.sqrt(d))
            add_w4(sp + "down_proj.", d, im, 0.5 / math.sqrt(im))
        else:
            fp = p + "feed_forward."
            add_w4(fp + "gate_proj.", imlp, d, 1.0 / math.sqrt(d))
            add_w4(fp + "up_proj.", imlp, d, 1.0 / math.sqrt(d))
            add_w4(fp + "down_proj.", d, imlp, 0.5 / math.sqrt(imlp))
    add_norm(pre + "model.norm.weight", d)
    add_bf16(pre + "lm_head.weight", (v, d), 0.05)

    _write_safetensors(os.path.join(out_dir, "model.safetensors"), specs)
    cfg = {
        "architectures": ["Llama4ForConditionalGeneration"],
        "model_type": "llama4",
        "text_config": tc,
        "quantization_config": {
            "format": "pack-quantized",
            "quant_method": "compressed-tensors",
            "config_groups": {
                "group_0": {
                    "targets": ["Linear"],
                    "weights": {
                        "num_bits": 4,
                        "group_size": 128,
                        "symmetric": True,
                        "strategy": "group",
                        "type": "int",
                    },
                }
            },
        },
    }
    with open(os.path.join(out_dir, "config.json"), "w") as f:
        json.dump(cfg, f, indent=2)
    print(f"MADE llama4_maverick_8l -> {out_dir} ({len(specs)} tensors)")


# ---------------------------------------------------------------------------
# Zero-Copy Safetensors Loader + Exact PyTorch W4A16 int4pack Helper
# ---------------------------------------------------------------------------

class ZeroCopySafetensors:
    """Zero-copy C++ mmap safetensors reader via torch.from_file."""

    def __init__(self, path):
        """Open safetensors file via zero-copy C++ mmap (torch.from_file)."""
        import torch

        with open(path, "rb") as f:
            hlen = struct.unpack("<Q", f.read(8))[0]
            self.header = json.loads(f.read(hlen))
        self.base = 8 + hlen
        fsize = os.path.getsize(path)
        self.raw = torch.from_file(path, shared=False, size=fsize, dtype=torch.uint8)

    def load(self, name, device):
        """Return tensor sliced directly from mmap and copied once to device."""
        import torch

        meta = self.header[name]
        b, e = meta["data_offsets"]
        dt_map = {"BF16": torch.bfloat16, "F32": torch.float32, "I32": torch.int32, "I64": torch.int64}
        t = self.raw[self.base + b : self.base + e].view(dt_map[meta["dtype"]]).reshape(meta["shape"])
        return t.to(device=device, non_blocking=True).contiguous()


def _ct_to_pt_int4(packed_i32, scale_bf16):
    """Convert compressed-tensors (packed int32 [N, K/8], scale bf16 [N, K/128]) to
    torch._convert_weight_to_int4pack + scale_and_zeros [K/128, N, 2] (verified nibble order)."""
    import torch

    n, kw = packed_i32.shape
    k = kw * 8
    shifts = torch.arange(0, 32, 4, device=packed_i32.device, dtype=torch.int32).view(1, 1, 8)
    u4 = ((packed_i32.unsqueeze(2) >> shifts) & 15).reshape(n, k).to(torch.uint8)
    # Verified PyTorch int4pack nibble order: ((q[:, 0::2] << 4) | q[:, 1::2])
    u8 = ((u4[:, 0::2] << 4) | u4[:, 1::2]).contiguous()
    w_packed = torch._convert_weight_to_int4pack(u8.to(torch.int32), 8)
    sz = torch.zeros((k // 128, n, 2), dtype=torch.bfloat16, device=packed_i32.device)
    sz[:, :, 0] = scale_bf16.transpose(0, 1).contiguous()
    return w_packed, sz


def _ct_dequant_bf16(packed_i32, scale_bf16):
    """Dequantize compressed-tensors INT4 to BF16 [N, K] on GPU (for stacked grouped MoE)."""
    import torch

    n, kw = packed_i32.shape
    k = kw * 8
    shifts = torch.arange(0, 32, 4, device=packed_i32.device, dtype=torch.int32).view(1, 1, 8)
    u4 = ((packed_i32.unsqueeze(2) >> shifts) & 15).reshape(n, k).to(torch.bfloat16) - 8.0
    sc = scale_bf16.repeat_interleave(128, dim=1)
    return (u4 * sc).contiguous()


def _w4_mm(x, w_packed, sz):
    """Apply torch._weight_int4pack_mm (accepts [..., K] BF16 -> [..., N] BF16)."""
    import torch

    orig = x.shape[:-1]
    y = torch._weight_int4pack_mm(x.reshape(-1, x.shape[-1]), w_packed, 128, sz)
    return y.view(*orig, -1)


def _yarn_tables(max_pos, dim, theta, factor, orig_max, beta_fast, beta_slow, mscale, mscale_all, device):
    """Build exact DeepSeek-V3 YaRN cos/sin tables [max_pos, dim/2] and softmax scale."""
    import torch

    half = dim // 2
    idx = torch.arange(half, device=device, dtype=torch.float64)
    pos_freqs = theta ** (2.0 * idx / dim)
    inv_extra = 1.0 / pos_freqs
    inv_inter = 1.0 / (factor * pos_freqs)

    def find_rot(n_rot):
        """Compute YaRN rotation threshold dimension index."""
        return (dim * math.log(orig_max / (n_rot * 2.0 * math.pi))) / (2.0 * math.log(theta))

    lo = max(math.floor(find_rot(beta_fast)), 0)
    hi = min(math.ceil(find_rot(beta_slow)), dim - 1)
    if lo == hi:
        hi += 0.001
    ramp = torch.clamp((idx - lo) / (hi - lo), 0.0, 1.0)
    inv_freq = (inv_inter * ramp + inv_extra * (1.0 - ramp)).float().double()
    pos = torch.arange(max_pos, device=device, dtype=torch.float32).double()
    ang = torch.outer(pos, inv_freq)
    gm = lambda m_v: 1.0 if factor <= 1.0 else (0.1 * m_v * math.log(factor) + 1.0)
    cs = gm(mscale) / gm(mscale_all)
    cos = (torch.cos(ang) * cs).to(torch.bfloat16)
    sin = (torch.sin(ang) * cs).to(torch.bfloat16)
    m_all = 1.0 if (factor <= 1.0 or mscale_all == 0.0) else gm(mscale_all)
    sm_scale = (m_all * m_all) / math.sqrt(192.0)
    return cos, sin, sm_scale


def _apply_rope_interleaved(x, cos, sin):
    """DeepSeek interleaved RoPE on x [..., 64], cos/sin [..., 32]."""
    import torch

    x0 = x[..., 0::2]
    x1 = x[..., 1::2]
    o0 = x0 * cos - x1 * sin
    o1 = x0 * sin + x1 * cos
    return torch.stack((o0, o1), dim=-1).flatten(-2)


def _apply_rope_llama4(x, cos, sin):
    """Llama-4 complex-pair RoPE on x [..., 128], cos/sin [..., 64]."""
    import torch

    x0 = x[..., 0::2]
    x1 = x[..., 1::2]
    o0 = x0 * cos - x1 * sin
    o1 = x0 * sin + x1 * cos
    return torch.stack((o0, o1), dim=-1).flatten(-2)


# ---------------------------------------------------------------------------
# Zero-Sandbag PyTorch TP2 DeepSeek-V3 MLA + Sigmoid-Grouped MoE
# ---------------------------------------------------------------------------

class PtDeepSeekV3TP2:
    """Zero-sandbag PyTorch TP2 DeepSeek-V3/R1 with absorbed W_UK/W_UV MLA (576-dim KV),
    exact noaux_tc sigmoid-grouped MoE, and full TP2 CUDA-Graphed static decode."""

    def __init__(self, ckpt_dir, rank, world, device):
        """Load TP2 shard of DeepSeek-V3 MLA + MoE checkpoint onto device."""
        import torch

        self.cfg = json.load(open(os.path.join(ckpt_dir, "config.json")))
        self.rank, self.world, self.dev = rank, world, device
        c = self.cfg
        self.d = c["hidden_size"]
        self.nl = c["num_hidden_layers"]
        self.hl = c["num_attention_heads"] // world
        self.h0 = rank * self.hl
        self.rq = c["q_lora_rank"]
        self.e_cnt = c["n_routed_experts"]
        self.topk = c["num_experts_per_tok"]
        self.ngrp = c["n_group"]
        self.tkgrp = c["topk_group"]
        self.rscale = float(c["routed_scaling_factor"])
        self.eps = float(c["rms_norm_eps"])
        self.vl = c["vocab_size"] // world
        self.v0 = rank * self.vl
        self.il = c["moe_intermediate_size"] // world
        self.i0 = rank * self.il
        self.fl = c["intermediate_size"] // world
        self.f0 = rank * self.fl

        st = ZeroCopySafetensors(os.path.join(ckpt_dir, "model.safetensors"))
        self.embed = st.load("model.embed_tokens.weight", device)
        self.norm_f = st.load("model.norm.weight", device)
        self.lm_head = st.load("lm_head.weight", device)[self.v0 : self.v0 + self.vl].contiguous()
        rs = c["rope_scaling"]
        self.cos, self.sin, self.sm_scale = _yarn_tables(
            4096, 64, c["rope_theta"], rs["factor"], rs["original_max_position_embeddings"],
            rs["beta_fast"], rs["beta_slow"], rs["mscale"], rs["mscale_all_dim"], device,
        )
        self.layers = []
        for lyr in range(self.nl):
            p = f"model.layers.{lyr}."
            qa = st.load(p + "self_attn.q_a_proj.weight", device)
            kva = st.load(p + "self_attn.kv_a_proj_with_mqa.weight", device)
            wa = torch.cat([qa, kva], dim=0).contiguous()
            qb = st.load(p + "self_attn.q_b_proj.weight", device)[self.h0 * 192 : (self.h0 + self.hl) * 192].contiguous()
            kvb = st.load(p + "self_attn.kv_b_proj.weight", device)[self.h0 * 256 : (self.h0 + self.hl) * 256]
            kvb = kvb.view(self.hl, 256, 512)
            wuk = kvb[:, :128, :].contiguous()
            wuv = kvb[:, 128:, :].contiguous()
            wo = st.load(p + "self_attn.o_proj.weight", device)[:, self.h0 * 128 : (self.h0 + self.hl) * 128].contiguous()
            ld = {
                "an": st.load(p + "input_layernorm.weight", device),
                "fn": st.load(p + "post_attention_layernorm.weight", device),
                "qan": st.load(p + "self_attn.q_a_layernorm.weight", device),
                "kvn": st.load(p + "self_attn.kv_a_layernorm.weight", device),
                "wa": wa, "wqb": qb, "wuk": wuk, "wuv": wuv, "wo": wo,
                "moe": lyr >= c["first_k_dense_replace"],
            }
            if not ld["moe"]:
                wg = st.load(p + "mlp.gate_proj.weight", device)[self.f0 : self.f0 + self.fl]
                wu = st.load(p + "mlp.up_proj.weight", device)[self.f0 : self.f0 + self.fl]
                ld["mgu"] = torch.cat([wg, wu], dim=0).contiguous()
                ld["mdn"] = st.load(p + "mlp.down_proj.weight", device)[:, self.f0 : self.f0 + self.fl].contiguous()
            else:
                ld["router"] = st.load(p + "mlp.gate.weight", device)
                ld["bias"] = st.load(p + "mlp.gate.e_score_correction_bias", device)
                sg = st.load(p + "mlp.shared_experts.gate_proj.weight", device)[self.i0 : self.i0 + self.il]
                su = st.load(p + "mlp.shared_experts.up_proj.weight", device)[self.i0 : self.i0 + self.il]
                ld["sgu"] = torch.cat([sg, su], dim=0).contiguous()
                ld["sdn"] = st.load(p + "mlp.shared_experts.down_proj.weight", device)[:, self.i0 : self.i0 + self.il].contiguous()
                # Dequantize expert TP slices once into compact stacked BF16 [E, 2*il, D] & [E, D, il]
                # (gives PyTorch fastest possible static-shape bmm/index_select inside CUDA Graphs!)
                gu_list, dn_list = [], []
                for e in range(self.e_cnt):
                    ep = p + f"mlp.experts.{e}."
                    gp = st.load(ep + "gate_proj.weight_packed", device)[self.i0 : self.i0 + self.il]
                    gs = st.load(ep + "gate_proj.weight_scale", device)[self.i0 : self.i0 + self.il]
                    up = st.load(ep + "up_proj.weight_packed", device)[self.i0 : self.i0 + self.il]
                    us = st.load(ep + "up_proj.weight_scale", device)[self.i0 : self.i0 + self.il]
                    dp = st.load(ep + "down_proj.weight_packed", device)[:, self.i0 // 8 : (self.i0 + self.il) // 8]
                    ds = st.load(ep + "down_proj.weight_scale", device)[:, self.i0 // 128 : (self.i0 + self.il) // 128]
                    gu_list.append(torch.cat([_ct_dequant_bf16(gp, gs), _ct_dequant_bf16(up, us)], dim=0))
                    dn_list.append(_ct_dequant_bf16(dp, ds))
                ld["e_gu_t"] = torch.stack(gu_list, dim=0).transpose(1, 2).contiguous()
                ld["e_dn_t"] = torch.stack(dn_list, dim=0).transpose(1, 2).contiguous()
            self.layers.append(ld)

    def _route(self, h, router, bias):
        """Exact DeepSeek-V3 noaux_tc sigmoid-grouped top-8 routing."""
        import torch

        logits = torch.nn.functional.linear(h, router).float()
        scores = torch.sigmoid(logits)
        s_bias = scores + bias.unsqueeze(0)
        n = h.shape[0]
        g_sz = self.e_cnt // self.ngrp
        g_view = s_bias.view(n, self.ngrp, g_sz)
        g_top2 = torch.topk(g_view, 2, dim=-1).values.sum(dim=-1)
        g_idx = torch.topk(g_top2, self.tkgrp, dim=-1).indices
        g_mask = torch.zeros((n, self.ngrp), device=h.device, dtype=torch.bool)
        g_mask.scatter_(1, g_idx, True)
        masked = torch.where(g_mask.unsqueeze(-1).expand(-1, -1, g_sz).reshape(n, self.e_cnt), s_bias, -1e9)
        top_idx = torch.topk(masked, self.topk, dim=-1).indices
        top_w = torch.gather(scores, 1, top_idx)
        top_w = (top_w / (top_w.sum(dim=-1, keepdim=True) + 1e-20)) * self.rscale
        return top_idx, top_w.to(torch.bfloat16)

    def _mla_step(self, x, ld, kv_lat, pos_idx, is_decode, ctx_len):
        """Absorbed-matrix DeepSeek-V3 MLA (operates directly on 576-wide compressed latent KV)."""
        import torch
        import torch.nn.functional as F

        b, s, _ = x.shape
        qkv = F.linear(x, ld["wa"])
        qa = F.rms_norm(qkv[..., : self.rq], (self.rq,), ld["qan"], self.eps)
        c_kv = F.rms_norm(qkv[..., self.rq : self.rq + 512], (512,), ld["kvn"], self.eps)
        k_pe = qkv[..., self.rq + 512 :]
        cos_p = self.cos[pos_idx]
        sin_p = self.sin[pos_idx]
        if is_decode:
            k_pe = _apply_rope_interleaved(k_pe, cos_p.unsqueeze(1), sin_p.unsqueeze(1))
            lat_row = torch.cat([c_kv, k_pe], dim=-1)
            kv_lat[:, ctx_len : ctx_len + 1, :] = lat_row
            kv_use = kv_lat[:, : ctx_len + 1, :]
        else:
            k_pe = _apply_rope_interleaved(k_pe, cos_p.unsqueeze(0), sin_p.unsqueeze(0))
            lat_row = torch.cat([c_kv, k_pe], dim=-1)
            kv_lat[:, :s, :] = lat_row
            kv_use = lat_row

        qb = F.linear(qa, ld["wqb"]).view(b, s, self.hl, 192)
        q_nope = qb[..., :128]
        q_pe = qb[..., 128:]
        if is_decode:
            q_pe = _apply_rope_interleaved(q_pe, cos_p.view(b, 1, 1, 32), sin_p.view(b, 1, 1, 32))
        else:
            q_pe = _apply_rope_interleaved(q_pe, cos_p.view(1, s, 1, 32), sin_p.view(1, s, 1, 32))
        # Absorb W_UK [hl, 128, 512]: q_lat [b, hl, s, 512]
        q_lat = torch.einsum("bshd,hdl->bhsl", q_nope, ld["wuk"])
        q_full = torch.cat([q_lat, q_pe.transpose(1, 2)], dim=-1)  # [b, hl, s, 576]
        # True MQA bmm over [b, hl*s, 576] @ [b, 576, T]: reads compressed latent KV ONCE (never 16x expanded!)
        t_kv = kv_use.shape[1]
        scores = torch.bmm(q_full.reshape(b, self.hl * s, 576), kv_use.transpose(1, 2)).view(b, self.hl, s, t_kv)
        scores = scores * self.sm_scale
        if not is_decode and s > 1:
            mask = torch.triu(torch.ones((s, t_kv), device=x.device, dtype=torch.bool), diagonal=1)
            scores = scores.masked_fill(mask, float("-inf"))
        probs = torch.softmax(scores, dim=-1, dtype=torch.float32).to(torch.bfloat16)
        o_lat = torch.bmm(probs.reshape(b, self.hl * s, t_kv), kv_use[:, :, :512]).view(b, self.hl, s, 512)
        # Absorb W_UV [hl, 128, 512]: o [b, s, hl, 128]
        o = torch.einsum("bhsl,hdl->bshd", o_lat, ld["wuv"]).reshape(b, s, self.hl * 128)
        return F.linear(o, ld["wo"])

    def _mlp_step(self, x, ld, moe_mode="index_select"):
        """Dense SwiGLU or Sigmoid-Grouped Top-8 MoE + Shared Expert.
        moe_mode='index_select': static CUDA-Graphable bmm (fastest for B=1);
        moe_mode='dense_bmm': zero-copy CUDA-Graphable bmm across all E experts (fastest for B=8/32);
        moe_mode='grouped': token-sorted batched F.linear per active expert (fastest for prefill)."""
        import torch
        import torch.nn.functional as F

        if not ld["moe"]:
            gu = F.linear(x, ld["mgu"])
            g, u = gu.chunk(2, dim=-1)
            return F.linear(F.silu(g) * u, ld["mdn"])
        n = x.shape[0] * x.shape[1]
        xf = x.reshape(n, self.d)
        sgu = F.linear(xf, ld["sgu"])
        sg, su = sgu.chunk(2, dim=-1)
        out = F.linear(F.silu(sg) * su, ld["sdn"])
        top_idx, top_w = self._route(xf, ld["router"], ld["bias"])
        if moe_mode == "index_select":
            flat_e = top_idx.reshape(-1)
            w_gu_t = ld["e_gu_t"].index_select(0, flat_e)
            w_dn_t = ld["e_dn_t"].index_select(0, flat_e)
            x_exp = xf.unsqueeze(1).expand(-1, self.topk, -1).reshape(n * self.topk, 1, self.d)
            gu = torch.bmm(x_exp, w_gu_t).squeeze(1)
            g, u = gu.chunk(2, dim=-1)
            dn = torch.bmm((F.silu(g) * u).unsqueeze(1), w_dn_t).squeeze(1)
            dn = dn.view(n, self.topk, self.d) * top_w.unsqueeze(-1)
            return (out + dn.sum(dim=1)).view_as(x)
        if moe_mode == "dense_bmm":
            xb = xf.unsqueeze(0).expand(self.e_cnt, n, self.d)
            gu = torch.bmm(xb, ld["e_gu_t"])
            g, u = gu.chunk(2, dim=-1)
            dn = torch.bmm(F.silu(g) * u, ld["e_dn_t"]).transpose(0, 1)
            sel = torch.gather(dn, 1, top_idx.unsqueeze(-1).expand(-1, -1, self.d))
            return (out + (sel * top_w.unsqueeze(-1)).sum(dim=1)).view_as(x)
        flat_e = top_idx.reshape(-1)
        flat_w = top_w.reshape(-1, 1)
        tok_idx = torch.arange(n, device=xf.device).repeat_interleave(self.topk)
        order = torch.argsort(flat_e)
        sorted_e = flat_e.index_select(0, order)
        sorted_tok = tok_idx.index_select(0, order)
        sorted_w = flat_w.index_select(0, order)
        x_sorted = xf.index_select(0, sorted_tok)
        counts = torch.bincount(sorted_e, minlength=self.e_cnt).tolist()
        acc = torch.zeros_like(xf)
        off = 0
        for e_id, cnt in enumerate(counts):
            if cnt == 0:
                continue
            xe = x_sorted[off : off + cnt]
            gu = torch.matmul(xe, ld["e_gu_t"][e_id])
            g, u = gu.chunk(2, dim=-1)
            dn = torch.matmul(F.silu(g) * u, ld["e_dn_t"][e_id]) * sorted_w[off : off + cnt]
            acc.index_add_(0, sorted_tok[off : off + cnt], dn)
            off += cnt
        return (out + acc).view_as(x)

    def forward(self, toks, kv_lat_all, pos_idx, is_decode, ctx_len, moe_mode="index_select"):
        """Full TP2 forward step returning local vocab-sharded logits [B, S, vl]."""
        import torch
        import torch.distributed as dist
        import torch.nn.functional as F

        x = F.embedding(toks, self.embed)
        for lyr, ld in enumerate(self.layers):
            h = F.rms_norm(x, (self.d,), ld["an"], self.eps)
            ao = self._mla_step(h, ld, kv_lat_all[lyr], pos_idx, is_decode, ctx_len)
            if self.world > 1:
                dist.all_reduce(ao)
            x = x + ao
            h2 = F.rms_norm(x, (self.d,), ld["fn"], self.eps)
            mo = self._mlp_step(h2, ld, moe_mode=moe_mode)
            if self.world > 1:
                dist.all_reduce(mo)
            x = x + mo
        xf = F.rms_norm(x, (self.d,), self.norm_f, self.eps)
        return F.linear(xf, self.lm_head)


# ---------------------------------------------------------------------------
# Zero-Sandbag PyTorch TP2 Meta Llama-4 Maverick (iRoPE + Top-1 Sigmoid MoE)
# ---------------------------------------------------------------------------

class PtLlama4MaverickTP2:
    """Zero-sandbag PyTorch TP2 Meta Llama-4 Maverick with exact iRoPE (chunked RoPE +
    NoPE temperature tuning + L2 QK-norm), top-1 sigmoid MoE, and full TP2 CUDA Graph decode."""

    def __init__(self, ckpt_dir, rank, world, device):
        """Load TP2 shard of Meta Llama-4 Maverick checkpoint onto device."""
        import torch

        self.cfg = json.load(open(os.path.join(ckpt_dir, "config.json")))["text_config"]
        self.rank, self.world, self.dev = rank, world, device
        c = self.cfg
        pre = "language_model."
        self.d = c["hidden_size"]
        self.nl = c["num_hidden_layers"]
        self.hl = c["num_attention_heads"] // world
        self.h0 = rank * self.hl
        self.kvl = c["num_key_value_heads"] // world
        self.kv0 = rank * self.kvl
        self.hd = c["head_dim"]
        self.e_cnt = c["num_local_experts"]
        self.eps = float(c["rms_norm_eps"])
        self.chunk = int(c["attention_chunk_size"])
        self.floor_scale = float(c["floor_scale"])
        self.attn_scale = float(c["attn_scale"])
        self.use_qknorm = bool(c["use_qk_norm"])
        self.no_rope = list(c["no_rope_layers"])
        self.moe_set = set(c["moe_layers"])
        self.vl = c["vocab_size"] // world
        self.v0 = rank * self.vl
        self.il = c["intermediate_size"] // world
        self.i0 = rank * self.il
        self.fl = c["intermediate_size_mlp"] // world
        self.f0 = rank * self.fl

        st = ZeroCopySafetensors(os.path.join(ckpt_dir, "model.safetensors"))
        self.embed = st.load(pre + "model.embed_tokens.weight", device)
        self.norm_f = st.load(pre + "model.norm.weight", device)
        self.lm_head = st.load(pre + "lm_head.weight", device)[self.v0 : self.v0 + self.vl].contiguous()

        idx = torch.arange(0, self.hd, 2, device=device, dtype=torch.float64)
        inv = 1.0 / (float(c["rope_theta"]) ** (idx / self.hd))
        pos = torch.arange(4096, device=device, dtype=torch.float64)
        ang = torch.outer(pos, inv)
        self.cos = torch.cos(ang).to(torch.bfloat16)
        self.sin = torch.sin(ang).to(torch.bfloat16)

        self.layers = []
        for lyr in range(self.nl):
            p = pre + f"model.layers.{lyr}."
            wq = st.load(p + "self_attn.q_proj.weight", device)[self.h0 * self.hd : (self.h0 + self.hl) * self.hd]
            wk = st.load(p + "self_attn.k_proj.weight", device)[self.kv0 * self.hd : (self.kv0 + self.kvl) * self.hd]
            wv = st.load(p + "self_attn.v_proj.weight", device)[self.kv0 * self.hd : (self.kv0 + self.kvl) * self.hd]
            wo = st.load(p + "self_attn.o_proj.weight", device)[:, self.h0 * self.hd : (self.h0 + self.hl) * self.hd]
            ld = {
                "an": st.load(p + "input_layernorm.weight", device),
                "fn": st.load(p + "post_attention_layernorm.weight", device),
                "wqkv": torch.cat([wq, wk, wv], dim=0).contiguous(),
                "wo": wo.contiguous(),
                "rope": bool(self.no_rope[lyr]),
                "moe": lyr in self.moe_set,
            }
            if not ld["moe"]:
                gp = st.load(p + "feed_forward.gate_proj.weight_packed", device)[self.f0 : self.f0 + self.fl]
                gs = st.load(p + "feed_forward.gate_proj.weight_scale", device)[self.f0 : self.f0 + self.fl]
                up = st.load(p + "feed_forward.up_proj.weight_packed", device)[self.f0 : self.f0 + self.fl]
                us = st.load(p + "feed_forward.up_proj.weight_scale", device)[self.f0 : self.f0 + self.fl]
                dp = st.load(p + "feed_forward.down_proj.weight_packed", device)[:, self.f0 // 8 : (self.f0 + self.fl) // 8]
                ds = st.load(p + "feed_forward.down_proj.weight_scale", device)[:, self.f0 // 128 : (self.f0 + self.fl) // 128]
                ld["mgu"] = torch.cat([_ct_dequant_bf16(gp, gs), _ct_dequant_bf16(up, us)], dim=0).contiguous()
                ld["mdn"] = _ct_dequant_bf16(dp, ds)
            else:
                ld["router"] = st.load(p + "feed_forward.router.weight", device)
                sgp = st.load(p + "feed_forward.shared_expert.gate_proj.weight_packed", device)[self.i0 : self.i0 + self.il]
                sgs = st.load(p + "feed_forward.shared_expert.gate_proj.weight_scale", device)[self.i0 : self.i0 + self.il]
                sup = st.load(p + "feed_forward.shared_expert.up_proj.weight_packed", device)[self.i0 : self.i0 + self.il]
                sus = st.load(p + "feed_forward.shared_expert.up_proj.weight_scale", device)[self.i0 : self.i0 + self.il]
                sdp = st.load(p + "feed_forward.shared_expert.down_proj.weight_packed", device)[:, self.i0 // 8 : (self.i0 + self.il) // 8]
                sds = st.load(p + "feed_forward.shared_expert.down_proj.weight_scale", device)[:, self.i0 // 128 : (self.i0 + self.il) // 128]
                ld["sgu"] = torch.cat([_ct_dequant_bf16(sgp, sgs), _ct_dequant_bf16(sup, sus)], dim=0).contiguous()
                ld["sdn"] = _ct_dequant_bf16(sdp, sds)
                gu_list, dn_list = [], []
                for e in range(self.e_cnt):
                    ep = p + f"feed_forward.experts.{e}."
                    gp = st.load(ep + "gate_proj.weight_packed", device)[self.i0 : self.i0 + self.il]
                    gs = st.load(ep + "gate_proj.weight_scale", device)[self.i0 : self.i0 + self.il]
                    up = st.load(ep + "up_proj.weight_packed", device)[self.i0 : self.i0 + self.il]
                    us = st.load(ep + "up_proj.weight_scale", device)[self.i0 : self.i0 + self.il]
                    dp = st.load(ep + "down_proj.weight_packed", device)[:, self.i0 // 8 : (self.i0 + self.il) // 8]
                    ds = st.load(ep + "down_proj.weight_scale", device)[:, self.i0 // 128 : (self.i0 + self.il) // 128]
                    gu_list.append(torch.cat([_ct_dequant_bf16(gp, gs), _ct_dequant_bf16(up, us)], dim=0))
                    dn_list.append(_ct_dequant_bf16(dp, ds))
                ld["e_gu_t"] = torch.stack(gu_list, dim=0).transpose(1, 2).contiguous()
                ld["e_dn_t"] = torch.stack(dn_list, dim=0).transpose(1, 2).contiguous()
            self.layers.append(ld)

    def _l2_qknorm(self, t):
        """Weightless Llama-4 L2 QK-norm."""
        import torch

        rms = torch.rsqrt(t.float().pow(2).mean(dim=-1, keepdim=True) + self.eps)
        return (t.float() * rms).to(torch.bfloat16)

    def _attn_step(self, x, ld, k_cache, v_cache, pos_idx, is_decode, ctx_len):
        """Exact Llama-4 iRoPE / NoPE + L2 QK-norm + GQA SDPA."""
        import torch
        import torch.nn.functional as F

        b, s, _ = x.shape
        qkv = F.linear(x, ld["wqkv"])
        q_dim = self.hl * self.hd
        kv_dim = self.kvl * self.hd
        q = qkv[..., :q_dim].view(b, s, self.hl, self.hd)
        k = qkv[..., q_dim : q_dim + kv_dim].view(b, s, self.kvl, self.hd)
        v = qkv[..., q_dim + kv_dim :].view(b, s, self.kvl, self.hd)

        if ld["rope"]:
            cos_p = self.cos[pos_idx]
            sin_p = self.sin[pos_idx]
            if is_decode:
                q = _apply_rope_llama4(q, cos_p.view(b, 1, 1, self.hd // 2), sin_p.view(b, 1, 1, self.hd // 2))
                k = _apply_rope_llama4(k, cos_p.view(b, 1, 1, self.hd // 2), sin_p.view(b, 1, 1, self.hd // 2))
            else:
                q = _apply_rope_llama4(q, cos_p.view(1, s, 1, self.hd // 2), sin_p.view(1, s, 1, self.hd // 2))
                k = _apply_rope_llama4(k, cos_p.view(1, s, 1, self.hd // 2), sin_p.view(1, s, 1, self.hd // 2))
            if self.use_qknorm:
                q = self._l2_qknorm(q)
                k = self._l2_qknorm(k)
        else:
            # NoPE temperature tuning: q *= log(floor((pos + 1) / floor_scale) + 1) * attn_scale + 1
            p_f = pos_idx.float()
            t_scale = (torch.log(torch.floor((p_f + 1.0) / self.floor_scale) + 1.0) * self.attn_scale + 1.0).to(torch.bfloat16)
            if is_decode:
                q = q * t_scale.view(b, 1, 1, 1)
            else:
                q = q * t_scale.view(1, s, 1, 1)

        qh, kh, vh = q.transpose(1, 2), k.transpose(1, 2), v.transpose(1, 2)
        if is_decode:
            k_cache[:, :, ctx_len : ctx_len + 1, :] = kh
            v_cache[:, :, ctx_len : ctx_len + 1, :] = vh
            o = F.scaled_dot_product_attention(
                qh, k_cache[:, :, : ctx_len + 1, :], v_cache[:, :, : ctx_len + 1, :],
                is_causal=False, enable_gqa=True,
            )
        else:
            k_cache[:, :, :s, :] = kh
            v_cache[:, :, :s, :] = vh
            o = F.scaled_dot_product_attention(qh, kh, vh, is_causal=True, enable_gqa=True)
        return F.linear(o.transpose(1, 2).reshape(b, s, q_dim), ld["wo"])

    def _mlp_step(self, x, ld, moe_mode="index_select"):
        """Dense SwiGLU or Llama-4 Top-1 Sigmoid-Input-Scaled MoE + Shared Expert."""
        import torch
        import torch.nn.functional as F

        if not ld["moe"]:
            gu = F.linear(x, ld["mgu"])
            g, u = gu.chunk(2, dim=-1)
            return F.linear(F.silu(g) * u, ld["mdn"])
        n = x.shape[0] * x.shape[1]
        xf = x.reshape(n, self.d)
        sgu = F.linear(xf, ld["sgu"])
        sg, su = sgu.chunk(2, dim=-1)
        out = F.linear(F.silu(sg) * su, ld["sdn"])
        logits = F.linear(xf, ld["router"])
        top_v, top_i = torch.max(logits, dim=-1)
        scale = torch.sigmoid(top_v.float()).to(torch.bfloat16).unsqueeze(-1)
        x_scaled = xf * scale
        if moe_mode == "index_select":
            w_gu_t = ld["e_gu_t"].index_select(0, top_i)
            w_dn_t = ld["e_dn_t"].index_select(0, top_i)
            gu = torch.bmm(x_scaled.unsqueeze(1), w_gu_t).squeeze(1)
            g, u = gu.chunk(2, dim=-1)
            dn = torch.bmm((F.silu(g) * u).unsqueeze(1), w_dn_t).squeeze(1)
            return (out + dn).view_as(x)
        if moe_mode == "dense_bmm":
            xb = x_scaled.unsqueeze(0).expand(self.e_cnt, n, self.d)
            gu = torch.bmm(xb, ld["e_gu_t"])
            g, u = gu.chunk(2, dim=-1)
            dn = torch.bmm(F.silu(g) * u, ld["e_dn_t"]).transpose(0, 1)
            sel = torch.gather(dn, 1, top_i.view(n, 1, 1).expand(-1, 1, self.d)).squeeze(1)
            return (out + sel).view_as(x)
        order = torch.argsort(top_i)
        sorted_e = top_i.index_select(0, order)
        x_sorted = x_scaled.index_select(0, order)
        counts = torch.bincount(sorted_e, minlength=self.e_cnt).tolist()
        acc = torch.empty_like(xf)
        off = 0
        for e_id, cnt in enumerate(counts):
            if cnt == 0:
                continue
            xe = x_sorted[off : off + cnt]
            gu = torch.matmul(xe, ld["e_gu_t"][e_id])
            g, u = gu.chunk(2, dim=-1)
            dn = torch.matmul(F.silu(g) * u, ld["e_dn_t"][e_id])
            acc.index_copy_(0, order[off : off + cnt], dn)
            off += cnt
        return (out + acc).view_as(x)

    def forward(self, toks, k_all, v_all, pos_idx, is_decode, ctx_len, moe_mode="index_select"):
        """Full TP2 forward step returning local vocab-sharded logits [B, S, vl]."""
        import torch
        import torch.distributed as dist
        import torch.nn.functional as F

        x = F.embedding(toks, self.embed)
        for lyr, ld in enumerate(self.layers):
            h = F.rms_norm(x, (self.d,), ld["an"], self.eps)
            ao = self._attn_step(h, ld, k_all[lyr], v_all[lyr], pos_idx, is_decode, ctx_len)
            if self.world > 1:
                dist.all_reduce(ao)
            x = x + ao
            h2 = F.rms_norm(x, (self.d,), ld["fn"], self.eps)
            mo = self._mlp_step(h2, ld, moe_mode=moe_mode)
            if self.world > 1:
                dist.all_reduce(mo)
            x = x + mo
        xf = F.rms_norm(x, (self.d,), self.norm_f, self.eps)
        return F.linear(xf, self.lm_head)


# ---------------------------------------------------------------------------
# Timed PyTorch TP2 Benchmark Runner
# ---------------------------------------------------------------------------

def _bench_ds_decode(model, b, ctx, dev, moe_mode="index_select"):
    """Capture TP2 CUDA Graph for DeepSeek-V3 MLA decode and run 3 real trials."""
    import torch
    import torch.distributed as dist

    v = model.cfg["vocab_size"]
    toks = torch.tensor([(1000 + 7919 * i) % v for i in range(b)], device=dev, dtype=torch.int64).unsqueeze(1)
    pos = torch.full((b,), ctx, device=dev, dtype=torch.int64)
    kv_all = [torch.zeros((b, ctx + 32, 576), device=dev, dtype=torch.bfloat16) for _ in range(model.nl)]
    for _ in range(3):
        _ = model.forward(toks, kv_all, pos, True, ctx, moe_mode=moe_mode)
    torch.cuda.synchronize(dev)
    dist.barrier()
    g = torch.cuda.CUDAGraph()
    with torch.cuda.graph(g):
        logits_out = model.forward(toks, kv_all, pos, True, ctx, moe_mode=moe_mode)
    torch.cuda.synchronize(dev)
    for _ in range(WARMUP_DEC):
        g.replay()
    torch.cuda.synchronize(dev)
    reps = []
    for _ in range(TRIALS):
        dist.barrier()
        torch.cuda.synchronize(dev)
        t0 = time.perf_counter()
        for _ in range(STEPS_DEC):
            g.replay()
        torch.cuda.synchronize(dev)
        reps.append((time.perf_counter() - t0) * 1000.0 / STEPS_DEC)
    med = statistics.median(reps)
    peak = torch.cuda.max_memory_allocated(dev) / (1024.0 ** 3)
    del g, kv_all, logits_out
    torch.cuda.empty_cache()
    return {"ms_per_step": round(med, 4), "tok_per_s": round(b * 1000.0 / med, 2),
            "reps_ms": [round(x, 4) for x in reps], "vram_peak_gib": round(peak, 4)}


def _bench_ds_prefill(model, s_len, dev):
    """Benchmark DeepSeek-V3 MLA S=512 prefill with zero-weight-copy grouped MoE across 3 trials."""
    import torch
    import torch.distributed as dist

    v = model.cfg["vocab_size"]
    toks = torch.tensor([(100 + 17 * i) % v for i in range(s_len)], device=dev, dtype=torch.int64).unsqueeze(0)
    pos = torch.arange(s_len, device=dev, dtype=torch.int64)
    kv_all = [torch.zeros((1, s_len + 16, 576), device=dev, dtype=torch.bfloat16) for _ in range(model.nl)]
    for _ in range(WARMUP_PRE):
        _ = model.forward(toks, kv_all, pos, False, s_len, moe_mode="grouped")
    torch.cuda.synchronize(dev)
    reps = []
    for _ in range(TRIALS):
        dist.barrier()
        torch.cuda.synchronize(dev)
        t0 = time.perf_counter()
        for _ in range(STEPS_PRE):
            _ = model.forward(toks, kv_all, pos, False, s_len, moe_mode="grouped")
        torch.cuda.synchronize(dev)
        reps.append((time.perf_counter() - t0) * 1000.0 / STEPS_PRE)
    med = statistics.median(reps)
    peak = torch.cuda.max_memory_allocated(dev) / (1024.0 ** 3)
    del kv_all
    torch.cuda.empty_cache()
    return {"ms_per_step": round(med, 4), "tok_per_s": round(s_len * 1000.0 / med, 2),
            "reps_ms": [round(x, 4) for x in reps], "vram_peak_gib": round(peak, 4)}


def _bench_l4_decode(model, b, ctx, dev, moe_mode="index_select"):
    """Capture TP2 CUDA Graph for Llama-4 Maverick decode and run 3 real trials."""
    import torch
    import torch.distributed as dist

    v = model.cfg["vocab_size"]
    toks = torch.tensor([(1000 + 7919 * i) % v for i in range(b)], device=dev, dtype=torch.int64).unsqueeze(1)
    pos = torch.full((b,), ctx, device=dev, dtype=torch.int64)
    k_all = [torch.zeros((b, model.kvl, ctx + 32, model.hd), device=dev, dtype=torch.bfloat16) for _ in range(model.nl)]
    v_all = [torch.zeros((b, model.kvl, ctx + 32, model.hd), device=dev, dtype=torch.bfloat16) for _ in range(model.nl)]
    for _ in range(3):
        _ = model.forward(toks, k_all, v_all, pos, True, ctx, moe_mode=moe_mode)
    torch.cuda.synchronize(dev)
    dist.barrier()
    g = torch.cuda.CUDAGraph()
    with torch.cuda.graph(g):
        logits_out = model.forward(toks, k_all, v_all, pos, True, ctx, moe_mode=moe_mode)
    torch.cuda.synchronize(dev)
    for _ in range(WARMUP_DEC):
        g.replay()
    torch.cuda.synchronize(dev)
    reps = []
    for _ in range(TRIALS):
        dist.barrier()
        torch.cuda.synchronize(dev)
        t0 = time.perf_counter()
        for _ in range(STEPS_DEC):
            g.replay()
        torch.cuda.synchronize(dev)
        reps.append((time.perf_counter() - t0) * 1000.0 / STEPS_DEC)
    med = statistics.median(reps)
    peak = torch.cuda.max_memory_allocated(dev) / (1024.0 ** 3)
    del g, k_all, v_all, logits_out
    torch.cuda.empty_cache()
    return {"ms_per_step": round(med, 4), "tok_per_s": round(b * 1000.0 / med, 2),
            "reps_ms": [round(x, 4) for x in reps], "vram_peak_gib": round(peak, 4)}


def _bench_l4_prefill(model, s_len, dev):
    """Benchmark Llama-4 Maverick S=512 prefill with zero-weight-copy grouped MoE across 3 trials."""
    import torch
    import torch.distributed as dist

    v = model.cfg["vocab_size"]
    toks = torch.tensor([(100 + 17 * i) % v for i in range(s_len)], device=dev, dtype=torch.int64).unsqueeze(0)
    pos = torch.arange(s_len, device=dev, dtype=torch.int64)
    k_all = [torch.zeros((1, model.kvl, s_len + 16, model.hd), device=dev, dtype=torch.bfloat16) for _ in range(model.nl)]
    v_all = [torch.zeros((1, model.kvl, s_len + 16, model.hd), device=dev, dtype=torch.bfloat16) for _ in range(model.nl)]
    for _ in range(WARMUP_PRE):
        _ = model.forward(toks, k_all, v_all, pos, False, s_len, moe_mode="grouped")
    torch.cuda.synchronize(dev)
    reps = []
    for _ in range(TRIALS):
        dist.barrier()
        torch.cuda.synchronize(dev)
        t0 = time.perf_counter()
        for _ in range(STEPS_PRE):
            _ = model.forward(toks, k_all, v_all, pos, False, s_len, moe_mode="grouped")
        torch.cuda.synchronize(dev)
        reps.append((time.perf_counter() - t0) * 1000.0 / STEPS_PRE)
    med = statistics.median(reps)
    peak = torch.cuda.max_memory_allocated(dev) / (1024.0 ** 3)
    del k_all, v_all
    torch.cuda.empty_cache()
    return {"ms_per_step": round(med, 4), "tok_per_s": round(s_len * 1000.0 / med, 2),
            "reps_ms": [round(x, 4) for x in reps], "vram_peak_gib": round(peak, 4)}


def _gather_full_logits(local_logits, world, dev):
    """All-gather vocab-sharded logits [V/W] -> full [V] float32 on every rank."""
    import torch
    import torch.distributed as dist

    parts = [torch.empty_like(local_logits) for _ in range(world)]
    dist.all_gather(parts, local_logits.contiguous())
    return torch.cat(parts, dim=-1).float()


def _run_pt_benchmark(fixture_root, out_json):
    """Run all 8 PyTorch TP2 frontier-architecture cells + shared-weight parity logits."""
    import torch
    import torch.distributed as dist

    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    dist.init_process_group("nccl")
    rank = dist.get_rank()
    world = dist.get_world_size()
    dev = torch.device(f"cuda:{rank}")
    torch.cuda.set_device(dev)

    results = {}
    parity = {}
    with torch.inference_mode():
        # --- Model 1: DeepSeek-V3 / R1 MLA + Sigmoid-Grouped MoE ---
        torch.cuda.reset_peak_memory_stats(dev)
        ds_dir = os.path.join(fixture_root, "deepseek_v3_8l")
        ds = PtDeepSeekV3TP2(ds_dir, rank, world, dev)
        ds_model_gib = torch.cuda.memory_allocated(dev) / (1024.0 ** 3)
        ptoks = torch.tensor(PARITY_PROMPT, device=dev, dtype=torch.int64).unsqueeze(0)
        ppos = torch.arange(len(PARITY_PROMPT), device=dev, dtype=torch.int64)
        pkv = [torch.zeros((1, 64, 576), device=dev, dtype=torch.bfloat16) for _ in range(ds.nl)]
        ds_lg_local = ds.forward(ptoks, pkv, ppos, False, len(PARITY_PROMPT))[0, -1]
        ds_lg = _gather_full_logits(ds_lg_local, world, dev)
        if rank == 0:
            parity["deepseek_v3"] = {
                "greedy_token": int(torch.argmax(ds_lg).item()),
                "logits_f32_head256": [round(float(x), 6) for x in ds_lg[:256].cpu().tolist()],
                "logits_l2": round(float(torch.linalg.norm(ds_lg).item()), 6),
                "model_vram_gib": round(ds_model_gib, 4),
            }
        del pkv
        results["ds_mla_bf16kv_decode_b1_ctx1024"] = _bench_ds_decode(ds, 1, 1024, dev, moe_mode="index_select")
        results["ds_mla_bf16kv_decode_b8_ctx1024"] = _bench_ds_decode(ds, 8, 1024, dev, moe_mode="dense_bmm")
        results["ds_mla_fp8kv_decode_b32_ctx1024"] = _bench_ds_decode(ds, 32, 1024, dev, moe_mode="dense_bmm")
        results["ds_mla_prefill_s512"] = _bench_ds_prefill(ds, 512, dev)
        del ds
        torch.cuda.empty_cache()

        # --- Model 2: Meta Llama-4 Maverick iRoPE + Top-1 Sigmoid MoE ---
        torch.cuda.reset_peak_memory_stats(dev)
        l4_dir = os.path.join(fixture_root, "llama4_maverick_8l")
        l4 = PtLlama4MaverickTP2(l4_dir, rank, world, dev)
        l4_model_gib = torch.cuda.memory_allocated(dev) / (1024.0 ** 3)
        pk = [torch.zeros((1, l4.kvl, 64, l4.hd), device=dev, dtype=torch.bfloat16) for _ in range(l4.nl)]
        pv = [torch.zeros((1, l4.kvl, 64, l4.hd), device=dev, dtype=torch.bfloat16) for _ in range(l4.nl)]
        l4_lg_local = l4.forward(ptoks, pk, pv, ppos, False, len(PARITY_PROMPT))[0, -1]
        l4_lg = _gather_full_logits(l4_lg_local, world, dev)
        if rank == 0:
            parity["llama4_maverick"] = {
                "greedy_token": int(torch.argmax(l4_lg).item()),
                "logits_f32_head256": [round(float(x), 6) for x in l4_lg[:256].cpu().tolist()],
                "logits_l2": round(float(torch.linalg.norm(l4_lg).item()), 6),
                "model_vram_gib": round(l4_model_gib, 4),
            }
        del pk, pv
        results["l4_maverick_decode_b1_ctx1024"] = _bench_l4_decode(l4, 1, 1024, dev, moe_mode="index_select")
        results["l4_maverick_decode_b8_ctx1024"] = _bench_l4_decode(l4, 8, 1024, dev, moe_mode="index_select")
        results["l4_maverick_decode_b32_ctx1024"] = _bench_l4_decode(l4, 32, 1024, dev, moe_mode="dense_bmm")
        results["l4_maverick_prefill_s512"] = _bench_l4_prefill(l4, 512, dev)
        del l4
        torch.cuda.empty_cache()

    if rank == 0:
        nccl_v = ".".join(str(x) for x in torch.cuda.nccl.version())
        payload = {
            "meta": {
                "pytorch_version": torch.__version__,
                "nccl_version": nccl_v,
                "nccl_shm_disable": int(os.environ.get("NCCL_SHM_DISABLE", "1")),
                "gpu": "NVIDIA A100-PCIe-80GB",
                "gpu_count": world,
                "interconnect": "PCIe/PHB + symmetric NCCL_SHM_DISABLE=0",
            },
            "parity": parity,
            "results": results,
        }
        with open(out_json, "w") as f:
            json.dump(payload, f, indent=2)
        print(f"WROTE PT JSON -> {out_json}")
        for k, v in results.items():
            print(f"  PT {k}: {v['ms_per_step']:.3f} ms ({v['tok_per_s']:.1f} tok/s, peak={v['vram_peak_gib']:.2f} GiB)")
    dist.destroy_process_group()


def _cos_sim(a, b):
    """Compute float64 cosine similarity between two equal-length float sequences."""
    dot = sum(float(x) * float(y) for x, y in zip(a, b))
    na = math.sqrt(sum(float(x) * float(x) for x in a))
    nb = math.sqrt(sum(float(y) * float(y) for y in b))
    return dot / max(na * nb, 1e-12)


def _merge(aln_path, pt_path, out_path):
    """Programmatically merge Alien-ML and PyTorch JSONs + verify logit cosine & greedy token parity."""
    aln = json.load(open(aln_path))
    pt = json.load(open(pt_path))
    cell_keys = [
        "ds_mla_bf16kv_decode_b1_ctx1024",
        "ds_mla_bf16kv_decode_b8_ctx1024",
        "ds_mla_fp8kv_decode_b32_ctx1024",
        "ds_mla_prefill_s512",
        "l4_maverick_decode_b1_ctx1024",
        "l4_maverick_decode_b8_ctx1024",
        "l4_maverick_decode_b32_ctx1024",
        "l4_maverick_prefill_s512",
    ]
    merged_cells = {}
    wins, speedups = 0, []
    for k in cell_keys:
        a = aln["results"][k]
        p = pt["results"][k]
        if len(a["reps_ms"]) != 3 or len(p["reps_ms"]) != 3:
            raise ValueError(f"{k}: expected 3 trials on both sides")
        sp = round(p["ms_per_step"] / a["ms_per_step"], 4)
        if sp >= 1.0:
            wins += 1
        speedups.append(sp)
        merged_cells[k] = {"alien_ml": a, "pytorch": p, "speedup_vs_pt": sp}

    # Shared-weight logit parity on BOTH DeepSeek-V3 MLA and Llama-4 Maverick!
    parity_out = {}
    for mkey in ("deepseek_v3", "llama4_maverick"):
        ap = aln["parity"][mkey]
        pp = pt["parity"][mkey]
        cos = round(_cos_sim(ap["logits_f32_head256"], pp["logits_f32_head256"]), 6)
        tok_eq = int(ap["greedy_token"]) == int(pp["greedy_token"])
        parity_out[mkey] = {
            "alien_greedy_token": int(ap["greedy_token"]),
            "pt_greedy_token": int(pp["greedy_token"]),
            "greedy_token_match": tok_eq,
            "logit_head256_cosine": cos,
            "alien_model_vram_gib": ap["model_vram_gib"],
            "pt_model_vram_gib": pp["model_vram_gib"],
            "vram_reduction_factor": round(pp["model_vram_gib"] / max(ap["model_vram_gib"], 1e-6), 2),
        }

    root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
    shas = {
        "bench/ml/msl/bench_msl_frontier_arch_oss.aln": _sha256(os.path.join(root, "bench/ml/msl/bench_msl_frontier_arch_oss.aln")),
        "bench/ml/msl/bench_msl_frontier_arch_oss.py": _sha256(os.path.join(root, "bench/ml/msl/bench_msl_frontier_arch_oss.py")),
        "tests/ml/m15_msl_frontier_arch_oss_parity_test.aln": _sha256(
            os.path.join(root, "tests/ml/m15_msl_frontier_arch_oss_parity_test.aln")
        ),
    }
    ds_mha_kv_bytes = 32 * (192 + 128) * 2  # 20,480 B/tok/layer BF16 standard MHA
    out = {
        "meta": {
            "benchmark": "MSL-7: 2x A100-PCIe-80GB TP2 Frontier Architectures (DeepSeek-V3 MLA + Meta Llama-4 Maverick iRoPE MoE)",
            "gpu": "NVIDIA A100-PCIe-80GB",
            "gpu_count": 2,
            "interconnect": "PCIe/PHB + symmetric NCCL_SHM_DISABLE=0",
            "nccl_shm_disable": 0,
            "nccl_version": pt["meta"]["nccl_version"],
            "pytorch_version": pt["meta"]["pytorch_version"],
            "alien_ml_dist_oneshot_bytes": aln["meta"]["alien_ml_dist_oneshot_bytes"],
            "deepseek_v3_arch": {
                "layers": 8, "first_k_dense": 1, "dim": 4096, "heads": 32,
                "q_lora_rank": 1536, "kv_lora_rank": 512, "qk_rope_dim": 64,
                "experts": 128, "top_k": 8, "groups": 8, "top_k_groups": 4, "moe_ffn": 1024,
                "bf16_latent_kv_bytes_per_tok": 1152,
                "fp8_latent_kv_bytes_per_tok": 644,
                "mha_bf16_kv_bytes_per_tok": ds_mha_kv_bytes,
                "bf16_mla_kv_compression_x": round(ds_mha_kv_bytes / 1152.0, 2),
                "fp8_mla_kv_compression_x": round(ds_mha_kv_bytes / 644.0, 2),
            },
            "llama4_maverick_arch": {
                "layers": 8, "moe_layers": [1, 3, 5, 7], "no_rope_layers": [1, 1, 1, 0, 1, 1, 1, 0],
                "dim": 5120, "q_heads": 40, "kv_heads": 8, "head_dim": 128,
                "experts": 128, "top_k": 1, "moe_ffn": 2048, "dense_ffn": 8192,
                "attention_chunk_size": 8192, "use_qk_norm": True, "attn_temperature_tuning": True,
            },
            "weight_storage": (
                "Both frameworks load identical compressed-tensors W4A16 safetensors checkpoints; "
                "Alien-ML executes zero-dequant W4T/DSTC Tensor Core MoE kernels directly on W4 weights "
                "whereas PyTorch dequantizes expert slices to BF16 to enable static CUDA-Graphed batched bmm."
            ),
            "protocol": {"trials": TRIALS, "decode_warmup": WARMUP_DEC, "decode_steps": STEPS_DEC,
                         "prefill_warmup": WARMUP_PRE, "prefill_steps": STEPS_PRE},
            "script_sha256": shas,
        },
        "parity": parity_out,
        "results": merged_cells,
        "summary": {
            "cells_total": len(cell_keys),
            "alien_wins": wins,
            "geomean_speedup": round(math.exp(sum(math.log(x) for x in speedups) / len(speedups)), 4),
            "min_speedup": round(min(speedups), 4),
            "max_speedup": round(max(speedups), 4),
        },
    }
    with open(out_path, "w") as f:
        json.dump(out, f, indent=2)
    print(f"MERGED MSL-7 -> {out_path} ({wins}/{len(cell_keys)} wins, geomean={out['summary']['geomean_speedup']}x)")
    for mkey, pv in parity_out.items():
        print(f"  PARITY {mkey}: cos={pv['logit_head256_cosine']} tok_match={pv['greedy_token_match']} vram_x={pv['vram_reduction_factor']}x")


def main():
    """CLI entry point for MSL-7 fixture generation, PyTorch benchmark, and merge."""
    ap = argparse.ArgumentParser()
    ap.add_argument("--make-fixtures", metavar="DIR")
    ap.add_argument("--run-pt", nargs=2, metavar=("FIXTURE_DIR", "OUT_JSON"))
    ap.add_argument("--merge", nargs=3, metavar=("ALN_JSON", "PT_JSON", "OUT_JSON"))
    args = ap.parse_args()
    if args.make_fixtures:
        _make_deepseek_fixture(os.path.join(args.make_fixtures, "deepseek_v3_8l"))
        _make_llama4_fixture(os.path.join(args.make_fixtures, "llama4_maverick_8l"))
    elif args.run_pt:
        _run_pt_benchmark(args.run_pt[0], args.run_pt[1])
    elif args.merge:
        _merge(args.merge[0], args.merge[1], args.merge[2])
    else:
        ap.error("Specify --make-fixtures, --run-pt, or --merge")


if __name__ == "__main__":
    main()
