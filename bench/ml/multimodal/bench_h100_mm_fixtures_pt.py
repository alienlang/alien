#!/usr/bin/env python3
"""Streaming deterministic exact-architecture BF16/FP16 safetensors fixture generator
for Multimodal OSS (Whisper Large-v3 1.55B, Qwen3-VL-8B, Flux.1-schnell 12B + VAE).
Uses streaming disk writes (< 1 GB RAM peak, no external safetensors/transformers deps)."""
import argparse, json, math, os, struct, sys
import numpy as np
import torch


def _stream_safetensors(path, specs, dtype_str, seed=1234):
    """specs: list of (name, shape, mean, std). Writes valid safetensors streaming."""
    dt_map = {"F16": (torch.float16, 2), "BF16": (torch.bfloat16, 2), "F32": (torch.float32, 4)}
    tdt, esz = dt_map[dtype_str]
    header = {}
    off = 0
    for name, shape, _m, _s in specs:
        nbytes = math.prod(shape) * esz
        header[name] = {"dtype": dtype_str, "shape": list(shape), "data_offsets": [off, off + nbytes]}
        off += nbytes
    hb = json.dumps(header, separators=(",", ":")).encode("utf-8")
    pad = (8 - (len(hb) % 8)) % 8
    hb += b" " * pad
    os.makedirs(os.path.dirname(path), exist_ok=True)
    g = torch.Generator(device="cuda" if torch.cuda.is_available() else "cpu")
    g.manual_seed(seed)
    dev = "cuda" if torch.cuda.is_available() else "cpu"
    with open(path, "wb") as f:
        f.write(struct.pack("<Q", len(hb)))
        f.write(hb)
        for name, shape, mean, std in specs:
            numel = math.prod(shape)
            t = torch.empty(numel, dtype=torch.float32, device=dev)
            t.normal_(mean=mean, std=std, generator=g)
            tb = t.to(tdt).cpu().view(torch.uint8).numpy()
            f.write(tb.tobytes())
    print(f"[gen] {path}: {len(specs)} tensors, {off / (1024**3):.2f} GiB", flush=True)


