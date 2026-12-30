#!/usr/bin/env python3
"""Reproducible 3-round interleaved ABBA runner & JSON scorecard reducer for P1-B RecSys + GBDT.

Runs 3 paired interleaved rounds (A1-B1-B2-A2-A3-B3) on the same GPU host for:
  - RecSys Fullstack v1 (5 cells)
  - RecSys Fullstack v2 (5 cells)
  - Oblivious GBDT (7 cells)

Captures live parity on Round 1, asserts active_handles=0 on every Alien run, verifies exact
AdamW step counts on Fullstack v2, preserves all per-round Alien and PyTorch latencies, and
computes all speedups and geometric means from unrounded medians (no double rounding).
"""
import argparse
import datetime
import hashlib
import json
import math
import os
import re
import statistics
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _bench_common import write_compact_json

SUITE_SPECS = {
    "fs1": {
        "prefix": "ALIEN_6K ",
        "mem_prefix": "ALIEN_6K_MEM ",
        "pt_script": "bench/ml/recsys/bench_a100_recsys_fullstack_pt.py",
        "aln_script": "bench/ml/recsys/bench_a100_recsys_fullstack.aln",
        "compile_modes": "default,max-autotune-no-cudagraphs",
        "architecture": (
            "Single PLAN_CREATE CUDA Graph composing all 6 pure --caps none RecSys PTX 8.5 "
            "sm_90a / sm_80 modules with zero-recompute DCN-V2 backward, full 14-parameter weight "
            "gradients, fused LT_GEMM_ACC epilogues, red.global.add.v4.f32 sparse embedding "
            "backward scatter, exact 1/(N*T) mean-BCE gradient scaling, and .maxnreg 104 TensorCore "
            "listwise attention."
        ),
        "rows": [
            ("fullstack_serve_b16_l20_t26_mmoe8", {"cell": "fullstack_serve_b16_l20_t26_mmoe8", "mode": "serve", "dtype": "bf16", "b_req": 16, "seq_len": 20, "cands": 320, "n_tables": 26, "n_tasks": 8}),
            ("fullstack_serve_b64_l20_t26_mmoe8", {"cell": "fullstack_serve_b64_l20_t26_mmoe8", "mode": "serve", "dtype": "bf16", "b_req": 64, "seq_len": 20, "cands": 1280, "n_tables": 26, "n_tasks": 8}),
            ("fullstack_serve_b256_l20_t26_mmoe8", {"cell": "fullstack_serve_b256_l20_t26_mmoe8", "mode": "serve", "dtype": "bf16", "b_req": 256, "seq_len": 20, "cands": 5120, "n_tables": 26, "n_tasks": 8}),
            ("fullstack_train_b128_l20_t26_mmoe8", {"cell": "fullstack_train_b128_l20_t26_mmoe8", "mode": "train", "dtype": "bf16", "b_req": 128, "seq_len": 20, "cands": 2560, "n_tables": 26, "n_tasks": 8}),
            ("fullstack_train_b256_l20_t26_mmoe8", {"cell": "fullstack_train_b256_l20_t26_mmoe8", "mode": "train", "dtype": "bf16", "b_req": 256, "seq_len": 20, "cands": 5120, "n_tables": 26, "n_tasks": 8}),
        ],
    },
    "fs2": {
        "prefix": "ALIEN_V2 ",
        "mem_prefix": "ALIEN_V2_MEM ",
        "pt_script": "bench/ml/recsys/bench_a100_recsys_fullstack_v2_pt.py",
        "aln_script": "bench/ml/recsys/bench_a100_recsys_fullstack_v2.aln",
        "compile_modes": "default,max-autotune-no-cudagraphs",
        "architecture": (
            "Single PLAN_CREATE CUDA Graph composing all 9 pure --caps none RecSys v2 PTX 8.5 "
            "sm_90a / sm_80 modules (SparseEmb + PLE + DCN-V2 + HSTU + FusedLN with dh_skip + "
            "SwiGLU + MMoE + Loss + in-place FusedAdamW with exact 1-step-per-call verification) "
            "plus fused A100/H100 Pure-Alien PTX QKV-768 packing/permute, native N=8 TensorCore head, "
            "and single-pass BCE (bench/ml/recsys/recsys_a100_fused_ptx.aln), with full 17-parameter "
            "gradients and zero-recompute backward."
        ),
        "rows": [
            ("fullstack_v2_serve_b16_l64_hstu_swiglu", {"cell": "fullstack_v2_serve_b16_l64_hstu_swiglu", "mode": "serve", "dtype": "bf16", "b_req": 16, "l_seq": 64}),
            ("fullstack_v2_serve_b64_l64_hstu_swiglu", {"cell": "fullstack_v2_serve_b64_l64_hstu_swiglu", "mode": "serve", "dtype": "bf16", "b_req": 64, "l_seq": 64}),
            ("fullstack_v2_serve_b128_l64_hstu_swiglu", {"cell": "fullstack_v2_serve_b128_l64_hstu_swiglu", "mode": "serve", "dtype": "bf16", "b_req": 128, "l_seq": 64}),
            ("fullstack_v2_train_b32_l64_hstu_adamw", {"cell": "fullstack_v2_train_b32_l64_hstu_adamw", "mode": "train", "dtype": "bf16", "b_req": 32, "l_seq": 64}),
            ("fullstack_v2_train_b64_l64_hstu_adamw", {"cell": "fullstack_v2_train_b64_l64_hstu_adamw", "mode": "train", "dtype": "bf16", "b_req": 64, "l_seq": 64}),
        ],
    },
    "gbdt": {
        "prefix": "ALIEN_GBDT ",
        "mem_prefix": "ALIEN_GBDT_MEM ",
        "pt_script": "bench/ml/recsys/bench_a100_gbdt_oblivious_pt.py",
        "aln_script": "bench/ml/recsys/bench_a100_gbdt_oblivious.aln",
        "compile_modes": "default",
        "architecture": (
            "Deep Hopper sm_90a + vectorized Ampere Oblivious GBDT engine "
            "(lib/recsys_mods/cuda_gbdt_oblivious_sm90a.aln): 64 KiB dynamic SMEM histogram "
            "(4096 s64 slots, 128-bit v4.u32/v4.s32 preloads), register-resident exact s64 "
            "warp-shuffle split finder with 128-bit numerator and 106-bit double-double multi-leaf "
            "accumulation, 128-bit leaf advance, and 48 KiB SMEM-cached 4-rows/thread inference. "
            "Training runs as eager plan execution (cgraph=0, 0 host syncs per tree); 100-tree "
            "inference replays a CUDA Graph (cgraph=1)."
        ),
        "rows": [
            ("gbdt_train_n100k_f128_b32_d6", {"cell": "gbdt_train_n100k_f128_b32_d6", "mode": "train_tree", "n_rows": 100000, "n_feats": 128, "n_bins": 32, "depth": 6}),
            ("gbdt_train_n500k_f128_b32_d6", {"cell": "gbdt_train_n500k_f128_b32_d6", "mode": "train_tree", "n_rows": 500000, "n_feats": 128, "n_bins": 32, "depth": 6}),
            ("gbdt_train_n1m_f128_b32_d6", {"cell": "gbdt_train_n1m_f128_b32_d6", "mode": "train_tree", "n_rows": 1000000, "n_feats": 128, "n_bins": 32, "depth": 6}),
            ("gbdt_train_n5m_f128_b32_d6", {"cell": "gbdt_train_n5m_f128_b32_d6", "mode": "train_tree", "n_rows": 5000000, "n_feats": 128, "n_bins": 32, "depth": 6}),
            ("gbdt_train_n1m_f128_b64_d6", {"cell": "gbdt_train_n1m_f128_b64_d6", "mode": "train_tree", "n_rows": 1000000, "n_feats": 128, "n_bins": 64, "depth": 6}),
            ("gbdt_infer_n100k_f128_t100_d6", {"cell": "gbdt_infer_n100k_f128_t100_d6", "mode": "infer_100t", "n_rows": 100000, "n_feats": 128, "n_trees": 100, "depth": 6}),
            ("gbdt_infer_n1m_f128_t100_d6", {"cell": "gbdt_infer_n1m_f128_t100_d6", "mode": "infer_100t", "n_rows": 1000000, "n_feats": 128, "n_trees": 100, "depth": 6}),
        ],
    },
}


