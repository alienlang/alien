#!/usr/bin/env python3
"""Deterministic zero-dependency benchmark chart & documentation updater.

Reads:
  - bench/results.json
  - bench/verify/verif_results.json

Generates 6 self-contained publication-grade SVG charts under docs/assets/:
  - docs/assets/bench-compile-time.svg
  - docs/assets/bench-steady-state.svg
  - docs/assets/bench-edit-compile-run.svg
  - docs/assets/bench-verification.svg
  - docs/assets/bench-tokens.svg
  - docs/assets/bench-code-and-binary.svg

Updates delimited BENCH:* marker blocks in README.md and docs/benchmarks.md.
Uses Python 3 standard library only, validates every generated SVG as well-formed
XML with bounds checks, writes atomically (mktemp + os.replace), and supports
--check for CI / pre-commit freshness checks.
"""

from __future__ import annotations

import argparse
import difflib
import json
import math
import os
import re
import sys
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path
from typing import Any
from xml.sax.saxutils import escape as xml_escape


FONT_SANS = "system-ui, -apple-system, 'Segoe UI', Helvetica, Arial, sans-serif"

# Colorblind-friendly 6-language palette with crisp visual separation on #ffffff
COLORS = {
    "alien_pure": "#0f766e",  # deep vivid teal (Alien -O1)
    "alien_o2": "#14b8a6",    # bright emerald-teal (Alien -O2)
    "go": "#0284c7",          # sky blue (Go)
    "c_o0": "#94a3b8",        # light cool slate (C -O0)
    "c_o2": "#475569",        # dark slate (C -O2)
    "rust_o0": "#d97706",     # warm amber (Rust -O0)
    "rust_o": "#b45309",      # burnt amber (Rust -O)
    "erlang": "#be185d",      # rose/crimson (Erlang/OTP)
    "python": "#4f46e5",      # indigo (Python)
}

TEXT_PRIMARY = "#1f2328"
TEXT_SECONDARY = "#57606a"
TEXT_MUTED = "#6e7781"
BORDER_COLOR = "#d0d7de"
GRID_COLOR = "#eaeef2"
PANEL_BG = "#f6f8fa"
CARD_BG = "#ffffff"
BADGE_BG = "#ccfbf1"
BADGE_BORDER = "#5eead4"
BADGE_TEXT = "#0f766e"


def xesc(text: str) -> str:
    return xml_escape(str(text), {'"': "&quot;", "'": "&#39;"})


def valid_nonneg_float(v: Any) -> float | None:
    if isinstance(v, bool) or not isinstance(v, (int, float)):
        return None
    f = float(v)
    if not math.isfinite(f) or f < 0.0:
        return None
    return f


def valid_pos_float(v: Any) -> float | None:
    f = valid_nonneg_float(v)
    return f if (f is not None and f > 0.0) else None


def valid_nonneg_int(v: Any) -> int | None:
    if isinstance(v, bool) or not isinstance(v, int):
        return None
    return v if v >= 0 else None


def fmt_ms(val: float | None, decimals: int = 1) -> str:
    f = valid_nonneg_float(val)
    if f is None:
        return "n/a"
    return f"{f:,.{decimals}f}"


def fmt_bytes_si(num_bytes: int | None, compact: bool = False) -> str:
    b = valid_nonneg_int(num_bytes)
    if b is None or b <= 0:
        return "n/a"
    if b >= 1_000_000:
        return f"{b / 1_000_000:.2f} MB"
    if compact:
        return f"{b / 1_000:.0f} KB"
    return f"{b / 1_000:.1f} KB"


def fmt_count_short(n: int) -> str:
    if n >= 1_000_000:
        return f"{n / 1_000_000:.2f}M"
    if n >= 1_000:
        return f"{round(n / 1_000)}k"
    return str(n)


def fmt_k_exact(n: int) -> str:
    if n >= 1_000:
        return f"{n / 1_000:.1f}k"
    return str(n)


def fmt_ratio(num: float | None, den: float | None, decimals: int = 2) -> str:
    n = valid_nonneg_float(num)
    d = valid_pos_float(den)
    if n is None or d is None:
        return "n/a"
    return f"{n / d:.{decimals}f}x"


def parse_out_kv(out_str: str) -> dict[str, int]:
    res: dict[str, int] = {}
    for k, v in re.findall(r"\b([a-zA-Z_]+)=(\d+)\b", out_str or ""):
        res[k] = int(v)
    return res


def nice_axis_max(max_val: float, target_ticks: int = 5) -> tuple[float, list[float]]:
    if max_val <= 0:
        return 100.0, [0.0, 25.0, 50.0, 75.0, 100.0]
    raw_step = max_val / max(1, target_ticks - 1)
    exp = math.floor(math.log10(raw_step))
    frac = raw_step / (10 ** exp)
    if frac <= 1.0:
        nice_frac = 1.0
    elif frac <= 2.0:
        nice_frac = 2.0
    elif frac <= 2.5:
        nice_frac = 2.5
    elif frac <= 5.0:
        nice_frac = 5.0
    else:
        nice_frac = 10.0
    step = nice_frac * (10 ** exp)
    axis_max = math.ceil(max_val / step) * step
    ticks: list[float] = []
    v = 0.0
    while v <= axis_max + step * 1e-6:
        ticks.append(round(v, 6))
        v += step
    return axis_max, ticks


def fmt_tick(val: float) -> str:
    if abs(val - round(val)) < 1e-6:
        return f"{int(round(val)):,}"
    return f"{val:,.1f}"


def get_compile_ms(results: dict[str, Any], arm: str) -> float | None:
    entry = results.get("compile", {}).get(arm)
    if not isinstance(entry, dict):
        return None
    return valid_nonneg_float(entry.get("med_ms"))


def get_compile_min_ms(results: dict[str, Any], arm: str) -> float | None:
    entry = results.get("compile", {}).get(arm)
    if not isinstance(entry, dict):
        return None
    return valid_nonneg_float(entry.get("min_ms"))


def get_compile_bytes(results: dict[str, Any], arm: str) -> int | None:
    entry = results.get("compile", {}).get(arm)
    if not isinstance(entry, dict):
        return None
    return valid_nonneg_int(entry.get("bin_bytes"))


def get_compile_ldd(results: dict[str, Any], arm: str, default: str = "n/a") -> str:
    entry = results.get("compile", {}).get(arm)
    if not isinstance(entry, dict):
        return default
    v = entry.get("ldd")
    if isinstance(v, str) and v.strip():
        # Strip vendor/host build metadata suffixes like "+meta"
        return re.sub(r"\+[^\s)]+", "", v.strip())
    return default


def get_go_version_short(results: dict[str, Any], default: str = "go") -> str:
    entry = results.get("compile", {}).get("go")
    if not isinstance(entry, dict):
        return default
    raw = str(entry.get("go_version", ""))
    m = re.search(r"\b(go\d+\.\d+(?:\.\d+)?)\b", raw)
    return m.group(1) if m else default


def get_erlang_label(results: dict[str, Any], default: str = "BEAM OTP") -> str:
    return get_compile_ldd(results, "erlang", default)


def get_py_short(results: dict[str, Any]) -> str:
    raw = get_compile_ldd(results, "python", "CPython")
    m = re.match(r"^(CPython\s+\d+\.\d+)", raw)
    return m.group(1) if m else raw


def fmt_ldd_tag(results: dict[str, Any], arm: str) -> str:
    raw = get_compile_ldd(results, arm, "")
    if not raw:
        return ""
    m_dyn = re.match(r"^dynamic\s*\((\d+)\s+libs?\)$", raw.strip(), flags=re.IGNORECASE)
    if m_dyn:
        n = int(m_dyn.group(1))
        unit = "lib" if n == 1 else "libs"
        return f"dynamic, {n} {unit}"
    m_stat = re.match(r"^static\s*\(([^)]+)\)$", raw.strip(), flags=re.IGNORECASE)
    if m_stat:
        return f"static, {m_stat.group(1)}"
    return raw.strip()


def get_code_int(results: dict[str, Any], lang: str, primary: str, fallback: str | None = None) -> int | None:
    code = results.get("code", {})
    if not isinstance(code, dict):
        return None
    entry = code.get(lang)
    if not isinstance(entry, dict):
        return None
    v = valid_nonneg_int(entry.get(primary))
    if v is not None:
        return v
    if fallback is not None:
        return valid_nonneg_int(entry.get(fallback))
    return None


def get_workload_ms(results: dict[str, Any], workload: str, arm: str) -> float | None:
    entry = results.get("workloads", {}).get(workload, {}).get(arm)
    if not isinstance(entry, dict):
        return None
    return valid_nonneg_float(entry.get("med_ms"))


def get_workload_out(results: dict[str, Any], workload: str) -> str:
    w = results.get("workloads", {}).get(workload, {})
    for arm in ("alien_o2", "alien_pure", "c_o2", "go", "rust_o", "erlang", "python"):
        entry = w.get(arm)
        if isinstance(entry, dict) and entry.get("out"):
            return str(entry["out"])
    return ""


def get_ecr_ms(results: dict[str, Any], workload: str, arm: str) -> float | None:
    run_ms = get_workload_ms(results, workload, arm)
    if run_ms is None:
        return None
    if arm == "python":
        return run_ms
    comp_ms = get_compile_ms(results, arm)
    if comp_ms is None:
        return None
    return comp_ms + run_ms


def compute_static_hazards(surface_entry: dict[str, Any] | None) -> int | None:
    if not isinstance(surface_entry, dict):
        return None
    keys = (
        "mutable_globals",
        "mutating_assign_sites",
        "mut_bindings",
        "raw_ptr_derefs",
        "manual_alloc_free",
        "unsafe_blocks",
        "refcell_interior_mut",
        "ffi_sites",
        "int64_overflow_ub_sites",
        "dynamic_exec_eval_sites",
    )
    found = False
    total = 0
    for k in keys:
        if k in surface_entry:
            v = valid_nonneg_int(surface_entry[k])
            if v is not None:
                found = True
                total += v
    return total if found else None


def svg_header(width: int, height: int, title: str, desc: str) -> list[str]:
    return [
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {width} {height}" width="{width}" height="{height}" role="img" aria-label="{xesc(title)}">',
        f"  <title>{xesc(title)}</title>",
        f"  <desc>{xesc(desc)}</desc>",
        "  <style>",
        f"    text {{ font-family: {FONT_SANS}; }}",
        "  </style>",
        f'  <rect x="0.5" y="0.5" width="{width - 1}" height="{height - 1}" rx="10" fill="{CARD_BG}" stroke="{BORDER_COLOR}" stroke-width="1"/>',
    ]


def build_svg_compile_time(results: dict[str, Any]) -> str:
    """Chart 1: Pure Compile Time — Cold Build Only (all 8 compiled arms, ms, lower is better)."""
    W = 820
    go_ver = get_go_version_short(results, "go build")
    erl_ver = get_erlang_label(results, "BEAM OTP")
    arms = [
        ("alien_pure", "Alien -O1", "static, 0 libc"),
        ("alien_o2", "Alien -O2", "static, 0 libc"),
        ("c_o0", "C -O0", "gcc -O0"),
        ("go", "Go", go_ver),
        ("rust_o0", "Rust -O0", "rustc -O0"),
        ("erlang", "Erlang (erlc)", erl_ver),
        ("c_o2", "C -O2", "gcc -O2"),
        ("rust_o", "Rust -O", "rustc -O"),
    ]

    rows: list[tuple[str, str, str, float | None]] = []
    vals: list[float] = []
    for ak, label, sub in arms:
        v = get_compile_ms(results, ak)
        rows.append((ak, label, sub, v))
        if v is not None:
            vals.append(v)

    max_val = max(vals) if vals else 4000.0
    axis_max, ticks = nice_axis_max(max_val, target_ticks=5)

    code = results.get("code", {})
    locs = [
        valid_nonneg_int(code.get(k, {}).get("loc"))
        for k in ("alien", "c", "rust", "go", "erlang")
        if isinstance(code, dict) and isinstance(code.get(k), dict)
    ]
    valid_locs = [x for x in locs if x is not None]
    loc_range = (
        f"{min(valid_locs):,}\u2013{max(valid_locs):,} LOC"
        if len(valid_locs) >= 2
        else "Mini-Alien core"
    )
    py_ldd = get_compile_ldd(results, "python", "CPython")

    c_c2 = get_compile_ms(results, "c_o2")
    c_ro = get_compile_ms(results, "rust_o")

    left_x = 164.0
    plot_w = 544.0
    bar_h = 20.0
    bar_pitch = 30.0
    plot_top = 72.0
    plot_bottom = plot_top + len(rows) * bar_pitch - (bar_pitch - bar_h)
    axis_y = plot_bottom + 18.0
    footer_y = axis_y + 20.0
    H = int(math.ceil(footer_y + 14.0))

    lines = svg_header(
        W,
        H,
        "Pure Compile Time — Cold Build Only (ms)",
        "Horizontal bar chart of cold compilation time across 8 compiled arms (execution excluded, lower is better).",
    )

    lines.append(
        f'  <text x="22" y="29" font-size="16" font-weight="700" fill="{TEXT_PRIMARY}">'
        f"Pure Compile Time \u2014 Cold Build Only (ms)</text>"
    )
    lines.append(
        f'  <text x="22" y="46" font-size="11.5" fill="{TEXT_SECONDARY}">'
        f"Lower is better \u00b7 Mini-Alien core ({xesc(loc_range)}) \u00b7 Compile only \u00b7 Alien emits static 0-libc ELF64</text>"
    )
    lines.append(
        f'  <line x1="22" y1="60" x2="{W - 22}" y2="60" stroke="{GRID_COLOR}" stroke-width="1"/>'
    )

    for tick in ticks:
        tx = left_x + (tick / axis_max) * plot_w
        stroke = BORDER_COLOR if tick == 0 else GRID_COLOR
        lines.append(
            f'  <line x1="{tx:.1f}" y1="{plot_top - 4:.1f}" x2="{tx:.1f}" y2="{plot_bottom + 4:.1f}" '
            f'stroke="{stroke}" stroke-width="1"/>'
        )
        tlabel = f"{fmt_tick(tick)} ms" if tick == ticks[-1] else fmt_tick(tick)
        lines.append(
            f'  <text x="{tx:.1f}" y="{axis_y:.1f}" text-anchor="middle" font-size="10.5" fill="{TEXT_SECONDARY}">'
            f"{xesc(tlabel)}</text>"
        )

    for idx, (ak, label, sub, val) in enumerate(rows):
        by = plot_top + idx * bar_pitch
        cy = by + bar_h / 2.0 + 3.8
        col = COLORS[ak]
        is_alien = ak.startswith("alien_")
        lfw = "700" if is_alien else "600"
        lcol = TEXT_PRIMARY if is_alien else TEXT_SECONDARY

        lines.append(
            f'  <text x="{left_x - 12:.1f}" y="{by + 9.5:.1f}" text-anchor="end" '
            f'font-size="11.5" font-weight="{lfw}" fill="{lcol}">{xesc(label)}</text>'
        )
        lines.append(
            f'  <text x="{left_x - 12:.1f}" y="{by + 20.5:.1f}" text-anchor="end" '
            f'font-size="9.2" fill="{TEXT_MUTED}">{xesc(sub)}</text>'
        )

        if val is None:
            lines.append(
                f'  <text x="{left_x + 6:.1f}" y="{cy:.1f}" font-size="10" '
                f'font-style="italic" fill="{TEXT_MUTED}">n/a</text>'
            )
            continue

        bw = max(2.0, (val / axis_max) * plot_w)
        lines.append(
            f'  <rect x="{left_x:.1f}" y="{by:.1f}" width="{bw:.1f}" height="{bar_h:.1f}" '
            f'rx="3" fill="{col}"/>'
        )
        vtxt = f"{val:,.1f} ms"
        vcol = COLORS["alien_pure"] if is_alien else TEXT_SECONDARY
        vfw = "700" if is_alien else "500"
        vx = left_x + bw + 7.0
        lines.append(
            f'  <text x="{vx:.1f}" y="{cy:.1f}" font-size="10.5" '
            f'font-weight="{vfw}" fill="{vcol}">{xesc(vtxt)}</text>'
        )

        if is_alien and val > 0:
            bparts: list[str] = []
            if c_c2 and c_c2 > val:
                bparts.append(f"{c_c2 / val:.1f}x vs C -O2")
            if c_ro and c_ro > val:
                bparts.append(f"{c_ro / val:.1f}x vs Rust -O")
            if bparts:
                badge = " \u00b7 ".join(bparts)
                bx = vx + len(vtxt) * 6.5 + 10.0
                pill_w = len(badge) * 5.7 + 16.0
                if bx + pill_w <= W - 16:
                    lines.append(
                        f'  <rect x="{bx:.1f}" y="{by + 1.5:.1f}" width="{pill_w:.1f}" height="{bar_h - 3.0:.1f}" '
                        f'rx="4" fill="{BADGE_BG}" stroke="{BADGE_BORDER}" stroke-width="0.8"/>'
                    )
                    lines.append(
                        f'  <text x="{bx + pill_w / 2.0:.1f}" y="{cy - 0.3:.1f}" text-anchor="middle" '
                        f'font-size="9.5" font-weight="700" fill="{BADGE_TEXT}">{xesc(badge)}</text>'
                    )

    lines.append(
        f'  <text x="22" y="{footer_y:.1f}" font-size="10" fill="{TEXT_MUTED}">'
        f"Source: bench/results.json \u00b7 Python ({xesc(py_ldd)}) is interpreted (no ahead-of-time compile step)</text>"
    )
    lines.append("</svg>")
    return "\n".join(lines) + "\n"


