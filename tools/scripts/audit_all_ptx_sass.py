#!/usr/bin/env python3
"""Complete PTX/SASS Register, Spill, Occupancy & Hazard Auditor for Alien-ML.

Extracts every built-in PTX module across ext/ml/ (both static arrays and
dynamically emitted paged-attention and quantized KV decode variants), assembles each with
ptxas -arch=sm_80 -v and ptxas -arch=sm_90 -v, computes theoretical A100
(SM 8.0) SM occupancy, and scans PTX bodies for:
  - spill stores / spill loads > 0
  - stack frame > 0
  - registers > 64 (low SM 8.0 occupancy < 50%)
  - scalar global loads/stores where v4 vectorization may be possible
  - 32-bit mul.lo/mad.lo/shl.b32 address arithmetic that can overflow >4GiB/>8GiB tensors
"""

import argparse
from concurrent.futures import ThreadPoolExecutor
import json
import math
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path


def find_cc():
    """Return the first executable C compiler (gcc or cc) in PATH, else None."""
    return shutil.which("gcc") or shutil.which("cc")


def find_ptxas(explicit=None):
    """Return the first executable ptxas from --ptxas, $PTXAS, PATH or the standard CUDA prefixes, else None.

    An explicit --ptxas that is not an executable file is an error, never a silent fallback to another version."""
    if explicit is not None:
        if os.path.isfile(explicit) and os.access(explicit, os.X_OK):
            return explicit
        raise SystemExit(f"--ptxas {explicit!r} is not an executable file")
    candidates = [
        os.environ.get("PTXAS"),
        shutil.which("ptxas"),
        "/usr/local/cuda-12.8/bin/ptxas",
        "/usr/local/cuda/bin/ptxas",
        "/usr/local/cuda-13.0/bin/ptxas",
    ]
    for c in candidates:
        if c and os.path.isfile(c) and os.access(c, os.X_OK):
            return c
    return None


def unescape_c_string(s: str) -> str:
    """Unescape a C string literal body (without surrounding quotes)."""
    out = []
    i = 0
    n = len(s)
    escapes = {
        "n": "\n",
        "r": "\r",
        "t": "\t",
        "\\": "\\",
        '"': '"',
        "'": "'",
        "a": "\a",
        "b": "\b",
        "f": "\f",
        "v": "\v",
    }
    while i < n:
        ch = s[i]
        if ch == "\\" and i + 1 < n:
            nxt = s[i + 1]
            if nxt in escapes:
                out.append(escapes[nxt])
                i += 2
            elif nxt == "x":
                j = i + 2
                while j < n and s[j] in "0123456789abcdefABCDEF":
                    j += 1
                out.append(chr(int(s[i + 2 : j], 16)))
                i = j
            elif nxt in "01234567":
                j = i + 1
                while j < min(n, i + 4) and s[j] in "01234567":
                    j += 1
                out.append(chr(int(s[i + 1 : j], 8)))
                i = j
            else:
                out.append(nxt)
                i += 2
        else:
            out.append(ch)
            i += 1
    return "".join(out)


ARRAY = re.compile(r'\bchar\s+(\w+)\s*\[[^\]\n]*\]\s*=\s*(?="|\{)')
STRING = re.compile(r'"((?:\\.|[^"\\])*)"\s*')


def extract_arrays(source: str):
    """Yield each string-initialized byte array from preprocessed C."""
    for match in ARRAY.finditer(source):
        name = match.group(1)
        pos = match.end()
        braced = source[pos] == "{"
        if braced:
            pos += 1
            pos += len(source[pos:]) - len(source[pos:].lstrip())
        parts = []
        while literal := STRING.match(source, pos):
            parts.append(unescape_c_string(literal.group(1)))
            pos = literal.end()
        if parts:
            if braced and source[pos:pos + 1] == ",":
                pos += 1
            if braced and source[pos:].lstrip().startswith("}"):
                pos = source.index("}", pos) + 1
            if not source[pos:].lstrip().startswith(";"):
                # A plain string in a multi-declarator line (char a[64] = "x", b[64] = "y"; W4-4's HF config
                # parser) is not an embedded module: skip it. Anything named like a module still fails loudly.
                if not braced and source[pos:].lstrip().startswith(",") and "ptx" not in name.lower():
                    continue
                raise RuntimeError(f"Unsupported string initializer for {name}")
            yield name, "".join(parts)