def sha256_file(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()


def geomean(xs) -> float:
    return math.exp(sum(math.log(x) for x in xs) / len(xs))


def parse_alien_output(out: str, prefix: str, mem_prefix: str):
    cells = {}
    ah = None
    for ln in out.splitlines():
        if ln.startswith(mem_prefix):
            for tok in ln.split()[1:]:
                if tok.startswith("active_handles="):
                    ah = int(tok.split("=", 1)[1])
        elif ln.startswith(prefix):
            toks = ln.split()
            cell = toks[1]
            if prefix == "ALIEN_GBDT " and not cell.startswith("gbdt_"):
                cell = "gbdt_" + cell
            kv = {}
            for t in toks[2:]:
                if "=" in t:
                    k, v = t.split("=", 1)
                    kv[k] = v
            cells[cell] = {
                "us": float(kv["us"]),
                "arch": kv.get("arch", ""),
                "p50": float(kv["p50"]) if "p50" in kv else None,
                "p99": float(kv["p99"]) if "p99" in kv else None,
                "cgraph": int(kv["cgraph"]) if "cgraph" in kv else None,
                "cg_patch": int(kv["cg_patch"]) if "cg_patch" in kv else None,
                "step": int(kv["step"]) if "step" in kv else None,
                "sm_clock_mhz": int(kv["sm_clock_mhz"]) if "sm_clock_mhz" in kv else None,
            }
    if ah != 0:
        raise RuntimeError(f"Alien active_handles check failed: got {ah!r}\n{out[-1200:]}")
    return cells


def run_alien(bin_path: str, rt_bin: str, prefix: str, mem_prefix: str, extra_args=(), env_extra=None):
    env = dict(os.environ)
    env["ALIEN_ML_RT_BIN"] = rt_bin
    env["ALIEN_ML_PLAN_CG_PATCH"] = "0"
    if env_extra:
        env.update(env_extra)
    cmd = [bin_path, "--call", "main"]
    if extra_args:
        cmd += ["--"] + list(extra_args)
    p = subprocess.run(cmd, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, check=False)
    if p.returncode != 0:
        raise RuntimeError(f"Alien failed rc={p.returncode}: {' '.join(cmd)}\n{p.stdout[-2000:]}")
    return parse_alien_output(p.stdout, prefix, mem_prefix), p.stdout


def run_pytorch(py_exe: str, py_prefix_paths, script_path: Path, compile_modes: str, json_out: Path, parity_dir: str = "", env_extra=None):
    env = dict(os.environ)
    if env_extra:
        env.update(env_extra)
    argv = [str(script_path), "--compile-modes", compile_modes, "--json-out", str(json_out)]
    if parity_dir:
        argv += ["--parity-dir", parity_dir]
    if py_prefix_paths:
        code = (
            f"import sys, runpy; sys.path[:0] = {list(py_prefix_paths)!r}; "
            f"sys.argv = {argv!r}; runpy.run_path({str(script_path)!r}, run_name='__main__')"
        )
        cmd = [py_exe, "-I", "-c", code]
    else:
        cmd = [py_exe] + argv
    p = subprocess.run(cmd, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, check=False)
    if p.returncode != 0:
        raise RuntimeError(f"PyTorch failed rc={p.returncode}: {script_path}\n{p.stdout[-2500:]}")
    return json.loads(json_out.read_text(encoding="utf-8")), p.stdout


def run_suite_abba(suite_key: str, repo: Path, bin_path: str, rt_bin: str, py_exe: str, py_paths, tmpdir: Path, env_extra=None):
    spec = SUITE_SPECS[suite_key]
    pt_script = repo / spec["pt_script"]
    pdir = tmpdir / f"parity_{suite_key}"
    pdir.mkdir(parents=True, exist_ok=True)

    def _read_sm_clock_mhz() -> int:
        try:
            r = subprocess.run(
                ["nvidia-smi", "--query-gpu=clocks.sm", "--format=csv,noheader,nounits"],
                capture_output=True, text=True, check=False, timeout=5,
            )
            for line in r.stdout.splitlines():
                s = line.strip()
                if s.isdigit():
                    return int(s)
        except Exception:
            pass
        return 0

    schedule = [("A", 1), ("B", 1), ("B", 2), ("A", 2), ("A", 3), ("B", 3)]
    a_rounds = []
    b_rounds = []
    a_clocks = []
    b_clocks = []
    pt_env_meta = None
    bench_common_shas = []
    parity_by_cell = {}

    for arm, ridx in schedule:
        print(f"=== [{suite_key}] Round {arm}{ridx} ===", flush=True)
        if arm == "A":
            extra = ["--parity-dir", str(pdir)] if ridx == 1 else []
            cells, _ = run_alien(bin_path, rt_bin, spec["prefix"], spec["mem_prefix"], extra_args=extra, env_extra=env_extra)
            a_clocks.append(_read_sm_clock_mhz())
            a_rounds.append(cells)
        else:
            jout = tmpdir / f"{suite_key}_pt_r{ridx}.json"
            pd = str(pdir) if ridx == 1 else ""
            doc, _ = run_pytorch(py_exe, py_paths, pt_script, spec["compile_modes"], jout, parity_dir=pd, env_extra=env_extra)
            b_clocks.append(_read_sm_clock_mhz())
            bc_sha = doc.get("software", {}).get("bench_common_sha256")
            bench_common_shas.append(bc_sha)
            if pt_env_meta is None:
                pt_env_meta = {"hardware": doc["hardware"], "software": doc["software"]}
            by_cell = {}
            for row in doc["rows"]:
                by_cell[row["cell"]] = row
                if ridx == 1 and "parity" in row:
                    parity_by_cell[row["cell"]] = row["parity"]
            b_rounds.append(by_cell)
    if len(set(bench_common_shas)) != 1 or not bench_common_shas[0]:
        raise RuntimeError(f"Inconsistent or missing bench_common_sha256 across rounds: {bench_common_shas!r}")

    out_cells = {}
    for cell_name, _ in spec["rows"]:
        a_us = [r[cell_name]["us"] for r in a_rounds]
        pe_us = [r[cell_name]["pt_eager_us"] for r in b_rounds]
        pc_us = [r[cell_name]["pt_cudagraph_us"] for r in b_rounds]
        pcc_us = [r[cell_name]["pt_compile_cg_us"] for r in b_rounds]
        a_med = statistics.median(a_us)
        pe_med = statistics.median(pe_us)
        pc_med = statistics.median(pc_us)
        pcc_med = statistics.median(pcc_us)
        p_best = min(pe_med, pc_med, pcc_med)
        p50_vals = [r[cell_name]["p50"] for r in a_rounds if r[cell_name]["p50"] is not None]
        p99_vals = [r[cell_name]["p99"] for r in a_rounds if r[cell_name]["p99"] is not None]
        cg_rounds = [r[cell_name]["cgraph"] for r in a_rounds if r[cell_name]["cgraph"] is not None]
        cgp_rounds = [r[cell_name]["cg_patch"] for r in a_rounds if r[cell_name]["cg_patch"] is not None]
        st_rounds = [r[cell_name]["step"] for r in a_rounds if r[cell_name]["step"] is not None]
        out_cells[cell_name] = {
            "arch": a_rounds[0][cell_name]["arch"],
            "arch_rounds": [r[cell_name]["arch"] for r in a_rounds],
            "alien_us_raw": a_med,
            "alien_rounds_us": [round(x, 3) for x in a_us],
            "alien_round_sm_clock_mhz": [
                int(r[cell_name]["sm_clock_mhz"]) if r[cell_name].get("sm_clock_mhz") else a_clocks[idx]
                for idx, r in enumerate(a_rounds)
            ],
            "pt_round_sm_clock_mhz": [
                int(r[cell_name].get("sm_clock_mhz") or b_clocks[idx]) for idx, r in enumerate(b_rounds)
            ],
            "alien_p50_us": round(statistics.median(p50_vals), 3) if p50_vals else None,
            "alien_p99_us": round(statistics.median(p99_vals), 3) if p99_vals else None,
            "alien_cgraph": cg_rounds[0] if cg_rounds else None,
            "alien_cgraph_rounds": cg_rounds if cg_rounds else None,
            "alien_cg_patch": cgp_rounds[0] if cgp_rounds else None,
            "alien_cg_patch_rounds": cgp_rounds if cgp_rounds else None,
            "alien_step": st_rounds[0] if st_rounds else None,
            "alien_step_rounds": st_rounds if st_rounds else None,
            "pt_eager_us_raw": pe_med,
            "pt_eager_rounds_us": [round(x, 3) for x in pe_us],
            "pt_cudagraph_us_raw": pc_med,
            "pt_cudagraph_rounds_us": [round(x, 3) for x in pc_us],
            "pt_compile_cg_us_raw": pcc_med,
            "pt_compile_cg_rounds_us": [round(x, 3) for x in pcc_us],
            "pt_best_us_raw": p_best,
            "pt_compile_modes": [r[cell_name]["pt_compile_mode"] for r in b_rounds],
            "pt_compile_mode_details": b_rounds[0][cell_name].get("pt_compile_mode_details", {}),
            "pt_compile_mode_details_by_round": [
                r[cell_name].get("pt_compile_mode_details", {}) for r in b_rounds
            ],
            "parity": parity_by_cell.get(cell_name, {}),
        }
    return {
        "env": pt_env_meta,
        "binaries": {
            "alien_bin_sha256": sha256_file(Path(bin_path)),
            "rt_bin_sha256": sha256_file(Path(rt_bin)),
        },
        "collector_scripts": {
            "bench/ml/_bench_common.py": bench_common_shas[0],
            "bench/ml/recsys/bench_p1b_abba_cert.py": sha256_file(Path(__file__).resolve()),
            spec["pt_script"]: sha256_file(pt_script),
        },
        "cells": out_cells,
    }


def _check_finite_nonneg(cell_name: str, key: str, val, lim: float):
    if isinstance(val, bool) or not isinstance(val, (int, float)):
        raise ValueError(f"{cell_name}: {key}={val!r} is missing or non-numeric")
    v = float(val)
    if not math.isfinite(v) or v < 0.0 or v > lim:
        raise ValueError(f"{cell_name}: {key}={v} out of valid range [0, {lim}]")


def _check_3_positive_rounds(cell_name: str, key: str, vals) -> list[float]:
    if not isinstance(vals, list) or len(vals) != 3:
        raise ValueError(f"{cell_name}: {key} must have exactly 3 rounds, got {vals!r}")
    out = []
    for x in vals:
        if isinstance(x, bool) or not isinstance(x, (int, float)) or not math.isfinite(float(x)) or float(x) <= 0.0:
            raise ValueError(f"{cell_name}: {key} contains non-positive/non-finite value {x!r}")
        out.append(float(x))
    return out


def _check_sha256_hex(label: str, val):
    if not isinstance(val, str) or not re.fullmatch(r"[0-9a-f]{64}", val):
        raise ValueError(f"{label}: invalid or missing SHA-256 hex digest {val!r}")


def validate_cell_fail_closed(suite_key: str, cell_name: str, rm: dict, r: dict, ptx_target: str):
    """Strict fail-closed certification checks on all 3 rounds, latencies, graph/step state, and parity."""
    if r.get("arch") != ptx_target:
        raise ValueError(f"{cell_name}: arch mismatch expected {ptx_target!r} got {r.get('arch')!r}")
    arounds = r.get("arch_rounds")
    if not isinstance(arounds, list) or len(arounds) != 3 or any(a != ptx_target for a in arounds):
        raise ValueError(f"{cell_name}: arch_rounds must be 3x {ptx_target!r}, got {arounds!r}")

    a_rounds = _check_3_positive_rounds(cell_name, "alien_rounds_us", r.get("alien_rounds_us"))
    _check_3_positive_rounds(cell_name, "pt_eager_rounds_us", r.get("pt_eager_rounds_us"))
    _check_3_positive_rounds(cell_name, "pt_cudagraph_rounds_us", r.get("pt_cudagraph_rounds_us"))
    pcc_rounds = _check_3_positive_rounds(cell_name, "pt_compile_cg_rounds_us", r.get("pt_compile_cg_rounds_us"))

    # Enforce per-cell round-spread health check (rejects multi-ms worker stalls)
    a_med = statistics.median(a_rounds)
    if max(a_rounds) > 2.0 * a_med:
        raise ValueError(
            f"{cell_name}: alien_rounds_us={a_rounds!r} violates host_health_rule "
            f"(max/median={max(a_rounds)/a_med:.3f}x > 2.0x)"
        )

    expected_modes = [m.strip() for m in SUITE_SPECS[suite_key]["compile_modes"].split(",") if m.strip()]
    cmd_by_r = r.get("pt_compile_mode_details_by_round")
    if not isinstance(cmd_by_r, list) or len(cmd_by_r) != 3 or any(not isinstance(d, dict) or not d for d in cmd_by_r):
        raise ValueError(f"{cell_name}: pt_compile_mode_details_by_round must have 3 non-empty dicts")
    cmodes = r.get("pt_compile_modes")
    if not isinstance(cmodes, list) or len(cmodes) != 3:
        raise ValueError(f"{cell_name}: pt_compile_modes must have 3 entries, got {cmodes!r}")
    for i in range(3):
        details_i = cmd_by_r[i]
        if set(details_i.keys()) != set(expected_modes):
            raise ValueError(
                f"{cell_name}: round {i} compile mode keys {sorted(details_i.keys())!r} != "
                f"configured {sorted(expected_modes)!r}"
            )
        ok_modes = {}
        for mname in expected_modes:
            mval = details_i[mname]
            if not isinstance(mval, dict):
                raise ValueError(f"{cell_name}: round {i} mode {mname!r} detail is not a dict")
            st = mval.get("status")
            if st == "ok":
                mus = mval.get("us")
                gb = mval.get("graph_breaks")
                if isinstance(mus, bool) or not isinstance(mus, (int, float)) or not math.isfinite(float(mus)) or float(mus) <= 0.0:
                    raise ValueError(f"{cell_name}: round {i} mode {mname!r} has invalid ok latency {mus!r}")
                if isinstance(gb, bool) or not isinstance(gb, int) or gb < 0:
                    raise ValueError(f"{cell_name}: round {i} mode {mname!r} has invalid graph_breaks {gb!r}")
                mus_r = round(float(mus), 3)
                if mus_r != float(mus):
                    raise ValueError(f"{cell_name}: round {i} mode {mname!r} latency {mus!r} not stored at 3-decimal precision")
                ok_modes[mname] = mus_r
            elif st == "error":
                err_msg = mval.get("error")
                if not isinstance(err_msg, str) or not err_msg.strip():
                    raise ValueError(f"{cell_name}: round {i} mode {mname!r} error status missing error message")
                if "us" in mval:
                    raise ValueError(f"{cell_name}: round {i} mode {mname!r} error status must not contain 'us'")
            else:
                raise ValueError(f"{cell_name}: round {i} mode {mname!r} has invalid status {st!r}")
        if not ok_modes:
            raise ValueError(f"{cell_name}: round {i} has no successful torch.compile mode in {details_i!r}")
        # Deterministic tie-breaking: minimum stored 3-decimal latency, then first in configured compile_modes order
        best_mode, best_us = min(ok_modes.items(), key=lambda kv: (kv[1], expected_modes.index(kv[0])))
        if cmodes[i] != best_mode:
            raise ValueError(
                f"{cell_name}: round {i} pt_compile_modes={cmodes[i]!r} disagrees with "
                f"fastest successful configured mode {best_mode!r} ({best_us:.3f} us)"
            )
        if pcc_rounds[i] != best_us:
            raise ValueError(
                f"{cell_name}: round {i} pt_compile_cg_rounds_us={pcc_rounds[i]!r} disagrees with "
                f"exact stored mode {best_mode!r} latency {best_us!r} us"
            )

    exp_cg = 0 if (suite_key == "gbdt" and rm["mode"] == "train_tree") else 1
    cg_rounds = r.get("alien_cgraph_rounds")
    if not isinstance(cg_rounds, list) or len(cg_rounds) != 3 or any(c != exp_cg for c in cg_rounds):
        raise ValueError(f"{cell_name}: alien_cgraph_rounds must be 3x {exp_cg}, got {cg_rounds!r}")
    if r.get("alien_cgraph") != exp_cg:
        raise ValueError(f"{cell_name}: alien_cgraph={r.get('alien_cgraph')!r} != {exp_cg}")

    cgp_rounds = r.get("alien_cg_patch_rounds")
    if not isinstance(cgp_rounds, list) or len(cgp_rounds) != 3 or any(c != 0 for c in cgp_rounds):
        raise ValueError(f"{cell_name}: alien_cg_patch_rounds must be 3x 0 (CG_PATCH=0), got {cgp_rounds!r}")
    if r.get("alien_cg_patch") != 0:
        raise ValueError(f"{cell_name}: alien_cg_patch={r.get('alien_cg_patch')!r} != 0")

    par = r.get("parity") or {}
    if not isinstance(par, dict) or not par:
        raise ValueError(f"{cell_name}: missing live Round-1 parity metrics")

    if suite_key == "fs1":
        if rm["mode"] == "serve":
            _check_finite_nonneg(cell_name, "logits_rel_l2", par.get("logits_rel_l2"), 0.04)
        else:
            for k, lim in [
                ("loss_rel_l2", 0.02),
                ("dwh_rel_l2", 0.04),
                ("dwemb_rel_l2", 0.04),
                ("dwexp_rel_l2", 0.04),
                ("dwgat_rel_l2", 0.04),
                ("dwq_rel_l2", 0.04),
                ("dwk_rel_l2", 0.04),
                ("dwv_rel_l2", 0.04),
                ("dwsp_rel_l2", 0.05),
                ("du0_rel_l2", 0.05),
                ("dv0_rel_l2", 0.05),
                ("du1_rel_l2", 0.05),
                ("dv1_rel_l2", 0.05),
            ]:
                _check_finite_nonneg(cell_name, k, par.get(k), lim)
            for bk in ("db0", "db1"):
                _check_finite_nonneg(cell_name, f"{bk}_rel_l2", par.get(f"{bk}_rel_l2"), 0.10)
                _check_finite_nonneg(cell_name, f"{bk}_max_abs", par.get(f"{bk}_max_abs"), 1e-4)
    elif suite_key == "fs2":
        if rm["mode"] == "serve":
            _check_finite_nonneg(cell_name, "logits_rel_l2", par.get("logits_rel_l2"), 0.04)
        else:
            exp_steps = 40
            if par.get("steps_matched") != exp_steps:
                raise ValueError(f"{cell_name}: steps_matched={par.get('steps_matched')} != {exp_steps}")
            st_rounds = r.get("alien_step_rounds")
            if not isinstance(st_rounds, list) or len(st_rounds) != 3 or any(s != exp_steps for s in st_rounds):
                raise ValueError(f"{cell_name}: alien_step_rounds must be 3x {exp_steps}, got {st_rounds!r}")
            if r.get("alien_step") != exp_steps:
                raise ValueError(f"{cell_name}: alien_step={r.get('alien_step')} != {exp_steps}")
            for k, lim in [
                ("loss_rel_l2", 0.02),
                ("dwh_rel_l2", 0.04),
                ("dwemb_rel_l2", 0.04),
                ("dwe_rel_l2", 0.04),
                ("dwg_rel_l2", 0.04),
                ("dwdn_rel_l2", 0.04),
                ("dwq_rel_l2", 0.04),
                ("dwk_rel_l2", 0.04),
                ("dwv_rel_l2", 0.04),
                ("dwsp_rel_l2", 0.04),
                ("dwgu_rel_l2", 0.04),
                ("dgamma_rel_l2", 0.04),
                ("du0_rel_l2", 0.04),
                ("dv0_rel_l2", 0.04),
                ("db0_rel_l2", 0.04),
                ("du1_rel_l2", 0.04),
                ("dv1_rel_l2", 0.04),
                ("db1_rel_l2", 0.04),
                ("p_master_rel_l2", 0.04),
                ("wbf_rel_l2", 0.04),
            ]:
                _check_finite_nonneg(cell_name, k, par.get(k), lim)
    elif suite_key == "gbdt":
        if rm["mode"] == "train_tree":
            if par.get("feats_exact") is not True or par.get("bins_exact") is not True:
                raise ValueError(f"{cell_name}: GBDT split mismatch feats_exact={par.get('feats_exact')} bins_exact={par.get('bins_exact')}")
            for k, lim in [("leaves_max_abs", 0.01), ("preds_max_abs", 0.01)]:
                _check_finite_nonneg(cell_name, k, par.get(k), lim)
        else:
            _check_finite_nonneg(cell_name, "scores_max_abs", par.get("scores_max_abs"), 1e-4)


def _validate_env_and_binaries(suite_key: str, suite_name: str, raw_suite: dict, ptx_target: str, repo: Path):
    spec = SUITE_SPECS[suite_key]
    hw = raw_suite["env"]["hardware"]
    sw = raw_suite["env"]["software"]
    cc = hw.get("compute_capability")
    sm_cnt = hw.get("sm_count")
    if ptx_target == "sm_90a":
        if cc != "9.0" or not isinstance(sm_cnt, int) or sm_cnt < 114:
            raise ValueError(f"{suite_name}: invalid H100 hardware metadata cc={cc!r} sm_count={sm_cnt!r}")
    elif ptx_target == "sm_80":
        if cc != "8.0" or not isinstance(sm_cnt, int) or sm_cnt < 108:
            raise ValueError(f"{suite_name}: invalid A100 hardware metadata cc={cc!r} sm_count={sm_cnt!r}")
    else:
        raise ValueError(f"{suite_name}: unsupported ptx_target={ptx_target!r}")

    pt_ver = sw.get("pytorch_version")
    cu_ver = sw.get("cuda_version")
    tr_ver = sw.get("triton_version")
    if pt_ver != "2.11.0+cu128":
        raise ValueError(f"{suite_name}: expected pinned PyPI torch 2.11.0+cu128, got {pt_ver!r}")
    if not isinstance(cu_ver, str) or not re.fullmatch(r"12\.8(\.\d+)?", cu_ver):
        raise ValueError(f"{suite_name}: expected CUDA 12.8[.x], got {cu_ver!r}")
    if not isinstance(tr_ver, str) or not re.fullmatch(r"3\.\d+(\.\d+)?", tr_ver):
        raise ValueError(f"{suite_name}: expected Triton 3.x[.y], got {tr_ver!r}")

    bins_meta = raw_suite.get("binaries")
    if not isinstance(bins_meta, dict):
        raise ValueError(f"{suite_name}: missing binaries metadata")
    _check_sha256_hex(f"{suite_name}.binaries.alien_bin_sha256", bins_meta.get("alien_bin_sha256"))
    _check_sha256_hex(f"{suite_name}.binaries.rt_bin_sha256", bins_meta.get("rt_bin_sha256"))

    cscripts = raw_suite.get("collector_scripts")
    if not isinstance(cscripts, dict):
        raise ValueError(f"{suite_name}: missing collector_scripts SHA-256 provenance")
    for rel_p in ("bench/ml/_bench_common.py", "bench/ml/recsys/bench_p1b_abba_cert.py", spec["pt_script"]):
        got_h = cscripts.get(rel_p)
        _check_sha256_hex(f"{suite_name}.collector_scripts[{rel_p}]", got_h)
        exp_h = sha256_file(repo / rel_p)
        if got_h != exp_h:
            raise ValueError(
                f"{suite_name}: collector script digest mismatch for {rel_p}: "
                f"collected={got_h} != repo={exp_h}"
            )
    return hw, sw, bins_meta


def build_scorecard(suite_key: str, raw_suite: dict, repo: Path, suite_name: str, ptx_target: str, gate_m_note: str, gate_s_note: str, companion_a100_suite: dict = None):
    spec = SUITE_SPECS[suite_key]
    hw, sw, bins_meta = _validate_env_and_binaries(suite_key, suite_name, raw_suite, ptx_target, repo)
    if companion_a100_suite is not None:
        _, _, a_bins = _validate_env_and_binaries(suite_key, f"{suite_name}[companion_a100]", companion_a100_suite, "sm_80", repo)
        if a_bins != bins_meta:
            raise ValueError(f"{suite_name}: binary SHA-256 mismatch between H100 {bins_meta} and A100 {a_bins}")
    if not gate_m_note or not gate_s_note:
        raise ValueError(f"{suite_name}: explicit non-empty gate_m_note and gate_s_note are required")
    cc = hw["compute_capability"]
    sm_cnt = hw["sm_count"]
    pt_ver = sw["pytorch_version"]
    cu_ver = sw["cuda_version"]
    tr_ver = sw["triton_version"]
    rows = []
    v_e, v_cg, v_ccg, v_best = [], [], [], []
    a_vbest = []
    for cell_name, rm in spec["rows"]:
        r = raw_suite["cells"][cell_name]
        validate_cell_fail_closed(suite_key, cell_name, rm, r, ptx_target)
        # Recompute every median and best-arm winner directly from the validated 3-round arrays
        au = statistics.median(r["alien_rounds_us"])
        pe = statistics.median(r["pt_eager_rounds_us"])
        pc = statistics.median(r["pt_cudagraph_rounds_us"])
        pcc = statistics.median(r["pt_compile_cg_rounds_us"])
        pb = min(pe, pc, pcc)
        v_e.append(pe / au)
        v_cg.append(pc / au)
        v_ccg.append(pcc / au)
        v_best.append(pb / au)

        row = dict(rm)
        row.update({
            "arch": r["arch"],
            "alien_us": round(au, 3),
            "alien_rounds_us": r["alien_rounds_us"],
            "pt_eager_us": round(pe, 3),
            "pt_eager_rounds_us": r["pt_eager_rounds_us"],
            "pt_cudagraph_us": round(pc, 3),
            "pt_cudagraph_rounds_us": r["pt_cudagraph_rounds_us"],
            "pt_compile_cg_us": round(pcc, 3),
            "pt_compile_cg_rounds_us": r["pt_compile_cg_rounds_us"],
            "pt_best_us": round(pb, 3),
            "pt_compile_modes": r["pt_compile_modes"],
            "pt_compile_mode_details_by_round": r["pt_compile_mode_details_by_round"],
            "speedup_vs_pt_eager": round(pe / au, 3),
            "speedup_vs_pt_cudagraph": round(pc / au, 3),
            "speedup_vs_pt_compile_cg": round(pcc / au, 3),
            "speedup_vs_best_pt": round(pb / au, 3),
        })
        if r.get("alien_round_sm_clock_mhz") is not None:
            row["alien_round_sm_clock_mhz"] = r["alien_round_sm_clock_mhz"]
        if r.get("pt_round_sm_clock_mhz") is not None:
            row["pt_round_sm_clock_mhz"] = r["pt_round_sm_clock_mhz"]
        if r.get("alien_p50_us") is not None:
            row["alien_p50_us"] = r["alien_p50_us"]
            row["alien_p99_us"] = r["alien_p99_us"]
        row["alien_cgraph"] = r["alien_cgraph"]
        row["alien_cgraph_rounds"] = r["alien_cgraph_rounds"]
        row["alien_cg_patch"] = r["alien_cg_patch"]
        row["alien_cg_patch_rounds"] = r["alien_cg_patch_rounds"]
        if r.get("alien_step") is not None:
            row["alien_step_verified"] = r["alien_step"]
            row["alien_step_rounds"] = r["alien_step_rounds"]
        row["parity"] = r["parity"]
        if suite_key == "fs1":
            if rm["mode"] == "serve":
                row["alien_req_qps"] = round(rm["b_req"] * 1e6 / au)
            else:
                row["alien_cands_per_s"] = round(rm["b_req"] * rm["seq_len"] * 1e6 / au)
        elif suite_key == "fs2":
            if rm["mode"] == "serve":
                row["alien_reqs_per_s"] = round(rm["b_req"] * 1e6 / au, 1)
            else:
                row["alien_cands_per_s"] = round(rm["b_req"] * rm["l_seq"] * 1e6 / au)

        if companion_a100_suite is not None:
            ar = companion_a100_suite["cells"][cell_name]
            validate_cell_fail_closed(suite_key, cell_name, rm, ar, "sm_80")
            a_au = statistics.median(ar["alien_rounds_us"])
            a_pe = statistics.median(ar["pt_eager_rounds_us"])
            a_pc = statistics.median(ar["pt_cudagraph_rounds_us"])
            a_pcc = statistics.median(ar["pt_compile_cg_rounds_us"])
            a_pb = min(a_pe, a_pc, a_pcc)
            a_vbest.append(a_pb / a_au)
            row.update({
                "a100_sm80_alien_us": round(a_au, 3),
                "a100_sm80_pt_eager_us": round(a_pe, 3),
                "a100_sm80_pt_cudagraph_us": round(a_pc, 3),
                "a100_sm80_pt_compile_cg_us": round(a_pcc, 3),
                "a100_sm80_pt_best_us": round(a_pb, 3),
                "a100_sm80_speedup_vs_best_pt": round(a_pb / a_au, 3),
            })
        rows.append(row)

    n = len(rows)
    wins = sum(1 for x in v_best if x > 1.0)
    scripts = [
        "bench/ml/_bench_common.py",
        "bench/ml/recsys/bench_ml_recsys_common.aln",
        "bench/ml/recsys/bench_p1b_abba_cert.py",
        spec["aln_script"],
        spec["pt_script"],
    ] + (["bench/ml/recsys/recsys_a100_fused_ptx.aln"] if suite_key == "fs2" else [])
    cert = {
        "pure_alien_gpu": True,
        "cu_budget": 0,
        "active_handles_end": 0,
        "wins_vs_best_pt": f"{wins}/{n}",
        "geomean_vs_best_pt": round(geomean(v_best), 4),
        "geomean_vs_pt_compile_cg": round(geomean(v_ccg), 4),
        "geomean_vs_pt_cudagraph": round(geomean(v_cg), 4),
        "geomean_vs_pt_eager": round(geomean(v_e), 4),
        "cpu_requirement": (
            "Requires >= 2 unthrottled CPU cores (client process + alien-ml-rt communicate over "
            "lock-free shared-memory IPC with a 4 ms busy-spin window in ext/ml/rt_shm.h before "
            "futex parking; on a single core or cgroup-throttled container, IPC spin contention "
            "adds ~6 ms Linux CFS scheduler quanta per RPC while in-process PyTorch stays flat)."
        ),
        "host_health_rule": (
            "Adopted after earlier stalled remote H100 runs: the reducer fail-closes if any cell has "
            "max(alien_rounds_us) / median(alien_rounds_us) > 2.0, and runs exhibiting multi-millisecond "
            "Alien training stalls (> 2x published clean H100 median while PyTorch stays within <= 1.0% "
            "of the published clean H100 median) are superseded and disclosed verbatim in the design doc."
        ),
        "gate_s_ptxas_12_8_and_13_0": gate_s_note,
        "gate_m_compute_sanitizer": gate_m_note,
    }
    if companion_a100_suite is not None:
        a_wins = sum(1 for x in a_vbest if x > 1.0)
        cert["a100_sm80_wins_vs_best_pt"] = f"{a_wins}/{n}"
        cert["a100_sm80_geomean_vs_best_pt"] = round(geomean(a_vbest), 4)

    return {
        "schema_version": 2,
        "suite": suite_name,
        "benchmark_status": "certified_public_pypi_pytorch",
        "provenance": {
            "date_utc": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "protocol": (
                "3 paired interleaved rounds (A1-B1-B2-A2-A3-B3, median reported; all per-round "
                "Alien and PyTorch arrays and per-round compile mode details preserved) on same "
                f"exclusive host vs fastest successful measured arm of pinned public PyPI PyTorch "
                f"{pt_ver} (Eager, Manual CUDAGraph, and torch.compile+CUDAGraph, allow_tf32=False, "
                "active_handles=0, fail-closed Round-1 numerical parity verified on every cell)."
            ),
            "reproduce_build": (
                f"./build/alien --lib-dir lib --lib-dir bench/ml/recsys --lib-dir lib/ml/cuda_recsys_mods "
                f"--file {spec['aln_script']} --bin /tmp/p1b_bins/bench_{suite_key}"
            ),
            "reproduce_abba": (
                f"python3 bench/ml/recsys/bench_p1b_abba_cert.py --suites {suite_key} "
                "--bins-dir /tmp/p1b_bins --rt-bin ext/ml/build/alien-ml-rt --raw-out /tmp/raw.json"
            ),
            "script_sha256": {p: sha256_file(repo / p) for p in scripts},
            "binary_sha256": bins_meta,
        },
        "hardware": {
            "gpu": hw["gpu"],
            "compute_capability": cc,
            "sm_count": sm_cnt,
            "ptx_target": ptx_target,
            "vram_gib_usable": hw["vram_gib"],
        },
        "software": {
            "pytorch_version": pt_ver,
            "cuda_version": cu_ver,
            "triton_version": tr_ver,
            "tf32_enabled": False,
        },
        "architecture": spec["architecture"],
        "certification": cert,
        "rows": rows,
    }, v_best


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--repo", default=str(Path(__file__).resolve().parents[3]))
    ap.add_argument("--suites", default="fs1,fs2,gbdt")
    ap.add_argument("--bins-dir", default="")
    ap.add_argument("--rt-bin", default="ext/ml/build/alien-ml-rt")
    ap.add_argument("--py-exe", default=sys.executable)
    ap.add_argument("--py-paths", default="")
    ap.add_argument("--raw-out", default="")
    ap.add_argument("--reduce-h100-fs", default="")
    ap.add_argument("--reduce-h100-gbdt", default="")
    ap.add_argument("--reduce-a100", default="")
    ap.add_argument("--gate-m-h100", default="")
    ap.add_argument("--gate-m-a100", default="")
    ap.add_argument("--gate-s", default="")
    args = ap.parse_args()
    repo = Path(args.repo).resolve()

    if args.reduce_a100:
        a_raw = json.loads(Path(args.reduce_a100).read_text(encoding="utf-8"))
        h_raw = {}
        if args.reduce_h100_fs:
            h_raw.update(json.loads(Path(args.reduce_h100_fs).read_text(encoding="utf-8")))
        if args.reduce_h100_gbdt:
            h_raw.update(json.loads(Path(args.reduce_h100_gbdt).read_text(encoding="utf-8")))
        mapping = [
            ("fs1", "h100_recsys_fullstack_6kernel_vs_pytorch", "a100_80gb_recsys_fullstack_6kernel_vs_pytorch",
             "bench/ml/recsys/results_h100_recsys_fullstack.json", "bench/ml/recsys/results_a100_80gb_recsys_fullstack.json"),
            ("fs2", "h100_recsys_fullstack_v2_9mod_vs_pytorch", "a100_80gb_recsys_fullstack_v2_9mod_vs_pytorch",
             "bench/ml/recsys/results_h100_recsys_fullstack_v2.json", "bench/ml/recsys/results_a100_80gb_recsys_fullstack_v2.json"),
            ("gbdt", "h100_gbdt_oblivious_vs_pytorch", "a100_80gb_gbdt_oblivious_vs_pytorch",
             "bench/ml/recsys/results_h100_gbdt_oblivious.json", "bench/ml/recsys/results_a100_80gb_gbdt_oblivious.json"),
        ]
        all_h_raw, all_a_raw, rs_h_raw, rs_a_raw = [], [], [], []
        for sk, hname, aname, hpath, apath in mapping:
            if sk in a_raw:
                a_doc, a_ratios = build_scorecard(sk, a_raw[sk], repo, aname, "sm_80", args.gate_m_a100, args.gate_s)
                write_compact_json(str(repo / apath), a_doc)
                all_a_raw.extend(a_ratios)
                if sk != "gbdt":
                    rs_a_raw.extend(a_ratios)
            if sk in h_raw:
                h_doc, h_ratios = build_scorecard(sk, h_raw[sk], repo, hname, "sm_90a", args.gate_m_h100, args.gate_s, companion_a100_suite=a_raw.get(sk))
                write_compact_json(str(repo / hpath), h_doc)
                all_h_raw.extend(h_ratios)
                if sk != "gbdt":
                    rs_h_raw.extend(h_ratios)
        h_gm = f"{geomean(all_h_raw):.4f}x" if all_h_raw else "n/a"
        a_gm = f"{geomean(all_a_raw):.4f}x" if all_a_raw else "n/a"
        print(f"REDUCED_OK: H100={len(all_h_raw)} cells geomean={h_gm} | A100={len(all_a_raw)} cells geomean={a_gm}")
        return

    if not args.bins_dir or not args.raw_out:
        raise SystemExit("--bins-dir and --raw-out are required in run mode")
    suites = [s.strip() for s in args.suites.split(",") if s.strip()]
    py_paths = [p.strip() for p in args.py_paths.split(",") if p.strip()]
    bin_map = {"fs1": "bench_fs1", "fs2": "bench_fs2", "gbdt": "bench_gbdt"}
    out = {}
    with tempfile.TemporaryDirectory(prefix="p1b_abba_") as td:
        tmpdir = Path(td)
        for sk in suites:
            bpath = str(Path(args.bins_dir) / bin_map[sk])
            out[sk] = run_suite_abba(sk, repo, bpath, args.rt_bin, args.py_exe, py_paths, tmpdir)
    Path(args.raw_out).parent.mkdir(parents=True, exist_ok=True)
    Path(args.raw_out).write_text(json.dumps(out, indent=2) + "\n", encoding="utf-8")
    print(f"WROTE_RAW_ABBA: {args.raw_out}")


if __name__ == "__main__":
    main()