def gen_whisper(out_dir):
    os.makedirs(out_dir, exist_ok=True)
    cfg = {
        "model_type": "whisper", "d_model": 1280, "encoder_layers": 32, "decoder_layers": 32,
        "encoder_attention_heads": 20, "decoder_attention_heads": 20,
        "encoder_ffn_dim": 5120, "decoder_ffn_dim": 5120, "num_mel_bins": 128,
        "max_source_positions": 1500, "max_target_positions": 448, "vocab_size": 51866,
    }
    with open(os.path.join(out_dir, "config.json"), "w") as f:
        json.dump(cfg, f, indent=2)
    D, F, V, MS, MT, NM = 1280, 5120, 51866, 1500, 448, 128
    specs = [
        ("model.encoder.conv1.weight", (D, NM, 3), 0.0, 0.02),
        ("model.encoder.conv1.bias", (D,), 0.0, 0.01),
        ("model.encoder.conv2.weight", (D, D, 3), 0.0, 0.02),
        ("model.encoder.conv2.bias", (D,), 0.0, 0.01),
        ("model.encoder.embed_positions.weight", (MS, D), 0.0, 0.02),
        ("model.encoder.layer_norm.weight", (D,), 1.0, 0.02),
        ("model.encoder.layer_norm.bias", (D,), 0.0, 0.01),
    ]
    for i in range(32):
        p = f"model.encoder.layers.{i}."
        specs += [
            (p + "self_attn_layer_norm.weight", (D,), 1.0, 0.02), (p + "self_attn_layer_norm.bias", (D,), 0.0, 0.01),
            (p + "self_attn.q_proj.weight", (D, D), 0.0, 0.02), (p + "self_attn.q_proj.bias", (D,), 0.0, 0.01),
            (p + "self_attn.k_proj.weight", (D, D), 0.0, 0.02),
            (p + "self_attn.v_proj.weight", (D, D), 0.0, 0.02), (p + "self_attn.v_proj.bias", (D,), 0.0, 0.01),
            (p + "self_attn.out_proj.weight", (D, D), 0.0, 0.02), (p + "self_attn.out_proj.bias", (D,), 0.0, 0.01),
            (p + "final_layer_norm.weight", (D,), 1.0, 0.02), (p + "final_layer_norm.bias", (D,), 0.0, 0.01),
            (p + "fc1.weight", (F, D), 0.0, 0.02), (p + "fc1.bias", (F,), 0.0, 0.01),
            (p + "fc2.weight", (D, F), 0.0, 0.02), (p + "fc2.bias", (D,), 0.0, 0.01),
        ]
    specs += [
        ("model.decoder.embed_tokens.weight", (V, D), 0.0, 0.02),
        ("model.decoder.embed_positions.weight", (MT, D), 0.0, 0.02),
        ("model.decoder.layer_norm.weight", (D,), 1.0, 0.02),
        ("model.decoder.layer_norm.bias", (D,), 0.0, 0.01),
    ]
    for i in range(32):
        p = f"model.decoder.layers.{i}."
        specs += [
            (p + "self_attn_layer_norm.weight", (D,), 1.0, 0.02), (p + "self_attn_layer_norm.bias", (D,), 0.0, 0.01),
            (p + "self_attn.q_proj.weight", (D, D), 0.0, 0.02), (p + "self_attn.q_proj.bias", (D,), 0.0, 0.01),
            (p + "self_attn.k_proj.weight", (D, D), 0.0, 0.02),
            (p + "self_attn.v_proj.weight", (D, D), 0.0, 0.02), (p + "self_attn.v_proj.bias", (D,), 0.0, 0.01),
            (p + "self_attn.out_proj.weight", (D, D), 0.0, 0.02), (p + "self_attn.out_proj.bias", (D,), 0.0, 0.01),
            (p + "encoder_attn_layer_norm.weight", (D,), 1.0, 0.02), (p + "encoder_attn_layer_norm.bias", (D,), 0.0, 0.01),
            (p + "encoder_attn.q_proj.weight", (D, D), 0.0, 0.02), (p + "encoder_attn.q_proj.bias", (D,), 0.0, 0.01),
            (p + "encoder_attn.k_proj.weight", (D, D), 0.0, 0.02),
            (p + "encoder_attn.v_proj.weight", (D, D), 0.0, 0.02), (p + "encoder_attn.v_proj.bias", (D,), 0.0, 0.01),
            (p + "encoder_attn.out_proj.weight", (D, D), 0.0, 0.02), (p + "encoder_attn.out_proj.bias", (D,), 0.0, 0.01),
            (p + "final_layer_norm.weight", (D,), 1.0, 0.02), (p + "final_layer_norm.bias", (D,), 0.0, 0.01),
            (p + "fc1.weight", (F, D), 0.0, 0.02), (p + "fc1.bias", (F,), 0.0, 0.01),
            (p + "fc2.weight", (D, F), 0.0, 0.02), (p + "fc2.bias", (D,), 0.0, 0.01),
        ]
    _stream_safetensors(os.path.join(out_dir, "model.safetensors"), specs, "F16", seed=101)


