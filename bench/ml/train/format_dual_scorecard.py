#!/usr/bin/env python3
"""bench/ml/train/format_dual_scorecard.py -- Dual-Arch (A100 + H100) Scorecard Formatter.

Formats certified ABBA benchmark JSON files from A100 (sm_80) and H100 (sm_90a)
into a clean Pure-OSS bullet scorecard (no Markdown tables, no em/en dashes,
strict allowlist validation of public fields) suitable for docs/ALIEN-TRAIN-GPU-DESIGN.md and docs/ML.md.
"""

from __future__ import annotations

import argparse
import json
import re
import sys


WORKLOAD_ORDER = [
    "W1_1B_none",
    "W1_1B_full",
    "W2_3B_full",
    "W3_8B_lora",
    "W4_8B_grpo",
]

_ALLOWED_GPU_RE = re.compile(r"^[A-Za-z0-9 ._+/:-]{1,80}$")
_A100_MODEL_RE = re.compile(r"^(?:NVIDIA\s+)?(?:TESLA\s+)?(?:A100|PG509)(?:[\s\-_].*)?$", re.IGNORECASE)
_H100_MODEL_RE = re.compile(r"^(?:NVIDIA\s+)?H100(?:[\s\-_].*)?$", re.IGNORECASE)
_ALLOWED_SM_RE = re.compile(r"^sm_[0-9]{2,3}a?$")
_ALLOWED_COMPILE_MODES = {
    "eager",
    "default",
    "reduce-overhead",
    "max-autotune",
    "max-autotune-no-cudagraphs",
}
_FORBIDDEN_INPUT_RE = re.compile(r"[\u2013\u2014|<>`]|https?://", re.IGNORECASE)
_FORBIDDEN_OUTPUT_RE = re.compile(r"[\u2013\u2014|<>]|https?://", re.IGNORECASE)


def _validate_gpu_name(raw: object) -> str:
    text = str(raw or "").strip()
    if not _ALLOWED_GPU_RE.match(text) or _FORBIDDEN_INPUT_RE.search(text):
        raise ValueError(f"Invalid or non-OSS gpu_name: {text!r}")
    return text


def _validate_compile_mode(raw: object) -> str:
    mode = str(raw or "").strip()
    if mode not in _ALLOWED_COMPILE_MODES:
        raise ValueError(f"Unsupported pt_compile_mode: {mode!r}")
    return mode


def _infer_and_validate_arch(hw: dict, expected_sm: str) -> tuple[str, str]:
    gpu = _validate_gpu_name(hw.get("gpu_name", ""))
    sm = str(hw.get("sm_arch") or "").strip()
    cc = str(hw.get("compute_cap") or "").strip()
    u = gpu.upper()

    if not sm or sm == "unknown":
        if any(k in u for k in ("H100", "H200", "H800", "GH200")):
            sm = "sm_90a"
        elif "B200" in u or "GB200" in u:
            sm = "sm_100a"
        elif "A100" in u or "PG509" in u:
            sm = "sm_80"
    if not _ALLOWED_SM_RE.match(sm):
        raise ValueError(f"Invalid or missing sm_arch: {sm!r}")
    if expected_sm and sm != expected_sm:
        raise ValueError(f"Expected {expected_sm}, got {sm!r} ({gpu})")

    # Strict SKU family allowlist + compute_cap cross-check to reject contradictory or MIG metadata.
    if "MIG" in u:
        raise ValueError(f"MIG slice {gpu!r} is not eligible for full-GPU scorecard slot {expected_sm!r}")
    if cc and cc != "unknown":
        expected_cc = "9.0" if sm == "sm_90a" else ("8.0" if sm == "sm_80" else ("10.0" if sm == "sm_100a" else ""))
        if expected_cc and cc != expected_cc:
            raise ValueError(f"Contradictory compute_cap {cc!r} for sm_arch {sm!r}")
    if expected_sm == "sm_80" and not _A100_MODEL_RE.match(gpu):
        raise ValueError(f"GPU {gpu!r} does not match expected A100 (sm_80) model prefix")
    if expected_sm == "sm_90a" and not _H100_MODEL_RE.match(gpu):
        raise ValueError(f"GPU {gpu!r} does not match expected H100 (sm_90a) model prefix")
    return gpu, sm


