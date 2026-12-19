#!/usr/bin/env python3
"""bench/ml/train/gpu_specs.py -- GPU Architecture & BF16 Dense Peak TFLOPS Detection.

Provides consistent dense BF16 Tensor Core peak TFLOPS and SM architecture tags
across known NVIDIA GPUs (A100, H100, H200, B200, GB200) without fabricating
fallback specs for unrecognized SKUs, and strictly resolves logical CUDA device 0.
"""

from __future__ import annotations

import math
import os
import subprocess


def resolve_bf16_peak_tflops(gpu_name: str, sm_arch: str = "") -> float | None:
    """Return dense (non-sparse) BF16 Tensor Core peak TFLOPS for recognized full-GPU NVIDIA SKUs, else None."""
    _ = sm_arch
    name = (gpu_name or "").upper()
    if "MIG" in name:
        return None
    if "GB200" in name:
        return 2500.0
    if "B200" in name:
        return 2250.0
    if "H200" in name or "GH200" in name:
        return 989.4
    if "H100" in name or "H800" in name:
        if "PCIE" in name:
            return 756.5
        if "NVL" in name:
            return 835.5
        return 989.4
    if "A100" in name or "PG509" in name:
        return 312.0
    return None


def resolve_fp8_peak_tflops(gpu_name: str, sm_arch: str = "", bf16_peak: float | None = None) -> float | None:
    """Return dense (non-sparse) FP8 Tensor Core peak TFLOPS for FP8-capable Hopper/Blackwell GPUs, else None."""
    bf16 = bf16_peak if bf16_peak is not None else resolve_bf16_peak_tflops(gpu_name, sm_arch)
    if bf16 is None:
        return None
    if sm_arch in ("sm_90a", "sm_90", "sm_100a", "sm_100"):
        return round(2.0 * float(bf16), 1)
    name = (gpu_name or "").upper()
    if any(k in name for k in ("H100", "H200", "GH200", "H800", "B200", "GB200")) and "MIG" not in name:
        return round(2.0 * float(bf16), 1)
    return None


def _cc_to_sm_arch(cc_str: str) -> str:
    if not cc_str or "." not in cc_str:
        return "unknown"
    try:
        maj_s, min_s = cc_str.split(".", 1)
        maj, minor = int(maj_s), int(min_s)
        if maj == 9 and minor == 0:
            return "sm_90a"
        if maj == 10 and minor == 0:
            return "sm_100a"
        return f"sm_{maj}{minor}"
    except Exception:
        return "unknown"


def _normalize_uuid(raw: object) -> str:
    if raw is None:
        return ""
    s = str(raw).strip()
    if not s or s.lower() in ("unknown", "none"):
        return ""
    if s.upper().startswith("GPU-") or s.upper().startswith("MIG-"):
        return s
    return f"GPU-{s}"


def query_nvidia_smi_by_selector(selector: str | None) -> dict | None:
    """Query nvidia-smi telemetry for a specific GPU UUID or PCI selector; return None if unresolvable."""
    if selector is None or not selector.strip():
        return None
    try:
        out = subprocess.check_output(
            [
                "nvidia-smi",
                "-i",
                selector.strip(),
                "--query-gpu=uuid,name,compute_cap,driver_version,power.limit,power.draw,temperature.gpu,clocks.sm,clocks.mem,memory.total",
                "--format=csv,noheader,nounits",
            ],
            text=True,
            stderr=subprocess.DEVNULL,
            timeout=5.0,
        ).strip().splitlines()
        if not out:
            return None
        parts = [p.strip() for p in out[0].split(",")]
        if len(parts) < 10:
            return None
        return {
            "gpu_uuid": parts[0],
            "gpu_name": parts[1],
            "compute_cap": parts[2],
            "driver": parts[3],
            "power_limit_w": float(parts[4]),
            "power_draw_w": float(parts[5]),
            "temp_c": float(parts[6]),
            "sm_mhz": float(parts[7]),
            "mem_mhz": float(parts[8]),
            "total_vram_gib": round(float(parts[9]) / 1024.0, 2),
        }
    except Exception:
        return None