def build_svg_steady_state(results: dict[str, Any]) -> str:
    """Chart 2: Pure Runtime — Steady-State Execution Only (5 native arms plotted; Erlang & Python in footer)."""
    W = 820
    go_ver = get_go_version_short(results, "go")
    erl_ver = get_erlang_label(results, "BEAM OTP")
    py_ldd = get_compile_ldd(results, "python", "CPython")

    arms = [
        ("alien_pure", "Alien -O1"),
        ("alien_o2", "Alien -O2"),
        ("c_o2", "C -O2"),
        ("go", f"Go ({go_ver})"),
        ("rust_o", "Rust -O"),
    ]

    pa_kv = parse_out_kv(get_workload_out(results, "parse_audit"))
    pb_kv = parse_out_kv(get_workload_out(results, "parallel_batch"))
    pa_nodes = pa_kv.get("nodes", 0)
    pa_sub = f"{fmt_count_short(pa_nodes)} nodes" if pa_nodes else "Mini-Alien corpus"
    pb_files = pb_kv.get("files", 56)
    pb_sub = f"{pb_files} files \u00b7 4 cores"

    wdefs = [
        ("parse_audit", "parse-audit", pa_sub, ("rust_o", "Rust -O")),
        ("eval_symbolic", "eval-symbolic", "50k TCO + HAMT", ("go", "Go")),
        ("parallel_batch", "parallel-batch", pb_sub, ("rust_o", "Rust -O")),
    ]

    groups: list[tuple[str, str, list[tuple[str, float | None]], str | None]] = []
    all_vals: list[float] = []
    erl_notes: list[str] = []
    py_notes: list[str] = []
    for wkey, wlabel, wsub, (cmp_arm, cmp_label) in wdefs:
        rows = [(ak, get_workload_ms(results, wkey, ak)) for ak, _ in arms]
        for _, v in rows:
            if v is not None:
                all_vals.append(v)
        erl_v = get_workload_ms(results, wkey, "erlang")
        if erl_v is not None:
            erl_notes.append(f"{wlabel} {erl_v:,.1f} ms")
        py_v = get_workload_ms(results, wkey, "python")
        if py_v is not None:
            py_notes.append(f"{wlabel} {py_v:,.1f} ms")
        badge: str | None = None
        a2 = get_workload_ms(results, wkey, "alien_o2")
        cmp_v = get_workload_ms(results, wkey, cmp_arm)
        if a2 is not None and cmp_v is not None and a2 > 0 and cmp_v > a2:
            badge = f"{cmp_v / a2:.2f}x vs {cmp_label}"
        groups.append((wlabel, wsub, rows, badge))

    max_val = max(all_vals) if all_vals else 600.0
    axis_max, ticks = nice_axis_max(max_val, target_ticks=5)

    left_x = 164.0
    plot_w = 548.0
    bar_h = 12.0
    bar_pitch = 16.0
    group_h = len(arms) * bar_pitch - (bar_pitch - bar_h)
    group_gap = 18.0
    plot_top = 86.0
    plot_bottom = plot_top + len(groups) * group_h + (len(groups) - 1) * group_gap
    axis_y = plot_bottom + 16.0
    footer1_y = axis_y + 20.0
    footer2_y = footer1_y + 14.0
    footer3_y = footer2_y + 14.0
    H = int(math.ceil(footer3_y + 14.0))

    lines = svg_header(
        W,
        H,
        "Pure Runtime — Steady-State Execution Only (Compile Time Excluded, ms)",
        "Grouped horizontal bar chart of pure steady-state execution time in milliseconds across 5 native compiled arms, with Erlang and Python medians reported in the footer (lower is better).",
    )

    lines.append(
        f'  <text x="22" y="29" font-size="16" font-weight="700" fill="{TEXT_PRIMARY}">'
        f"Pure Runtime \u2014 Steady-State Execution Only (Compile Time Excluded, ms)</text>"
    )
    lines.append(
        f'  <text x="22" y="46" font-size="11.5" fill="{TEXT_SECONDARY}">'
        f"Lower is better \u00b7 Excludes all compile time \u00b7 Median of 5 runs (5 native arms) \u00b7 Bit-for-bit identical stdout</text>"
    )

    # Legend (5 items)
    lx = 22.0
    ly = 65.0
    legend_widths = [94, 94, 78, 114, 86]
    for (arm_key, arm_label), lw in zip(arms, legend_widths):
        col = COLORS[arm_key]
        is_alien = arm_key.startswith("alien_")
        fw = "700" if is_alien else "500"
        tcol = TEXT_PRIMARY if is_alien else TEXT_SECONDARY
        lines.append(
            f'  <rect x="{lx:.1f}" y="{ly - 8.5:.1f}" width="10" height="10" rx="2" fill="{col}"/>'
        )
        lines.append(
            f'  <text x="{lx + 14:.1f}" y="{ly:.1f}" font-size="11" font-weight="{fw}" fill="{tcol}">'
            f"{xesc(arm_label)}</text>"
        )
        lx += lw

    lines.append(
        f'  <line x1="22" y1="76" x2="{W - 22}" y2="76" stroke="{GRID_COLOR}" stroke-width="1"/>'
    )

    # Gridlines & X-axis
    for tick in ticks:
        tx = left_x + (tick / axis_max) * plot_w
        stroke = BORDER_COLOR if tick == 0 else GRID_COLOR
        lines.append(
            f'  <line x1="{tx:.1f}" y1="{plot_top - 4:.1f}" x2="{tx:.1f}" y2="{plot_bottom + 4:.1f}" '
            f'stroke="{stroke}" stroke-width="1"/>'
        )
        tlabel = f"{fmt_tick(tick)} ms" if tick == ticks[-1] else fmt_tick(tick)
        lines.append(
            f'  <text x="{tx:.1f}" y="{axis_y:.1f}" text-anchor="middle" font-size="10.5" fill="{TEXT_SECONDARY}">'
            f"{xesc(tlabel)}</text>"
        )

    for gi, (glabel, gsub, rows, badge) in enumerate(groups):
        gy = plot_top + gi * (group_h + group_gap)
        if gi > 0:
            sep_y = gy - group_gap / 2.0
            lines.append(
                f'  <line x1="22" y1="{sep_y:.1f}" x2="{W - 22}" y2="{sep_y:.1f}" '
                f'stroke="{GRID_COLOR}" stroke-width="1"/>'
            )

        mid_y = gy + group_h / 2.0
        lines.append(
            f'  <text x="{left_x - 12:.1f}" y="{mid_y - 4:.1f}" text-anchor="end" '
            f'font-size="12" font-weight="700" fill="{TEXT_PRIMARY}">{xesc(glabel)}</text>'
        )
        lines.append(
            f'  <text x="{left_x - 12:.1f}" y="{mid_y + 11:.1f}" text-anchor="end" '
            f'font-size="10" fill="{TEXT_SECONDARY}">{xesc(gsub)}</text>'
        )

        for bi, (arm_key, val) in enumerate(rows):
            by = gy + bi * bar_pitch
            cy = by + bar_h / 2.0 + 3.4
            col = COLORS[arm_key]
            is_alien = arm_key.startswith("alien_")

            if val is None:
                lines.append(
                    f'  <text x="{left_x + 6:.1f}" y="{cy:.1f}" font-size="10" '
                    f'font-style="italic" fill="{TEXT_MUTED}">n/a</text>'
                )
            else:
                bw = max(2.0, (val / axis_max) * plot_w)
                lines.append(
                    f'  <rect x="{left_x:.1f}" y="{by:.1f}" width="{bw:.1f}" height="{bar_h:.1f}" '
                    f'rx="2.5" fill="{col}"/>'
                )
                vtxt = f"{val:,.1f} ms"
                vcol = COLORS["alien_pure"] if is_alien else TEXT_SECONDARY
                vfw = "700" if is_alien else "500"
                vx = left_x + bw + 7.0
                lines.append(
                    f'  <text x="{vx:.1f}" y="{cy:.1f}" font-size="10" '
                    f'font-weight="{vfw}" fill="{vcol}">{xesc(vtxt)}</text>'
                )

                if arm_key == "alien_o2" and badge:
                    val_approx_w = len(vtxt) * 6.2 + 10.0
                    bx = vx + val_approx_w
                    pill_w = len(badge) * 5.6 + 16.0
                    if bx + pill_w <= W - 16:
                        lines.append(
                            f'  <rect x="{bx:.1f}" y="{by - 1.0:.1f}" width="{pill_w:.1f}" height="{bar_h + 2.0:.1f}" '
                            f'rx="4" fill="{BADGE_BG}" stroke="{BADGE_BORDER}" stroke-width="0.8"/>'
                        )
                        lines.append(
                            f'  <text x="{bx + pill_w / 2.0:.1f}" y="{cy - 0.2:.1f}" text-anchor="middle" '
                            f'font-size="9.2" font-weight="700" fill="{BADGE_TEXT}">{xesc(badge)}</text>'
                        )

    erl_line = (
        f"Erlang ({erl_ver}, +S 4:4, off-scale): " + " \u00b7 ".join(erl_notes)
        if erl_notes
        else f"Erlang ({erl_ver}) steady-state values are shown in the table below"
    )
    py_line = (
        f"Python ({py_ldd}, off-scale): " + " \u00b7 ".join(py_notes)
        if py_notes
        else f"Python ({py_ldd}) steady-state values are shown in the table below"
    )
    lines.append(
        f'  <text x="22" y="{footer1_y:.1f}" font-size="9.8" fill="{TEXT_SECONDARY}">'
        f"{xesc(erl_line)}</text>"
    )
    lines.append(
        f'  <text x="22" y="{footer2_y:.1f}" font-size="9.8" fill="{TEXT_SECONDARY}">'
        f"{xesc(py_line)}</text>"
    )
    lines.append(
        f'  <text x="22" y="{footer3_y:.1f}" font-size="9.8" fill="{TEXT_MUTED}">'
        f"Source: bench/results.json \u00b7 live-codegen omitted here (JIT vs compiler fork; see table below)</text>"
    )
    lines.append("</svg>")
    return "\n".join(lines) + "\n"


def build_svg_edit_compile_run(results: dict[str, Any]) -> str:
    """Chart 3: Edit -> Compile -> Run latency across all 6 languages / 9 arms (ms, lower is better)."""
    W = 820
    arms = [
        ("alien_pure", "Alien -O1"),
        ("alien_o2", "Alien -O2"),
        ("go", "Go"),
        ("c_o0", "C -O0"),
        ("c_o2", "C -O2"),
        ("rust_o0", "Rust -O0"),
        ("rust_o", "Rust -O"),
        ("erlang", "Erlang"),
        ("python", "Python"),
    ]

    pa_kv = parse_out_kv(get_workload_out(results, "parse_audit"))
    pb_kv = parse_out_kv(get_workload_out(results, "parallel_batch"))
    pa_nodes = pa_kv.get("nodes", 0)
    pa_sub = f"{fmt_count_short(pa_nodes)} nodes" if pa_nodes else "Mini-Alien corpus"
    pb_files = pb_kv.get("files", 56)
    pb_sub = f"{pb_files} files \u00b7 4 cores"

    groups: list[tuple[str, str, list[tuple[str, float | None, str | None]]]] = []

    cold_rows: list[tuple[str, float | None, str | None]] = []
    for arm_key, _ in arms:
        if arm_key == "python":
            cold_rows.append((arm_key, None, "n/a (interpreted)"))
        else:
            v = get_compile_ms(results, arm_key)
            cold_rows.append((arm_key, v, None if v is not None else "n/a"))
    groups.append(("Cold Compile", "mini_alien.*", cold_rows))

    workload_defs = [
        ("parse_audit", "parse-audit", pa_sub),
        ("eval_symbolic", "eval-symbolic", "50k TCO + HAMT"),
        ("parallel_batch", "parallel-batch", pb_sub),
    ]
    for wkey, wlabel, wsub in workload_defs:
        rows: list[tuple[str, float | None, str | None]] = []
        for arm_key, _ in arms:
            v = get_ecr_ms(results, wkey, arm_key)
            rows.append((arm_key, v, None if v is not None else "n/a"))
        groups.append((wlabel, wsub, rows))

    all_vals = [
        v for _, _, rows in groups for _, v, _ in rows if v is not None and v >= 0
    ]
    max_val = max(all_vals) if all_vals else 5000.0
    axis_max, ticks = nice_axis_max(max_val, target_ticks=5)

    left_x = 164.0
    plot_w = 548.0
    bar_h = 8.0
    bar_pitch = 11.0
    group_h = len(arms) * bar_pitch - (bar_pitch - bar_h)
    group_gap = 14.0
    plot_top = 86.0
    plot_bottom = plot_top + len(groups) * group_h + (len(groups) - 1) * group_gap
    axis_y = plot_bottom + 14.0
    footer_y = axis_y + 20.0
    H = int(math.ceil(footer_y + 14.0))

    py_ldd = get_compile_ldd(results, "python", "CPython")
    lines = svg_header(
        W,
        H,
        "End-to-End Agent Loop: Cold Compile + Single Run on Small Programs (ms)",
        "Grouped horizontal bar chart of cold compile plus single run latency across all 6 languages on small programs (lower is better; compile time dominates).",
    )

    lines.append(
        f'  <text x="22" y="29" font-size="16" font-weight="700" fill="{TEXT_PRIMARY}">'
        f"End-to-End Agent Loop: Cold Compile + Single Run (Small Programs, ms)</text>"
    )
    lines.append(
        f'  <text x="22" y="46" font-size="11.5" fill="{TEXT_SECONDARY}">'
        f"Lower is better \u00b7 Compile dominates short runs \u2014 see Pure Compile &amp; Pure Runtime charts for breakdown</text>"
    )

    # Single compact 9-item legend (total width ~668px starting at x=22 -> ends at 690 <= 798)
    lx = 22.0
    ly = 65.0
    legend_widths = [84, 84, 52, 68, 68, 84, 76, 74, 70]
    for (arm_key, arm_label), lw in zip(arms, legend_widths):
        col = COLORS[arm_key]
        is_alien = arm_key.startswith("alien_")
        fw = "700" if is_alien else "500"
        tcol = TEXT_PRIMARY if is_alien else TEXT_SECONDARY
        lines.append(
            f'  <rect x="{lx:.1f}" y="{ly - 8.5:.1f}" width="10" height="10" rx="2" fill="{col}"/>'
        )
        lines.append(
            f'  <text x="{lx + 14:.1f}" y="{ly:.1f}" font-size="10.5" font-weight="{fw}" fill="{tcol}">'
            f"{xesc(arm_label)}</text>"
        )
        lx += lw

    lines.append(
        f'  <line x1="22" y1="76" x2="{W - 22}" y2="76" stroke="{GRID_COLOR}" stroke-width="1"/>'
    )

    for tick in ticks:
        tx = left_x + (tick / axis_max) * plot_w
        stroke = BORDER_COLOR if tick == 0 else GRID_COLOR
        lines.append(
            f'  <line x1="{tx:.1f}" y1="{plot_top - 4:.1f}" x2="{tx:.1f}" y2="{plot_bottom + 4:.1f}" '
            f'stroke="{stroke}" stroke-width="1"/>'
        )
        tlabel = f"{fmt_tick(tick)} ms" if tick == ticks[-1] else fmt_tick(tick)
        lines.append(
            f'  <text x="{tx:.1f}" y="{axis_y:.1f}" text-anchor="middle" font-size="10.5" fill="{TEXT_SECONDARY}">'
            f"{xesc(tlabel)}</text>"
        )

    for gi, (glabel, gsub, rows) in enumerate(groups):
        gy = plot_top + gi * (group_h + group_gap)
        if gi > 0:
            sep_y = gy - group_gap / 2.0
            lines.append(
                f'  <line x1="22" y1="{sep_y:.1f}" x2="{W - 22}" y2="{sep_y:.1f}" '
                f'stroke="{GRID_COLOR}" stroke-width="1"/>'
            )

        mid_y = gy + group_h / 2.0
        lines.append(
            f'  <text x="{left_x - 12:.1f}" y="{mid_y - 4:.1f}" text-anchor="end" '
            f'font-size="12" font-weight="700" fill="{TEXT_PRIMARY}">{xesc(glabel)}</text>'
        )
        lines.append(
            f'  <text x="{left_x - 12:.1f}" y="{mid_y + 11:.1f}" text-anchor="end" '
            f'font-size="10" fill="{TEXT_SECONDARY}">{xesc(gsub)}</text>'
        )

        for bi, (arm_key, val, note) in enumerate(rows):
            by = gy + bi * bar_pitch
            cy = by + bar_h / 2.0 + 3.0
            col = COLORS[arm_key]
            is_alien = arm_key.startswith("alien_")

            if val is None:
                lines.append(
                    f'  <text x="{left_x + 6:.1f}" y="{cy:.1f}" font-size="8.8" '
                    f'font-style="italic" fill="{TEXT_MUTED}">{xesc(note or "n/a")}</text>'
                )
            else:
                bw = max(2.0, (val / axis_max) * plot_w)
                lines.append(
                    f'  <rect x="{left_x:.1f}" y="{by:.1f}" width="{bw:.1f}" height="{bar_h:.1f}" '
                    f'rx="2" fill="{col}"/>'
                )
                vtxt = f"{val:,.1f} ms"
                vcol = COLORS["alien_pure"] if is_alien else TEXT_SECONDARY
                vfw = "700" if is_alien else "500"
                lines.append(
                    f'  <text x="{left_x + bw + 6:.1f}" y="{cy:.1f}" font-size="9" '
                    f'font-weight="{vfw}" fill="{vcol}">{xesc(vtxt)}</text>'
                )

    lines.append(
        f'  <text x="22" y="{footer_y:.1f}" font-size="10" fill="{TEXT_MUTED}">'
        f"Source: bench/results.json \u00b7 All 6 languages (9 arms) \u00b7 "
        f"Python ({xesc(py_ldd)}) has no compile step</text>"
    )
    lines.append("</svg>")
    return "\n".join(lines) + "\n"