def format_arch_section(expected_sm: str, data: dict) -> list[str]:
    hw = data.get("hardware", {})
    proto = data.get("protocol", {})
    gpu, sm = _infer_and_validate_arch(hw, expected_sm)
    is_fp8 = bool(proto.get("fp8", False))
    if is_fp8:
        peak = hw.get("peak_fp8_tflops")
        peak_str = f"{float(peak):.1f} TFLOPS FP8 dense peak" if peak is not None else "unknown FP8 peak"
        mfu_label = "FP8 MFU"
    else:
        peak = hw.get("peak_bf16_tflops")
        peak_str = f"{float(peak):.1f} TFLOPS BF16 peak" if peak is not None else "unknown BF16 peak"
        mfu_label = "MFU"
    vram_gib = hw.get("total_vram_gib")
    cap_str = f", {float(vram_gib):.1f} GiB" if vram_gib is not None else ""
    compile_mode = _validate_compile_mode(proto.get("pt_compile_mode", "default"))
    prec_tag = "Hopper FP8 (E4M3/E5M2 dynamic tensorwise vs torchao Float8)" if is_fp8 else "BF16"
    lines = [
        f"### {gpu} ({sm}{cap_str}, {peak_str})",
        f"- Protocol: {prec_tag}, {int(proto.get('blocks', 0))} balanced ABBA/BAAB blocks, "
        f"{int(proto.get('warmup_steps', 0))} warmup, {int(proto.get('timed_steps', 0))} timed steps, "
        f"PyTorch compile mode `{compile_mode}`.",
    ]
    wls = data.get("workloads", {})
    for wname in WORKLOAD_ORDER:
        if wname not in wls:
            continue
        w = wls[wname]
        al = w["alien"]
        pt = w["pytorch_chunked_compiled"]
        a_tps = float(al["tok_per_s"]["median"])
        a_ms = float(al["step_ms"]["median"])
        a_mfu = float(al["mfu_pct"]["median"])
        a_cold = float(al["cold_start_s"]["median"])
        a_host = float(al["host_submit_us"]["median"])
        a_vram = float(al["driver_delta_gib"])

        p_tps = float(pt["tok_per_s"]["median"])
        p_ms = float(pt["step_ms"]["median"])
        p_mfu = float(pt["mfu_pct"]["median"])
        p_cold = float(pt["cold_start_clean_s"])
        p_host = float(pt["host_submit_us"]["median"])
        nvml_src = pt.get("nvml_source")
        nvml_val = pt.get("nvml_peak_gib")
        res_val = pt.get("reserved_gib")

        if nvml_src == "nvidia_smi" and nvml_val is not None:
            p_vram_str = f"NVML `{float(nvml_val):.3f} GiB`"
            delta_str = f"`{float(nvml_val) - a_vram:+.2f} GiB` (NVML minus driver delta)"
        elif nvml_src == "torch_reserved_fallback" and res_val is not None:
            p_vram_str = f"PT reserved `{float(res_val):.3f} GiB`"
            delta_str = f"`{float(res_val) - a_vram:+.2f} GiB` (PT reserved minus driver delta)"
        else:
            p_vram_str = "PT VRAM provenance mixed/unknown"
            delta_str = "VRAM delta omitted (mixed/unknown provenance)"

        sp = float(w["speedup_vs_pt_chunked"])
        ci = w.get("speedup_block_ci95")
        ci_str = f" (CI95 `[{float(ci[0]):.3f}, {float(ci[1]):.3f}]`)" if (isinstance(ci, list) and len(ci) == 2) else ""
        cold_str = f"`{p_cold / a_cold:.1f}x` faster cold start" if a_cold > 0.0 else "cold start N/A"
        host_str = f"`{p_host / a_host:,.1f}x` host submit ratio" if a_host > 0.0 else "host submit N/A"
        caveats = []
        if wname == "W4_8B_grpo":
            caveats.append("Alien FP32 GRPO head logits vs PyTorch BF16 widened to FP32")
        if is_fp8 and wname == "W3_8B_lora":
            caveats.append("Alien retains W_base BF16 + FP8 tail (+13.22 GiB total FP8 slab: 13.00 GiB W_fp8/W_fp8_t + scales/work)")
        elif is_fp8 and wname == "W4_8B_grpo":
            caveats.append("Alien retains W_base BF16 + FP8 tail (+13.44 GiB total FP8 slab: 13.00 GiB W_fp8/W_fp8_t + scales/work)")
        caveat = f" ({'; '.join(caveats)})" if caveats else ""

        pt_label = "PyTorch eager" if compile_mode == "eager" else f"PyTorch compiled ({compile_mode})"
        if is_fp8:
            pt_label += " + torchao Float8"
        lines.append(
            f"- `{wname}`: Alien `{a_tps:,.1f} tok/s` (`{a_ms:.2f} ms`, {mfu_label} `{a_mfu:.2f}%`, "
            f"cold `{a_cold:.2f} s`, host `{a_host:.1f} us`, driver delta `{a_vram:.3f} GiB`) vs "
            f"{pt_label} `{p_tps:,.1f} tok/s` (`{p_ms:.2f} ms`, {mfu_label} `{p_mfu:.2f}%`, "
            f"clean cold `{p_cold:.2f} s`, {p_vram_str}): "
            f"speedup `{sp:.3f}x`{ci_str}, {cold_str}, {delta_str}, {host_str}{caveat}."
        )
    return lines


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--a100", help="Path to A100 (sm_80) results JSON")
    ap.add_argument("--h100", help="Path to H100 (sm_90a) results JSON")
    ap.add_argument("--out", default="", help="Optional output Markdown path (defaults to stdout)")
    args = ap.parse_args()

    if not args.a100 and not args.h100:
        print("Pass at least one of --a100 or --h100", file=sys.stderr)
        return 1

    if args.a100 and args.h100:
        title = "## Dual-Architecture GPU Benchmark Scorecard (A100 sm_80 + H100 sm_90a)"
    elif args.a100:
        title = "## GPU Benchmark Scorecard (A100 sm_80)"
    else:
        title = "## GPU Benchmark Scorecard (H100 sm_90a)"

    out_lines = [title, ""]
    if args.a100:
        with open(args.a100, "r") as f:
            out_lines.extend(format_arch_section("sm_80", json.load(f)))
        out_lines.append("")
    if args.h100:
        with open(args.h100, "r") as f:
            out_lines.extend(format_arch_section("sm_90a", json.load(f)))
        out_lines.append("")

    text = "\n".join(out_lines)
    if _FORBIDDEN_OUTPUT_RE.search(text):
        raise ValueError("Generated scorecard failed Pure-OSS hygiene validation")
    if args.out:
        with open(args.out, "w") as f:
            f.write(text)
    else:
        print(text)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
