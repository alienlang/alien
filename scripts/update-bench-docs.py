#!/usr/bin/env python3
"""Deterministic zero-dependency benchmark chart & documentation updater.

Reads:
  - bench/results.json
  - bench/verify/verif_results.json

Generates 5 self-contained publication-grade SVG charts under docs/assets/:
  - docs/assets/bench-compile-time.svg
  - docs/assets/bench-steady-state.svg
  - docs/assets/bench-edit-compile-run.svg
  - docs/assets/bench-verification.svg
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

# Palette: vivid emerald/teal for Alien vs muted cool slates, ambers, and steel blue
COLORS = {
    "alien_pure": "#0f766e",  # deep vivid teal (Alien -O1)
    "alien_o2": "#14b8a6",    # bright emerald-teal (Alien -O2)
    "c_o0": "#94a3b8",        # muted cool slate (C -O0)
    "c_o2": "#475569",        # dark slate (C -O2)
    "rust_o0": "#e2a03f",     # soft amber (Rust -O0)
    "rust_o": "#b45309",      # burnt amber (Rust -O)
    "python": "#6b8cae",      # muted steel blue (Python)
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
    return str(v) if isinstance(v, str) and v else default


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


def get_workload_ms(results: dict[str, Any], workload: str, arm: str) -> float | None:
    entry = results.get("workloads", {}).get(workload, {}).get(arm)
    if not isinstance(entry, dict):
        return None
    return valid_nonneg_float(entry.get("med_ms"))


def get_workload_out(results: dict[str, Any], workload: str) -> str:
    w = results.get("workloads", {}).get(workload, {})
    for arm in ("alien_o2", "alien_pure", "c_o2", "rust_o", "python"):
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
    """Chart 0: Pure Compile Time — Cold Build Only (ms, lower is better)."""
    W = 820
    arms = [
        ("alien_pure", "Alien -O1", "static, 0 libc"),
        ("alien_o2", "Alien -O2", "static, 0 libc"),
        ("c_o0", "C -O0", "gcc -O0"),
        ("rust_o0", "Rust -O0", "rustc -O0"),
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
        for k in ("alien", "c", "rust")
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
        "Horizontal bar chart of cold compilation time only (execution excluded, lower is better).",
    )

    lines.append(
        f'  <text x="22" y="29" font-size="16" font-weight="700" fill="{TEXT_PRIMARY}">'
        f"Pure Compile Time \u2014 Cold Build Only (ms)</text>"
    )
    lines.append(
        f'  <text x="22" y="46" font-size="11.5" fill="{TEXT_SECONDARY}">'
        f"Lower is better \u00b7 Mini-Alien core ({xesc(loc_range)}) \u00b7 Compile only (no execution) \u00b7 Alien emits static 0-libc ELF64</text>"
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
            f'  <text x="{left_x - 12:.1f}" y="{by + 20.0:.1f}" text-anchor="end" '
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


def build_svg_edit_compile_run(results: dict[str, Any]) -> str:
    """Chart 1: Edit -> Compile -> Run latency (ms, lower is better)."""
    W = 820
    arms = [
        ("alien_pure", "Alien -O1"),
        ("alien_o2", "Alien -O2"),
        ("c_o0", "C -O0"),
        ("c_o2", "C -O2"),
        ("rust_o0", "Rust -O0"),
        ("rust_o", "Rust -O"),
        ("python", "Python"),
    ]

    pa_kv = parse_out_kv(get_workload_out(results, "parse_audit"))
    pb_kv = parse_out_kv(get_workload_out(results, "parallel_batch"))
    pa_nodes = pa_kv.get("nodes", 0)
    pa_sub = "5.4 MB · 576k nodes" if pa_nodes == 576275 else (
        f"{fmt_count_short(pa_nodes)} nodes" if pa_nodes else "5.4 MB corpus"
    )
    pb_files = pb_kv.get("files", 56)
    pb_sub = f"{pb_files} files · 4 cores"

    groups: list[tuple[str, str, list[tuple[str, float | None, str | None]]]] = []

    # Group 1: Cold Compile
    cold_rows: list[tuple[str, float | None, str | None]] = []
    for arm_key, _ in arms:
        if arm_key == "python":
            cold_rows.append((arm_key, None, "n/a (interpreted)"))
        else:
            v = get_compile_ms(results, arm_key)
            cold_rows.append((arm_key, v, None if v is not None else "n/a"))
    groups.append(("Cold Compile", "mini_alien.*", cold_rows))

    # Groups 2..4: Workloads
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
    max_val = max(all_vals) if all_vals else 1000.0
    axis_max, ticks = nice_axis_max(max_val, target_ticks=5)

    # Layout constants (carefully sized so nothing clips or overlaps)
    left_x = 164.0
    plot_w = 548.0   # bars end at x=712, leaving 108px right margin for numeric labels
    bar_h = 8.5
    bar_pitch = 11.0
    group_h = len(arms) * bar_pitch - (bar_pitch - bar_h)  # 74.5px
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
        "Grouped horizontal bar chart of cold compile plus single run latency in milliseconds on small programs (lower is better; compile time dominates).",
    )

    # Header
    lines.append(
        f'  <text x="22" y="29" font-size="16" font-weight="700" fill="{TEXT_PRIMARY}">'
        f"End-to-End Agent Loop: Cold Compile + Single Run (Small Programs, ms)</text>"
    )
    lines.append(
        f'  <text x="22" y="46" font-size="11.5" fill="{TEXT_SECONDARY}">'
        f"Lower is better \u00b7 Compile time dominates on ~100 ms workloads \u2014 see Pure Compile &amp; Pure Runtime charts for breakdown</text>"
    )

    # Legend (single clean row)
    lx = 22.0
    ly = 65.0
    legend_widths = [84, 84, 68, 68, 86, 78, 72]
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

    # Subtle top divider
    lines.append(
        f'  <line x1="22" y1="76" x2="{W - 22}" y2="76" stroke="{GRID_COLOR}" stroke-width="1"/>'
    )

    # Vertical gridlines & X-axis ticks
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

    # Groups & bars
    for gi, (glabel, gsub, rows) in enumerate(groups):
        gy = plot_top + gi * (group_h + group_gap)

        # Horizontal separator between groups
        if gi > 0:
            sep_y = gy - group_gap / 2.0
            lines.append(
                f'  <line x1="22" y1="{sep_y:.1f}" x2="{W - 22}" y2="{sep_y:.1f}" '
                f'stroke="{GRID_COLOR}" stroke-width="1"/>'
            )

        # Group label (left column, vertically centered in group)
        mid_y = gy + group_h / 2.0
        lines.append(
            f'  <text x="{left_x - 12:.1f}" y="{mid_y - 4:.1f}" text-anchor="end" '
            f'font-size="12" font-weight="700" fill="{TEXT_PRIMARY}">{xesc(glabel)}</text>'
        )
        lines.append(
            f'  <text x="{left_x - 12:.1f}" y="{mid_y + 11:.1f}" text-anchor="end" '
            f'font-size="10" fill="{TEXT_SECONDARY}">{xesc(gsub)}</text>'
        )

        # Find best Alien value and best non-Alien value for optional subtle emphasis
        for bi, (arm_key, val, note) in enumerate(rows):
            by = gy + bi * bar_pitch
            cy = by + bar_h / 2.0 + 3.2
            col = COLORS[arm_key]
            is_alien = arm_key.startswith("alien_")

            if val is None:
                lines.append(
                    f'  <text x="{left_x + 6:.1f}" y="{cy:.1f}" font-size="9.2" '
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
                    f'  <text x="{left_x + bw + 6:.1f}" y="{cy:.1f}" font-size="9.5" '
                    f'font-weight="{vfw}" fill="{vcol}">{xesc(vtxt)}</text>'
                )

    # Footer
    lines.append(
        f'  <text x="22" y="{footer_y:.1f}" font-size="10" fill="{TEXT_MUTED}">'
        f"Source: bench/results.json \u00b7 Short single runs (~60\u2013340 ms) weight compile speed heavily \u00b7 "
        f"Python ({xesc(py_ldd)}) has no compile step</text>"
    )
    lines.append("</svg>")
    return "\n".join(lines) + "\n"


def build_svg_steady_state(results: dict[str, Any]) -> str:
    """Chart 2: Pure Runtime — Steady-State Execution Only (compile time excluded, lower is better)."""
    W = 820
    # Show native compiled arms on an uncompressed axis so Alien -O2 vs C -O2 vs Rust -O
    # differences are clearly visible; report Python baselines accurately in the footer.
    arms = [
        ("alien_pure", "Alien -O1"),
        ("alien_o2", "Alien -O2"),
        ("c_o2", "C -O2"),
        ("rust_o", "Rust -O"),
    ]

    pa_kv = parse_out_kv(get_workload_out(results, "parse_audit"))
    pb_kv = parse_out_kv(get_workload_out(results, "parallel_batch"))
    pa_nodes = pa_kv.get("nodes", 0)
    pa_sub = "5.4 MB \u00b7 576k nodes" if pa_nodes == 576275 else (
        f"{fmt_count_short(pa_nodes)} nodes" if pa_nodes else "5.4 MB corpus"
    )
    pb_files = pb_kv.get("files", 56)
    pb_sub = f"{pb_files} files \u00b7 4 cores"

    wdefs = [
        ("parse_audit", "parse-audit", pa_sub, True),
        ("eval_symbolic", "eval-symbolic", "50k TCO + HAMT", False),
        ("parallel_batch", "parallel-batch", pb_sub, True),
    ]

    groups: list[tuple[str, str, list[tuple[str, float | None]], str | None]] = []
    all_vals: list[float] = []
    py_notes: list[str] = []
    for wkey, wlabel, wsub, annotate_rust in wdefs:
        rows = [(ak, get_workload_ms(results, wkey, ak)) for ak, _ in arms]
        for _, v in rows:
            if v is not None:
                all_vals.append(v)
        py_v = get_workload_ms(results, wkey, "python")
        if py_v is not None:
            py_notes.append(f"{wlabel} {py_v:,.1f} ms")
        badge: str | None = None
        if annotate_rust:
            a2 = get_workload_ms(results, wkey, "alien_o2")
            ro = get_workload_ms(results, wkey, "rust_o")
            if a2 is not None and ro is not None and a2 > 0 and ro > a2:
                badge = f"{ro / a2:.2f}x vs Rust -O"
        groups.append((wlabel, wsub, rows, badge))

    max_val = max(all_vals) if all_vals else 400.0
    axis_max, ticks = nice_axis_max(max_val, target_ticks=5)

    left_x = 164.0
    plot_w = 548.0
    bar_h = 14.0
    bar_pitch = 18.0
    group_h = len(arms) * bar_pitch - (bar_pitch - bar_h)  # 68px
    group_gap = 20.0
    plot_top = 86.0
    plot_bottom = plot_top + len(groups) * group_h + (len(groups) - 1) * group_gap
    axis_y = plot_bottom + 16.0
    footer_y = axis_y + 20.0
    footer2_y = footer_y + 14.0
    H = int(math.ceil(footer2_y + 14.0))

    py_ldd = get_compile_ldd(results, "python", "CPython")
    lines = svg_header(
        W,
        H,
        "Pure Runtime — Steady-State Execution Only (Compile Time Excluded, ms)",
        "Grouped horizontal bar chart of pure steady-state execution time in milliseconds with compile time excluded (lower is better).",
    )

    lines.append(
        f'  <text x="22" y="29" font-size="16" font-weight="700" fill="{TEXT_PRIMARY}">'
        f"Pure Runtime \u2014 Steady-State Execution Only (Compile Time Excluded, ms)</text>"
    )
    lines.append(
        f'  <text x="22" y="46" font-size="11.5" fill="{TEXT_SECONDARY}">'
        f"Lower is better \u00b7 Excludes all compile time \u00b7 Median of 5 runs (native compiled arms) \u00b7 Bit-for-bit identical stdout</text>"
    )

    # Legend
    lx = 22.0
    ly = 65.0
    legend_widths = [96, 96, 82, 88]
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
            cy = by + bar_h / 2.0 + 3.6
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
                    f'  <text x="{vx:.1f}" y="{cy:.1f}" font-size="10.5" '
                    f'font-weight="{vfw}" fill="{vcol}">{xesc(vtxt)}</text>'
                )

                # Annotate Alien -O2 speedup vs Rust -O on parse-audit and parallel-batch
                if arm_key == "alien_o2" and badge:
                    val_approx_w = len(vtxt) * 6.3 + 10.0
                    bx = vx + val_approx_w
                    pill_w = len(badge) * 5.7 + 16.0
                    if bx + pill_w <= W - 16:
                        lines.append(
                            f'  <rect x="{bx:.1f}" y="{by - 1.0:.1f}" width="{pill_w:.1f}" height="{bar_h + 2.0:.1f}" '
                            f'rx="4" fill="{BADGE_BG}" stroke="{BADGE_BORDER}" stroke-width="0.8"/>'
                        )
                        lines.append(
                            f'  <text x="{bx + pill_w / 2.0:.1f}" y="{cy:.1f}" text-anchor="middle" '
                            f'font-size="9.5" font-weight="700" fill="{BADGE_TEXT}">{xesc(badge)}</text>'
                        )

    py_line = (
        f"Python ({py_ldd}, median of 3 runs, off-scale): " + " \u00b7 ".join(py_notes)
        if py_notes
        else f"Python ({py_ldd}) steady-state values are shown in the table below"
    )
    lines.append(
        f'  <text x="22" y="{footer_y:.1f}" font-size="10" fill="{TEXT_SECONDARY}">'
        f"{xesc(py_line)}</text>"
    )
    lines.append(
        f'  <text x="22" y="{footer2_y:.1f}" font-size="10" fill="{TEXT_MUTED}">'
        f"Source: bench/results.json \u00b7 live-codegen omitted here (JIT vs compiler fork; see table below)</text>"
    )
    lines.append("</svg>")
    return "\n".join(lines) + "\n"


def build_svg_verification(verif: dict[str, Any]) -> str:
    """Chart 3: 3-panel Workload 5 Lean 4 Formal Verifiability comparison."""
    W = 820
    H = 316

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
    haz_py = compute_static_hazards(surface.get("python"))
    haz_rust = compute_static_hazards(surface.get("rust"))
    haz_c = compute_static_hazards(surface.get("c"))

    total_suite_thms = valid_nonneg_int(suites.get("total_theorems_verified"))
    lean_ver_raw = str(lean.get("lean_version", "Lean 4"))
    m_ver = re.search(r"version\s+([0-9.]+)", lean_ver_raw)
    lean_ver_short = f"Lean {m_ver.group(1)}" if m_ver else "Lean 4"

    lines = svg_header(
        W,
        H,
        "Workload 5: Lean 4 Formal Verifiability",
        "Three-panel comparison of handwritten Lean 4 proof LOC, manual proof hypotheses, and static safety hazards (lower is better).",
    )

    lines.append(
        f'  <text x="22" y="29" font-size="16" font-weight="700" fill="{TEXT_PRIMARY}">'
        f"Workload 5: {xesc(lean_ver_short)} Formal Verifiability</text>"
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
            f"(0 sorry, 0 sorryAx) + static hazard surface audit"
        )
    elif al_proved is not None and al_total is not None and al_total > 0:
        subtitle_txt = (
            f"Lower is better \u00b7 {al_proved}/{al_total} universal theorems checked + static hazard surface audit"
        )
    else:
        subtitle_txt = "Lower is better \u00b7 Verification data unavailable (run make verify to populate)"
    lines.append(
        f'  <text x="22" y="46" font-size="11.5" fill="{TEXT_SECONDARY}">'
        f"{xesc(subtitle_txt)}</text>"
    )

    panel_w = 248.0
    panel_h = 224.0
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
    ) -> None:
        bx = px + 14.0
        bw_max = panel_w - 28.0
        fw = "700" if bold else "600"
        lcol = TEXT_PRIMARY if bold else TEXT_SECONDARY
        vcol = COLORS["alien_pure"] if bold else TEXT_PRIMARY
        lines.append(
            f'  <text x="{bx:.1f}" y="{y:.1f}" font-size="11" font-weight="{fw}" fill="{lcol}">{xesc(label)}</text>'
        )
        lines.append(
            f'  <text x="{bx + bw_max:.1f}" y="{y:.1f}" text-anchor="end" font-size="11" font-weight="700" fill="{vcol}">{xesc(val_str)}</text>'
        )
        ty = y + 6.0
        th = 11.0
        lines.append(
            f'  <rect x="{bx:.1f}" y="{ty:.1f}" width="{bw_max:.1f}" height="{th:.1f}" rx="3" fill="{GRID_COLOR}"/>'
        )
        if val is not None and vmax > 0:
            if val == 0:
                lines.append(
                    f'  <line x1="{bx + 0.5:.1f}" y1="{ty:.1f}" x2="{bx + 0.5:.1f}" y2="{ty + th:.1f}" '
                    f'stroke="{color}" stroke-width="1"/>'
                )
            elif val > 0:
                fill_w = max(4.0, (val / vmax) * bw_max)
                lines.append(
                    f'  <rect x="{bx:.1f}" y="{ty:.1f}" width="{fill_w:.1f}" height="{th:.1f}" rx="3" fill="{color}"/>'
                )
        if note:
            lines.append(
                f'  <text x="{bx:.1f}" y="{ty + th + 12:.1f}" font-size="9.5" fill="{TEXT_MUTED}">{xesc(note)}</text>'
            )

    def draw_panel_badge(px: float, text: str) -> None:
        bx = px + 14.0
        bw = panel_w - 28.0
        by = panel_y + panel_h - 32.0
        lines.append(
            f'  <rect x="{bx:.1f}" y="{by:.1f}" width="{bw:.1f}" height="22" rx="5" '
            f'fill="{BADGE_BG}" stroke="{BADGE_BORDER}" stroke-width="0.9"/>'
        )
        lines.append(
            f'  <text x="{bx + bw / 2.0:.1f}" y="{by + 14.5:.1f}" text-anchor="middle" '
            f'font-size="10.5" font-weight="700" fill="{BADGE_TEXT}">{xesc(text)}</text>'
        )

    # Panel 1: Handwritten Proof LOC
    p1 = panel_xs[0]
    p1_sub = f"{al_total} universal theorems in Lean 4" if al_total is not None else "Universal theorems in Lean 4"
    draw_panel_frame(p1, "Handwritten Proof LOC", p1_sub)
    p1_max = max(float(alien_proof_loc or 1), float(c_proof_loc or 1))
    if alien_ext_loc is not None and alien_ext_ms is not None:
        ext_note = f"+{alien_ext_loc:,} LOC auto-extracted in {alien_ext_ms:.2f} ms"
    elif alien_l.get("mechanical_extraction") is True:
        ext_note = "Mechanical AST extraction"
    else:
        ext_note = "n/a"
    draw_track_bar(
        p1,
        panel_y + 66,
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
        panel_y + 132,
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
            draw_panel_badge(p1, f"{c_proof_loc / alien_proof_loc:.2f}x less handwritten Lean")
        elif c_proof_loc == alien_proof_loc:
            draw_panel_badge(p1, f"Equal handwritten Lean ({alien_proof_loc:,} LOC)")
        else:
            draw_panel_badge(p1, f"Handwritten Lean: {alien_proof_loc:,} vs {c_proof_loc:,} LOC")

    # Panel 2: Manual Proof Hypotheses
    p2 = panel_xs[1]
    p2_sub = f"Explicit preconditions across {al_total} thms" if al_total is not None else "Explicit proof preconditions"
    draw_panel_frame(p2, "Manual Proof Hypotheses", p2_sub)
    p2_max = max(float(alien_hyps or 1), float(c_hyps or 1))
    if alien_hyps == 1:
        al_hyp_note = "k1 \u2260 k2 key distinctness only"
    elif alien_hyps == 0:
        al_hyp_note = "Zero explicit preconditions"
    elif alien_hyps is not None:
        al_hyp_note = "Explicit theorem preconditions"
    else:
        al_hyp_note = "n/a"
    draw_track_bar(
        p2,
        panel_y + 66,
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
        panel_y + 132,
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
            draw_panel_badge(p2, f"{c_hyps / alien_hyps:.1f}x fewer proof preconditions")
        elif c_hyps == alien_hyps:
            draw_panel_badge(p2, f"Equal preconditions ({alien_hyps:,} vs {c_hyps:,})")
        else:
            draw_panel_badge(p2, f"Preconditions: {alien_hyps:,} vs {c_hyps:,}")

    # Panel 3: Static Memory / UB / Mutation Hazards
    p3 = panel_xs[2]
    draw_panel_frame(p3, "Static Safety Hazards", "Mutation, ptr, alloc, unsafe, FFI, UB")
    haz_rows = [
        ("Alien (--pure)", haz_alien, COLORS["alien_pure"], True),
        ("Python", haz_py, COLORS["python"], False),
        ("Rust", haz_rust, COLORS["rust_o"], False),
        ("C11", haz_c, COLORS["c_o2"], False),
    ]
    p3_vals = [float(v) for _, v, _, _ in haz_rows if v is not None]
    p3_max = max(p3_vals) if p3_vals else 1.0
    for idx, (lbl, hv, hcol, is_bold) in enumerate(haz_rows):
        ry = panel_y + 62.0 + idx * 38.0
        draw_track_bar(
            p3,
            ry,
            lbl,
            f"{hv:,}" if hv is not None else "n/a",
            float(hv) if hv is not None else None,
            p3_max,
            hcol,
            bold=is_bold,
        )

    # Footer
    suite_note = (
        f" \u00b7 +{total_suite_thms:,} formal security/compiler theorems (0 sorry)"
        if total_suite_thms
        else ""
    )
    lines.append(
        f'  <text x="22" y="{H - 12}" font-size="10" fill="{TEXT_MUTED}">'
        f"Source: bench/verify/verif_results.json{xesc(suite_note)}</text>"
    )
    lines.append("</svg>")
    return "\n".join(lines) + "\n"


def build_svg_code_and_binary(results: dict[str, Any]) -> str:
    """Chart 4: 2-panel comparison of Source Size (LOC) and Compiled Binary Size."""
    W = 820
    H = 316

    code = results.get("code", {})
    code_rows = [
        ("Alien", code.get("alien", {}), COLORS["alien_pure"], True),
        ("Python", code.get("python", {}), COLORS["python"], False),
        ("Rust", code.get("rust", {}), COLORS["rust_o"], False),
        ("C11", code.get("c", {}), COLORS["c_o2"], False),
    ]

    def bin_arm_label(base: str, arm: str) -> str:
        tag = fmt_ldd_tag(results, arm)
        return f"{base} ({tag})" if tag else base

    bin_rows = [
        (bin_arm_label("C -O2", "c_o2"), get_compile_bytes(results, "c_o2"), COLORS["c_o2"], False),
        (bin_arm_label("Alien -O1", "alien_pure"), get_compile_bytes(results, "alien_pure"), COLORS["alien_pure"], True),
        (bin_arm_label("Alien -O2", "alien_o2"), get_compile_bytes(results, "alien_o2"), COLORS["alien_o2"], True),
        (bin_arm_label("Rust -O", "rust_o"), get_compile_bytes(results, "rust_o"), COLORS["rust_o"], False),
    ]

    lines = svg_header(
        W,
        H,
        "Alien vs C, Rust, and Python Code and Binary Footprint",
        "Two-panel comparison of source lines of code and compiled binary sizes (lower is better).",
    )

    lines.append(
        f'  <text x="22" y="29" font-size="16" font-weight="700" fill="{TEXT_PRIMARY}">'
        f"Code &amp; Compiled Binary Footprint</text>"
    )
    lines.append(
        f'  <text x="22" y="46" font-size="11.5" fill="{TEXT_SECONDARY}">'
        f"Lower is better \u00b7 Full 4-workload Mini-Alien implementation (bench/mini_alien.*)</text>"
    )

    panel_w = 380.0
    panel_h = 224.0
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
            f'  <text x="{bx:.1f}" y="{y:.1f}" font-size="11" font-weight="{fw}" fill="{lcol}">{xesc(label)}</text>'
        )
        lines.append(
            f'  <text x="{bx + bw_max:.1f}" y="{y:.1f}" text-anchor="end" font-size="11" font-weight="700" fill="{vcol}">{xesc(val_str)}</text>'
        )
        ty = y + 6.0
        th = 10.5
        lines.append(
            f'  <rect x="{bx:.1f}" y="{ty:.1f}" width="{bw_max:.1f}" height="{th:.1f}" rx="3" fill="{GRID_COLOR}"/>'
        )
        if val is not None and vmax > 0 and val > 0:
            fill_w = max(4.0, (val / vmax) * bw_max)
            lines.append(
                f'  <rect x="{bx:.1f}" y="{ty:.1f}" width="{fill_w:.1f}" height="{th:.1f}" rx="3" fill="{color}"/>'
            )

    # Panel 1: Source LOC + Est LLM tokens
    p1 = panel_xs[0]
    draw_panel(p1, "Source Size (LOC & Est. LLM Tokens)", "Compact 1-token defaults with gradual types")
    locs = [
        float(v)
        for _, e, _, _ in code_rows
        if isinstance(e, dict)
        for v in (valid_nonneg_int(e.get("loc")),)
        if v is not None and v > 0
    ]
    loc_max = max(locs) if locs else 1.0
    for idx, (lbl, entry, col, bold) in enumerate(code_rows):
        ry = panel_y + 60.0 + idx * 34.0
        loc = valid_nonneg_int(entry.get("loc")) if isinstance(entry, dict) else None
        tok = valid_nonneg_int(entry.get("est_llm_tokens")) if isinstance(entry, dict) else None
        if loc is not None:
            vstr = f"{loc:,} LOC" + (f" \u00b7 ~{tok / 1000:.1f}k tok" if tok is not None else "")
        else:
            vstr = "n/a"
        draw_bar(p1, ry, lbl, vstr, float(loc) if loc is not None else None, loc_max, col, bold)

    # Panel 1 callout
    a_loc = valid_nonneg_int(code.get("alien", {}).get("loc")) if isinstance(code.get("alien"), dict) else None
    c_loc = valid_nonneg_int(code.get("c", {}).get("loc")) if isinstance(code.get("c"), dict) else None
    r_loc = valid_nonneg_int(code.get("rust", {}).get("loc")) if isinstance(code.get("rust"), dict) else None
    p1_parts = []
    if a_loc is not None and a_loc > 0:
        if c_loc is not None and c_loc > 0:
            if c_loc > a_loc:
                p1_parts.append(f"{c_loc / a_loc:.2f}x smaller than C")
            elif c_loc == a_loc:
                p1_parts.append("same LOC as C")
            else:
                p1_parts.append(f"{a_loc:,} vs {c_loc:,} LOC (C)")
        if r_loc is not None and r_loc > 0:
            if r_loc > a_loc:
                p1_parts.append(f"{r_loc / a_loc:.2f}x smaller than Rust")
            elif r_loc == a_loc:
                p1_parts.append("same LOC as Rust")
            else:
                p1_parts.append(f"{a_loc:,} vs {r_loc:,} LOC (Rust)")
    if p1_parts:
        bx = p1 + 14.0
        bw = panel_w - 28.0
        by = panel_y + panel_h - 28.0
        lines.append(
            f'  <rect x="{bx:.1f}" y="{by:.1f}" width="{bw:.1f}" height="20" rx="4" '
            f'fill="{BADGE_BG}" stroke="{BADGE_BORDER}" stroke-width="0.8"/>'
        )
        lines.append(
            f'  <text x="{bx + bw / 2.0:.1f}" y="{by + 13.5:.1f}" text-anchor="middle" '
            f'font-size="10" font-weight="700" fill="{BADGE_TEXT}">{xesc(" \u00b7 ".join(p1_parts))}</text>'
        )

    # Panel 2: Compiled Binary Size
    p2 = panel_xs[1]
    draw_panel(p2, "Compiled Binary Size (KB / MB)", "Alien emits fully static 0-libc ELF64 binaries")
    bvals = [float(b) for _, b, _, _ in bin_rows if b is not None and b > 0]
    bin_max = max(bvals) if bvals else 1.0
    for idx, (lbl, bsz, col, bold) in enumerate(bin_rows):
        ry = panel_y + 60.0 + idx * 34.0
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

    # Panel 2 callout
    a1_b = get_compile_bytes(results, "alien_pure")
    a2_b = get_compile_bytes(results, "alien_o2")
    r_b = get_compile_bytes(results, "rust_o")
    alien_bs = [b for b in (a1_b, a2_b) if b is not None and b > 0]
    if alien_bs and r_b is not None and r_b > 0:
        if len(alien_bs) == 2:
            lo = r_b / max(alien_bs)
            hi = r_b / min(alien_bs)
            if lo > 1.0:
                btxt = f"Alien static ELF64 is {lo:.1f}x\u2013{hi:.1f}x smaller than Rust -O"
            else:
                btxt = (
                    f"Alien static ELF64: {fmt_bytes_si(min(alien_bs), True)}\u2013"
                    f"{fmt_bytes_si(max(alien_bs), True)} vs Rust -O {fmt_bytes_si(r_b)}"
                )
        else:
            ab = alien_bs[0]
            if r_b > ab:
                btxt = f"Alien static ELF64 is {r_b / ab:.1f}x smaller than Rust -O"
            else:
                btxt = f"Alien static ELF64: {fmt_bytes_si(ab)} vs Rust -O {fmt_bytes_si(r_b)}"
        bx = p2 + 14.0
        bw = panel_w - 28.0
        by = panel_y + panel_h - 28.0
        lines.append(
            f'  <rect x="{bx:.1f}" y="{by:.1f}" width="{bw:.1f}" height="20" rx="4" '
            f'fill="{BADGE_BG}" stroke="{BADGE_BORDER}" stroke-width="0.8"/>'
        )
        lines.append(
            f'  <text x="{bx + bw / 2.0:.1f}" y="{by + 13.5:.1f}" text-anchor="middle" '
            f'font-size="10" font-weight="700" fill="{BADGE_TEXT}">{xesc(btxt)}</text>'
        )

    py_ldd = get_compile_ldd(results, "python", "CPython")
    lines.append(
        f'  <text x="22" y="{H - 12}" font-size="10" fill="{TEXT_MUTED}">'
        f"Source: bench/results.json \u00b7 Python ({xesc(py_ldd)}) is interpreted (no compiled binary) \u00b7 "
        f"Sizes shown in decimal SI KB/MB</text>"
    )
    lines.append("</svg>")
    return "\n".join(lines) + "\n"


def validate_svg(svg_text: str, name: str) -> None:
    """Validate XML well-formedness, dimensions, no NaN/None, and text bounds."""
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


def build_headline_table(results: dict[str, Any], verif: dict[str, Any]) -> str:
    py_ldd = get_compile_ldd(results, "python", "CPython")
    pa_kv = parse_out_kv(get_workload_out(results, "parse_audit"))
    pb_kv = parse_out_kv(get_workload_out(results, "parallel_batch"))
    pa_nodes = pa_kv.get("nodes", 0)
    pa_desc = (
        "`5.40 MB`, `576k` nodes"
        if pa_nodes == 576275
        else f"`{fmt_count_short(pa_nodes)}` nodes"
    )
    pb_files = pb_kv.get("files", 56)
    pb_nodes = pb_kv.get("nodes", 0)
    pb_desc = (
        f"`{pb_files}` files, `{fmt_count_short(pb_nodes)}` nodes"
        if pb_nodes
        else f"`{pb_files}` files"
    )

    # Cold compile
    c_alien = fmt_pair_ms(get_compile_ms(results, "alien_pure"), get_compile_ms(results, "alien_o2"), bold=True)
    c_c = fmt_pair_ms(get_compile_ms(results, "c_o0"), get_compile_ms(results, "c_o2"))
    c_rust = fmt_pair_ms(get_compile_ms(results, "rust_o0"), get_compile_ms(results, "rust_o"))

    # Workloads (Edit -> Compile -> Run)
    def w_row(wkey: str) -> tuple[str, str, str, str]:
        al = fmt_pair_ms(get_ecr_ms(results, wkey, "alien_pure"), get_ecr_ms(results, wkey, "alien_o2"), bold=True)
        cc = fmt_pair_ms(get_ecr_ms(results, wkey, "c_o0"), get_ecr_ms(results, wkey, "c_o2"))
        rr = fmt_pair_ms(get_ecr_ms(results, wkey, "rust_o0"), get_ecr_ms(results, wkey, "rust_o"))
        py_v = get_ecr_ms(results, wkey, "python")
        py = f"{fmt_ms(py_v, 1)} ms" if py_v is not None else "n/a"
        return al, cc, rr, py

    pa_al, pa_c, pa_r, pa_p = w_row("parse_audit")
    ev_al, ev_c, ev_r, ev_p = w_row("eval_symbolic")
    pb_al, pb_c, pb_r, pb_p = w_row("parallel_batch")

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
    lc_py_v = get_ecr_ms(results, "live_codegen", "python")
    lc_py = f"{fmt_ms(lc_py_v, 1)} ms" if lc_py_v is not None else "n/a"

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
    p_haz = compute_static_hazards(surface.get("python"))

    v_al = (
        f"**{al_loc:,} LOC / {al_hyps} / {al_haz}**"
        if None not in (al_loc, al_hyps, al_haz)
        else "n/a"
    )
    v_c = (
        f"{c_vloc:,} LOC / {c_vhyps} / {c_haz:,}"
        if None not in (c_vloc, c_vhyps, c_haz)
        else "n/a"
    )
    v_r = f"manual / {r_haz:,}" if r_haz is not None else "n/a"
    v_p = f"no verifier / {p_haz:,}" if p_haz is not None else "n/a"

    # Code Size / Binary row
    code = results.get("code", {})
    if not isinstance(code, dict):
        code = {}
    a_cloc = valid_nonneg_int(code.get("alien", {}).get("loc")) if isinstance(code.get("alien"), dict) else None
    c_cloc = valid_nonneg_int(code.get("c", {}).get("loc")) if isinstance(code.get("c"), dict) else None
    r_cloc = valid_nonneg_int(code.get("rust", {}).get("loc")) if isinstance(code.get("rust"), dict) else None
    p_cloc = valid_nonneg_int(code.get("python", {}).get("loc")) if isinstance(code.get("python"), dict) else None

    a1_b = get_compile_bytes(results, "alien_pure")
    a2_b = get_compile_bytes(results, "alien_o2")
    c2_b = get_compile_bytes(results, "c_o2")
    r2_b = get_compile_bytes(results, "rust_o")

    if a_cloc is not None and a1_b and a2_b:
        lo_b, hi_b = min(a1_b, a2_b), max(a1_b, a2_b)
        if lo_b == hi_b:
            a_sz = f"**{a_cloc:,} LOC / {fmt_bytes_si(lo_b, compact=True)}**"
        elif hi_b < 1_000_000:
            a_sz = f"**{a_cloc:,} LOC / {lo_b / 1000:.0f}\u2013{hi_b / 1000:.0f} KB**"
        else:
            a_sz = (
                f"**{a_cloc:,} LOC / {fmt_bytes_si(lo_b, compact=True)}\u2013"
                f"{fmt_bytes_si(hi_b, compact=True)}**"
            )
    elif a_cloc is not None and (a1_b or a2_b):
        a_sz = f"**{a_cloc:,} LOC / {fmt_bytes_si(a1_b or a2_b, compact=True)}**"
    elif a_cloc is not None:
        a_sz = f"**{a_cloc:,} LOC**"
    else:
        a_sz = "n/a"

    c_sz = (
        f"{c_cloc:,} LOC / {fmt_bytes_si(c2_b, compact=True)}"
        if c_cloc is not None and c2_b
        else (f"{c_cloc:,} LOC" if c_cloc is not None else "n/a")
    )
    r_sz = (
        f"{r_cloc:,} LOC / {fmt_bytes_si(r2_b)}"
        if r_cloc is not None and r2_b
        else (f"{r_cloc:,} LOC" if r_cloc is not None else "n/a")
    )
    p_sz = f"{p_cloc:,} LOC" if p_cloc is not None else "n/a"

    rows = [
        f"| Metric (`Edit -> Compile -> Run`) | **Alien `-O1` / `-O2`** | C `-O0` / `-O2` | Rust `-O0` / `-O` | Python ({py_ldd}) |",
        "|---|---:|---:|---:|---:|",
        f"| Cold Compile | {c_alien} | {c_c} | {c_rust} | n/a |",
        f"| `parse-audit` ({pa_desc}) | {pa_al} | {pa_c} | {pa_r} | {pa_p} |",
        f"| `eval-symbolic` (`50k` TCO + HAMT) | {ev_al} | {ev_c} | {ev_r} | {ev_p} |",
        f"| `parallel-batch` ({pb_desc}) | {pb_al} | {pb_c} | {pb_r} | {pb_p} |",
        f"| `live-codegen` (`20` fns x `50k`)<sup>1</sup> | {lc_al} | {lc_c} | {lc_r} | {lc_py} |",
        f"| Lean 4 Verify (7 thms / hyps / hazards) | {v_al} | {v_c} | {v_r} | {v_p} |",
        f"| Code Size / Binary | {a_sz} | {c_sz} | {r_sz} | {p_sz} |",
    ]
    return "\n".join(rows)


def build_steady_summary(results: dict[str, Any]) -> str:
    pa_a2 = get_workload_ms(results, "parse_audit", "alien_o2")
    pa_ro = get_workload_ms(results, "parse_audit", "rust_o")
    pb_a2 = get_workload_ms(results, "parallel_batch", "alien_o2")
    pb_ro = get_workload_ms(results, "parallel_batch", "rust_o")

    c_a1 = get_compile_ms(results, "alien_pure")
    c_a2 = get_compile_ms(results, "alien_o2")
    c_c2 = get_compile_ms(results, "c_o2")
    c_ro = get_compile_ms(results, "rust_o")

    pa_kv = parse_out_kv(get_workload_out(results, "parse_audit"))
    pa_nodes = pa_kv.get("nodes", 0)
    corpus_phrase = "`5.40 MB` corpus" if pa_nodes == 576275 else f"`{fmt_count_short(pa_nodes)}`-node corpus"

    beats_parts: list[str] = []
    other_parts: list[str] = []
    if pa_a2 and pa_ro:
        if pa_ro > pa_a2:
            beats_parts.append(
                f"**{pa_ro / pa_a2:.2f}x** on `parse-audit` (`{pa_a2:.1f}` vs `{pa_ro:.1f} ms`)"
            )
        else:
            other_parts.append(
                f"`parse-audit` in `{pa_a2:.1f} ms` vs `rustc -O` `{pa_ro:.1f} ms`"
            )
    if pb_a2 and pb_ro:
        if pb_ro > pb_a2:
            beats_parts.append(
                f"**{pb_ro / pb_a2:.2f}x** on `parallel-batch` (`{pb_a2:.1f}` vs `{pb_ro:.1f} ms`, zero-copy `pmap` + `with-arena`)"
            )
        else:
            other_parts.append(
                f"`parallel-batch` in `{pb_a2:.1f} ms` vs `rustc -O` `{pb_ro:.1f} ms`"
            )

    comp_ratios: list[float] = []
    for alien_c in (c_a1, c_a2):
        for other_c in (c_c2, c_ro):
            if alien_c and other_c and alien_c > 0:
                comp_ratios.append(other_c / alien_c)

    comp_clause = ""
    if comp_ratios:
        lo_r, hi_r = min(comp_ratios), max(comp_ratios)
        other_names = []
        if c_c2:
            other_names.append("C `-O2`")
        if c_ro:
            other_names.append("Rust `-O`")
        others_s = " / ".join(other_names)
        if lo_r > 1.0:
            if len(comp_ratios) == 1 or abs(hi_r - lo_r) < 0.05:
                comp_clause = f", while compiling **{lo_r:.1f}x faster** than {others_s}"
            else:
                comp_clause = f", while compiling **{lo_r:.1f}x\u2013{hi_r:.1f}x faster** than {others_s}"
        else:
            if len(comp_ratios) == 1 or abs(hi_r - lo_r) < 0.05:
                comp_clause = f", with cold compile ratio `{lo_r:.2f}x` vs {others_s}"
            else:
                comp_clause = f", with cold compile ratio `{lo_r:.2f}x`\u2013`{hi_r:.2f}x` vs {others_s}"

    pa_c2 = get_workload_ms(results, "parse_audit", "c_o2")
    pb_c2 = get_workload_ms(results, "parallel_batch", "c_o2")
    c_clause = ""
    if pa_a2 and pb_a2 and pa_c2 and pb_c2 and pa_c2 > 0 and pb_c2 > 0:
        if pa_a2 >= pa_c2 and pb_a2 >= pb_c2:
            pcts = [((pa_a2 - pa_c2) / pa_c2) * 100.0, ((pb_a2 - pb_c2) / pb_c2) * 100.0]
            lo_p, hi_p = round(min(pcts)), round(max(pcts))
            pct_s = f"{lo_p}%" if lo_p == hi_p else f"{lo_p}\u2013{hi_p}%"
            c_clause = f", and trails `gcc -O2` by {pct_s} (`{pa_c2:.1f}` / `{pb_c2:.1f} ms`)"
        elif pa_c2 > pa_a2 and pb_c2 > pb_a2:
            c_clause = f", and beats `gcc -O2` (`{pa_c2:.1f}` / `{pb_c2:.1f} ms`)"
        else:
            c_clause = f" (`gcc -O2`: `{pa_c2:.1f}` / `{pb_c2:.1f} ms`)"

    if beats_parts and not other_parts:
        return (
            f"In pure steady-state runtime (compile time excluded) on the {corpus_phrase}, Alien `-O2` beats `rustc -O` by "
            f"{' and '.join(beats_parts)}{c_clause}{comp_clause}."
        )
    if beats_parts and other_parts:
        return (
            f"In pure steady-state runtime (compile time excluded) on the {corpus_phrase}, Alien `-O2` beats `rustc -O` by "
            f"{' and '.join(beats_parts)} and runs {' and '.join(other_parts)}{c_clause}{comp_clause}."
        )
    if other_parts:
        return (
            f"In pure steady-state runtime (compile time excluded) on the {corpus_phrase}, Alien `-O2` runs "
            f"{' and '.join(other_parts)}{c_clause}{comp_clause}."
        )

    fallback_parts: list[str] = []
    if pa_a2 is not None:
        fallback_parts.append(f"`parse-audit` in `{fmt_ms(pa_a2, 1)} ms`")
    if pb_a2 is not None:
        fallback_parts.append(f"`parallel-batch` in `{fmt_ms(pb_a2, 1)} ms`")
    if fallback_parts:
        return (
            f"In pure steady-state runtime (compile time excluded) on the {corpus_phrase}, Alien `-O2` runs "
            f"{' and '.join(fallback_parts)}{c_clause}{comp_clause}."
        )

    pa_a1 = get_workload_ms(results, "parse_audit", "alien_pure")
    pb_a1 = get_workload_ms(results, "parallel_batch", "alien_pure")
    a1_parts: list[str] = []
    if pa_a1 is not None:
        a1_parts.append(f"`parse-audit` in `{fmt_ms(pa_a1, 1)} ms`")
    if pb_a1 is not None:
        a1_parts.append(f"`parallel-batch` in `{fmt_ms(pb_a1, 1)} ms`")
    if a1_parts:
        return (
            f"In steady-state execution on the {corpus_phrase}, Alien `-O1` runs "
            f"{' and '.join(a1_parts)}{comp_clause}."
        )
    return f"Steady-state execution summary for the {corpus_phrase} is unavailable."


def build_steady_table(results: dict[str, Any]) -> str:
    py_ldd = get_compile_ldd(results, "python", "CPython")
    pa_kv = parse_out_kv(get_workload_out(results, "parse_audit"))
    pb_kv = parse_out_kv(get_workload_out(results, "parallel_batch"))
    pa_desc = (
        f"`{pa_kv['nodes']:,}` nodes" if "nodes" in pa_kv else "`5.40 MB` corpus"
    )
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

    def ratio_vs_rust(wkey: str) -> str:
        a2 = get_workload_ms(results, wkey, "alien_o2")
        ro = get_workload_ms(results, wkey, "rust_o")
        if a2 is None or ro is None or a2 <= 0:
            return "n/a"
        r = ro / a2
        return f"**{r:.2f}x**" if r > 1.0 else f"{r:.2f}x"

    lc_ss = get_workload_ms(results, "live_codegen", "alien_pure")
    lc_1s = get_workload_ms(results, "live_codegen", "alien_jit_1shot")
    lc_a1 = (
        f"**{lc_ss:,.2f} ms** *(1-shot {lc_1s:,.2f})*"
        if lc_ss is not None and lc_1s is not None
        else cell("live_codegen", "alien_pure", bold=True)
    )
    lc_ro = get_workload_ms(results, "live_codegen", "rust_o")
    if lc_ro is not None and lc_ss is not None and lc_ss > 0:
        lc_r = lc_ro / lc_ss
        lc_ratio = f"**{lc_r:.1f}x** *(JIT vs fork)*" if lc_r > 1.0 else f"{lc_r:.1f}x *(JIT vs fork)*"
    else:
        lc_ratio = "n/a"

    rows = [
        f"| Workload | **Alien `-O2`** | **Alien `-O1`** | C `-O2` | C `-O0` | Rust `-O` | Rust `-O0` | Python ({py_ldd}) | Alien vs Rust `-O` |",
        "|---|---:|---:|---:|---:|---:|---:|---:|---:|",
        f"| `parse-audit` ({pa_desc}) | {cell('parse_audit', 'alien_o2', True)} | {cell('parse_audit', 'alien_pure')} | {cell('parse_audit', 'c_o2')} | {cell('parse_audit', 'c_o0')} | {cell('parse_audit', 'rust_o')} | {cell('parse_audit', 'rust_o0')} | {cell('parse_audit', 'python')} | {ratio_vs_rust('parse_audit')} |",
        f"| `eval-symbolic` (`50k` TCO + HAMT) | {cell('eval_symbolic', 'alien_o2', True)} | {cell('eval_symbolic', 'alien_pure')} | {cell('eval_symbolic', 'c_o2')} | {cell('eval_symbolic', 'c_o0')} | {cell('eval_symbolic', 'rust_o')} | {cell('eval_symbolic', 'rust_o0')} | {cell('eval_symbolic', 'python')} | {ratio_vs_rust('eval_symbolic')} |",
        f"| `parallel-batch` ({pb_desc}) | {cell('parallel_batch', 'alien_o2', True)} | {cell('parallel_batch', 'alien_pure')} | {cell('parallel_batch', 'c_o2')} | {cell('parallel_batch', 'c_o0')} | {cell('parallel_batch', 'rust_o')} | {cell('parallel_batch', 'rust_o0')} | {cell('parallel_batch', 'python')} | {ratio_vs_rust('parallel_batch')} |",
        f"| `live-codegen` (`20` fns x `50k`)<sup>1</sup> | — | {lc_a1} | {cell('live_codegen', 'c_o2')} | {cell('live_codegen', 'c_o0')} | {cell('live_codegen', 'rust_o')} | {cell('live_codegen', 'rust_o0')} | {cell('live_codegen', 'python')} | {lc_ratio} |",
    ]

    # Exact parity outputs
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
        rows.append("Verified bit-for-bit identical stdout across all arms:")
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
    rs = surface.get("rust", {}) if isinstance(surface.get("rust"), dict) else {}
    cc = surface.get("c", {}) if isinstance(surface.get("c"), dict) else {}
    py = surface.get("python", {}) if isinstance(surface.get("python"), dict) else {}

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
    haz_rs = compute_static_hazards(rs)
    haz_c = compute_static_hazards(cc)
    haz_py = compute_static_hazards(py)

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
        "#### Static Verification-Surface Audit (`bench/mini_alien.*`)",
        "",
        "| Verification-Surface Metric | **Alien `--pure`** | Rust | C11 | Python |",
        "|---|---:|---:|---:|---:|",
        f"| Total LOC / Functions | {loc_fn(al, True)} | {loc_fn(rs)} | {loc_fn(cc)} | {loc_fn(py)} |",
        f"| Mutable globals | {fmt_opt_int(valid_nonneg_int(al.get('mutable_globals')), True)} | {fmt_opt_int(valid_nonneg_int(rs.get('mutable_globals')))} | {c_glob} | {fmt_opt_int(valid_nonneg_int(py.get('mutable_globals')))} |",
        f"| Mutating bindings / `RefCell` | {fmt_opt_int(valid_nonneg_int(al.get('mutating_assign_sites')), True)} | {rs_mut_cell} | {c_mut_cell} | {py_mut_cell} |",
        f"| Raw ptr derefs / `malloc`+`free` | {fmt_pair_int(al, 'raw_ptr_derefs', 'manual_alloc_free', True)} | {fmt_pair_int(rs, 'raw_ptr_derefs', 'manual_alloc_free')} | {fmt_pair_int(cc, 'raw_ptr_derefs', 'manual_alloc_free')} | {fmt_pair_int(py, 'raw_ptr_derefs', 'manual_alloc_free')} |",
        f"| `unsafe` blocks / FFI (`dlopen`) | {fmt_pair_int(al, 'unsafe_blocks', 'ffi_sites', True)} | {fmt_pair_int(rs, 'unsafe_blocks', 'ffi_sites')} | {c_unsafe_cell} | {fmt_pair_int(py, 'unsafe_blocks', 'ffi_sites')} |",
        f"| Signed `int64_t` overflow UB sites | {fmt_opt_int(valid_nonneg_int(al.get('int64_overflow_ub_sites')), True)} | {fmt_opt_int(valid_nonneg_int(rs.get('int64_overflow_ub_sites')))} | {fmt_opt_int(valid_nonneg_int(cc.get('int64_overflow_ub_sites')))} | {fmt_opt_int(valid_nonneg_int(py.get('int64_overflow_ub_sites')))} |",
        f"| Dynamic `exec`/`eval` | {fmt_opt_int(valid_nonneg_int(al.get('dynamic_exec_eval_sites')), True)} | {fmt_opt_int(valid_nonneg_int(rs.get('dynamic_exec_eval_sites')))} | {fmt_opt_int(valid_nonneg_int(cc.get('dynamic_exec_eval_sites')))} | {fmt_opt_int(valid_nonneg_int(py.get('dynamic_exec_eval_sites')))} |",
        f"| **Total counted hazards** | {fmt_opt_int(haz_al, True)} | {fmt_opt_int(haz_rs)} | {fmt_opt_int(haz_c)} | {fmt_opt_int(haz_py)} |",
        f"| Compiler pure enforcement | {fmt_bool_cell(al, 'compiler_enforced_pure', yes_s='**YES**', no_s='no')} | {fmt_bool_cell(rs, 'compiler_enforced_pure')} | {fmt_bool_cell(cc, 'compiler_enforced_pure')} | {fmt_bool_cell(py, 'compiler_enforced_pure')} |",
        f"| Direct 1-to-1 Lean 4 extraction | {ext_cell} | {fmt_bool_cell(rs, 'direct_lean4_extraction', no_s='no *(Charon/Aeneas)*')} | {fmt_bool_cell(cc, 'direct_lean4_extraction', no_s='no *(CompCert/VST)*')} | {fmt_bool_cell(py, 'direct_lean4_extraction')} |",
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

    # Row 1: Mechanical AST -> Lean 4 extraction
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

    # Row 2: Handwritten Lean 4 proof/model LOC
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

    # Row 3: Total Lean LOC
    al_tloc_cell = f"{al_tloc:,} LOC" if al_tloc is not None else "n/a"
    c_tloc_cell = f"{c_ploc:,} LOC" if c_ploc is not None else "n/a"
    tloc_ratio_cell = f"{c_ploc / al_tloc:.2f}x" if (c_ploc is not None and al_tloc and al_tloc > 0) else "n/a"

    # Row 4: Side-condition hypotheses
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

    # Row 5: Kernel result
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


def build_code_table(results: dict[str, Any]) -> str:
    py_ldd = get_compile_ldd(results, "python", "CPython")
    code = results.get("code", {})

    arm_specs = [
        ("alien_pure", "alien", "**Alien (`-O1`)**", True),
        ("alien_o2", "alien", "**Alien (`-O2`)**", True),
        ("python", "python", f"Python ({py_ldd})", False),
        ("c_o0", "c", "C11 (`gcc -O0`)", False),
        ("c_o2", "c", "C11 (`gcc -O2`)", False),
        ("rust_o0", "rust", "Rust (`rustc -O0`)", False),
        ("rust_o", "rust", "Rust (`rustc -O`)", False),
    ]

    rows = [
        "| Arm | Compile (med) | Compile (min) | Binary Size | Deps (`ldd`) | Source LOC | Source Bytes | Est. LLM Tokens |",
        "|---|---:|---:|---:|---|---:|---:|---:|",
    ]
    for arm_key, lang_key, label, is_bold in arm_specs:
        c_entry = results.get("compile", {}).get(arm_key)
        s_entry = code.get(lang_key, {})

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

        loc = valid_nonneg_int(s_entry.get("loc")) if isinstance(s_entry, dict) else None
        sbytes = valid_nonneg_int(s_entry.get("bytes")) if isinstance(s_entry, dict) else None
        toks = valid_nonneg_int(s_entry.get("est_llm_tokens")) if isinstance(s_entry, dict) else None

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

    # 1. Generate and validate all 5 SVGs
    assets_dir = root / "docs" / "assets"
    svg_outputs: dict[Path, str] = {
        assets_dir / "bench-compile-time.svg": build_svg_compile_time(results),
        assets_dir / "bench-steady-state.svg": build_svg_steady_state(results),
        assets_dir / "bench-edit-compile-run.svg": build_svg_edit_compile_run(results),
        assets_dir / "bench-verification.svg": build_svg_verification(verif),
        assets_dir / "bench-code-and-binary.svg": build_svg_code_and_binary(results),
    }
    for spath, svg_text in svg_outputs.items():
        validate_svg(svg_text, spath.name)

    # 2. Generate Markdown marker blocks
    blocks = {
        "HEADLINE_TABLE": build_headline_table(results, verif),
        "STEADY_SUMMARY": build_steady_summary(results),
        "STEADY_TABLE": build_steady_table(results),
        "VERIF_TABLE": build_verif_table(verif),
        "CODE_TABLE": build_code_table(results),
    }

    md_targets: dict[Path, tuple[str, ...]] = {
        root / "README.md": ("HEADLINE_TABLE", "STEADY_SUMMARY"),
        root / "docs" / "benchmarks.md": (
            "HEADLINE_TABLE",
            "STEADY_SUMMARY",
            "STEADY_TABLE",
            "VERIF_TABLE",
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