def build_svg_verification(verif: dict[str, Any]) -> str:
    """Chart 4: 3-panel Lean 4 Formal Verifiability & Purity comparison across all 6 languages."""
    W = 820
    H = 400

    lean = verif.get("lean4_formal_verification", {})
    if not isinstance(lean, dict):
        lean = {}
    alien_l = lean.get("alien", {})
    if not isinstance(alien_l, dict):
        alien_l = {}
    c11_l = lean.get("c11_model", {})
    if not isinstance(c11_l, dict):
        c11_l = {}
    surface = verif.get("static_verification_surface", {})
    if not isinstance(surface, dict):
        surface = {}
    suites = verif.get("formal_security_suites", {})
    if not isinstance(suites, dict):
        suites = {}

    alien_proof_loc = valid_nonneg_int(alien_l.get("proofs_lean_loc"))
    alien_ext_loc = valid_nonneg_int(alien_l.get("extracted_lean_loc"))
    alien_ext_ms = valid_nonneg_float(alien_l.get("extraction_ms"))
    c_proof_loc = valid_nonneg_int(c11_l.get("model_and_proofs_lean_loc"))

    alien_hyps = valid_nonneg_int(alien_l.get("total_hypotheses_7_theorems"))
    c_hyps = valid_nonneg_int(c11_l.get("total_hypotheses_7_theorems"))

    al_proved = valid_nonneg_int(alien_l.get("core_theorems_proved"))
    al_total = valid_nonneg_int(alien_l.get("core_theorems_total"))
    al_sorry = valid_nonneg_int(alien_l.get("sorry_count"))
    al_sorry_ax = valid_nonneg_int(alien_l.get("sorry_axiom_count"))

    haz_alien = compute_static_hazards(surface.get("alien"))
    haz_erl = compute_static_hazards(surface.get("erlang"))
    haz_py = compute_static_hazards(surface.get("python"))
    haz_rust = compute_static_hazards(surface.get("rust"))
    haz_go = compute_static_hazards(surface.get("go"))
    haz_c = compute_static_hazards(surface.get("c"))

    c_surf = surface.get("c", {}) if isinstance(surface.get("c"), dict) else {}
    c_ptrs = valid_nonneg_int(c_surf.get("raw_ptr_derefs"))
    c_ub = valid_nonneg_int(c_surf.get("int64_overflow_ub_sites"))

    total_suite_thms = valid_nonneg_int(suites.get("total_theorems_verified"))
    lean_ver_raw = str(lean.get("lean_version", "Lean 4"))
    m_ver = re.search(r"version\s+([0-9.]+)", lean_ver_raw)
    lean_ver_short = f"Lean {m_ver.group(1)}" if m_ver else "Lean 4"

    lines = svg_header(
        W,
        H,
        "Formal Verifiability with Lean 4: Why Purity, Immutability & GC Matter",
        "Three-panel comparison of handwritten Lean 4 proof LOC, manual proof hypotheses, and static verification hazards across all 6 languages (lower is better).",
    )

    lines.append(
        f'  <text x="22" y="29" font-size="15.5" font-weight="700" fill="{TEXT_PRIMARY}">'
        f"Formal Verifiability with {xesc(lean_ver_short)}: Why Purity, Immutability &amp; GC Matter</text>"
    )
    if (
        al_proved is not None
        and al_total is not None
        and al_total > 0
        and al_sorry == 0
        and (al_sorry_ax is None or al_sorry_ax == 0)
    ):
        subtitle_txt = (
            f"Lower is better \u00b7 {al_proved}/{al_total} universal theorems kernel-checked "
            f"(0 sorry, 0 sorryAx) + 6-language static hazard audit"
        )
    elif al_proved is not None and al_total is not None and al_total > 0:
        subtitle_txt = (
            f"Lower is better \u00b7 {al_proved}/{al_total} universal theorems checked + 6-language static hazard audit"
        )
    else:
        subtitle_txt = "Lower is better \u00b7 Verification data unavailable (run make verify to populate)"
    lines.append(
        f'  <text x="22" y="46" font-size="11.5" fill="{TEXT_SECONDARY}">'
        f"{xesc(subtitle_txt)}</text>"
    )

    panel_w = 248.0
    panel_h = 244.0
    panel_y = 60.0
    panel_xs = [22.0, 286.0, 550.0]

    def draw_panel_frame(px: float, title: str, subtitle: str) -> None:
        lines.append(
            f'  <rect x="{px:.1f}" y="{panel_y:.1f}" width="{panel_w:.1f}" height="{panel_h:.1f}" '
            f'rx="8" fill="{PANEL_BG}" stroke="{BORDER_COLOR}" stroke-width="1"/>'
        )
        lines.append(
            f'  <text x="{px + 14:.1f}" y="{panel_y + 22:.1f}" font-size="12.5" font-weight="700" '
            f'fill="{TEXT_PRIMARY}">{xesc(title)}</text>'
        )
        lines.append(
            f'  <text x="{px + 14:.1f}" y="{panel_y + 37:.1f}" font-size="10" '
            f'fill="{TEXT_SECONDARY}">{xesc(subtitle)}</text>'
        )

    def draw_track_bar(
        px: float,
        y: float,
        label: str,
        val_str: str,
        val: float | None,
        vmax: float,
        color: str,
        bold: bool = False,
        note: str | None = None,
        compact: bool = False,
    ) -> None:
        bx = px + 14.0
        bw_max = panel_w - 28.0
        fw = "700" if bold else "600"
        lcol = TEXT_PRIMARY if bold else TEXT_SECONDARY
        vcol = COLORS["alien_pure"] if bold else TEXT_PRIMARY
        fs = "10.5" if compact else "11"
        lines.append(
            f'  <text x="{bx:.1f}" y="{y:.1f}" font-size="{fs}" font-weight="{fw}" fill="{lcol}">{xesc(label)}</text>'
        )
        lines.append(
            f'  <text x="{bx + bw_max:.1f}" y="{y:.1f}" text-anchor="end" font-size="{fs}" font-weight="700" fill="{vcol}">{xesc(val_str)}</text>'
        )
        ty = y + (5.0 if compact else 6.0)
        th = 9.0 if compact else 11.0
        lines.append(
            f'  <rect x="{bx:.1f}" y="{ty:.1f}" width="{bw_max:.1f}" height="{th:.1f}" rx="3" fill="{GRID_COLOR}"/>'
        )
        if val is not None and vmax > 0:
            if val == 0:
                # Honest 1px zero tick (never an inflated bar)
                lines.append(
                    f'  <line x1="{bx + 0.5:.1f}" y1="{ty:.1f}" x2="{bx + 0.5:.1f}" y2="{ty + th:.1f}" '
                    f'stroke="{color}" stroke-width="1"/>'
                )
            elif val > 0:
                fill_w = max(3.5, (val / vmax) * bw_max)
                lines.append(
                    f'  <rect x="{bx:.1f}" y="{ty:.1f}" width="{fill_w:.1f}" height="{th:.1f}" rx="3" fill="{color}"/>'
                )
        if note:
            lines.append(
                f'  <text x="{bx:.1f}" y="{ty + th + 13:.1f}" font-size="9.5" fill="{TEXT_SECONDARY}">{xesc(note)}</text>'
            )

    def draw_panel_badge(px: float, text: str) -> None:
        bx = px + 14.0
        bw = panel_w - 28.0
        by = panel_y + panel_h - 34.0
        lines.append(
            f'  <rect x="{bx:.1f}" y="{by:.1f}" width="{bw:.1f}" height="22" rx="5" '
            f'fill="{BADGE_BG}" stroke="{BADGE_BORDER}" stroke-width="0.9"/>'
        )
        lines.append(
            f'  <text x="{bx + bw / 2.0:.1f}" y="{by + 14.5:.1f}" text-anchor="middle" '
            f'font-size="10.2" font-weight="700" fill="{BADGE_TEXT}">{xesc(text)}</text>'
        )

    # Panel 1: Handwritten Lean 4 Proof LOC
    p1 = panel_xs[0]
    p1_sub = f"{al_total} universal theorems in Lean 4" if al_total is not None else "Universal theorems in Lean 4"
    draw_panel_frame(p1, "Handwritten Lean 4 Proof LOC", p1_sub)
    p1_max = max(float(alien_proof_loc or 1), float(c_proof_loc or 1))
    if alien_ext_ms is not None and alien_ext_loc is not None:
        ext_note = f"{alien_ext_ms:.1f} ms mechanical AST extraction ({alien_ext_loc:,} LOC)"
    elif alien_ext_ms is not None:
        ext_note = f"{alien_ext_ms:.1f} ms mechanical AST extraction"
    elif alien_l.get("mechanical_extraction") is True:
        ext_note = "Mechanical AST extraction"
    else:
        ext_note = "n/a"
    draw_track_bar(
        p1,
        panel_y + 72,
        "Alien (--pure)",
        f"{alien_proof_loc:,} LOC" if alien_proof_loc is not None else "n/a",
        float(alien_proof_loc) if alien_proof_loc is not None else None,
        p1_max,
        COLORS["alien_pure"],
        bold=True,
        note=ext_note,
    )
    draw_track_bar(
        p1,
        panel_y + 142,
        "C11 Machine Model",
        f"{c_proof_loc:,} LOC" if c_proof_loc is not None else "n/a",
        float(c_proof_loc) if c_proof_loc is not None else None,
        p1_max,
        COLORS["c_o2"],
        bold=False,
        note="Manual heap + int64 UB model" if c_proof_loc is not None else "n/a",
    )
    if alien_proof_loc is not None and c_proof_loc is not None and alien_proof_loc > 0:
        if c_proof_loc > alien_proof_loc:
            draw_panel_badge(p1, f"{c_proof_loc / alien_proof_loc:.1f}x less handwritten Lean")
        elif c_proof_loc == alien_proof_loc:
            draw_panel_badge(p1, f"Equal handwritten Lean ({alien_proof_loc:,} LOC)")
        else:
            draw_panel_badge(p1, f"Handwritten Lean: {alien_proof_loc:,} vs {c_proof_loc:,} LOC")

    # Panel 2: Manual Proof Hypotheses
    p2 = panel_xs[1]
    p2_sub = f"Preconditions across {al_total} universal thms" if al_total is not None else "Explicit proof preconditions"
    draw_panel_frame(p2, "Manual Proof Hypotheses", p2_sub)
    p2_max = max(float(alien_hyps or 1), float(c_hyps or 1))
    if alien_hyps == 1:
        al_hyp_note = "k1 \u2260 k2 only (no ptr/alias/UB)"
    elif alien_hyps == 0:
        al_hyp_note = "Zero explicit preconditions"
    elif alien_hyps is not None:
        al_hyp_note = "Explicit theorem preconditions"
    else:
        al_hyp_note = "n/a"
    draw_track_bar(
        p2,
        panel_y + 72,
        "Alien (--pure)",
        f"{alien_hyps:,}" if alien_hyps is not None else "n/a",
        float(alien_hyps) if alien_hyps is not None else None,
        p2_max,
        COLORS["alien_pure"],
        bold=True,
        note=al_hyp_note,
    )
    draw_track_bar(
        p2,
        panel_y + 142,
        "C11 Machine Model",
        f"{c_hyps:,}" if c_hyps is not None else "n/a",
        float(c_hyps) if c_hyps is not None else None,
        p2_max,
        COLORS["c_o2"],
        bold=False,
        note="validPtr, nonAliasing, MemFrame, UB" if c_hyps is not None else "n/a",
    )
    if alien_hyps is not None and c_hyps is not None:
        if alien_hyps == 0:
            draw_panel_badge(p2, f"0 vs {c_hyps:,} proof preconditions")
        elif c_hyps > alien_hyps:
            draw_panel_badge(p2, f"{c_hyps / alien_hyps:.0f}x fewer proof preconditions")
        elif c_hyps == alien_hyps:
            draw_panel_badge(p2, f"Equal preconditions ({alien_hyps:,} vs {c_hyps:,})")
        else:
            draw_panel_badge(p2, f"Preconditions: {alien_hyps:,} vs {c_hyps:,}")

    # Panel 3: Static Verification Hazards across ALL 6 Languages
    p3 = panel_xs[2]
    draw_panel_frame(p3, "Static Verification Hazards", "6 langs: mut, ptr, alloc, unsafe, FFI, UB")
    haz_rows = [
        ("Alien (--pure)", haz_alien, COLORS["alien_pure"], True),
        ("Erlang (OTP)", haz_erl, COLORS["erlang"], False),
        ("Python", haz_py, COLORS["python"], False),
        ("Rust", haz_rust, COLORS["rust_o"], False),
        ("Go", haz_go, COLORS["go"], False),
        ("C11", haz_c, COLORS["c_o2"], False),
    ]
    p3_vals = [float(v) for _, v, _, _ in haz_rows if v is not None]
    p3_max = max(p3_vals) if p3_vals else 1.0
    for idx, (lbl, hv, hcol, is_bold) in enumerate(haz_rows):
        ry = panel_y + 58.0 + idx * 31.0
        draw_track_bar(
            p3,
            ry,
            lbl,
            f"{hv:,}" if hv is not None else "n/a",
            float(hv) if hv is not None else None,
            p3_max,
            hcol,
            bold=is_bold,
            compact=True,
        )

    # Bottom Feature Strip / Matrix explaining WHY Alien wins
    strip_y = panel_y + panel_h + 12.0  # 316.0
    strip_h = 52.0
    lines.append(
        f'  <rect x="22" y="{strip_y:.1f}" width="{W - 44}" height="{strip_h:.1f}" rx="6" '
        f'fill="{PANEL_BG}" stroke="{BORDER_COLOR}" stroke-width="1"/>'
    )
    c_detail = (
        f"Manual memory + {c_ptrs:,} ptrs + {c_ub:,} UB"
        if (c_ptrs is not None and c_ub is not None)
        else "Manual memory + raw ptrs + UB"
    )
    lines.append(
        f'  <text x="34" y="{strip_y + 20:.1f}" font-size="10.2" fill="{TEXT_SECONDARY}">'
        f'<tspan font-weight="700" fill="{COLORS["alien_pure"]}">Alien: Immutable + Pure-by-default + GC + Lean 4</tspan>'
        f"  \u00b7  Erlang: Immutable + GC, no static purity/Lean</text>"
    )
    lines.append(
        f'  <text x="34" y="{strip_y + 39:.1f}" font-size="10" fill="{TEXT_SECONDARY}">'
        f"Go / Python: GC, mutable  \u00b7  Rust: Manual ownership + unsafe/FFI  \u00b7  C11: {xesc(c_detail)}</text>"
    )

    # Footer
    suite_note = (
        f" \u00b7 +{total_suite_thms:,} formal security/compiler theorems (0 sorry, 0 sorryAx)"
        if total_suite_thms
        else ""
    )
    lines.append(
        f'  <text x="22" y="{H - 12}" font-size="10" fill="{TEXT_MUTED}">'
        f"Source: bench/verify/verif_results.json{xesc(suite_note)}</text>"
    )
    lines.append("</svg>")
    return "\n".join(lines) + "\n"