LOCAL_INCLUDE = re.compile(r'^\s*#\s*include\s*"([^"\n]+)"[^\n]*$', re.M)
LINE_MARKER = re.compile(r'^# \d+ "((?:\\.|[^"\\])*)"')


def _strip_includes(path: Path, keep_local: bool) -> str:
    """Drop system includes; keep a quoted include only when keep_local and it names a sibling header."""
    def repl(m):
        """Keep or drop one quoted include directive."""
        return m.group(0) if keep_local and (path.parent / m.group(1)).is_file() else ""
    source = LOCAL_INCLUDE.sub(repl, path.read_text())
    return re.sub(r"^\s*#\s*include\s*<[^\n]*", "", source, flags=re.M)


def _own_lines(expanded: str) -> str:
    """Keep only the preprocessed lines that originate from the input itself (gcc line markers name '<stdin>')."""
    out, own = [], True
    for line in expanded.splitlines():
        m = LINE_MARKER.match(line)
        if m:
            own = m.group(1) == "<stdin>"
        elif own:
            out.append(line)
    return "\n".join(out) + "\n"


def preprocess(path: Path) -> str:
    """Expand a header's host branch with gcc -E so embedded PTX literals become plain strings.

    System includes are dropped (no CUDA toolkit or libc headers are needed). Sibling quoted includes are
    expanded only for their macros: lines that come from them are filtered out, so every array is attributed
    to the header that defines it. A header whose local includes do not preprocess standalone falls back to
    the include-free expansion."""
    def run(source, keep_markers):
        """Run gcc -E on source, with line markers when keep_markers."""
        cc_bin = find_cc() or "gcc"
        argv = [cc_bin, "-E", "-x", "c", "-I", str(path.parent), "-"]
        if not keep_markers:
            argv.insert(2, "-P")
        return subprocess.run(argv, input=source, capture_output=True, text=True)
    result = run(_strip_includes(path, True), True)
    if result.returncode == 0:
        return _own_lines(result.stdout)
    result = run(_strip_includes(path, False), False)
    if result.returncode:
        raise RuntimeError(f"{path}: {result.stderr.strip()}")
    return result.stdout


