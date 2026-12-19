#!/usr/bin/env python3
"""Offline lossless F32 PyTorch .bin -> .safetensors converter for DiT-XL/2-256.

Verifies input SHA-256 digests, preserves exact F32 weights (zero precision loss
so both the FP32 PyTorch oracle and the BF16 AlienDiffusion engine consume the
exact same upstream weights), and writes output SHA-256 manifests.
"""

import argparse
import hashlib
import json
import os
import sys
import torch
from safetensors.torch import save_file

PINNED_INPUT_SHA256 = {
    "transformer/diffusion_pytorch_model.bin": "e592d64df5a579691e65d2b245641a00bb070b652e2c5ca775cce20a729ce9d9",
    "vae/diffusion_pytorch_model.bin": "4ec99ed96663e2418dba665762930f9eae8884e6b0a223fd53507931e8446eba",
}


def sha256_file(path: str) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        while True:
            chunk = f.read(8 * 1024 * 1024)
            if not chunk:
                break
            h.update(chunk)
    return h.hexdigest()


def convert_one(src_bin: str, dst_st: str, expected_sha: str | None) -> dict:
    if not os.path.isfile(src_bin):
        raise FileNotFoundError(f"Missing source checkpoint: {src_bin}")
    in_sha = sha256_file(src_bin)
    if expected_sha is not None and in_sha != expected_sha:
        raise ValueError(
            f"SHA-256 mismatch for {src_bin}: got {in_sha}, expected {expected_sha}"
        )
    sd = torch.load(src_bin, map_location="cpu", weights_only=True)
    if not isinstance(sd, dict):
        raise ValueError(f"Expected state_dict dict in {src_bin}")
    clean = {}
    for k, v in sd.items():
        if not isinstance(v, torch.Tensor):
            raise ValueError(f"Non-tensor entry {k!r} in {src_bin}")
        if v.dtype != torch.float32:
            raise ValueError(f"Expected F32 tensor for {k!r}, got {v.dtype}")
        clean[k] = v.contiguous()
    tmp_path = dst_st + ".tmp"
    save_file(clean, tmp_path, metadata={"format": "pt", "source_sha256": in_sha})
    os.replace(tmp_path, dst_st)
    out_sha = sha256_file(dst_st)
    return {
        "source": src_bin,
        "source_sha256": in_sha,
        "output": dst_st,
        "output_sha256": out_sha,
        "num_tensors": len(clean),
        "dtype": "F32",
    }


def main() -> int:
    ap = argparse.ArgumentParser(description="Convert DiT-XL/2 .bin to lossless F32 safetensors")
    ap.add_argument("--dit-dir", required=True, help="Path to local facebook/DiT-XL-2-256 directory")
    ap.add_argument("--expected-transformer-sha256",
                    default=PINNED_INPUT_SHA256["transformer/diffusion_pytorch_model.bin"])
    ap.add_argument("--expected-vae-sha256",
                    default=PINNED_INPUT_SHA256["vae/diffusion_pytorch_model.bin"])
    ap.add_argument("--skip-sha-pin", action="store_true", help="Disable built-in SHA-256 verification")
    ap.add_argument("--remove-old-bf16", action="store_true", help="Remove stale *.bf16.safetensors")
    ap.add_argument("--out-json", default=None, help="Optional JSON summary output path")
    args = ap.parse_args()

    if args.remove_old_bf16:
        for rel in [
            "transformer/diffusion_pytorch_model.bf16.safetensors",
            "vae/decoder.bf16.safetensors",
            "vae/diffusion_pytorch_model.bf16.safetensors",
        ]:
            p = os.path.join(args.dit_dir, rel)
            if os.path.exists(p):
                os.remove(p)

    results = {}
    results["transformer"] = convert_one(
        os.path.join(args.dit_dir, "transformer", "diffusion_pytorch_model.bin"),
        os.path.join(args.dit_dir, "transformer", "diffusion_pytorch_model.safetensors"),
        None if args.skip_sha_pin else args.expected_transformer_sha256,
    )
    results["vae"] = convert_one(
        os.path.join(args.dit_dir, "vae", "diffusion_pytorch_model.bin"),
        os.path.join(args.dit_dir, "vae", "diffusion_pytorch_model.safetensors"),
        None if args.skip_sha_pin else args.expected_vae_sha256,
    )
    summary = {"dit_dir": os.path.abspath(args.dit_dir), "converted": results}
    if args.out_json:
        with open(args.out_json, "w", encoding="utf-8") as f:
            json.dump(summary, f, indent=2, sort_keys=True)
    print(json.dumps(summary, indent=2, sort_keys=True))
    return 0


if __name__ == "__main__":
    sys.exit(main())