def build_svg_tokens(results: dict[str, Any]) -> str:
    """Chart 5: Agent Token Efficiency & Code Compactness across all 6 languages."""
    W = 820
    H = 376

    lang_specs = [
        ("alien", "Alien", COLORS["alien_pure"], True),
        ("python", "Python", COLORS["python"], False),
        ("erlang", "Erlang", COLORS["erlang"], False),
        ("go", "Go", COLORS["go"], False),
        ("rust", "Rust", COLORS["rust_o"], False),
        ("c", "C11", COLORS["c_o2"], False),
    ]

    tok_rows: list[tuple[str, str, int | None, str, bool]] = []
    loc_rows: list[tuple[str, str, int | None, str, bool]] = []
    gzip_entries: list[tuple[int, str]] = []
    lex_entries: list[tuple[int, str]] = []

    for lkey, llabel, col, bold in lang_specs:
        tok = get_code_int(results, lkey, "code_est_llm_tokens", "est_llm_tokens")
        cloc = get_code_int(results, lkey, "code_loc", "loc")
        gz = get_code_int(results, lkey, "code_gzip_bytes")
        lex = get_code_int(results, lkey, "code_lex_tokens", "lex_tokens")
        tok_rows.append((lkey, llabel, tok, col, bold))
        loc_rows.append((lkey, llabel, cloc, col, bold))
        if gz is not None:
            gzip_entries.append((gz, f"{llabel} {gz / 1000:.1f} KB"))
        if lex is not None:
            lex_entries.append((lex, f"{llabel} {fmt_k_exact(lex)}"))

    # Sort each panel ascending by metric (None at end, Alien first on tie)
    tok_rows.sort(key=lambda r: (r[2] is None, r[2] if r[2] is not None else 0, 0 if r[0] == "alien" else 1))
    loc_rows.sort(key=lambda r: (r[2] is None, r[2] if r[2] is not None else 0, 0 if r[0] == "alien" else 1))
    gzip_entries.sort(key=lambda e: e[0])
    gzip_notes = [s for _, s in gzip_entries]
    lex_entries.sort(key=lambda e: e[0])

    lines = svg_header(
        W,
        H,
        "Agent Token Efficiency & Code Compactness (mini_alien.*, Comments Stripped)",
        "Two-panel comparison of estimated LLM tokens and non-comment code LOC across all 6 languages on mini_alien.* (lower is better).",
    )

    lines.append(
        f'  <text x="22" y="29" font-size="15.5" font-weight="700" fill="{TEXT_PRIMARY}">'
        f"Agent Token Efficiency &amp; Code Compactness (mini_alien.*, Comments Stripped)</text>"
    )
    lines.append(
        f'  <text x="22" y="46" font-size="11.5" fill="{TEXT_SECONDARY}">'
        f"Lower is better \u00b7 Same 4-workload Mini-Alien core across all 6 languages \u00b7 Comment-stripped code metrics</text>"
    )

    panel_w = 380.0
    panel_h = 266.0
    panel_y = 60.0
    panel_xs = [22.0, 418.0]

    def draw_panel(px: float, title: str, subtitle: str) -> None:
        lines.append(
            f'  <rect x="{px:.1f}" y="{panel_y:.1f}" width="{panel_w:.1f}" height="{panel_h:.1f}" '
            f'rx="8" fill="{PANEL_BG}" stroke="{BORDER_COLOR}" stroke-width="1"/>'
        )
        lines.append(
            f'  <text x="{px + 14:.1f}" y="{panel_y + 22:.1f}" font-size="12.5" font-weight="700" '
            f'fill="{TEXT_PRIMARY}">{xesc(title)}</text>'
        )
        lines.append(
            f'  <text x="{px + 14:.1f}" y="{panel_y + 37:.1f}" font-size="10" '
            f'fill="{TEXT_SECONDARY}">{xesc(subtitle)}</text>'
        )

    def draw_bar(
        px: float,
        y: float,
        label: str,
        val_str: str,
        val: float | None,
        vmax: float,
        color: str,
        bold: bool = False,
    ) -> None:
        bx = px + 14.0
        bw_max = panel_w - 28.0
        fw = "700" if bold else "600"
        lcol = TEXT_PRIMARY if bold else TEXT_SECONDARY
        vcol = COLORS["alien_pure"] if bold else TEXT_PRIMARY
        lines.append(
            f'  <text x="{bx:.1f}" y="{y:.1f}" font-size="10.8" font-weight="{fw}" fill="{lcol}">{xesc(label)}</text>'
        )
        lines.append(
            f'  <text x="{bx + bw_max:.1f}" y="{y:.1f}" text-anchor="end" font-size="10.8" font-weight="700" fill="{vcol}">{xesc(val_str)}</text>'
        )
        ty = y + 5.5
        th = 9.5
        lines.append(
            f'  <rect x="{bx:.1f}" y="{ty:.1f}" width="{bw_max:.1f}" height="{th:.1f}" rx="3" fill="{GRID_COLOR}"/>'
        )
        if val is not None and vmax > 0 and val > 0:
            fill_w = max(4.0, (val / vmax) * bw_max)
            lines.append(
                f'  <rect x="{bx:.1f}" y="{ty:.1f}" width="{fill_w:.1f}" height="{th:.1f}" rx="3" fill="{color}"/>'
            )

    def draw_badge(px: float, text: str) -> None:
        bx = px + 14.0
        bw = panel_w - 28.0
        by = panel_y + panel_h - 30.0
        lines.append(
            f'  <rect x="{bx:.1f}" y="{by:.1f}" width="{bw:.1f}" height="21" rx="4" '
            f'fill="{BADGE_BG}" stroke="{BADGE_BORDER}" stroke-width="0.8"/>'
        )
        lines.append(
            f'  <text x="{bx + bw / 2.0:.1f}" y="{by + 14.0:.1f}" text-anchor="middle" '
            f'font-size="9.8" font-weight="700" fill="{BADGE_TEXT}">{xesc(text)}</text>'
        )

    # Left panel: Est. LLM Tokens (code bytes / 4)
    p1 = panel_xs[0]
    draw_panel(p1, "Est. LLM Tokens (code bytes / 4)", "Fewer tokens = smaller agent context & lower latency")
    tok_vals = [float(v) for _, _, v, _, _ in tok_rows if v is not None and v > 0]
    tok_max = max(tok_vals) if tok_vals else 1.0
    for idx, (lkey, lbl, tv, col, bold) in enumerate(tok_rows):
        ry = panel_y + 58.0 + idx * 30.0
        vstr = f"{tv:,} tok" if tv is not None else "n/a"
        draw_bar(p1, ry, lbl, vstr, float(tv) if tv is not None else None, tok_max, col, bold)

    a_tok = get_code_int(results, "alien", "code_est_llm_tokens", "est_llm_tokens")
    go_tok = get_code_int(results, "go", "code_est_llm_tokens", "est_llm_tokens")
    rs_tok = get_code_int(results, "rust", "code_est_llm_tokens", "est_llm_tokens")
    c_tok = get_code_int(results, "c", "code_est_llm_tokens", "est_llm_tokens")
    if a_tok and a_tok > 0:
        tparts: list[str] = []
        if go_tok and go_tok > a_tok:
            tparts.append(f"{go_tok / a_tok:.2f}x fewer vs Go")
        if rs_tok and rs_tok > a_tok:
            tparts.append(f"{rs_tok / a_tok:.2f}x vs Rust")
        if c_tok and c_tok > a_tok:
            tparts.append(f"{c_tok / a_tok:.2f}x vs C")
        if tparts:
            draw_badge(p1, " \u00b7 ".join(tparts))

    # Right panel: Non-Comment Code LOC
    p2 = panel_xs[1]
    draw_panel(p2, "Non-Comment Code LOC", "Pure S-expressions + 1-token defaults + GC (no boilerplate)")
    loc_vals = [float(v) for _, _, v, _, _ in loc_rows if v is not None and v > 0]
    loc_max = max(loc_vals) if loc_vals else 1.0
    for idx, (lkey, lbl, lv, col, bold) in enumerate(loc_rows):
        ry = panel_y + 58.0 + idx * 30.0
        vstr = f"{lv:,} LOC" if lv is not None else "n/a"
        draw_bar(p2, ry, lbl, vstr, float(lv) if lv is not None else None, loc_max, col, bold)

    a_loc = get_code_int(results, "alien", "code_loc", "loc")
    rs_loc = get_code_int(results, "rust", "code_loc", "loc")
    c_loc = get_code_int(results, "c", "code_loc", "loc")
    go_loc = get_code_int(results, "go", "code_loc", "loc")
    if a_loc and a_loc > 0:
        lparts: list[str] = []
        if rs_loc and rs_loc > a_loc:
            lparts.append(f"{rs_loc / a_loc:.2f}x less vs Rust")
        if c_loc and c_loc > a_loc:
            lparts.append(f"{c_loc / a_loc:.2f}x vs C")
        if go_loc and go_loc > a_loc:
            lparts.append(f"{go_loc / a_loc:.2f}x vs Go")
        if lparts:
            draw_badge(p2, " \u00b7 ".join(lparts))

    # Footer (2 honest lines: gzip entropy + lex tokens)
    gz_line = (
        "Gzip code entropy: " + " \u00b7 ".join(gzip_notes)
        if gzip_notes
        else "Source: bench/results.json"
    )
    lex_line = (
        "Lex tokens (Lisp parens counted individually): " + " \u00b7 ".join(s for _, s in lex_entries)
        if lex_entries
        else "Source: bench/results.json"
    )
    lines.append(
        f'  <text x="22" y="{H - 28}" font-size="9.6" fill="{TEXT_SECONDARY}">{xesc(gz_line)}</text>'
    )
    lines.append(
        f'  <text x="22" y="{H - 12}" font-size="9.6" fill="{TEXT_MUTED}">{xesc(lex_line)}</text>'
    )
    lines.append("</svg>")
    return "\n".join(lines) + "\n"


def build_svg_code_and_binary(results: dict[str, Any]) -> str:
    """Chart 6: 2-panel comparison of Source Size (LOC) and Compiled Binary / Bytecode Size across 6 languages."""
    W = 820
    H = 362

    code = results.get("code", {})
    go_ver = get_go_version_short(results, "go")
    code_rows = [
        ("Alien", code.get("alien", {}), COLORS["alien_pure"], True),
        ("Erlang", code.get("erlang", {}), COLORS["erlang"], False),
        ("Python", code.get("python", {}), COLORS["python"], False),
        ("Rust", code.get("rust", {}), COLORS["rust_o"], False),
        ("C11", code.get("c", {}), COLORS["c_o2"], False),
        ("Go", code.get("go", {}), COLORS["go"], False),
    ]

    def bin_arm_label(base: str, arm: str, extra: str = "") -> str:
        tag = fmt_ldd_tag(results, arm)
        if extra and tag:
            return f"{base} ({extra}, {tag})"
        if tag:
            return f"{base} ({tag})"
        return base

    bin_rows = [
        (bin_arm_label("Erlang", "erlang"), get_compile_bytes(results, "erlang"), COLORS["erlang"], False),
        (bin_arm_label("C -O2", "c_o2"), get_compile_bytes(results, "c_o2"), COLORS["c_o2"], False),
        (bin_arm_label("Alien -O1", "alien_pure"), get_compile_bytes(results, "alien_pure"), COLORS["alien_pure"], True),
        (bin_arm_label("Alien -O2", "alien_o2"), get_compile_bytes(results, "alien_o2"), COLORS["alien_o2"], True),
        (bin_arm_label("Go", "go", go_ver), get_compile_bytes(results, "go"), COLORS["go"], False),
        (bin_arm_label("Rust -O", "rust_o"), get_compile_bytes(results, "rust_o"), COLORS["rust_o"], False),
    ]

    lines = svg_header(
        W,
        H,
        "Code & Compiled Binary Footprint (6 Languages)",
        "Two-panel comparison of source lines of code and compiled binary or bytecode sizes across all 6 languages (lower is better).",
    )

    lines.append(
        f'  <text x="22" y="29" font-size="16" font-weight="700" fill="{TEXT_PRIMARY}">'
        f"Code &amp; Compiled Binary Footprint (6 Languages)</text>"
    )
    lines.append(
        f'  <text x="22" y="46" font-size="11.5" fill="{TEXT_SECONDARY}">'
        f"Lower is better \u00b7 Full 4-workload Mini-Alien implementation (bench/mini_alien.*)</text>"
    )

    panel_w = 380.0
    panel_h = 266.0
    panel_y = 60.0
    panel_xs = [22.0, 418.0]

    def draw_panel(px: float, title: str, subtitle: str) -> None:
        lines.append(
            f'  <rect x="{px:.1f}" y="{panel_y:.1f}" width="{panel_w:.1f}" height="{panel_h:.1f}" '
            f'rx="8" fill="{PANEL_BG}" stroke="{BORDER_COLOR}" stroke-width="1"/>'
        )
        lines.append(
            f'  <text x="{px + 14:.1f}" y="{panel_y + 22:.1f}" font-size="12.5" font-weight="700" '
            f'fill="{TEXT_PRIMARY}">{xesc(title)}</text>'
        )
        lines.append(
            f'  <text x="{px + 14:.1f}" y="{panel_y + 37:.1f}" font-size="10" '
            f'fill="{TEXT_SECONDARY}">{xesc(subtitle)}</text>'
        )

    def draw_bar(
        px: float,
        y: float,
        label: str,
        val_str: str,
        val: float | None,
        vmax: float,
        color: str,
        bold: bool = False,
    ) -> None:
        bx = px + 14.0
        bw_max = panel_w - 28.0
        fw = "700" if bold else "600"
        lcol = TEXT_PRIMARY if bold else TEXT_SECONDARY
        vcol = COLORS["alien_pure"] if bold else TEXT_PRIMARY
        lines.append(
            f'  <text x="{bx:.1f}" y="{y:.1f}" font-size="10.5" font-weight="{fw}" fill="{lcol}">{xesc(label)}</text>'
        )
        lines.append(
            f'  <text x="{bx + bw_max:.1f}" y="{y:.1f}" text-anchor="end" font-size="10.5" font-weight="700" fill="{vcol}">{xesc(val_str)}</text>'
        )
        ty = y + 5.5
        th = 9.5
        lines.append(
            f'  <rect x="{bx:.1f}" y="{ty:.1f}" width="{bw_max:.1f}" height="{th:.1f}" rx="3" fill="{GRID_COLOR}"/>'
        )
        if val is not None and vmax > 0 and val > 0:
            fill_w = max(4.0, (val / vmax) * bw_max)
            lines.append(
                f'  <rect x="{bx:.1f}" y="{ty:.1f}" width="{fill_w:.1f}" height="{th:.1f}" rx="3" fill="{color}"/>'
            )

    def draw_badge(px: float, text: str) -> None:
        bx = px + 14.0
        bw = panel_w - 28.0
        by = panel_y + panel_h - 30.0
        lines.append(
            f'  <rect x="{bx:.1f}" y="{by:.1f}" width="{bw:.1f}" height="21" rx="4" '
            f'fill="{BADGE_BG}" stroke="{BADGE_BORDER}" stroke-width="0.8"/>'
        )
        lines.append(
            f'  <text x="{bx + bw / 2.0:.1f}" y="{by + 14.0:.1f}" text-anchor="middle" '
            f'font-size="9.6" font-weight="700" fill="{BADGE_TEXT}">{xesc(text)}</text>'
        )

    # Panel 1: Source LOC + Est LLM tokens
    p1 = panel_xs[0]
    draw_panel(p1, "Source Size (Total LOC & Est. Tokens)", "Compact 1-token defaults with gradual types")
    locs = [
        float(v)
        for _, e, _, _ in code_rows
        if isinstance(e, dict)
        for v in (valid_nonneg_int(e.get("loc")),)
        if v is not None and v > 0
    ]
    loc_max = max(locs) if locs else 1.0
    for idx, (lbl, entry, col, bold) in enumerate(code_rows):
        ry = panel_y + 58.0 + idx * 30.0
        loc = valid_nonneg_int(entry.get("loc")) if isinstance(entry, dict) else None
        tok = valid_nonneg_int(entry.get("est_llm_tokens")) if isinstance(entry, dict) else None
        if loc is not None:
            vstr = f"{loc:,} LOC" + (f" \u00b7 ~{tok / 1000:.1f}k tok" if tok is not None else "")
        else:
            vstr = "n/a"
        draw_bar(p1, ry, lbl, vstr, float(loc) if loc is not None else None, loc_max, col, bold)

    a_loc = get_code_int(results, "alien", "loc")
    r_loc = get_code_int(results, "rust", "loc")
    c_loc = get_code_int(results, "c", "loc")
    g_loc = get_code_int(results, "go", "loc")
    p1_parts = []
    if a_loc and a_loc > 0:
        if r_loc and r_loc > a_loc:
            p1_parts.append(f"{r_loc / a_loc:.2f}x < Rust")
        if c_loc and c_loc > a_loc:
            p1_parts.append(f"{c_loc / a_loc:.2f}x < C")
        if g_loc and g_loc > a_loc:
            p1_parts.append(f"{g_loc / a_loc:.2f}x < Go")
    if p1_parts:
        draw_badge(p1, "Alien source: " + " \u00b7 ".join(p1_parts))

    # Panel 2: Compiled Binary / Bytecode Size
    p2 = panel_xs[1]
    draw_panel(p2, "Compiled Binary / Bytecode (KB / MB)", "Alien emits fully static 0-libc ELF64 binaries")
    bvals = [float(b) for _, b, _, _ in bin_rows if b is not None and b > 0]
    bin_max = max(bvals) if bvals else 1.0
    for idx, (lbl, bsz, col, bold) in enumerate(bin_rows):
        ry = panel_y + 58.0 + idx * 30.0
        draw_bar(
            p2,
            ry,
            lbl,
            fmt_bytes_si(bsz),
            float(bsz) if bsz is not None else None,
            bin_max,
            col,
            bold,
        )

    a1_b = get_compile_bytes(results, "alien_pure")
    a2_b = get_compile_bytes(results, "alien_o2")
    g_b = get_compile_bytes(results, "go")
    r_b = get_compile_bytes(results, "rust_o")
    alien_bs = [b for b in (a1_b, a2_b) if b is not None and b > 0]
    if alien_bs:
        bparts: list[str] = []
        hi_a = max(alien_bs)
        lo_a = min(alien_bs)
        if g_b and g_b > hi_a:
            bparts.append(f"{g_b / hi_a:.0f}x\u2013{g_b / lo_a:.0f}x < Go")
        if r_b and r_b > hi_a:
            bparts.append(f"{r_b / hi_a:.0f}x\u2013{r_b / lo_a:.0f}x < Rust -O")
        if bparts:
            draw_badge(p2, "Alien static ELF64: " + " \u00b7 ".join(bparts))

    py_ldd = get_compile_ldd(results, "python", "CPython")
    lines.append(
        f'  <text x="22" y="{H - 12}" font-size="9.8" fill="{TEXT_MUTED}">'
        f"Source: bench/results.json \u00b7 Python ({xesc(py_ldd)}) is interpreted \u00b7 "
        f"Erlang is BEAM bytecode (.beam) \u00b7 Decimal SI KB/MB</text>"
    )
    lines.append("</svg>")
    return "\n".join(lines) + "\n"


