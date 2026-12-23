#!/usr/bin/env python3
"""bench/ml/train/bench_gemm_parity.py -- cuBLASLt Inode Match & PyTorch GEMM Reference Check.

Performs ldd-to-inode verification confirming AlienTrain-GPU and PyTorch 2.x resolve the exact
same libcublasLt.so.13 library file, plus PyTorch-only BF16 and FP32 beta=1.0 reference checks.
"""

from __future__ import annotations

import argparse
import os
import subprocess
import sys
from pathlib import Path
import torch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _bench_common import format_compact_json


SHAPES = [
    ("W1_MLP_dW", 8192, 2048, 8192),
    ("W1_LMHead_C1024", 128256, 2048, 1024),
    ("W3_8B_MLP", 14336, 4096, 8192),
    ("W3_LoRA_r16", 4096, 16, 8192),
]


def find_loaded_cublaslt() -> list[str]:
    paths = []
    try:
        with open("/proc/self/maps", "r") as f:
            for line in f:
                if "libcublasLt.so" in line:
                    p = line.strip().split()[-1]
                    if p not in paths:
                        paths.append(p)
    except OSError:
        pass
    return paths


def find_elf_cublaslt(bin_path: str) -> str:
    if not bin_path or not os.path.exists(bin_path):
        return ""
    try:
        out = subprocess.check_output(["ldd", bin_path], text=True, stderr=subprocess.DEVNULL)
        for line in out.splitlines():
            if "libcublasLt.so" in line:
                parts = line.split("=>")
                if len(parts) == 2:
                    return parts[1].strip().split()[0]
    except Exception:
        pass
    return ""


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--alien-bin", default="", help="Path to alien-train-stripped to verify shared libcublasLt.so")
    args = ap.parse_args()

    device = torch.device("cuda:0")
    pt_libs = find_loaded_cublaslt()
    alien_lib = find_elf_cublaslt(args.alien_bin)
    same_inode = False
    if pt_libs and alien_lib and os.path.exists(pt_libs[0]) and os.path.exists(alien_lib):
        same_inode = os.path.samefile(pt_libs[0], alien_lib)
    if args.alien_bin and not same_inode:
        pt_names = [os.path.basename(p) for p in pt_libs]
        al_name = os.path.basename(alien_lib) if alien_lib else ""
        raise RuntimeError(f"libcublasLt mismatch: pytorch={pt_names} vs alien={al_name}")

    from gpu_specs import detect_gpu_spec
    gpu_spec = detect_gpu_spec()
    out = {
        "torch_version": torch.__version__,
        "cuda_version": torch.version.cuda,
        "gpu": torch.cuda.get_device_name(0),
        "sm_arch": gpu_spec["sm_arch"],
        "peak_bf16_tflops": gpu_spec["peak_bf16_tflops"],
        "pytorch_cublaslt": [os.path.basename(p) for p in pt_libs],
        "alien_cublaslt": os.path.basename(alien_lib) if alien_lib else "",
        "same_cublaslt_file": same_inode,
        "shapes": {},
    }
    for name, M, N, K in SHAPES:
        A = torch.randn(M, K, device=device, dtype=torch.bfloat16)
        B = torch.randn(K, N, device=device, dtype=torch.bfloat16)
        for _ in range(15):
            _ = A @ B
        torch.cuda.synchronize()

        ev0 = torch.cuda.Event(enable_timing=True)
        ev1 = torch.cuda.Event(enable_timing=True)
        ev0.record()
        for _ in range(50):
            D_bf16 = A @ B
        ev1.record()
        torch.cuda.synchronize()
        ms_bf16 = ev0.elapsed_time(ev1) / 50.0
        tflops_bf16 = (2.0 * M * N * K) / (ms_bf16 * 1e9)

        # Direct FP32 accumulation check (beta=1.0 semantics vs FP32 reference)
        C_init = torch.randn(64, min(64, N), device=device, dtype=torch.float32)
        C_acc = C_init.clone()
        C_acc.addmm_(A[:64].float(), B[:, :min(64, N)].float(), beta=1.0, alpha=1.0)
        C_ref = C_init + torch.matmul(A[:64].float(), B[:, :min(64, N)].float())
        fp32_beta1_err = float((C_acc - C_ref).abs().max().item())
        D_ref = torch.matmul(A[:64].float(), B[:, :min(64, N)].float())
        bf16_err = float((D_bf16[:64, :min(64, N)].float() - D_ref).abs().max().item())
        if not (fp32_beta1_err < 1e-3):
            raise RuntimeError(f"FP32 beta=1 error {fp32_beta1_err} exceeds tolerance on {name}")
        if not (bf16_err < 10.0):
            raise RuntimeError(f"BF16 vs FP32 error {bf16_err} exceeds tolerance on {name}")
        out["shapes"][name] = {
            "M": M, "N": N, "K": K,
            "ms_bf16": round(ms_bf16, 4),
            "tflops_bf16": round(tflops_bf16, 2),
            "bf16_vs_fp32_max_err": round(bf16_err, 4),
            "fp32_beta1_max_err": round(fp32_beta1_err, 6),
        }
    print(format_compact_json(out), end="")


if __name__ == "__main__":
    main()