def extract_decode_variants(ext_ml_dir: Path):
    """Build the supported runtime images and the paged non-MMA references."""
    have_pa = (ext_ml_dir / "rt_cuda_paged_attn.h").is_file()
    have_kvq = (ext_ml_dir / "rt_cuda_kv_quant.h").is_file()
    if not have_pa and not have_kvq:
        return []
    c_code = r"""
#define RT_PA_GEN_ONLY 1
#define RT_KVQ_GEN_ONLY 1
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <stdbool.h>
#include <string.h>
#ifdef HAVE_RT_PA
#include "rt_cuda_paged_attn.h"
#endif
#ifdef HAVE_RT_KVQ
#include "rt_cuda_kv_quant.h"
#endif

int main(int argc, char **argv) {
    if (argc < 2) return 1;
    const char *outdir = argv[1];
    int Ds[2] = {64, 128};
    int GCs[4] = {1, 2, 4, 8};
#ifdef HAVE_RT_PA
    for (int bf16 = 0; bf16 <= 1; ++bf16) {
        for (int di = 0; di < 2; ++di) {
            for (int gi = 0; gi < 4; ++gi) {
                int D = Ds[di], GC = GCs[gi];
                if (!bf16 && D == 128 && GC == 8) continue;
                RtPaBuf buf = { NULL, 0, 0, false };
                bool ok = (bf16 && GC == 8) ? rt_pa_gen_decode_mma_ptx(&buf, D, true)
                                            : rt_pa_gen_decode_ptx(&buf, bf16, D, GC, true);
                if (!ok) {
                    fprintf(stderr, "gen failed bf16=%d D=%d GC=%d\n", bf16, D, GC);
                    return 2;
                }
                char kname[96];
                rt_pa_kernel_name(kname, sizeof(kname), bf16, D, GC);
                char fpath[512];
                snprintf(fpath, sizeof(fpath), "%s/%s.ptx", outdir, kname);
                FILE *f = fopen(fpath, "wb");
                if (!f) return 3;
                fwrite(buf.p, 1, buf.n, f);
                fclose(f);
                printf("rt_cuda_paged_attn.h %s\n", kname);
                free(buf.p);
            }
        }
    }
#endif
#ifdef HAVE_RT_KVQ
    int seen[RT_KVQ_NVAR] = {0};
    for (int fp8 = 0; fp8 < 2; ++fp8)
        for (int bf16 = 0; bf16 < 2; ++bf16)
            for (int sc_f16 = 0; sc_f16 < 2; ++sc_f16)
                for (int di = 0; di < 2; ++di)
                    for (int gi = 0; gi < 4; ++gi) {
                        int D = Ds[di], GC = GCs[gi];
                        if (!bf16 && D == 128 && GC == 8) continue;
                        int variant = rt_kvq_variant_idx(fp8, bf16, sc_f16, D, GC);
                        if (variant < 0) continue;
                        if (variant >= RT_KVQ_NVAR) return 4;
                        if (seen[variant]++) continue;
                        RtKvqBuf buf = {0};
                        bool ok = bf16 ? rt_kvq_gen_decode_mma_ptx(&buf, fp8, sc_f16, D, true)
                                       : rt_kvq_gen_decode_f32_ptx(&buf, fp8, sc_f16, D, GC, true);
                        if (!ok) return 2;
                        char kname[96], fpath[512];
                        rt_kvq_kernel_name(kname, sizeof(kname), fp8, bf16, sc_f16, D, GC);
                        snprintf(fpath, sizeof(fpath), "%s/%s.ptx", outdir, kname);
                        FILE *f = fopen(fpath, "wb");
                        if (!f) return 3;
                        fwrite(buf.p, 1, buf.n, f);
                        fclose(f);
                        printf("rt_cuda_kv_quant.h %s\n", kname);
                        free(buf.p);
                    }
#endif
    return 0;
}
"""
    results = []
    with tempfile.TemporaryDirectory(prefix="decode-audit-") as td:
        src = os.path.join(td, "dump_pa.c")
        exe = os.path.join(td, "dump_pa")
        with open(src, "w") as f:
            f.write(c_code)
        cc_cmd = [find_cc() or "gcc", "-std=c11", "-O2", "-I", str(ext_ml_dir)]
        if have_pa:
            cc_cmd.append("-DHAVE_RT_PA=1")
        if have_kvq:
            cc_cmd.append("-DHAVE_RT_KVQ=1")
        cc_cmd.extend([src, "-o", exe])
        for argv in (cc_cmd, [exe, td]):
            proc = subprocess.run(argv, capture_output=True, text=True)
            if proc.returncode:
                raise RuntimeError(f"Decode generator exited {proc.returncode}: {proc.stderr.strip()}")
        for line in proc.stdout.splitlines():
            header, kname = line.split()
            ptx_text = Path(td, f"{kname}.ptx").read_text(encoding="utf-8")
            results.append((f"{header}::{kname}", header, ptx_text))
    return results


def discover_all_ptx_modules(ext_ml_dir: Path):
    """Collect (id, header, ptx) for every embedded and generated PTX module under ext/ml."""
    modules = []
    for path in sorted(ext_ml_dir.rglob("*")):
        if path.suffix not in {".h", ".c", ".inc"}:
            continue
        for name, ptx in extract_arrays(preprocess(path)):
            if "ptx" in name.lower() or re.search(r"^\s*\.version\b", ptx, re.M):
                modules.append((f"{path.name}::{name}", path.name, ptx))
    modules.extend(extract_decode_variants(ext_ml_dir))
    return modules


def split_ptx_entries(ptx_text: str):
    """Map kernel entry name -> its PTX body text (for static hazard scanning)."""
    entries = {}
    pattern = re.compile(r"(?:^|[;}]\s*)[ \t]*(?:\.visible\s+|\.weak\s+)?\.entry\s+([A-Za-z0-9_$.]+)", re.M)
    matches = list(pattern.finditer(ptx_text))
    for idx, m in enumerate(matches):
        name = m.group(1)
        start = m.start()
        end = matches[idx + 1].start() if idx + 1 < len(matches) else len(ptx_text)
        entries[name] = ptx_text[start:end]
    return entries