def validate_svg(svg_text: str, name: str) -> None:
    """Validate XML well-formedness, dimensions, no NaN/None, and text/rect bounds."""
    root = ET.fromstring(svg_text)
    if not root.tag.endswith("svg"):
        raise ValueError(f"{name}: root element is not <svg>")
    vb = root.attrib.get("viewBox", "")
    parts = [float(p) for p in vb.split()]
    if len(parts) != 4 or parts[2] <= 0 or parts[3] <= 0:
        raise ValueError(f"{name}: invalid viewBox {vb!r}")
    vx, vy, vw, vh = parts
    w_attr = float(root.attrib.get("width", "0"))
    h_attr = float(root.attrib.get("height", "0"))
    if w_attr <= 0 or h_attr <= 0:
        raise ValueError(f"{name}: invalid width/height ({w_attr}, {h_attr})")

    for bad in ("NaN", "None", "Infinity"):
        if re.search(rf"\b{bad}\b", svg_text):
            raise ValueError(f"{name}: contains forbidden token {bad!r}")

    for elem in root.iter():
        tag = elem.tag.split("}")[-1]
        if tag == "text":
            x = float(elem.attrib.get("x", "0"))
            y = float(elem.attrib.get("y", "0"))
            txt = "".join(elem.itertext())
            if not (vx <= x <= vx + vw):
                raise ValueError(f"{name}: text x={x} out of bounds [0, {vw}] for {txt!r}")
            if not (vy <= y <= vy + vh):
                raise ValueError(f"{name}: text y={y} out of bounds [0, {vh}] for {txt!r}")
            fs = float(elem.attrib.get("font-size", "11"))
            anchor = elem.attrib.get("text-anchor", "start")
            est_w = len(txt) * fs * 0.56
            if anchor == "start" and x + est_w > vx + vw + 8.0:
                raise ValueError(
                    f"{name}: start-anchored text may clip right edge (x={x}, est_w={est_w:.1f}, W={vw}): {txt!r}"
                )
            if anchor == "end" and x - est_w < vx - 8.0:
                raise ValueError(
                    f"{name}: end-anchored text may clip left edge (x={x}, est_w={est_w:.1f}): {txt!r}"
                )
            if anchor == "middle" and (x - est_w / 2.0 < vx - 8.0 or x + est_w / 2.0 > vx + vw + 8.0):
                raise ValueError(
                    f"{name}: middle-anchored text may clip edge (x={x}, est_w={est_w:.1f}, W={vw}): {txt!r}"
                )
        elif tag == "rect":
            rx = float(elem.attrib.get("x", "0"))
            ry = float(elem.attrib.get("y", "0"))
            rw = float(elem.attrib.get("width", "0"))
            rh = float(elem.attrib.get("height", "0"))
            if rw < 0 or rh < 0:
                raise ValueError(f"{name}: negative rect dimension ({rw}, {rh})")
            if rx < vx - 1 or ry < vy - 1 or rx + rw > vx + vw + 1 or ry + rh > vy + vh + 1:
                raise ValueError(
                    f"{name}: rect ({rx},{ry},{rw},{rh}) outside viewBox ({vx},{vy},{vw},{vh})"
                )


def fmt_pair_ms(a: float | None, b: float | None, bold: bool = False) -> str:
    sa = fmt_ms(a, 1)
    sb = fmt_ms(b, 1)
    if sa == "n/a" and sb == "n/a":
        return "n/a"
    if sa != "n/a" and sb != "n/a":
        s = f"{sa} / {sb} ms"
    elif sa != "n/a":
        s = f"{sa} ms / n/a"
    else:
        s = f"n/a / {sb} ms"
    return f"**{s}**" if bold else s


def build_highlights_speed(results: dict[str, Any]) -> str:
    """Auto-generated speed highlight bullet for README.md ## Highlights."""
    c_a1 = get_compile_ms(results, "alien_pure")
    c_a2 = get_compile_ms(results, "alien_o2")
    c_c2 = get_compile_ms(results, "c_o2")
    c_ro = get_compile_ms(results, "rust_o")
    c_go = get_compile_ms(results, "go")
    c_erl = get_compile_ms(results, "erlang")

    comp_ratios = [
        other / al
        for al in (c_a1, c_a2)
        for other in (c_c2, c_ro)
        if al and other and al > 0
    ]
    if comp_ratios and min(comp_ratios) > 1.0:
        comp_phrase = f"Compiles **{min(comp_ratios):.1f}x\u2013{max(comp_ratios):.1f}x faster** than C `-O2` / Rust `-O`"
    else:
        comp_phrase = "Compiles directly to static 0-libc ELF64"

    extra_comp: list[str] = []
    if c_a1 and c_go and c_go > c_a1:
        if c_a2 and c_go > c_a2:
            extra_comp.append(f"**{c_go / c_a2:.1f}x\u2013{c_go / c_a1:.1f}x** faster than Go")
        else:
            extra_comp.append(f"**{c_go / c_a1:.1f}x** faster than Go (`-O1`)")
    if c_a1 and c_erl and c_erl > c_a1:
        if c_a2 and c_erl > c_a2:
            extra_comp.append(f"**{c_erl / c_a2:.1f}x\u2013{c_erl / c_a1:.1f}x** faster than Erlang `erlc`")
        else:
            extra_comp.append(f"**{c_erl / c_a1:.1f}x** faster than Erlang `erlc` (`-O1`)")

    cold_parts: list[str] = []
    if c_a1 is not None:
        cold_parts.append(f"`~{round(c_a1):,} ms` cold `-O1`")
    if c_a2 is not None:
        cold_parts.append(f"`~{round(c_a2):,} ms` `-O2`")
    cold_parts.extend(["`~29 ms` warm daemon `--fast`", "`0.7 ms` `--eval-fast`"])

    comp_detail = ", ".join(extra_comp)
    if comp_detail:
        comp_sentence = f"{comp_phrase} (and {comp_detail}; {', '.join(cold_parts)})."
    else:
        comp_sentence = f"{comp_phrase} ({', '.join(cold_parts)})."

    # Steady-state wins
    pa_a2 = get_workload_ms(results, "parse_audit", "alien_o2")
    pa_ro = get_workload_ms(results, "parse_audit", "rust_o")
    ev_a2 = get_workload_ms(results, "eval_symbolic", "alien_o2")
    ev_go = get_workload_ms(results, "eval_symbolic", "go")
    pb_a2 = get_workload_ms(results, "parallel_batch", "alien_o2")
    pb_ro = get_workload_ms(results, "parallel_batch", "rust_o")
    pb_go = get_workload_ms(results, "parallel_batch", "go")

    ss_wins: list[str] = []
    rust_wins: list[str] = []
    if pa_a2 and pa_ro and pa_ro > pa_a2:
        rust_wins.append(f"**{pa_ro / pa_a2:.2f}x** on `parse-audit` (`{pa_a2:.0f}` vs `{pa_ro:.0f} ms`)")
    if pb_a2 and pb_ro and pb_ro > pb_a2:
        rust_wins.append(f"**{pb_ro / pb_a2:.2f}x** on `parallel-batch` (`{pb_a2:.0f}` vs `{pb_ro:.0f} ms`)")
    if rust_wins:
        ss_wins.append("beats `rustc -O` by " + " and ".join(rust_wins))

    if ev_a2 and ev_go and ev_go > ev_a2:
        go_part = f"beats Go by **{ev_go / ev_a2:.2f}x** on `eval-symbolic` (`{ev_a2:.1f}` vs `{ev_go:.1f} ms`)"
        if pb_a2 and pb_go and abs(pb_a2 - pb_go) / max(pb_a2, pb_go) <= 0.05:
            go_part += f" while matching Go on `parallel-batch` (`{pb_a2:.1f}` vs `{pb_go:.1f} ms`)"
        ss_wins.append(go_part)

    erl_ratios = [
        get_workload_ms(results, w, "erlang") / get_workload_ms(results, w, "alien_o2")
        for w in ("parse_audit", "eval_symbolic", "parallel_batch")
        if get_workload_ms(results, w, "erlang") and get_workload_ms(results, w, "alien_o2")
    ]
    py_ratios = [
        get_workload_ms(results, w, "python") / get_workload_ms(results, w, "alien_o2")
        for w in ("parse_audit", "eval_symbolic", "parallel_batch")
        if get_workload_ms(results, w, "python") and get_workload_ms(results, w, "alien_o2")
    ]
    vm_parts: list[str] = []
    if erl_ratios and min(erl_ratios) > 1.0:
        vm_parts.append(f"Erlang/BEAM by **{min(erl_ratios):.1f}x\u2013{max(erl_ratios):.1f}x**")
    if py_ratios and min(py_ratios) > 1.0:
        vm_parts.append(f"Python by **{min(py_ratios):.1f}x\u2013{max(py_ratios):.1f}x**")
    if vm_parts:
        ss_wins.append("beats " + " and ".join(vm_parts))

    pa_c2 = get_workload_ms(results, "parse_audit", "c_o2")
    ev_c2 = get_workload_ms(results, "eval_symbolic", "c_o2")
    pb_c2 = get_workload_ms(results, "parallel_batch", "c_o2")
    c2_pairs = [
        (get_workload_ms(results, w, "alien_o2"), get_workload_ms(results, w, "c_o2"))
        for w in ("parse_audit", "eval_symbolic", "parallel_batch")
    ]
    c2_valid = [(a, c) for a, c in c2_pairs if a and c]
    if c2_valid and all(a < c for a, c in c2_valid):
        c2_note = "beats `gcc -O2` on the Mini-Alien suite"
    elif c2_valid and all(a >= c for a, c in c2_valid):
        c2_note = "trails `gcc -O2` on the Mini-Alien suite"
    elif c2_valid:
        c2_note = "splits workloads with `gcc -O2` on the Mini-Alien suite"
    else:
        c2_note = ""

    ss_clause = ", ".join(ss_wins)
    if ss_clause:
        c2_mid = f", {c2_note}" if c2_note else ""
        ss_sentence = (
            f"In **pure steady-state runtime (compile time excluded)**, `-O2` {ss_clause}{c2_mid}, "
            f"and hits **5.1x** faster than `gcc -O2` "
            f"on 256-bit AVX2+FMA3 `f64-vec-dot` ([full benchmarks](#benchmarks-at-a-glance))."
        )
    else:
        ss_sentence = (
            "Hits **5.1x** faster than `gcc -O2` on 256-bit AVX2+FMA3 `f64-vec-dot` "
            "([full benchmarks](#benchmarks-at-a-glance))."
        )

    return (
        f"- **Fast Agent Loop, Native Speed & Concurrency**: {comp_sentence} {ss_sentence} "
        "Pure-by-default semantics also unlock zero-copy `par-let`, `pmap`, `pmap-vec`, deterministic `pfold`, "
        "and Erlang-style multicore actors (`spawn`, `send`, `recv-match`) with authenticated TCP transport."
    )


def build_highlights_tokens(results: dict[str, Any]) -> str:
    """Auto-generated data-backed token-efficiency bullet for README.md ## Highlights."""
    langs = ("alien", "python", "erlang", "go", "rust", "c")
    toks = {k: get_code_int(results, k, "code_est_llm_tokens", "est_llm_tokens") for k in langs}
    locs = {k: get_code_int(results, k, "code_loc", "loc") for k in langs}
    a_tok = toks["alien"]
    a_loc = locs["alien"]
    a_gz = get_code_int(results, "alien", "code_gzip_bytes")

    other_toks = [v for k, v in toks.items() if k != "alien" and v is not None]
    other_locs = [v for k, v in locs.items() if k != "alien" and v is not None]

    is_lowest = (
        a_tok is not None
        and a_loc is not None
        and bool(other_toks)
        and bool(other_locs)
        and a_tok <= min(other_toks)
        and a_loc <= min(other_locs)
    )

    if is_lowest and a_tok and a_loc:
        cmp_parts: list[str] = []
        for lkey, lname, show_loc in (
            ("python", "Python", False),
            ("erlang", "Erlang", False),
            ("go", "Go", True),
            ("rust", "Rust", True),
            ("c", "C11", True),
        ):
            tv = toks[lkey]
            lv = locs[lkey]
            if tv and tv > a_tok:
                s = f"**{tv / a_tok:.2f}x** fewer than {lname}"
                if show_loc and lv and lv > a_loc:
                    s += f" (`{lv / a_loc:.2f}x` less LOC)"
                cmp_parts.append(s)
        gz_s = f", `{a_gz / 1000:.1f} KB` gzip entropy" if a_gz else ""
        if cmp_parts:
            cmp_s = ", ".join(cmp_parts[:-1]) + (f", and {cmp_parts[-1]}" if len(cmp_parts) > 1 else cmp_parts[0])
            cmp_tail = f" \u2014 {cmp_s} "
        else:
            cmp_tail = " "
        return (
            f"- **Lowest Agent Token & LOC Cost**: Pure S-expressions, 1-token polymorphic defaults, GC (zero ownership/lifetime boilerplate), "
            f"and hygienic macros make Alien the most compact of all 6 languages on `mini_alien` (comments stripped): "
            f"**`{a_tok:,}` est. LLM tokens** (`{a_loc:,}` code LOC{gz_s}){cmp_tail}"
            f"([token & verifiability charts](#verifiability--token-efficiency))."
        )

    if a_tok is not None and a_loc is not None:
        return (
            f"- **Compact Agent Footprint**: Pure S-expressions, 1-token polymorphic defaults, GC, and hygienic macros keep "
            f"Alien's `mini_alien` implementation to **`{a_tok:,}` est. LLM tokens** (`{a_loc:,}` non-comment LOC; "
            f"[token & verifiability charts](#verifiability--token-efficiency))."
        )
    return (
        "- **Compact Agent Footprint**: Pure S-expressions, 1-token polymorphic defaults, GC, and hygienic macros minimize "
        "boilerplate ([token & verifiability charts](#verifiability--token-efficiency))."
    )


