"""PyTorch device-0 adapter for the shared Alien GPU specs lookup."""

from __future__ import annotations

import json
import math
import os
import subprocess
import sys
from pathlib import Path

HELPER_SECONDS = 20


def detect_gpu_spec(peak_override: float | None = None) -> dict:
    """Describe logical CUDA device 0 without guessing peaks for unknown GPUs."""
    if peak_override is not None:
        val = float(peak_override)
        if not math.isfinite(val) or val <= 0.0:
            raise ValueError(f"--peak-tflops must be finite and > 0, got {peak_override!r}")

    name, capability, uuid, vram = "unknown", "", "", None
    try:
        import torch
        if torch.cuda.is_available():
            name = torch.cuda.get_device_name(0)
            major, minor = torch.cuda.get_device_capability(0)
            capability = f"{major}.{minor}"
            props = torch.cuda.get_device_properties(0)
            vram = round(float(props.total_memory) / (1024 ** 3), 2)
            if getattr(props, "uuid", None) is not None:
                uuid = str(props.uuid).strip()
    except Exception:
        pass  # Alien can fall back to nvidia-smi for missing fields.

    script = Path(__file__).resolve().with_suffix(".aln")
    root = script.parents[3]
    runner = root / "build" / "alien-run"
    try:
        # timeout(1) also kills the compiler that alien-run starts, which would otherwise run into the timed steps.
        spec = json.loads(subprocess.check_output([
            "timeout", "-k", "2", str(HELPER_SECONDS),
            str(runner) if os.access(runner, os.X_OK) else "alien-run", "--lib-dir", str(root / "lib"),
            str(script), name, capability, uuid, "" if vram is None else repr(vram),
            "" if peak_override is None else repr(val),
        ]))
        if not isinstance(spec, dict) or "sm_arch" not in spec:
            raise ValueError(f"unexpected GPU specs: {spec!r}")
        return spec
    except (OSError, subprocess.SubprocessError, ValueError) as err:
        if peak_override is None:
            raise
        print(f"[gpu_specs] lookup failed, using Torch and --peak-tflops: {err}", file=sys.stderr)
        # An explicit BF16 peak needs no SKU lookup. Keep the metadata Torch supplied.
        if uuid.lower() in ("unknown", "none"):
            uuid = ""
        if uuid and not uuid.lower().startswith(("gpu-", "mig-")):
            uuid = "GPU-" + uuid
        arch = "sm_" + capability.replace(".", "") if capability else "unknown"
        has_fp8 = capability in ("9.0", "10.0")
        return dict(gpu_name=name, gpu_uuid=uuid or "unknown", compute_cap=capability or "unknown",
                    sm_arch=arch + "a" if has_fp8 else arch, total_vram_gib=vram, peak_bf16_tflops=val,
                    peak_fp8_tflops=round(2.0 * val, 1) if has_fp8 else None)