def a100_sm80_occupancy(regs: int, smem_bytes: int, threads_per_block: int = 256):
    """Compute theoretical A100 (SM 8.0) active warps / 64 (% occupancy).

    A100 SM 8.0 hardware limits:
      - 64 max active warps / SM (2048 threads)
      - 32 max active blocks / SM
      - 65,536 32-bit regs / SM across 4 sub-partitions (16,384 regs each)
      - Register allocation granularity: 256 regs/warp (i.e. regs rounded up to multiple of 8)
      - Max shared memory per SM: 164 KiB (167,936 bytes) with opt-in, granule 1024 B
    """
    max_warps_sm = 64
    max_blocks_sm = 32
    warps_per_block = max(1, (threads_per_block + 31) // 32)

    if regs <= 0:
        warps_reg = max_warps_sm
    else:
        gran_units = math.ceil(regs / 8.0)  # units of 256 regs/warp
        warps_per_subp = 64 // gran_units  # 16384 / 256 = 64 units per sub-partition
        warps_reg = min(max_warps_sm, 4 * warps_per_subp)

    # Blocks allowed by registers
    blocks_reg = warps_reg // warps_per_block
    # Blocks allowed by threads
    blocks_thr = max_warps_sm // warps_per_block
    # Blocks allowed by shared memory (164 KiB max configurable on A100; 1024B granule)
    if smem_bytes > 0:
        smem_alloc = math.ceil(smem_bytes / 1024.0) * 1024
        blocks_smem = 167936 // smem_alloc
    else:
        blocks_smem = max_blocks_sm

    active_blocks = min(max_blocks_sm, blocks_reg, blocks_thr, blocks_smem)
    active_warps = min(max_warps_sm, active_blocks * warps_per_block)
    # Also compute register-only ceiling (independent of assumed block size)
    reg_occ_pct = 100.0 * warps_reg / max_warps_sm
    occ_pct = 100.0 * active_warps / max_warps_sm
    return {
        "active_warps": active_warps,
        "occ_pct": round(occ_pct, 2),
        "reg_ceiling_warps": warps_reg,
        "reg_ceiling_pct": round(reg_occ_pct, 2),
        "assumed_threads": threads_per_block,
    }


def scan_ptx_hazards(kernel_name: str, body: str):
    """Static PTX pattern audit for scalar loads and 32-bit address overflow risks."""
    hazards = []
    # Check .maxntid / .reqntid if present
    threads_hint = None
    m_ntid = re.search(r"\.(?:maxntid|reqntid)\s+(\d+)(?:\s*,\s*(\d+)(?:\s*,\s*(\d+))?)?", body)
    if m_ntid:
        tx = int(m_ntid.group(1))
        ty = int(m_ntid.group(2) or 1)
        tz = int(m_ntid.group(3) or 1)
        threads_hint = tx * ty * tz

    # Count global loads/stores: scalar vs vectorized
    scalar_ld = 0
    vec_ld = 0
    for line in body.splitlines():
        s = line.strip()
        if s.startswith("//") or not s:
            continue
        if re.search(r"\bld\.global\b", s):
            if re.search(r"\.v[24]\.", s):
                vec_ld += 1
            else:
                scalar_ld += 1

    # Detect 32-bit index/offset multiplication feeding 64-bit pointer conversion (potential >4GiB/>8GiB overflow)
    # Pattern A: mul.lo.u32/s32 or mad.lo.u32/s32 or shl.b32 followed within a few lines by cvt.u64.u32/s64.s32 or mul.wide
    # Specifically flag when a 32-bit multiply result is widened to 64-bit for pointer arithmetic (add.u64 / add.s64).
    u32_mul_regs = set()
    u32_addr_overflow_hits = []
    lines = body.splitlines()
    for i, raw in enumerate(lines):
        s = raw.strip()
        if not s or s.startswith("//"):
            continue
        # Track dst regs of 32-bit mul.lo / mad.lo / shl.b32
        m_mul = re.search(r"\b(?:mul\.lo|mad\.lo)\.(?:u32|s32)\s+(%[A-Za-z0-9_]+)\s*,", s)
        if m_mul:
            u32_mul_regs.add(m_mul.group(1))
        m_shl = re.search(r"\bshl\.b32\s+(%[A-Za-z0-9_]+)\s*,\s*(%[A-Za-z0-9_]+)\s*,\s*(\d+)", s)
        if m_shl and m_shl.group(2) in u32_mul_regs:
            u32_mul_regs.add(m_shl.group(1))
        # Check if widened to 64-bit (cvt.u64.u32, cvt.s64.s32, cvt.u64.s32, mul.wide.u32/s32)
        m_cvt = re.search(
            r"\b(?:cvt\.(?:u64|s64)\.(?:u32|s32)|mul\.wide\.(?:u32|s32))\s+(%[A-Za-z0-9_]+)\s*,\s*(%[A-Za-z0-9_]+)",
            s,
        )
        if m_cvt and m_cvt.group(2) in u32_mul_regs:
            dst64 = m_cvt.group(1)
            # Look ahead up to 8 instructions for add.u64/add.s64 using dst64
            window = "\n".join(lines[i + 1 : i + 10])
            if re.search(r"\badd\.(?:u64|s64)\b.*" + re.escape(dst64), window) or re.search(
                r"\bshl\.b64\b.*" + re.escape(dst64), window
            ):
                u32_addr_overflow_hits.append((i + 1, s))

    if u32_addr_overflow_hits:
        hazards.append(f"32bit_addr_arith({len(u32_addr_overflow_hits)})")
    if scalar_ld >= 4 and vec_ld == 0:
        hazards.append(f"scalar_only_ld({scalar_ld})")

    return {
        "threads_hint": threads_hint,
        "scalar_ld": scalar_ld,
        "vec_ld": vec_ld,
        "u32_addr_hits": len(u32_addr_overflow_hits),
        "u32_addr_samples": [h[1] for h in u32_addr_overflow_hits[:3]],
        "hazards": hazards,
    }


def run_ptxas(ptxas_bin: str, ptx_text: str, arch: str):
    """Run ptxas -arch=<arch> -v on ptx_text and parse per-entry stats."""
    with tempfile.TemporaryDirectory(prefix="ptxas_audit_") as td:
        ptx_path = os.path.join(td, "mod.ptx")
        cubin_path = os.path.join(td, "mod.cubin")
        Path(ptx_path).write_text(ptx_text, encoding="utf-8")
        proc = subprocess.run(
            [ptxas_bin, f"-arch={arch}", "-v", ptx_path, "-o", cubin_path],
            capture_output=True,
            text=True,
        )
        combined = proc.stdout + "\n" + proc.stderr
        if proc.returncode != 0:
            return {"ok": False, "returncode": proc.returncode, "error": combined.strip(), "kernels": {}}

    kernels = {}
    cur = None
    properties = set()
    reports = []
    for line in combined.splitlines():
        m_fn = re.search(r"Compiling entry function '([^']+)'", line)
        if m_fn:
            cur = m_fn.group(1)
            kernels[cur] = {
                "regs": 0,
                "smem": 0,
                "cmem": 0,
                "stack": 0,
                "spill_stores": 0,
                "spill_loads": 0,
                "barriers": 0,
            }
            continue
        m_props = re.search(r"Function properties for (\S+)", line)
        if m_props:
            cur = m_props.group(1)
        m_stack = re.search(r"(\d+)\s+bytes stack frame,\s*(\d+)\s+bytes spill stores,\s*(\d+)\s+bytes spill loads", line)
        if m_stack:
            reports.append((cur, tuple(map(int, m_stack.groups()))))
            properties.add(cur)
            if cur not in kernels:
                continue
            kernels[cur]["stack"] = int(m_stack.group(1))
            kernels[cur]["spill_stores"] = int(m_stack.group(2))
            kernels[cur]["spill_loads"] = int(m_stack.group(3))
        if cur not in kernels:
            continue
        m_regs = re.search(r"Used\s+(\d+)\s+registers", line)
        if m_regs:
            kernels[cur]["regs"] = int(m_regs.group(1))
        m_smem = re.search(r"(\d+)\s+bytes smem", line)
        if m_smem:
            kernels[cur]["smem"] = int(m_smem.group(1))
        for m_cm in re.finditer(r"(\d+)\s+bytes cmem\[\d+\]", line):
            kernels[cur]["cmem"] += int(m_cm.group(1))
        m_bar = re.search(r"used\s+(\d+)\s+barriers", line)
        if m_bar:
            kernels[cur]["barriers"] = int(m_bar.group(1))

    expected = set(split_ptx_entries(ptx_text))
    if not expected or expected != kernels.keys() or expected - properties:
        missing = sorted(expected - (kernels.keys() & properties))
        extra = sorted(kernels.keys() - expected)
        return {"ok": False, "error": f"Incomplete ptxas report (missing {missing}, extra {extra})",
                "kernels": kernels}
    for name, resources in reports:
        if name not in kernels and any(resources):
            return {"ok": False, "error": f"{name}: nonzero device function stack/spills {resources}",
                    "kernels": kernels}
    return {"ok": True, "returncode": 0, "error": "", "kernels": kernels}


TARGET = re.compile(r"^\s*\.target\s+sm_(\d+)([a-z]?)", re.M)


def audit_archs(ptx_text: str):
    """Return the (low, high) ptxas archs for a module: sm_80 and sm_90, raised to a declared higher .target.

    A module that declares .target sm_89 (FP8) cannot be assembled for sm_80, so its low column uses its own
    minimum arch; an arch-specific target (sm_90a) is assembled as declared."""
    m = TARGET.search(ptx_text)
    major, suffix = (int(m.group(1)), m.group(2)) if m else (80, "")
    low = f"sm_{major}{suffix}" if major > 80 else "sm_80"
    high = f"sm_{major}{suffix}" if major >= 90 else "sm_90"
    return low, high


def audit_modules(ptxas_bin: str, modules, jobs: int):
    """Assemble every discovered PTX module for sm_80 and sm_90 and collect per-kernel rows."""
    all_rows = []
    compile_errors = []

    def assemble(module):
        """Assemble one module for its low and high arch (see audit_archs) and return both ptxas -v reports."""
        ptx = module[2]
        low, high = audit_archs(ptx)
        return run_ptxas(ptxas_bin, ptx, low), run_ptxas(ptxas_bin, ptx, high)

    with ThreadPoolExecutor(max_workers=jobs) as pool:
        results = list(pool.map(assemble, modules))
    for (mod_id, header_name, ptx_text), (res80, res90) in zip(modules, results):
        entries = split_ptx_entries(ptx_text)
        low, high = audit_archs(ptx_text)
        if not res80["ok"]:
            compile_errors.append((mod_id, low, res80["error"]))
        if not res90["ok"]:
            compile_errors.append((mod_id, high, res90["error"]))
        knames = sorted(set(entries.keys()) | set(res80["kernels"].keys()) | set(res90["kernels"].keys()))
        for kname in knames:
            k80 = res80["kernels"].get(kname, {})
            k90 = res90["kernels"].get(kname, {})
            haz = scan_ptx_hazards(kname, entries.get(kname, ""))
            occ = a100_sm80_occupancy(k80.get("regs", 0), k80.get("smem", 0), haz["threads_hint"] or 256)
            flags = []
            if k80.get("spill_stores", 0) > 0 or k80.get("spill_loads", 0) > 0:
                flags.append(f"SPILL_SM80(st={k80['spill_stores']},ld={k80['spill_loads']})")
            if k90.get("spill_stores", 0) > 0 or k90.get("spill_loads", 0) > 0:
                flags.append(f"SPILL_SM90(st={k90['spill_stores']},ld={k90['spill_loads']})")
            if k80.get("stack", 0) > 0 or k90.get("stack", 0) > 0:
                flags.append(f"STACK(80={k80.get('stack',0)},90={k90.get('stack',0)})")
            if k80.get("regs", 0) > 64:
                flags.append(f"HIGH_REGS_SM80({k80['regs']})")
            if k90.get("regs", 0) > 64:
                flags.append(f"HIGH_REGS_SM90({k90['regs']})")
            flags.extend(haz["hazards"])
            all_rows.append({
                "module": mod_id, "header": header_name, "kernel": kname,
                "sm80": k80, "sm90": k90, "occ_sm80": occ, "static": haz, "flags": flags,
            })
    return all_rows, compile_errors


def summarize_rows(all_rows):
    """Group audit rows by defect category."""
    return {
        "spills_80": [r for r in all_rows if r["sm80"].get("spill_stores", 0) > 0 or r["sm80"].get("spill_loads", 0) > 0],
        "spills_90": [r for r in all_rows if r["sm90"].get("spill_stores", 0) > 0 or r["sm90"].get("spill_loads", 0) > 0],
        "stack_any": [r for r in all_rows if r["sm80"].get("stack", 0) > 0 or r["sm90"].get("stack", 0) > 0],
        "high_reg_80": [r for r in all_rows if r["sm80"].get("regs", 0) > 64],
        "u32_risk": [r for r in all_rows if r["static"]["u32_addr_hits"] > 0],
        "scalar_only": [r for r in all_rows if any(f.startswith("scalar_only_ld") for f in r["flags"])],
    }


def print_summary(all_rows, compile_errors, buckets):
    """Print the human-readable audit summary and any flagged kernels."""
    print(f"\n=== PTX/SASS AUDIT SUMMARY ({len(all_rows)} kernels) ===")
    print(f"Compile errors:      {len(compile_errors)}")
    print(f"Spills (sm_80):      {len(buckets['spills_80'])}")
    print(f"Spills (sm_90):      {len(buckets['spills_90'])}")
    print(f"Stack frame > 0:     {len(buckets['stack_any'])}")
    print(f"Regs > 64 (sm_80):   {len(buckets['high_reg_80'])}")
    print(f"32-bit addr hazard:  {len(buckets['u32_risk'])}")
    print(f"Scalar-only ld >=4:  {len(buckets['scalar_only'])}")
    if compile_errors:
        print("\n--- COMPILE ERRORS ---")
        for m, a, e in compile_errors:
            print(f"[{m} {a}] {e}")
    defects = buckets["spills_80"] + buckets["spills_90"] + buckets["stack_any"]
    if defects:
        print("\n--- SPILL / STACK DEFECTS ---")
        seen = set()
        for r in defects:
            key = (r["module"], r["kernel"])
            if key not in seen:
                seen.add(key)
                print(f"  {r['header']}::{r['kernel']}: sm80={r['sm80']} sm90={r['sm90']}")
    if buckets["high_reg_80"]:
        print("\n--- HIGH REGISTER (>64) KERNELS (sm_80) ---")
        for r in sorted(buckets["high_reg_80"], key=lambda x: -x["sm80"].get("regs", 0)):
            print(
                f"  {r['header']}::{r['kernel']}: sm80_regs={r['sm80']['regs']} "
                f"sm90_regs={r['sm90'].get('regs',0)} smem={r['sm80']['smem']} "
                f"occ={r['occ_sm80']['occ_pct']}% (reg_ceil={r['occ_sm80']['reg_ceiling_pct']}%)"
            )
    if buckets["u32_risk"]:
        print("\n--- 32-BIT ADDRESS ARITHMETIC OVERFLOW CANDIDATES ---")
        for r in buckets["u32_risk"]:
            print(f"  {r['header']}::{r['kernel']}: hits={r['static']['u32_addr_hits']} sample={r['static']['u32_addr_samples']}")


def write_reports(args, ptxas_bin: str, ver: str, all_rows, compile_errors, buckets):
    """Write optional JSON and Markdown audit reports."""
    total = len(all_rows)
    if args.json_out:
        Path(args.json_out).write_text(
            json.dumps({
                "ptxas": ptxas_bin, "ptxas_version": ver, "compile_errors": compile_errors,
                "summary": {
                    "total_kernels": total, "spills_sm80": len(buckets["spills_80"]),
                    "spills_sm90": len(buckets["spills_90"]), "stack_gt_0": len(buckets["stack_any"]),
                    "high_regs_sm80": len(buckets["high_reg_80"]), "u32_addr_hazard": len(buckets["u32_risk"]),
                    "scalar_only_ld": len(buckets["scalar_only"]),
                },
                "kernels": all_rows,
            }, indent=2),
            encoding="utf-8",
        )
    if args.md_out:
        md = [
            f"# Full PTX/SASS Audit Matrix ({total} Kernels)\n",
            f"- **Assembler**: `{ptxas_bin}` (`{ver}`)",
            f"- **Total Kernels**: {total} | **Compile Errors**: {len(compile_errors)}",
            (f"- **Spills (sm_80 / sm_90)**: {len(buckets['spills_80'])} / {len(buckets['spills_90'])} | "
             f"**Stack > 0**: {len(buckets['stack_any'])} | **Regs > 64 (sm_80)**: {len(buckets['high_reg_80'])} | "
             f"**32-bit Addr Candidates**: {len(buckets['u32_risk'])} | **Scalar-only ld >= 4**: {len(buckets['scalar_only'])}\n"),
            "| Header | Kernel | sm_80 Regs | sm_90 Regs | Smem (B) | Cmem (B) | Stack (80/90) | Spill St/Ld (80) | Spill St/Ld (90) | A100 Occ % (Reg Ceil %) | Flags |",
            "|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---|",
        ]
        for r in all_rows:
            s80, s90, occ = r["sm80"], r["sm90"], r["occ_sm80"]
            fl = ", ".join(r["flags"]) if r["flags"] else "OK"
            md.append(
                f"| `{r['header']}` | `{r['kernel']}` | {s80.get('regs',0)} | {s90.get('regs',0)} | "
                f"{s80.get('smem',0)} | {s80.get('cmem',0)} | {s80.get('stack',0)}/{s90.get('stack',0)} | "
                f"{s80.get('spill_stores',0)}/{s80.get('spill_loads',0)} | "
                f"{s90.get('spill_stores',0)}/{s90.get('spill_loads',0)} | "
                f"{occ['occ_pct']}% ({occ['reg_ceiling_pct']}%) | {fl} |"
            )
        Path(args.md_out).write_text("\n".join(md) + "\n", encoding="utf-8")


def main():
    """Discover, assemble and summarize every Alien-ML PTX module; exits non-zero on defects with --fail-on-spill."""
    ap = argparse.ArgumentParser(description="Audit all Alien-ML PTX modules with ptxas sm_80 & sm_90")
    ap.add_argument("--repo", default=".", help="Path to Alien repo root")
    ap.add_argument("--ptxas", default=None, help="Explicit path to ptxas binary (overrides PTXAS env)")
    ap.add_argument("--json-out", default="", help="Optional path to write full JSON results")
    ap.add_argument("--md-out", default="", help="Optional path to write Markdown summary table")
    ap.add_argument("--jobs", type=int, default=min(4, os.cpu_count() or 1), help="Parallel modules")
    ap.add_argument("--fail-on-spill", action="store_true", help="Exit non-zero on any compile error or any kernel with spills/stack>0")
    ap.add_argument("--strict", action="store_true", help="Exit non-zero if optional host tools (ptxas, gcc/cc) are missing")
    args = ap.parse_args()
    if args.jobs < 1:
        ap.error("--jobs must be positive")

    ext_ml_dir = Path(args.repo).resolve() / "ext" / "ml"
    ptxas_bin = find_ptxas(args.ptxas)
    if ptxas_bin is None:
        if args.strict:
            print("[FAIL] PTX/SASS audit: ptxas not found (--strict)")
            sys.exit(1)
        print("[SKIP] PTX/SASS audit: ptxas not found")
        return
    cc_bin = find_cc()
    if cc_bin is None:
        if args.strict:
            print("[FAIL] PTX/SASS audit: gcc/cc not found (--strict)")
            sys.exit(1)
        print("[SKIP] PTX/SASS audit: gcc/cc not found")
        return
    ver = subprocess.run([ptxas_bin, "--version"], capture_output=True, text=True).stdout.strip().splitlines()[-1]
    print(f"ptxas: {ptxas_bin} ({ver})")
    modules = discover_all_ptx_modules(ext_ml_dir)
    if not modules:
        raise SystemExit("No PTX modules discovered")
    print(f"Discovered {len(modules)} PTX modules/variants in {ext_ml_dir}")

    all_rows, compile_errors = audit_modules(ptxas_bin, modules, args.jobs)
    buckets = summarize_rows(all_rows)
    print_summary(all_rows, compile_errors, buckets)
    write_reports(args, ptxas_bin, ver, all_rows, compile_errors, buckets)
    if compile_errors:
        sys.exit(2)
    # A module that fails to assemble has no stats, so it must not read as "0 spills".
    if args.fail_on_spill and (compile_errors or buckets["spills_80"] or buckets["spills_90"] or buckets["stack_any"]):
        sys.exit(1)


if __name__ == "__main__":
    main()