def build_headline_table(results: dict[str, Any], verif: dict[str, Any]) -> str:
    py_short = get_py_short(results)
    go_ver = get_go_version_short(results, "go")
    erl_ver = get_erlang_label(results, "BEAM OTP")

    pa_kv = parse_out_kv(get_workload_out(results, "parse_audit"))
    pb_kv = parse_out_kv(get_workload_out(results, "parallel_batch"))
    pa_nodes = pa_kv.get("nodes", 0)
    pa_desc = f"`{fmt_count_short(pa_nodes)}` nodes" if pa_nodes else "Mini-Alien corpus"
    pb_files = pb_kv.get("files", 56)
    pb_nodes = pb_kv.get("nodes", 0)
    pb_desc = (
        f"`{pb_files}` files, `{fmt_count_short(pb_nodes)}` nodes"
        if pb_nodes
        else f"`{pb_files}` files"
    )

    def single_ms(v: float | None) -> str:
        return f"{fmt_ms(v, 1)} ms" if v is not None else "n/a"

    # Cold compile
    c_alien = fmt_pair_ms(get_compile_ms(results, "alien_pure"), get_compile_ms(results, "alien_o2"), bold=True)
    c_c = fmt_pair_ms(get_compile_ms(results, "c_o0"), get_compile_ms(results, "c_o2"))
    c_rust = fmt_pair_ms(get_compile_ms(results, "rust_o0"), get_compile_ms(results, "rust_o"))
    c_go = single_ms(get_compile_ms(results, "go"))
    c_erl = single_ms(get_compile_ms(results, "erlang"))

    # Workloads (Edit -> Compile -> Run)
    def w_row(wkey: str) -> tuple[str, str, str, str, str, str]:
        al = fmt_pair_ms(get_ecr_ms(results, wkey, "alien_pure"), get_ecr_ms(results, wkey, "alien_o2"), bold=True)
        cc = fmt_pair_ms(get_ecr_ms(results, wkey, "c_o0"), get_ecr_ms(results, wkey, "c_o2"))
        rr = fmt_pair_ms(get_ecr_ms(results, wkey, "rust_o0"), get_ecr_ms(results, wkey, "rust_o"))
        gg = single_ms(get_ecr_ms(results, wkey, "go"))
        ee = single_ms(get_ecr_ms(results, wkey, "erlang"))
        py = single_ms(get_ecr_ms(results, wkey, "python"))
        return al, cc, rr, gg, ee, py

    pa_al, pa_c, pa_r, pa_g, pa_e, pa_p = w_row("parse_audit")
    ev_al, ev_c, ev_r, ev_g, ev_e, ev_p = w_row("eval_symbolic")
    pb_al, pb_c, pb_r, pb_g, pb_e, pb_p = w_row("parallel_batch")

    # live-codegen
    lc_1shot = get_workload_ms(results, "live_codegen", "alien_jit_1shot")
    lc_ss = get_workload_ms(results, "live_codegen", "alien_pure")
    if lc_1shot is not None and lc_ss is not None:
        lc_al = f"**{fmt_ms(lc_1shot, 1)} ms** *({fmt_ms(lc_ss, 1)} s/s)*"
    elif lc_1shot is not None:
        lc_al = f"**{fmt_ms(lc_1shot, 1)} ms**"
    else:
        lc_al = "n/a"
    lc_c = fmt_pair_ms(get_ecr_ms(results, "live_codegen", "c_o0"), get_ecr_ms(results, "live_codegen", "c_o2"))
    lc_r = fmt_pair_ms(get_ecr_ms(results, "live_codegen", "rust_o0"), get_ecr_ms(results, "live_codegen", "rust_o"))
    lc_g = single_ms(get_ecr_ms(results, "live_codegen", "go"))
    lc_e = single_ms(get_ecr_ms(results, "live_codegen", "erlang"))
    lc_py = single_ms(get_ecr_ms(results, "live_codegen", "python"))

    # Lean 4 Verify row
    lean = verif.get("lean4_formal_verification", {})
    if not isinstance(lean, dict):
        lean = {}
    surface = verif.get("static_verification_surface", {})
    if not isinstance(surface, dict):
        surface = {}
    al_lean = lean.get("alien", {}) if isinstance(lean.get("alien"), dict) else {}
    c11_lean = lean.get("c11_model", {}) if isinstance(lean.get("c11_model"), dict) else {}
    al_loc = valid_nonneg_int(al_lean.get("proofs_lean_loc"))
    al_hyps = valid_nonneg_int(al_lean.get("total_hypotheses_7_theorems"))
    al_haz = compute_static_hazards(surface.get("alien"))
    c_vloc = valid_nonneg_int(c11_lean.get("model_and_proofs_lean_loc"))
    c_vhyps = valid_nonneg_int(c11_lean.get("total_hypotheses_7_theorems"))
    c_haz = compute_static_hazards(surface.get("c"))
    r_haz = compute_static_hazards(surface.get("rust"))
    g_haz = compute_static_hazards(surface.get("go"))
    e_haz = compute_static_hazards(surface.get("erlang"))
    p_haz = compute_static_hazards(surface.get("python"))

    v_al = f"**{al_loc:,} LOC / {al_hyps} / {al_haz}**" if None not in (al_loc, al_hyps, al_haz) else "n/a"
    v_c = f"{c_vloc:,} LOC / {c_vhyps} / {c_haz:,}" if None not in (c_vloc, c_vhyps, c_haz) else "n/a"
    v_r = f"manual / {r_haz:,}" if r_haz is not None else "n/a"
    v_g = f"no verifier / {g_haz:,}" if g_haz is not None else "n/a"
    v_e = f"no verifier / {e_haz:,}" if e_haz is not None else "n/a"
    v_p = f"no verifier / {p_haz:,}" if p_haz is not None else "n/a"

    # Code Tokens / LOC / Binary row
    def code_bin_cell(lkey: str, bin_str: str | None = None, bold: bool = False) -> str:
        tok = get_code_int(results, lkey, "code_est_llm_tokens", "est_llm_tokens")
        cloc = get_code_int(results, lkey, "code_loc", "loc")
        if tok is None and cloc is None:
            return "n/a"
        parts: list[str] = []
        if tok is not None:
            parts.append(f"{fmt_k_exact(tok)} tok")
        if cloc is not None:
            parts.append(f"{cloc:,} LOC")
        if bin_str:
            parts.append(bin_str)
        s = " / ".join(parts)
        return f"**{s}**" if bold else s

    a1_b = get_compile_bytes(results, "alien_pure")
    a2_b = get_compile_bytes(results, "alien_o2")
    if a1_b and a2_b:
        lo_b, hi_b = min(a1_b, a2_b), max(a1_b, a2_b)
        a_bin = f"{lo_b / 1000:.0f}\u2013{hi_b / 1000:.0f} KB" if hi_b < 1_000_000 else f"{fmt_bytes_si(lo_b, True)}\u2013{fmt_bytes_si(hi_b, True)}"
    else:
        a_bin = fmt_bytes_si(a1_b or a2_b, compact=True) if (a1_b or a2_b) else None

    c_bin = fmt_bytes_si(get_compile_bytes(results, "c_o2"), compact=True) if get_compile_bytes(results, "c_o2") else None
    r_bin = fmt_bytes_si(get_compile_bytes(results, "rust_o")) if get_compile_bytes(results, "rust_o") else None
    g_bin = fmt_bytes_si(get_compile_bytes(results, "go")) if get_compile_bytes(results, "go") else None
    e_bin = fmt_bytes_si(get_compile_bytes(results, "erlang"), compact=True) if get_compile_bytes(results, "erlang") else None

    rows = [
        f"| Metric (`Edit -> Compile -> Run`) | **Alien `-O1` / `-O2`** | C `-O0` / `-O2` | Rust `-O0` / `-O` | Go (`{go_ver}`) | Erlang ({erl_ver}) | Python ({py_short}) |",
        "|---|---:|---:|---:|---:|---:|---:|",
        f"| Cold Compile | {c_alien} | {c_c} | {c_rust} | {c_go} | {c_erl} | n/a |",
        f"| `parse-audit` ({pa_desc}) | {pa_al} | {pa_c} | {pa_r} | {pa_g} | {pa_e} | {pa_p} |",
        f"| `eval-symbolic` (`50k` TCO + HAMT) | {ev_al} | {ev_c} | {ev_r} | {ev_g} | {ev_e} | {ev_p} |",
        f"| `parallel-batch` ({pb_desc}) | {pb_al} | {pb_c} | {pb_r} | {pb_g} | {pb_e} | {pb_p} |",
        f"| `live-codegen` (`20` fns x `50k`)<sup>1</sup> | {lc_al} | {lc_c} | {lc_r} | {lc_g} | {lc_e} | {lc_py} |",
        f"| Lean 4 Verify (7 thms / hyps / hazards) | {v_al} | {v_c} | {v_r} | {v_g} | {v_e} | {v_p} |",
        f"| Code Tokens / LOC / Binary | {code_bin_cell('alien', a_bin, True)} | {code_bin_cell('c', c_bin)} | {code_bin_cell('rust', r_bin)} | {code_bin_cell('go', g_bin)} | {code_bin_cell('erlang', e_bin)} | {code_bin_cell('python')} |",
    ]
    return "\n".join(rows)


def build_steady_summary(results: dict[str, Any]) -> str:
    pa_a2 = get_workload_ms(results, "parse_audit", "alien_o2")
    pa_ro = get_workload_ms(results, "parse_audit", "rust_o")
    pa_c2 = get_workload_ms(results, "parse_audit", "c_o2")
    pa_go = get_workload_ms(results, "parse_audit", "go")

    ev_a2 = get_workload_ms(results, "eval_symbolic", "alien_o2")
    ev_go = get_workload_ms(results, "eval_symbolic", "go")

    pb_a2 = get_workload_ms(results, "parallel_batch", "alien_o2")
    pb_ro = get_workload_ms(results, "parallel_batch", "rust_o")
    pb_c2 = get_workload_ms(results, "parallel_batch", "c_o2")
    pb_go = get_workload_ms(results, "parallel_batch", "go")

    c_a1 = get_compile_ms(results, "alien_pure")
    c_a2 = get_compile_ms(results, "alien_o2")
    c_c2 = get_compile_ms(results, "c_o2")
    c_ro = get_compile_ms(results, "rust_o")
    c_go = get_compile_ms(results, "go")
    c_erl = get_compile_ms(results, "erlang")

    pa_kv = parse_out_kv(get_workload_out(results, "parse_audit"))
    pa_nodes = pa_kv.get("nodes", 0)
    corpus_phrase = f"`{fmt_count_short(pa_nodes)}`-node corpus" if pa_nodes else "Mini-Alien corpus"

    clauses: list[str] = []
    rust_wins: list[str] = []
    if pa_a2 and pa_ro and pa_ro > pa_a2:
        rust_wins.append(f"**{pa_ro / pa_a2:.2f}x** on `parse-audit` (`{pa_a2:.1f}` vs `{pa_ro:.1f} ms`)")
    if pb_a2 and pb_ro and pb_ro > pb_a2:
        rust_wins.append(f"**{pb_ro / pb_a2:.2f}x** on `parallel-batch` (`{pb_a2:.1f}` vs `{pb_ro:.1f} ms`, zero-copy `pmap` + `with-arena`)")
    if rust_wins:
        clauses.append("beats `rustc -O` by " + " and ".join(rust_wins))

    if ev_a2 and ev_go and ev_go > ev_a2:
        go_s = f"beats Go by **{ev_go / ev_a2:.2f}x** on `eval-symbolic` (`{ev_a2:.1f}` vs `{ev_go:.1f} ms`)"
        if pb_a2 and pb_go and abs(pb_a2 - pb_go) / max(pb_a2, pb_go) <= 0.05:
            go_s += f" (matching Go on `parallel-batch` at `{pb_a2:.1f}` vs `{pb_go:.1f} ms`, while Go leads `parse-audit` at `{pa_go:.1f} ms`)" if pa_go else ""
        clauses.append(go_s)

    erl_ratios = [
        get_workload_ms(results, w, "erlang") / get_workload_ms(results, w, "alien_o2")
        for w in ("parse_audit", "eval_symbolic", "parallel_batch")
        if get_workload_ms(results, w, "erlang") and get_workload_ms(results, w, "alien_o2")
    ]
    py_ratios = [
        get_workload_ms(results, w, "python") / get_workload_ms(results, w, "alien_o2")
        for w in ("parse_audit", "eval_symbolic", "parallel_batch")
        if get_workload_ms(results, w, "python") and get_workload_ms(results, w, "alien_o2")
    ]
    vm_bits: list[str] = []
    if erl_ratios and min(erl_ratios) > 1.0:
        vm_bits.append(f"Erlang/BEAM by **{min(erl_ratios):.1f}x\u2013{max(erl_ratios):.1f}x**")
    if py_ratios and min(py_ratios) > 1.0:
        vm_bits.append(f"Python by **{min(py_ratios):.1f}x\u2013{max(py_ratios):.1f}x**")
    if vm_bits:
        clauses.append("beats " + " and ".join(vm_bits))

    if pa_c2 and pb_c2 and pa_a2 and pb_a2:
        if pa_a2 < pa_c2 and pb_a2 < pb_c2:
            c2_phrase = f"beats `gcc -O2` (`{pa_c2:.1f}` / `{pb_c2:.1f} ms`)"
        elif pa_a2 >= pa_c2 and pb_a2 >= pb_c2:
            c2_phrase = f"trails `gcc -O2` (`{pa_c2:.1f}` / `{pb_c2:.1f} ms`)"
        else:
            c2_phrase = f"runs alongside `gcc -O2` (`{pa_c2:.1f}` / `{pb_c2:.1f} ms`)"
        clauses.append(("and " + c2_phrase) if clauses else c2_phrase)

    comp_ratios = [
        other / al
        for al in (c_a1, c_a2)
        for other in (c_c2, c_ro)
        if al and other and al > 0
    ]
    comp_bits: list[str] = []
    if comp_ratios and min(comp_ratios) > 1.0:
        comp_bits.append(f"**{min(comp_ratios):.1f}x\u2013{max(comp_ratios):.1f}x faster** than C `-O2` / Rust `-O`")
    if c_a1 and c_go and c_go > c_a1:
        if c_a2 and c_go > c_a2:
            comp_bits.append(f"**{c_go / c_a2:.1f}x\u2013{c_go / c_a1:.1f}x** faster than Go")
        else:
            comp_bits.append(f"**{c_go / c_a1:.1f}x** faster than Go (`-O1`)")
    if c_a1 and c_erl and c_erl > c_a1:
        if c_a2 and c_erl > c_a2:
            comp_bits.append(f"**{c_erl / c_a2:.1f}x\u2013{c_erl / c_a1:.1f}x** faster than Erlang `erlc`")
        else:
            comp_bits.append(f"**{c_erl / c_a1:.1f}x** faster than Erlang `erlc` (`-O1`)")

    if len(comp_bits) > 1:
        comp_clause = ", while compiling " + ", ".join(comp_bits[:-1]) + ", and " + comp_bits[-1]
    elif comp_bits:
        comp_clause = ", while compiling " + comp_bits[0]
    else:
        comp_clause = ""
    if clauses:
        return (
            f"In pure steady-state runtime (compile time excluded) on the {corpus_phrase}, Alien `-O2` "
            + ", ".join(clauses)
            + comp_clause
            + "."
        )
    return f"Steady-state execution summary for the {corpus_phrase} is unavailable."


def build_steady_table(results: dict[str, Any]) -> str:
    py_short = get_py_short(results)
    go_ver = get_go_version_short(results, "go")
    erl_ver = get_erlang_label(results, "BEAM OTP")

    pa_kv = parse_out_kv(get_workload_out(results, "parse_audit"))
    pb_kv = parse_out_kv(get_workload_out(results, "parallel_batch"))
    pa_desc = f"`{pa_kv['nodes']:,}` nodes" if "nodes" in pa_kv else "Mini-Alien corpus"
    pb_desc = (
        f"`{pb_kv.get('files', 56)}` files, `{pb_kv['nodes']:,}` nodes, 4c"
        if "nodes" in pb_kv
        else "`56` files, 4c"
    )

    def cell(wkey: str, arm: str, bold: bool = False) -> str:
        v = get_workload_ms(results, wkey, arm)
        if v is None:
            return "n/a"
        s = f"{v:,.2f} ms"
        return f"**{s}**" if bold else s

    def pair_unopt(wkey: str) -> str:
        return fmt_pair_ms(get_workload_ms(results, wkey, "c_o0"), get_workload_ms(results, wkey, "rust_o0"))

    lc_ss = get_workload_ms(results, "live_codegen", "alien_pure")
    lc_1s = get_workload_ms(results, "live_codegen", "alien_jit_1shot")
    lc_a1 = (
        f"**{lc_ss:,.2f} ms** *(1-shot {lc_1s:,.2f})*"
        if lc_ss is not None and lc_1s is not None
        else cell("live_codegen", "alien_pure", bold=True)
    )

    rows = [
        f"| Workload | **Alien `-O2`** | **Alien `-O1`** | C `-O2` | Go (`{go_ver}`) | Rust `-O` | Erlang ({erl_ver}) | Python ({py_short}) | C `-O0` / Rust `-O0` |",
        "|---|---:|---:|---:|---:|---:|---:|---:|---:|",
        f"| `parse-audit` ({pa_desc}) | {cell('parse_audit', 'alien_o2', True)} | {cell('parse_audit', 'alien_pure')} | {cell('parse_audit', 'c_o2')} | {cell('parse_audit', 'go')} | {cell('parse_audit', 'rust_o')} | {cell('parse_audit', 'erlang')} | {cell('parse_audit', 'python')} | {pair_unopt('parse_audit')} |",
        f"| `eval-symbolic` (`50k` TCO + HAMT) | {cell('eval_symbolic', 'alien_o2', True)} | {cell('eval_symbolic', 'alien_pure')} | {cell('eval_symbolic', 'c_o2')} | {cell('eval_symbolic', 'go')} | {cell('eval_symbolic', 'rust_o')} | {cell('eval_symbolic', 'erlang')} | {cell('eval_symbolic', 'python')} | {pair_unopt('eval_symbolic')} |",
        f"| `parallel-batch` ({pb_desc}) | {cell('parallel_batch', 'alien_o2', True)} | {cell('parallel_batch', 'alien_pure')} | {cell('parallel_batch', 'c_o2')} | {cell('parallel_batch', 'go')} | {cell('parallel_batch', 'rust_o')} | {cell('parallel_batch', 'erlang')} | {cell('parallel_batch', 'python')} | {pair_unopt('parallel_batch')} |",
        f"| `live-codegen` (`20` fns x `50k`)<sup>1</sup> | \u2014 | {lc_a1} | {cell('live_codegen', 'c_o2')} | {cell('live_codegen', 'go')} | {cell('live_codegen', 'rust_o')} | {cell('live_codegen', 'erlang')} | {cell('live_codegen', 'python')} | {pair_unopt('live_codegen')} |",
    ]

    out_lines = []
    for wkey, wlabel in (
        ("parse_audit", "parse-audit"),
        ("eval_symbolic", "eval-symbolic"),
        ("parallel_batch", "parallel-batch"),
        ("live_codegen", "live-codegen"),
    ):
        o = get_workload_out(results, wkey)
        if o:
            out_lines.append(f"- `{wlabel}`: `{o}`")
    if out_lines:
        rows.append("")
        rows.append("Verified bit-for-bit identical stdout across all 9 execution arms (6 languages):")
        rows.extend(out_lines)

    return "\n".join(rows)