def gen_qwen(out_dir):
    os.makedirs(out_dir, exist_ok=True)
    cfg = {
        "model_type": "qwen3_vl", "tie_word_embeddings": False,
        "image_token_id": 151655, "vision_start_token_id": 151652, "vision_end_token_id": 151653,
        "vision_config": {
            "depth": 27, "hidden_size": 1152, "intermediate_size": 4304, "num_heads": 16,
            "in_channels": 3, "patch_size": 16, "temporal_patch_size": 2, "spatial_merge_size": 2,
            "num_position_embeddings": 2304, "out_hidden_size": 4096, "deepstack_visual_indexes": [8, 16, 24],
        },
        "text_config": {
            "num_hidden_layers": 36, "hidden_size": 4096, "num_attention_heads": 32,
            "num_key_value_heads": 8, "head_dim": 128, "intermediate_size": 12288,
            "vocab_size": 151936, "rope_theta": 5000000.0, "rms_norm_eps": 1e-6,
            "rope_scaling": {"mrope_section": [24, 20, 20]},
        },
    }
    with open(os.path.join(out_dir, "config.json"), "w") as f:
        json.dump(cfg, f, indent=2)
    vd, vf, md, od = 1152, 4304, 1152 * 4, 4096
    specs = [
        ("model.visual.patch_embed.proj.weight", (vd, 3, 2, 16, 16), 0.0, 0.02),
        ("model.visual.patch_embed.proj.bias", (vd,), 0.0, 0.01),
        ("model.visual.pos_embed.weight", (2304, vd), 0.0, 0.02),
    ]
    for l in range(27):
        p = f"model.visual.blocks.{l}."
        specs += [
            (p + "norm1.weight", (vd,), 1.0, 0.02), (p + "norm1.bias", (vd,), 0.0, 0.01),
            (p + "attn.qkv.weight", (3 * vd, vd), 0.0, 0.02), (p + "attn.qkv.bias", (3 * vd,), 0.0, 0.01),
            (p + "attn.proj.weight", (vd, vd), 0.0, 0.02), (p + "attn.proj.bias", (vd,), 0.0, 0.01),
            (p + "norm2.weight", (vd,), 1.0, 0.02), (p + "norm2.bias", (vd,), 0.0, 0.01),
            (p + "mlp.linear_fc1.weight", (vf, vd), 0.0, 0.02), (p + "mlp.linear_fc1.bias", (vf,), 0.0, 0.01),
            (p + "mlp.linear_fc2.weight", (vd, vf), 0.0, 0.02), (p + "mlp.linear_fc2.bias", (vd,), 0.0, 0.01),
        ]
    def _mrg(pfx, nd):
        return [
            (pfx + ".norm.weight", (nd,), 1.0, 0.02), (pfx + ".norm.bias", (nd,), 0.0, 0.01),
            (pfx + ".linear_fc1.weight", (md, md), 0.0, 0.02), (pfx + ".linear_fc1.bias", (md,), 0.0, 0.01),
            (pfx + ".linear_fc2.weight", (od, md), 0.0, 0.02), (pfx + ".linear_fc2.bias", (od,), 0.0, 0.01),
        ]
    specs += _mrg("model.visual.merger", vd)
    for k in range(3):
        specs += _mrg(f"model.visual.deepstack_merger_list.{k}", md)
    td, tf, qw, kvw, hd, tv = 4096, 12288, 32 * 128, 8 * 128, 128, 151936
    specs.append(("model.language_model.embed_tokens.weight", (tv, td), 0.0, 0.02))
    for l in range(36):
        p = f"model.language_model.layers.{l}."
        specs += [
            (p + "input_layernorm.weight", (td,), 1.0, 0.02),
            (p + "self_attn.q_proj.weight", (qw, td), 0.0, 0.02),
            (p + "self_attn.k_proj.weight", (kvw, td), 0.0, 0.02),
            (p + "self_attn.v_proj.weight", (kvw, td), 0.0, 0.02),
            (p + "self_attn.q_norm.weight", (hd,), 1.0, 0.02),
            (p + "self_attn.k_norm.weight", (hd,), 1.0, 0.02),
            (p + "self_attn.o_proj.weight", (td, qw), 0.0, 0.02),
            (p + "post_attention_layernorm.weight", (td,), 1.0, 0.02),
            (p + "mlp.gate_proj.weight", (tf, td), 0.0, 0.02),
            (p + "mlp.up_proj.weight", (tf, td), 0.0, 0.02),
            (p + "mlp.down_proj.weight", (td, tf), 0.0, 0.02),
        ]
    specs += [
        ("model.language_model.norm.weight", (td,), 1.0, 0.02),
        ("lm_head.weight", (tv, td), 0.0, 0.02),
    ]
    _stream_safetensors(os.path.join(out_dir, "model.safetensors"), specs, "BF16", seed=202)


def gen_flux(out_dir, cond_path):
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import bench_flux_pt as fpt
    with torch.device("meta"):
        dit = fpt.FluxTransformer(fpt.FLUX_SCHNELL)
        vae = fpt.VAE(fpt.VAE_FLUX)
    dit_specs = [(k, tuple(v.shape), 1.0 if ("norm" in k and k.endswith(".weight")) else 0.0, 0.02)
                 for k, v in dit.state_dict().items()]
    vae_specs = [(k, tuple(v.shape), 1.0 if ("norm" in k and k.endswith(".weight")) else 0.0, 0.02)
                 for k, v in vae.state_dict().items()]
    _stream_safetensors(os.path.join(out_dir, "transformer", "diffusion_pytorch_model.safetensors"), dit_specs, "BF16", seed=303)
    _stream_safetensors(os.path.join(out_dir, "vae", "diffusion_pytorch_model.safetensors"), vae_specs, "BF16", seed=304)
    cond_specs = [
        ("prompt_embeds", (256, 4096), 0.0, 0.2),
        ("pooled", (768,), 0.0, 0.2),
        ("z0_512", (1024, 64), 0.0, 1.0),
        ("z0_1024", (4096, 64), 0.0, 1.0),
    ]
    _stream_safetensors(cond_path, cond_specs, "BF16", seed=305)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("which", choices=["whisper", "qwen", "flux"])
    ap.add_argument("--out-dir", required=True)
    ap.add_argument("--cond", default="")
    a = ap.parse_args()
    if a.which == "whisper":
        gen_whisper(a.out_dir)
    elif a.which == "qwen":
        gen_qwen(a.out_dir)
    else:
        gen_flux(a.out_dir, a.cond)
