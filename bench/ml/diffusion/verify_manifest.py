#!/usr/bin/env python3
"""Verify pinned checkpoint manifests, licenses, configs, and SHA-256 digests."""

import argparse
import glob
import hashlib
import json
import os
import sys


PINNED_CHECKPOINTS = {
    "flux": {
        "repo_id": "Freepik/flux.1-lite-8B-alpha",
        "commit_sha": "812d376439b6e37b0e6f6dd401b2a98b1effacdb",
        "license": "FLUX.1-dev Non-Commercial License",
        "recommended_steps": "22-30",
        "latency_benchmark_steps": 8,
        "recommended_benchmark_steps": 22,
        "forbidden_shadow_files": [
            "transformer/diffusion_pytorch_model.safetensors",
            "text_encoder_2/model.safetensors",
            "vae/diffusion_pytorch_model.safetensors.index.json",
            "text_encoder/model.safetensors.index.json",
        ],
        "required_files": [
            "transformer/config.json",
            "transformer/diffusion_pytorch_model.safetensors.index.json",
            "transformer/diffusion_pytorch_model-00001-of-00002.safetensors",
            "transformer/diffusion_pytorch_model-00002-of-00002.safetensors",
            "vae/config.json",
            "vae/diffusion_pytorch_model.safetensors",
            "scheduler/scheduler_config.json",
            "text_encoder/config.json",
            "text_encoder/model.safetensors",
            "text_encoder_2/config.json",
            "text_encoder_2/model.safetensors.index.json",
            "text_encoder_2/model-00001-of-00002.safetensors",
            "text_encoder_2/model-00002-of-00002.safetensors",
            "tokenizer/vocab.json",
            "tokenizer/merges.txt",
            "tokenizer_2/tokenizer.json",
        ],
    },
    "dit": {
        "repo_id": "facebook/DiT-XL-2-256",
        "commit_sha": "eab87f77abd5aef071a632f08807fbaab0b704d0",
        "license": "CC-BY-NC-4.0",
        "forbidden_shadow_files": [
            "transformer/diffusion_pytorch_model.safetensors.index.json",
            "vae/diffusion_pytorch_model.safetensors.index.json",
        ],
        "required_files": [
            "transformer/config.json",
            "transformer/diffusion_pytorch_model.bin",
            "transformer/diffusion_pytorch_model.safetensors",
            "vae/config.json",
            "vae/diffusion_pytorch_model.bin",
            "vae/diffusion_pytorch_model.safetensors",
            "scheduler/scheduler_config.json",
        ],
    },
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


def verify_dir(root: str, spec: dict, expected_files: dict | None = None) -> dict:
    for shadow in spec.get("forbidden_shadow_files", []):
        sfull = os.path.join(root, shadow)
        if os.path.lexists(sfull):
            raise RuntimeError(
                f"Ambiguous checkpoint directory: unauthenticated shadow archive exists alongside pinned layout: {sfull}"
            )
    entries = {}
    for rel in spec["required_files"]:
        full = os.path.join(root, rel)
        if not os.path.isfile(full):
            raise FileNotFoundError(f"Missing required checkpoint file: {full}")
        st = os.stat(full)
        digest = sha256_file(full)
        if expected_files is not None:
            exp = expected_files.get(rel)
            if exp is None:
                raise ValueError(f"Expected manifest missing pin for {rel}")
            if exp["sha256"] != digest or exp["bytes"] != st.st_size:
                raise ValueError(
                    f"Checkpoint digest mismatch for {rel}: got ({st.st_size}B, {digest}), "
                    f"expected ({exp['bytes']}B, {exp['sha256']})"
                )
        entries[rel] = {
            "bytes": st.st_size,
            "sha256": digest,
        }
    return {
        "repo_id": spec["repo_id"],
        "commit_sha": spec["commit_sha"],
        "license": spec["license"],
        "files": entries,
    }


def main() -> int:
    ap = argparse.ArgumentParser(description="Verify or generate pinned AlienDiffusion checkpoint manifests")
    ap.add_argument("--flux-dir", required=True)
    ap.add_argument("--dit-dir", required=True)
    ap.add_argument("--out-json", default=None, help="Output path for generated/verified manifest JSON")
    ap.add_argument("--expected-manifest", default=None,
                    help="Pinned manifest JSON to authenticate all file SHA-256 digests against (REQUIRED unless --generate-manifest)")
    ap.add_argument("--generate-manifest", action="store_true",
                    help="Explicitly generate an unauthenticated digest manifest instead of verifying against a pinned manifest")
    args = ap.parse_args()

    if args.generate_manifest:
        if not args.out_json:
            raise SystemExit("ERROR: --generate-manifest requires --out-json")
        out = {
            "flux": verify_dir(args.flux_dir, PINNED_CHECKPOINTS["flux"], None),
            "dit": verify_dir(args.dit_dir, PINNED_CHECKPOINTS["dit"], None),
        }
        with open(args.out_json, "w", encoding="utf-8") as f:
            json.dump(out, f, indent=2, sort_keys=True)
        print(f"[GENERATED] Recorded {len(out['flux']['files'])} FLUX and {len(out['dit']['files'])} DiT digests -> {args.out_json} (unauthenticated)")
        return 0

    if not args.expected_manifest:
        raise SystemExit("ERROR: --expected-manifest is required to authenticate digests (pass --generate-manifest to record a new manifest)")
    with open(args.expected_manifest, "r", encoding="utf-8") as f:
        exp = json.load(f)
    if not isinstance(exp, dict) or "flux" not in exp or "dit" not in exp:
        raise SystemExit("ERROR: expected manifest must contain both 'flux' and 'dit' entries")
    flux_exp = exp["flux"].get("files") if isinstance(exp["flux"], dict) else None
    dit_exp  = exp["dit"].get("files")  if isinstance(exp["dit"], dict)  else None
    if not isinstance(flux_exp, dict) or not flux_exp or not isinstance(dit_exp, dict) or not dit_exp:
        raise SystemExit("ERROR: expected manifest 'files' maps must be non-empty")

    out = {
        "flux": verify_dir(args.flux_dir, PINNED_CHECKPOINTS["flux"], flux_exp),
        "dit": verify_dir(args.dit_dir, PINNED_CHECKPOINTS["dit"], dit_exp),
    }
    if args.out_json:
        with open(args.out_json, "w", encoding="utf-8") as f:
            json.dump(out, f, indent=2, sort_keys=True)
    print(f"[OK] Authenticated {len(out['flux']['files'])} FLUX files and {len(out['dit']['files'])} DiT files against {args.expected_manifest}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