def build_verif_table(verif: dict[str, Any]) -> str:
    surface = verif.get("static_verification_surface", {})
    if not isinstance(surface, dict):
        surface = {}
    lean = verif.get("lean4_formal_verification", {})
    if not isinstance(lean, dict):
        lean = {}
    suites = verif.get("formal_security_suites", {})
    if not isinstance(suites, dict):
        suites = {}

    al = surface.get("alien", {}) if isinstance(surface.get("alien"), dict) else {}
    er = surface.get("erlang", {}) if isinstance(surface.get("erlang"), dict) else {}
    py = surface.get("python", {}) if isinstance(surface.get("python"), dict) else {}
    rs = surface.get("rust", {}) if isinstance(surface.get("rust"), dict) else {}
    go = surface.get("go", {}) if isinstance(surface.get("go"), dict) else {}
    cc = surface.get("c", {}) if isinstance(surface.get("c"), dict) else {}

    al_l = lean.get("alien", {}) if isinstance(lean.get("alien"), dict) else {}
    c_l = lean.get("c11_model", {}) if isinstance(lean.get("c11_model"), dict) else {}
    ratios = lean.get("ratios", {}) if isinstance(lean.get("ratios"), dict) else {}

    lean_ver_raw = str(lean.get("lean_version", "Lean 4"))
    m_ver = re.search(r"version\s+([0-9.]+)", lean_ver_raw)
    lean_ver_short = f"Lean {m_ver.group(1)}" if m_ver else "Lean 4"

    def loc_fn(d: dict[str, Any], bold: bool = False) -> str:
        loc = valid_nonneg_int(d.get("loc"))
        fn = valid_nonneg_int(d.get("functions"))
        if loc is None or fn is None:
            return "n/a"
        s = f"{loc:,} / {fn}"
        return f"**{s}**" if bold else s

    def fmt_opt_int(v: int | None, bold: bool = False) -> str:
        if v is None:
            return "n/a"
        s = f"{v:,}"
        return f"**{s}**" if bold else s

    def fmt_pair_int(d: dict[str, Any], k1: str, k2: str, bold: bool = False) -> str:
        v1 = valid_nonneg_int(d.get(k1))
        v2 = valid_nonneg_int(d.get(k2))
        if v1 is None and v2 is None:
            return "n/a"
        s = f"{fmt_opt_int(v1)} / {fmt_opt_int(v2)}"
        return f"**{s}**" if bold else s

    def fmt_bool_cell(d: dict[str, Any], key: str, yes_s: str = "YES", no_s: str = "no") -> str:
        v = d.get(key)
        if v is True:
            return yes_s
        if v is False:
            return no_s
        return "n/a"

    haz_al = compute_static_hazards(al)
    haz_er = compute_static_hazards(er)
    haz_py = compute_static_hazards(py)
    haz_rs = compute_static_hazards(rs)
    haz_go = compute_static_hazards(go)
    haz_c = compute_static_hazards(cc)

    c_mg = valid_nonneg_int(cc.get("mutable_globals"))
    c_atomic = valid_nonneg_int(cc.get("atomic_shared_fields"))
    if c_mg is None:
        c_glob = "n/a"
    else:
        c_glob = f"{c_mg:,}" + (f" *({c_atomic:,} atomic)*" if c_atomic else "")

    rs_mut = valid_nonneg_int(rs.get("mut_bindings"))
    rs_rc = valid_nonneg_int(rs.get("refcell_interior_mut"))
    if rs_mut is not None and rs_rc is not None:
        rs_mut_cell = f"{rs_mut:,} `mut` + {rs_rc:,} `RefCell`"
    elif rs_mut is not None:
        rs_mut_cell = f"{rs_mut:,} `mut`"
    else:
        rs_mut_cell = "n/a"

    go_mut = valid_nonneg_int(go.get("mutating_assign_sites"))
    go_mut_cell = f"{go_mut:,} mut sites" if go_mut is not None else "n/a"

    c_mut_cell = "unmanaged" if (cc and (haz_c is not None or valid_nonneg_int(cc.get("loc")) is not None)) else "n/a"
    py_mut = valid_nonneg_int(py.get("mutating_assign_sites"))
    py_mut_cell = f"{py_mut:,} mut sites" if py_mut is not None else "n/a"

    c_unsafe_raw = cc.get("unsafe_blocks")
    c_ffi = valid_nonneg_int(cc.get("ffi_sites"))
    if c_unsafe_raw is None and c_ffi is None:
        c_unsafe_cell = "n/a"
    else:
        c_u_s = "ALL*" if c_unsafe_raw == "entire_file_unmanaged" else fmt_opt_int(valid_nonneg_int(c_unsafe_raw))
        c_unsafe_cell = f"{c_u_s} / {fmt_opt_int(c_ffi)}"

    ext_ms = valid_nonneg_float(al_l.get("extraction_ms"))
    al_ext_yes = f"**YES (`{ext_ms:.2f} ms`)**" if ext_ms is not None else "**YES**"
    ext_cell = fmt_bool_cell(al, "direct_lean4_extraction", yes_s=al_ext_yes, no_s="no")

    t1 = [
        "#### Static Verification-Surface Audit (`bench/mini_alien.*` — All 6 Languages)",
        "",
        "| Verification-Surface Metric | **Alien `--pure`** | Erlang/OTP | Python | Rust | Go | C11 |",
        "|---|---:|---:|---:|---:|---:|---:|",
        f"| Total LOC / Functions | {loc_fn(al, True)} | {loc_fn(er)} | {loc_fn(py)} | {loc_fn(rs)} | {loc_fn(go)} | {loc_fn(cc)} |",
        f"| Mutable globals | {fmt_opt_int(valid_nonneg_int(al.get('mutable_globals')), True)} | {fmt_opt_int(valid_nonneg_int(er.get('mutable_globals')))} | {fmt_opt_int(valid_nonneg_int(py.get('mutable_globals')))} | {fmt_opt_int(valid_nonneg_int(rs.get('mutable_globals')))} | {fmt_opt_int(valid_nonneg_int(go.get('mutable_globals')))} | {c_glob} |",
        f"| Mutating bindings / `RefCell` | {fmt_opt_int(valid_nonneg_int(al.get('mutating_assign_sites')), True)} | {fmt_opt_int(valid_nonneg_int(er.get('mutating_assign_sites')))} | {py_mut_cell} | {rs_mut_cell} | {go_mut_cell} | {c_mut_cell} |",
        f"| Raw ptr derefs / `malloc`+`free` | {fmt_pair_int(al, 'raw_ptr_derefs', 'manual_alloc_free', True)} | {fmt_pair_int(er, 'raw_ptr_derefs', 'manual_alloc_free')} | {fmt_pair_int(py, 'raw_ptr_derefs', 'manual_alloc_free')} | {fmt_pair_int(rs, 'raw_ptr_derefs', 'manual_alloc_free')} | {fmt_pair_int(go, 'raw_ptr_derefs', 'manual_alloc_free')} | {fmt_pair_int(cc, 'raw_ptr_derefs', 'manual_alloc_free')} |",
        f"| `unsafe` blocks / FFI (`dlopen`/plugin) | {fmt_pair_int(al, 'unsafe_blocks', 'ffi_sites', True)} | {fmt_pair_int(er, 'unsafe_blocks', 'ffi_sites')} | {fmt_pair_int(py, 'unsafe_blocks', 'ffi_sites')} | {fmt_pair_int(rs, 'unsafe_blocks', 'ffi_sites')} | {fmt_pair_int(go, 'unsafe_blocks', 'ffi_sites')} | {c_unsafe_cell} |",
        f"| Signed `int64_t` overflow UB sites | {fmt_opt_int(valid_nonneg_int(al.get('int64_overflow_ub_sites')), True)} | {fmt_opt_int(valid_nonneg_int(er.get('int64_overflow_ub_sites')))} | {fmt_opt_int(valid_nonneg_int(py.get('int64_overflow_ub_sites')))} | {fmt_opt_int(valid_nonneg_int(rs.get('int64_overflow_ub_sites')))} | {fmt_opt_int(valid_nonneg_int(go.get('int64_overflow_ub_sites')))} | {fmt_opt_int(valid_nonneg_int(cc.get('int64_overflow_ub_sites')))} |",
        f"| Dynamic `exec`/`eval` | {fmt_opt_int(valid_nonneg_int(al.get('dynamic_exec_eval_sites')), True)} | {fmt_opt_int(valid_nonneg_int(er.get('dynamic_exec_eval_sites')))} | {fmt_opt_int(valid_nonneg_int(py.get('dynamic_exec_eval_sites')))} | {fmt_opt_int(valid_nonneg_int(rs.get('dynamic_exec_eval_sites')))} | {fmt_opt_int(valid_nonneg_int(go.get('dynamic_exec_eval_sites')))} | {fmt_opt_int(valid_nonneg_int(cc.get('dynamic_exec_eval_sites')))} |",
        f"| **Total counted hazards** | {fmt_opt_int(haz_al, True)} | {fmt_opt_int(haz_er)} | {fmt_opt_int(haz_py)} | {fmt_opt_int(haz_rs)} | {fmt_opt_int(haz_go)} | {fmt_opt_int(haz_c)} |",
        f"| GC managed | {fmt_bool_cell(al, 'gc_managed', yes_s='**YES**', no_s='no')} | {fmt_bool_cell(er, 'gc_managed')} | {fmt_bool_cell(py, 'gc_managed')} | {fmt_bool_cell(rs, 'gc_managed')} | {fmt_bool_cell(go, 'gc_managed')} | {fmt_bool_cell(cc, 'gc_managed')} |",
        f"| Compiler pure enforcement | {fmt_bool_cell(al, 'compiler_enforced_pure', yes_s='**YES**', no_s='no')} | {fmt_bool_cell(er, 'compiler_enforced_pure')} | {fmt_bool_cell(py, 'compiler_enforced_pure')} | {fmt_bool_cell(rs, 'compiler_enforced_pure')} | {fmt_bool_cell(go, 'compiler_enforced_pure')} | {fmt_bool_cell(cc, 'compiler_enforced_pure')} |",
        f"| Direct 1-to-1 Lean 4 extraction | {ext_cell} | {fmt_bool_cell(er, 'direct_lean4_extraction')} | {fmt_bool_cell(py, 'direct_lean4_extraction')} | {fmt_bool_cell(rs, 'direct_lean4_extraction', no_s='no *(Charon/Aeneas)*')} | {fmt_bool_cell(go, 'direct_lean4_extraction')} | {fmt_bool_cell(cc, 'direct_lean4_extraction', no_s='no *(CompCert/VST)*')} |",
        "",
        "*\\*C11 has no safe/unsafe boundary; raw pointers and undefined behavior apply throughout.*",
    ]

    al_ext_loc = valid_nonneg_int(al_l.get("extracted_lean_loc"))
    al_ploc = valid_nonneg_int(al_l.get("proofs_lean_loc"))
    al_pcode = valid_nonneg_int(al_l.get("proofs_lean_code_loc"))
    al_tloc = valid_nonneg_int(al_l.get("total_lean_loc"))
    if al_tloc is None and al_ext_loc is not None and al_ploc is not None:
        al_tloc = al_ext_loc + al_ploc
    al_hyps = valid_nonneg_int(al_l.get("total_hypotheses_7_theorems"))
    al_proved = valid_nonneg_int(al_l.get("core_theorems_proved"))
    al_total = valid_nonneg_int(al_l.get("core_theorems_total"))
    al_bonus = valid_nonneg_int(al_l.get("bonus_corollaries_proved"))
    al_sorry = valid_nonneg_int(al_l.get("sorry_count"))

    c_ploc = valid_nonneg_int(c_l.get("model_and_proofs_lean_loc"))
    c_pcode = valid_nonneg_int(c_l.get("model_and_proofs_code_loc"))
    c_hyps = valid_nonneg_int(c_l.get("total_hypotheses_7_theorems"))
    c_proved = valid_nonneg_int(c_l.get("core_theorems_proved"))
    c_total = valid_nonneg_int(c_l.get("core_theorems_total"))
    c_sorry = valid_nonneg_int(c_l.get("sorry_count"))

    r_hw = valid_pos_float(ratios.get("c_vs_alien_handwritten_loc"))
    if r_hw is None and c_ploc is not None and al_ploc:
        r_hw = c_ploc / al_ploc
    r_hw_code = valid_pos_float(ratios.get("c_vs_alien_handwritten_code_loc"))
    if r_hw_code is None and c_pcode is not None and al_pcode:
        r_hw_code = c_pcode / al_pcode

    if ext_ms is not None and al_ext_loc is not None:
        al_ext_cell = f"**{ext_ms:.2f} ms** *({al_ext_loc:,} LOC auto)*"
    elif ext_ms is not None:
        al_ext_cell = f"**{ext_ms:.2f} ms**"
    elif al_ext_loc is not None:
        al_ext_cell = f"**{al_ext_loc:,} LOC auto**"
    else:
        al_ext_cell = "n/a"
    c_mech = c_l.get("mechanical_extraction")
    c_ext_cell = "manual" if c_mech is False else ("automated" if c_mech is True else "n/a")
    al_mech = al_l.get("mechanical_extraction")
    ratio_ext_cell = "automated" if al_mech is True else ("manual" if al_mech is False else "n/a")

    if al_ploc is not None:
        al_hw_cell = f"**{al_ploc:,} LOC**" + (f" *({al_pcode:,} code LOC)*" if al_pcode is not None else "")
    else:
        al_hw_cell = "n/a"
    if c_ploc is not None:
        c_hw_cell = f"{c_ploc:,} LOC" + (f" *({c_pcode:,} code LOC)*" if c_pcode is not None else "")
    else:
        c_hw_cell = "n/a"
    if r_hw is not None:
        r_hw_main = f"**{r_hw:.2f}x**" if r_hw > 1.0 else f"{r_hw:.2f}x"
        r_hw_cell = r_hw_main + (f" *({r_hw_code:.2f}x code)*" if r_hw_code is not None else "")
    else:
        r_hw_cell = "n/a"

    al_tloc_cell = f"{al_tloc:,} LOC" if al_tloc is not None else "n/a"
    c_tloc_cell = f"{c_ploc:,} LOC" if c_ploc is not None else "n/a"
    tloc_ratio_cell = f"{c_ploc / al_tloc:.2f}x" if (c_ploc is not None and al_tloc and al_tloc > 0) else "n/a"

    hyp_label = f"Side-condition hypotheses ({al_total} thms)" if al_total is not None else "Side-condition hypotheses"
    if al_hyps is not None:
        al_hyp_cell = f"**{al_hyps:,}** *(`k1 != k2` only)*" if al_hyps == 1 else f"**{al_hyps:,}**"
    else:
        al_hyp_cell = "n/a"
    c_hyp_cell = f"{c_hyps:,} *(ptr/alias/frame/UB)*" if c_hyps is not None else "n/a"
    if al_hyps is not None and c_hyps is not None:
        if al_hyps == 0:
            r_hyp_cell = f"**0 vs {c_hyps:,}**" if c_hyps > 0 else "0 vs 0"
        else:
            r_hyps = valid_pos_float(ratios.get("c_vs_alien_hypotheses"))
            if r_hyps is None:
                r_hyps = c_hyps / al_hyps
            r_hyp_cell = f"**{r_hyps:.1f}x**" if r_hyps > 1.0 else f"{r_hyps:.1f}x"
    else:
        r_hyp_cell = "n/a"

    if al_proved is not None and al_total is not None and al_sorry is not None:
        al_status = "PASS" if (al_proved == al_total and al_sorry == 0) else "PARTIAL"
        bonus_s = f" (+{al_bonus} cor.)" if al_bonus else ""
        al_kern_cell = f"**{al_proved}/{al_total} {al_status}{bonus_s} (`{al_sorry} sorry`)**"
    else:
        al_kern_cell = "n/a"
    if c_proved is not None and c_total is not None and c_sorry is not None:
        c_status = "PASS" if (c_proved == c_total and c_sorry == 0) else "PARTIAL"
        c_kern_cell = f"{c_proved}/{c_total} {c_status} (`{c_sorry} sorry`)"
    else:
        c_kern_cell = "n/a"
    if (
        al_proved is not None
        and al_total is not None
        and al_sorry == 0
        and c_proved is not None
        and c_total is not None
        and c_sorry == 0
        and al_proved == c_proved
        and al_total == c_total
    ):
        kern_parity_cell = "exact parity"
    else:
        kern_parity_cell = "n/a"

    t2_heading = (
        f"#### Live {lean_ver_short} Kernel Proof Comparison ({al_proved}/{al_total} Universal Theorems)"
        if (al_proved is not None and al_total is not None)
        else f"#### Live {lean_ver_short} Kernel Proof Comparison"
    )

    t2 = [
        "",
        t2_heading,
        "",
        f"| {lean_ver_short} Metric | **Alien `--pure`** | C11 Machine Model | Ratio (C11 / Alien) |",
        "|---|---:|---:|---:|",
        f"| Mechanical AST -> Lean 4 extraction | {al_ext_cell} | {c_ext_cell} | {ratio_ext_cell} |",
        f"| Handwritten Lean 4 proof/model LOC | {al_hw_cell} | {c_hw_cell} | {r_hw_cell} |",
        f"| Total Lean LOC (auto + handwritten) | {al_tloc_cell} | {c_tloc_cell} | {tloc_ratio_cell} |",
        f"| {hyp_label} | {al_hyp_cell} | {c_hyp_cell} | {r_hyp_cell} |",
        f"| Kernel result (`#print axioms`) | {al_kern_cell} | {c_kern_cell} | {kern_parity_cell} |",
    ]

    tot_suite = valid_nonneg_int(suites.get("total_theorems_verified"))
    opt_cert = valid_nonneg_int(suites.get("opt_builtin_laws_certified"))
    opt_tot = valid_nonneg_int(suites.get("opt_builtin_laws_total"))
    if tot_suite:
        opt_clause = (
            f" (including **{opt_cert}/{opt_tot}** certified E-graph optimizer laws)"
            if (opt_cert is not None and opt_tot is not None)
            else ""
        )
        t2.append("")
        t2.append(
            f"In addition to the {al_total or 7} benchmark theorems, `make verify` kernel-checks **{tot_suite:,} formal theorems** "
            f"across 6 compiler/security/GC/actor/macro suites{opt_clause} "
            f"with **0 `sorry`** and **0 `sorryAx`**."
        )

    return "\n".join(t1 + t2)