def _nvidia_smi_selector_from_env() -> str | None:
    """Return an unambiguous GPU UUID selector from CUDA_VISIBLE_DEVICES or a single-GPU host, else None."""
    if "CUDA_VISIBLE_DEVICES" in os.environ:
        cvd = os.environ["CUDA_VISIBLE_DEVICES"].strip()
        if not cvd:
            # Explicitly empty CUDA_VISIBLE_DEVICES means zero visible GPUs.
            return None
        first = cvd.split(",")[0].strip()
        if first.upper().startswith("GPU-") or first.upper().startswith("MIG-"):
            return first
        # Do not assume numeric CUDA ordinals match nvidia-smi PCI indices on multi-GPU hosts.
        try:
            rows = subprocess.check_output(
                ["nvidia-smi", "--query-gpu=uuid", "--format=csv,noheader"],
                text=True, stderr=subprocess.DEVNULL, timeout=5.0,
            ).strip().splitlines()
            if len(rows) == 1 and first == "0":
                return rows[0].strip()
        except Exception:
            pass
        return None

    # Unset CUDA_VISIBLE_DEVICES: unambiguous only when a single GPU exists on the host.
    try:
        rows = subprocess.check_output(
            ["nvidia-smi", "--query-gpu=uuid", "--format=csv,noheader"],
            text=True, stderr=subprocess.DEVNULL, timeout=5.0,
        ).strip().splitlines()
        if len(rows) == 1:
            return rows[0].strip()
    except Exception:
        pass
    return None


def detect_gpu_spec(peak_override: float | None = None) -> dict:
    """Query logical CUDA device 0 name, UUID, compute capability, SM tag, and BF16 dense peak TFLOPS."""
    if peak_override is not None:
        val = float(peak_override)
        if not math.isfinite(val) or val <= 0.0:
            raise ValueError(f"--peak-tflops must be finite and > 0, got {peak_override!r}")

    gpu_name = "unknown"
    cc_str = ""
    gpu_uuid = ""
    total_vram_gib = None

    # Prefer active CUDA logical device 0 via torch (always honors CUDA_VISIBLE_DEVICES & CUDA_DEVICE_ORDER).
    try:
        import torch
        if torch.cuda.is_available():
            gpu_name = torch.cuda.get_device_name(0)
            maj, minor = torch.cuda.get_device_capability(0)
            cc_str = f"{maj}.{minor}"
            props = torch.cuda.get_device_properties(0)
            total_vram_gib = round(float(props.total_memory) / (1024 ** 3), 2)
            if hasattr(props, "uuid"):
                gpu_uuid = _normalize_uuid(props.uuid)
    except Exception:
        pass

    if gpu_name == "unknown" or not cc_str or not gpu_uuid:
        sel = gpu_uuid or _nvidia_smi_selector_from_env()
        smi = query_nvidia_smi_by_selector(sel)
        if smi:
            if gpu_name == "unknown":
                gpu_name = smi["gpu_name"]
            if not cc_str:
                cc_str = smi["compute_cap"]
            if not gpu_uuid:
                gpu_uuid = smi["gpu_uuid"]
            if total_vram_gib is None:
                total_vram_gib = smi["total_vram_gib"]

    sm_arch = _cc_to_sm_arch(cc_str)
    peak_tflops = (
        float(peak_override)
        if peak_override is not None
        else resolve_bf16_peak_tflops(gpu_name, sm_arch)
    )
    peak_fp8_tflops = resolve_fp8_peak_tflops(gpu_name, sm_arch, bf16_peak=peak_tflops)
    return {
        "gpu_name": gpu_name,
        "gpu_uuid": gpu_uuid or "unknown",
        "compute_cap": cc_str or "unknown",
        "sm_arch": sm_arch,
        "total_vram_gib": total_vram_gib,
        "peak_bf16_tflops": peak_tflops,
        "peak_fp8_tflops": peak_fp8_tflops,
    }