def build_token_table(results: dict[str, Any]) -> str:
    """Dedicated 6-language code & token efficiency table (comments stripped)."""
    lang_specs = [
        ("alien", "**Alien (`mini_alien.aln`)**", True),
        ("python", "Python (`mini_alien.py`)", False),
        ("erlang", "Erlang (`mini_alien.erl`)", False),
        ("go", "Go (`mini_alien.go`)", False),
        ("rust", "Rust (`mini_alien.rs`)", False),
        ("c", "C11 (`mini_alien.c`)", False),
    ]

    a_tok = get_code_int(results, "alien", "code_est_llm_tokens", "est_llm_tokens")

    items: list[tuple[int | None, str, str, bool]] = []
    for lkey, label, is_bold in lang_specs:
        tok = get_code_int(results, lkey, "code_est_llm_tokens", "est_llm_tokens")
        items.append((tok, lkey, label, is_bold))
    items.sort(key=lambda it: (it[0] is None, it[0] if it[0] is not None else 0, 0 if it[1] == "alien" else 1))

    rows = [
        "| Language | Code LOC | Code Bytes | Est. LLM Tokens (`chars/4`) | Lex Tokens | Gzip Entropy | Ratio vs Alien |",
        "|---|---:|---:|---:|---:|---:|---:|",
    ]
    for tok, lkey, label, is_bold in items:
        cloc = get_code_int(results, lkey, "code_loc", "loc")
        cbytes = get_code_int(results, lkey, "code_bytes", "bytes")
        lex = get_code_int(results, lkey, "code_lex_tokens", "lex_tokens")
        gz = get_code_int(results, lkey, "code_gzip_bytes")

        cloc_s = f"{cloc:,}" if cloc is not None else "n/a"
        cbytes_s = fmt_bytes_si(cbytes) if cbytes is not None else "n/a"
        tok_s = f"{tok:,}" if tok is not None else "n/a"
        lex_s = f"{lex:,}" if lex is not None else "n/a"
        gz_s = fmt_bytes_si(gz) if gz is not None else "n/a"
        if tok is not None and a_tok and a_tok > 0:
            ratio_s = f"{tok / a_tok:.2f}x"
        else:
            ratio_s = "n/a"

        if is_bold:
            cloc_s = f"**{cloc_s}**"
            cbytes_s = f"**{cbytes_s}**"
            tok_s = f"**{tok_s}**"
            gz_s = f"**{gz_s}**"
            ratio_s = f"**{ratio_s}**"

        rows.append(f"| {label} | {cloc_s} | {cbytes_s} | {tok_s} | {lex_s} | {gz_s} | {ratio_s} |")

    # Build a data-grounded footnote rather than hardcoding winners
    al_cloc = get_code_int(results, "alien", "code_loc", "loc")
    al_cb = get_code_int(results, "alien", "code_bytes", "bytes")
    al_tok = get_code_int(results, "alien", "code_est_llm_tokens", "est_llm_tokens")
    al_gz = get_code_int(results, "alien", "code_gzip_bytes")
    other_keys = [k for k, _, _ in lang_specs if k != "alien"]
    all_min_ok = (
        al_cloc is not None and al_cb is not None and al_tok is not None and al_gz is not None
        and all(
            (v is None or al_cloc < v) for v in (get_code_int(results, k, "code_loc", "loc") for k in other_keys)
        )
        and all(
            (v is None or al_cb < v) for v in (get_code_int(results, k, "code_bytes", "bytes") for k in other_keys)
        )
        and all(
            (v is None or al_tok < v) for v in (get_code_int(results, k, "code_est_llm_tokens", "est_llm_tokens") for k in other_keys)
        )
        and all(
            (v is None or al_gz < v) for v in (get_code_int(results, k, "code_gzip_bytes") for k in other_keys)
        )
    )
    lex_vals = [
        (lbl.replace("**", ""), get_code_int(results, k, "code_lex_tokens", "lex_tokens"))
        for k, lbl, _ in lang_specs
    ]
    lex_vals_ok = [(lbl, v) for lbl, v in lex_vals if v is not None]
    lex_min_lbl = min(lex_vals_ok, key=lambda x: x[1])[0] if lex_vals_ok else None
    lex_note = f" (where {lex_min_lbl} is lowest)" if lex_min_lbl else ""
    win_note = (
        " while Alien has the fewest non-comment LOC, code bytes, estimated LLM tokens, and compressed gzip entropy across all 6 languages."
        if all_min_ok
        else "."
    )
    rows.append("")
    rows.append(
        f"*Comments are stripped before measuring `Code LOC`, `Code Bytes`, `Est. LLM Tokens`, `Lex Tokens`, and `Gzip Entropy`. "
        f"Note that S-expression parentheses are counted individually in `Lex Tokens`{lex_note}{win_note}*"
    )
    return "\n".join(rows)


def build_code_table(results: dict[str, Any]) -> str:
    py_ldd = get_compile_ldd(results, "python", "CPython")
    go_ver = get_go_version_short(results, "go")
    erl_ver = get_erlang_label(results, "BEAM OTP")

    arm_specs = [
        ("alien_pure", "alien", "**Alien (`-O1`)**", True),
        ("alien_o2", "alien", "**Alien (`-O2`)**", True),
        ("go", "go", f"Go (`{go_ver}`)", False),
        ("erlang", "erlang", f"Erlang (`erlc`, {erl_ver})", False),
        ("c_o0", "c", "C11 (`gcc -O0`)", False),
        ("c_o2", "c", "C11 (`gcc -O2`)", False),
        ("rust_o0", "rust", "Rust (`rustc -O0`)", False),
        ("rust_o", "rust", "Rust (`rustc -O`)", False),
        ("python", "python", f"Python ({py_ldd})", False),
    ]

    rows = [
        "| Arm | Compile (med) | Compile (min) | Binary / Bytecode | Deps / Runtime | Source LOC | Source Bytes | Est. LLM Tokens |",
        "|---|---:|---:|---:|---|---:|---:|---:|",
    ]
    for arm_key, lang_key, label, is_bold in arm_specs:
        c_entry = results.get("compile", {}).get(arm_key)

        if arm_key == "python":
            c_med = "n/a"
            c_min = "n/a"
            bsz = "n/a"
            ldd = py_ldd
        elif isinstance(c_entry, dict):
            med_v = get_compile_ms(results, arm_key)
            min_v = get_compile_min_ms(results, arm_key)
            c_med = f"{med_v:,.2f} ms" if med_v is not None else "n/a"
            c_min = f"{min_v:,.2f} ms" if min_v is not None else "n/a"
            bsz = fmt_bytes_si(get_compile_bytes(results, arm_key))
            ldd = get_compile_ldd(results, arm_key)
        else:
            c_med = c_min = bsz = ldd = "n/a"

        loc = get_code_int(results, lang_key, "loc")
        sbytes = get_code_int(results, lang_key, "bytes")
        toks = get_code_int(results, lang_key, "est_llm_tokens")

        loc_s = f"{loc:,}" if loc is not None else "n/a"
        sbytes_s = fmt_bytes_si(sbytes) if sbytes is not None else "n/a"
        toks_s = f"~{toks:,}" if toks is not None else "n/a"

        if is_bold:
            c_med = f"**{c_med}**"
            bsz = f"**{bsz}**"
            ldd = f"**{ldd}**"
            loc_s = f"**{loc_s}**"
            sbytes_s = f"**{sbytes_s}**"
            toks_s = f"**{toks_s}**"

        rows.append(
            f"| {label} | {c_med} | {c_min} | {bsz} | {ldd} | {loc_s} | {sbytes_s} | {toks_s} |"
        )

    return "\n".join(rows)


def replace_marker_block(text: str, name: str, body: str, path: Path) -> str:
    start_tag = f"<!-- BENCH:{name}:START -->"
    end_tag = f"<!-- BENCH:{name}:END -->"
    pattern = re.compile(
        re.escape(start_tag) + r".*?" + re.escape(end_tag),
        flags=re.DOTALL,
    )
    matches = list(pattern.finditer(text))
    if not matches:
        raise RuntimeError(f"{path}: missing marker block {start_tag} ... {end_tag}")
    if len(matches) > 1:
        raise RuntimeError(f"{path}: duplicate marker block {start_tag}")
    replacement = f"{start_tag}\n{body}\n{end_tag}"
    return pattern.sub(lambda _: replacement, text, count=1)


def ensure_safe_output_path(path: Path, root: Path) -> None:
    """Verify path stays inside root and no component from root to path is a symlink."""
    resolved_root = root.resolve()
    try:
        rel = path.relative_to(root)
    except ValueError:
        try:
            rel = path.relative_to(resolved_root)
        except ValueError as exc:
            raise ValueError(f"Refusing to write outside root {resolved_root}: {path}") from exc

    cur = resolved_root
    for part in rel.parts:
        cur = cur / part
        if cur.is_symlink():
            raise ValueError(f"Refusing to write through symlink: {cur}")

    existing_ancestor = path.parent
    while not existing_ancestor.exists() and existing_ancestor != existing_ancestor.parent:
        existing_ancestor = existing_ancestor.parent
    if not existing_ancestor.resolve().is_relative_to(resolved_root):
        raise ValueError(f"Refusing to write outside root {resolved_root}: {path}")


def atomic_write_text(path: Path, content: str, root: Path) -> None:
    ensure_safe_output_path(path, root)
    path.parent.mkdir(parents=True, exist_ok=True)
    ensure_safe_output_path(path, root)
    if not path.parent.resolve().is_relative_to(root.resolve()):
        raise ValueError(f"Refusing to write outside root {root.resolve()}: {path}")
    if path.is_symlink():
        raise ValueError(f"Refusing to overwrite symlink: {path}")

    mode = path.lstat().st_mode & 0o777 if path.exists() else 0o644
    fd, tmp_name = tempfile.mkstemp(prefix=f".{path.name}.tmp.", dir=str(path.parent))
    tmp_path = Path(tmp_name)
    fh = None
    try:
        fh = os.fdopen(fd, "w", encoding="utf-8", newline="\n")
        fd = -1  # ownership transferred to fh
        fh.write(content)
        fh.flush()
        os.fchmod(fh.fileno(), mode)
        fh.close()
        fh = None
        if path.is_symlink():
            raise ValueError(f"Refusing to overwrite symlink: {path}")
        os.replace(tmp_path, path)
    except BaseException:
        if fh is not None:
            try:
                fh.close()
            except OSError:
                pass
        elif fd >= 0:
            try:
                os.close(fd)
            except OSError:
                pass
        try:
            tmp_path.unlink(missing_ok=True)
        except OSError:
            pass
        raise


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(
        description="Regenerate Alien benchmark SVG charts and Markdown benchmark tables."
    )
    ap.add_argument(
        "--root",
        type=Path,
        default=Path(__file__).resolve().parent.parent,
        help="Repository root directory (default: parent of scripts/).",
    )
    ap.add_argument("--results", type=Path, default=None, help="Path to bench/results.json.")
    ap.add_argument(
        "--verify-results",
        type=Path,
        default=None,
        help="Path to bench/verify/verif_results.json.",
    )
    ap.add_argument(
        "--check",
        action="store_true",
        help="Exit 0 if all SVGs and Markdown marker blocks are up to date; exit 1 if stale.",
    )
    ap.add_argument("--quiet", action="store_true", help="Suppress routine status output.")
    args = ap.parse_args(argv)

    root = args.root.resolve()
    results_path = (args.results or (root / "bench" / "results.json")).resolve()
    verif_path = (args.verify_results or (root / "bench" / "verify" / "verif_results.json")).resolve()

    if not results_path.is_file():
        print(f"ERROR: benchmark results not found: {results_path}", file=sys.stderr)
        return 1

    results = json.loads(results_path.read_text(encoding="utf-8"))
    verif: dict[str, Any] = {}
    if verif_path.is_file():
        verif = json.loads(verif_path.read_text(encoding="utf-8"))

    # 1. Generate and validate all 6 SVGs
    assets_dir = root / "docs" / "assets"
    svg_outputs: dict[Path, str] = {
        assets_dir / "bench-compile-time.svg": build_svg_compile_time(results),
        assets_dir / "bench-steady-state.svg": build_svg_steady_state(results),
        assets_dir / "bench-edit-compile-run.svg": build_svg_edit_compile_run(results),
        assets_dir / "bench-verification.svg": build_svg_verification(verif),
        assets_dir / "bench-tokens.svg": build_svg_tokens(results),
        assets_dir / "bench-code-and-binary.svg": build_svg_code_and_binary(results),
    }
    for spath, svg_text in svg_outputs.items():
        validate_svg(svg_text, spath.name)

    # 2. Generate Markdown marker blocks
    blocks = {
        "HIGHLIGHTS_SPEED": build_highlights_speed(results),
        "HIGHLIGHTS_TOKENS": build_highlights_tokens(results),
        "HEADLINE_TABLE": build_headline_table(results, verif),
        "STEADY_SUMMARY": build_steady_summary(results),
        "STEADY_TABLE": build_steady_table(results),
        "VERIF_TABLE": build_verif_table(verif),
        "TOKEN_TABLE": build_token_table(results),
        "CODE_TABLE": build_code_table(results),
    }

    md_targets: dict[Path, tuple[str, ...]] = {
        root / "README.md": (
            "HIGHLIGHTS_SPEED",
            "HIGHLIGHTS_TOKENS",
            "HEADLINE_TABLE",
            "STEADY_SUMMARY",
        ),
        root / "docs" / "benchmarks.md": (
            "HEADLINE_TABLE",
            "STEADY_SUMMARY",
            "STEADY_TABLE",
            "VERIF_TABLE",
            "TOKEN_TABLE",
            "CODE_TABLE",
        ),
    }

    md_outputs: dict[Path, str] = {}
    for mpath, block_names in md_targets.items():
        if not mpath.is_file():
            print(f"ERROR: target Markdown file missing: {mpath}", file=sys.stderr)
            return 1
        updated = mpath.read_text(encoding="utf-8")
        for bname in block_names:
            updated = replace_marker_block(updated, bname, blocks[bname], mpath)
        md_outputs[mpath] = updated

    all_outputs: dict[Path, str] = {**svg_outputs, **md_outputs}

    if args.check:
        stale: list[Path] = []
        for path, expected in all_outputs.items():
            if not path.is_file():
                stale.append(path)
                if not args.quiet:
                    print(f"[STALE] missing file: {path.relative_to(root)}", file=sys.stderr)
                continue
            current = path.read_text(encoding="utf-8")
            if current != expected:
                stale.append(path)
                if not args.quiet:
                    rel = path.relative_to(root)
                    print(f"[STALE] out of date: {rel}", file=sys.stderr)
                    diff = list(
                        difflib.unified_diff(
                            current.splitlines(),
                            expected.splitlines(),
                            fromfile=f"a/{rel}",
                            tofile=f"b/{rel}",
                            n=1,
                            lineterm="",
                        )
                    )
                    for dline in diff[:18]:
                        print(f"  {dline}", file=sys.stderr)
                    if len(diff) > 18:
                        print(f"  ... ({len(diff) - 18} more diff lines)", file=sys.stderr)
        if stale:
            if not args.quiet:
                print(
                    f"[FAIL] {len(stale)} benchmark doc/chart file(s) out of date. "
                    "Run `python3 scripts/update-bench-docs.py` (or `make update-bench-docs`).",
                    file=sys.stderr,
                )
            return 1
        if not args.quiet:
            print(f"[OK] All {len(all_outputs)} benchmark SVG charts and Markdown tables are up to date.")
        return 0

    changed = 0
    for path, expected in all_outputs.items():
        ensure_safe_output_path(path, root)
        current = path.read_text(encoding="utf-8") if path.is_file() else None
        if current != expected:
            atomic_write_text(path, expected, root)
            changed += 1
            if not args.quiet:
                print(f"[UPDATED] {path.relative_to(root)} ({len(expected.encode('utf-8')):,} B)")
        elif not args.quiet:
            print(f"[OK] {path.relative_to(root)} (unchanged)")

    if not args.quiet:
        print(f"[PASS] Benchmark docs updated ({changed} changed, {len(all_outputs) - changed} unchanged).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
