#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
export PATH="$HOME/.local/bin:$HOME/.cargo/bin:$PATH"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/alien_bench_run.XXXXXXXX")"
trap 'rm -rf "$TMP"' EXIT

echo "=== Alien 4-Language Head-to-Head Benchmark ==="

# --- Dependency preflight: Alien needs only the kernel + build/alien-compiler. python3, gcc,
# rustc and cargo are OPTIONAL comparison arms; a missing tool prints [SKIP] and its arm is
# omitted (never reported as PASS). Without python3 the Alien-only shell fallback runs.
have() { command -v "$1" >/dev/null 2>&1; }
echo "--- dependency preflight ---"
for t in python3 gcc rustc cargo; do
  if have "$t"; then echo "  $t: $(command -v "$t")"; else echo "  $t: MISSING"; fi
done
echo "--- end preflight ---"
if [ ! -x "$ROOT/build/alien-compiler" ]; then
  echo "ERROR: $ROOT/build/alien-compiler is missing. Run make all (or tools/run_tests.sh bootstrap steps) first." >&2
  exit 1
fi
HAVE_PY=0; HAVE_GCC=0; HAVE_RUSTC=0
if have python3; then HAVE_PY=1; else echo "[SKIP] python arm and benchmark harness: python3 not found (running Alien-only shell fallback)"; fi
if have gcc; then HAVE_GCC=1; else echo "[SKIP] C arms (c_o0, c_o2): gcc not found"; fi
if have rustc; then HAVE_RUSTC=1; else echo "[SKIP] Rust arms (rust_o0, rust_o): rustc not found"; fi
if ! have cargo; then echo "[SKIP] cargo-based checks: cargo not found (not required by this benchmark)"; fi
echo "Host: $(nproc) vCPUs"
export HAVE_GCC HAVE_RUSTC

if [ "$HAVE_PY" != 1 ]; then
  ALIEN_COMP="$ROOT/build/alien-compiler"
  SRC="$ROOT/bench/mini_alien.aln"
  now_ms() { echo $(( $(date +%s%N) / 1000000 )); }
  timed() { # timed LABEL cmd...
    label="$1"; shift
    t0=$(now_ms); out="$("$@" 2>&1 | head -n 3 | tr '\n' ' ')"; t1=$(now_ms)
    echo "  $label: $((t1 - t0)) ms | $out"
  }
  echo "--- Alien-only (shell, single run each; no parity cross-check against other languages) ---"
  timed "compile alien_pure" "$ALIEN_COMP" --call xa-compile-to-elf-packed --aln-file-arg "$SRC" --out-elf "$TMP/bench_alien"
  timed "compile alien_o2  " "$ALIEN_COMP" --call xa-compile-to-elf-o2 --aln-file-arg "$SRC" --out-elf "$TMP/bench_alien_o2"
  timed "parse_audit alien_pure" "$TMP/bench_alien" parse-audit "$ROOT/src/xa_compiler_all.aln"
  timed "parse_audit alien_o2  " "$TMP/bench_alien_o2" parse-audit "$ROOT/src/xa_compiler_all.aln"
  timed "eval_symbolic alien_pure" "$TMP/bench_alien" eval-symbolic "$ROOT/bench/workload_eval.aln"
  timed "eval_symbolic alien_o2  " "$TMP/bench_alien_o2" eval-symbolic "$ROOT/bench/workload_eval.aln"
  echo "[SKIP] BENCHMARK PARTIAL: python/C/Rust arms and bench/results.json were not produced (python3 harness unavailable); Alien arms above ran"
  exit 0
fi

python3 - "$ROOT" "$TMP" <<'PYEOF'
import json, os, platform, re, statistics, subprocess, sys, time

ROOT, TMP = sys.argv[1], sys.argv[2]
HAVE_GCC = os.environ.get("HAVE_GCC") == "1"
HAVE_RUSTC = os.environ.get("HAVE_RUSTC") == "1"
SKIPPED = []
ALIEN_COMP = os.path.join(ROOT, "build", "alien-compiler")
SRC_ALIEN = os.path.join(ROOT, "bench", "mini_alien.aln")
SRC_PY    = os.path.join(ROOT, "bench", "mini_alien.py")
SRC_C     = os.path.join(ROOT, "bench", "mini_alien.c")
SRC_RS    = os.path.join(ROOT, "bench", "mini_alien.rs")

BIN_ALIEN     = os.path.join(TMP, "bench_alien")
BIN_ALIEN_O2  = os.path.join(TMP, "bench_alien_o2")
BIN_ALIEN_JIT = os.path.join(TMP, "bench_alien_jit")
BIN_C_O0      = os.path.join(TMP, "bench_c_o0")
BIN_C_O2      = os.path.join(TMP, "bench_c_o2")
BIN_RS_O0     = os.path.join(TMP, "bench_rs_o0")
BIN_RS_O      = os.path.join(TMP, "bench_rs_o")

JIT_MAN = os.path.join(TMP, "alien_jit.manifest")
with open(JIT_MAN, "w") as f:
    f.write(os.path.join(ROOT, "src", "xa_compiler_all.aln") + "\n" + SRC_ALIEN + "\n")

def time_cmd(cmd, reps=3):
    times = []
    out = ""
    for _ in range(reps):
        t0 = time.perf_counter()
        r = subprocess.run(cmd, capture_output=True, text=True, check=True)
        times.append((time.perf_counter() - t0) * 1000.0)
        out = r.stdout.strip()
    return statistics.median(times), min(times), out

def ldd_kind(path):
    try:
        r = subprocess.run(["ldd", path], capture_output=True, text=True)
    except FileNotFoundError:
        return "unknown (ldd not found)"
    txt = (r.stdout + r.stderr).lower()
    if "not a dynamic executable" in txt:
        return "static (0 libc)"
    libs = [ln.strip().split()[0] for ln in r.stdout.splitlines() if "=>" in ln]
    return f"dynamic ({len(libs)} libs)"

def code_stats(path):
    txt = open(path, encoding="utf-8").read()
    lines = txt.splitlines()
    nonblank = sum(1 for ln in lines if ln.strip())
    # Lexeme token count (identifiers, numbers, strings, punct) + standard chars/4 LLM est
    toks = len(re.findall(r'"(?:\\.|[^"\\])*"|[A-Za-z0-9_]+|[^\sA-Za-z0-9_]', txt))
    return {
        "loc": len(lines),
        "nonblank": nonblank,
        "bytes": len(txt.encode("utf-8")),
        "lex_tokens": toks,
        "est_llm_tokens": round(len(txt) / 4.0),
    }

print("\n--- 1. Cold Compile Times (median of 3) & Binary Sizes ---", flush=True)
comp_specs = [
    ("alien_pure",  [ALIEN_COMP, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", SRC_ALIEN, "--out-elf", BIN_ALIEN], BIN_ALIEN),
    ("alien_o2",    [ALIEN_COMP, "--call", "xa-compile-to-elf-o2", "--aln-file-arg", SRC_ALIEN, "--out-elf", BIN_ALIEN_O2], BIN_ALIEN_O2),
    ("c_o0",        ["gcc", "-O0", "-std=c11", "-Wall", "-Wextra", "-pthread", SRC_C, "-ldl", "-o", BIN_C_O0], BIN_C_O0),
    ("c_o2",        ["gcc", "-O2", "-std=c11", "-Wall", "-Wextra", "-pthread", SRC_C, "-ldl", "-o", BIN_C_O2], BIN_C_O2),
    ("rust_o0",     ["rustc", "-C", "opt-level=0", SRC_RS, "-o", BIN_RS_O0], BIN_RS_O0),
    ("rust_o",      ["rustc", "-O", SRC_RS, "-o", BIN_RS_O], BIN_RS_O),
]
def arm_available(name):
    if name.startswith("c_"):
        return HAVE_GCC
    if name.startswith("rust_"):
        return HAVE_RUSTC
    return True

comp_specs = [c for c in comp_specs if arm_available(c[0])]
results = {"compile": {}, "code": {}, "workloads": {}}
for k, p in [("alien", SRC_ALIEN), ("python", SRC_PY), ("c", SRC_C), ("rust", SRC_RS)]:
    results["code"][k] = code_stats(p)
if not HAVE_GCC:
    SKIPPED.append("C arms (gcc not found)")
if not HAVE_RUSTC:
    SKIPPED.append("Rust arms (rustc not found)")

# CPython has no separate compile step: 0.0 ms means "not applicable", NOT "instant"; the arm's cost is in the workload times.
# The interpreter version is derived at run time (this harness runs under the same python3 that executes the Python arm).
PY_LABEL = "CPython " + platform.python_version()
results["compile"]["python"] = {"med_ms": 0.0, "min_ms": 0.0, "bin_bytes": 0, "ldd": PY_LABEL}
for name, cmd, bpath in comp_specs:
    med, mn, _ = time_cmd(cmd, reps=3)
    sz = os.path.getsize(bpath)
    ld = ldd_kind(bpath)
    results["compile"][name] = {"med_ms": round(med, 2), "min_ms": round(mn, 2), "bin_bytes": sz, "ldd": ld}
    print(f"  {name:12s}: compile med={med:7.1f} ms (min={mn:7.1f} ms) | bin={sz:9,d} B | {ld}", flush=True)

# Also build standalone JIT-enabled Alien binary (links compiler + bench_alien!)
med_j, mn_j, _ = time_cmd([ALIEN_COMP, "--call", "xa-compile-to-elf-packed", "--aln-manifest", JIT_MAN, "--out-elf", BIN_ALIEN_JIT], reps=1)
results["compile"]["alien_jit_linked"] = {"med_ms": round(med_j, 2), "min_ms": round(mn_j, 2), "bin_bytes": os.path.getsize(BIN_ALIEN_JIT), "ldd": ldd_kind(BIN_ALIEN_JIT)}
print(f"  {'alien_jit':12s}: compile={med_j:7.1f} ms (compiler+app linked) | bin={os.path.getsize(BIN_ALIEN_JIT):9,d} B", flush=True)

print("\n--- 2. Steady-State Workloads (Parity Verified Bit-for-Bit!) ---", flush=True)
W_ARGS = {
    "parse_audit":    (["parse-audit", os.path.join(ROOT, "src", "xa_compiler_all.aln")], 5),
    "eval_symbolic":  (["eval-symbolic", os.path.join(ROOT, "bench", "workload_eval.aln")], 5),
    "parallel_batch": (["parallel-batch", ROOT, "4"], 5),
    "live_codegen":   (["live-codegen", "20", "50000"], 3),
}

for wname, (wargs, default_reps) in W_ARGS.items():
    results["workloads"][wname] = {}
    exp_out = None
    arms = [
        ("alien_pure", [BIN_ALIEN] + wargs if wname != "live_codegen" else [BIN_ALIEN_JIT] + wargs, default_reps),
    ]
    if wname != "live_codegen":
        arms.append(("alien_o2", [BIN_ALIEN_O2] + wargs, default_reps))
    if wname == "live_codegen":
        arms.append(("alien_jit_1shot", [ALIEN_COMP, "--jit-aln", SRC_ALIEN, "--call", "bm-live-codegen", "--args", "(20 50000)", "--raw"], default_reps))
    arms.extend([
        ("c_o2",    [BIN_C_O2] + wargs, 2 if wname == "live_codegen" else default_reps),
        ("c_o0",    [BIN_C_O0] + wargs, 2 if wname == "live_codegen" else 3),
        ("rust_o",  [BIN_RS_O] + wargs, 2 if wname == "live_codegen" else default_reps),
        ("rust_o0", [BIN_RS_O0] + wargs, 1 if wname == "live_codegen" else 3),
        ("python",  ["python3", SRC_PY] + wargs, 3),
    ])
    arms = [a for a in arms if arm_available(a[0])]
    print(f"\n  [Workload: {wname}]", flush=True)
    for arm, cmd, reps in arms:
        med, mn, out = time_cmd(cmd, reps=reps)
        if exp_out is None:
            exp_out = out
        else:
            assert out == exp_out, f"PARITY MISMATCH in {wname}/{arm}!\nEXP: {exp_out!r}\nGOT: {out!r}"
        results["workloads"][wname][arm] = {"med_ms": round(med, 2), "min_ms": round(mn, 2), "out": out}
        print(f"    {arm:16s}: med={med:8.2f} ms (min={mn:8.2f} ms) | {out}", flush=True)

full = not SKIPPED
out_json = os.path.join(ROOT, "bench", "results.json" if full else "results.partial.json")
with open(out_json, "w") as f:
    json.dump(results, f, indent=2)
if full:
    print(f"\n[PASS] ALL 4 WORKLOADS BIT-FOR-BIT IDENTICAL ACROSS Alien (-O1/-O2), C (-O0/-O2), RUST (-O0/-O), AND " + PY_LABEL.upper() + "!", flush=True)
else:
    for sk in SKIPPED:
        print(f"[SKIP] {sk}", flush=True)
    print("[SKIP] PARTIAL RUN: workloads are bit-for-bit identical across the arms that ran, but the full 4-language comparison was NOT performed (not a full PASS); committed bench/results.json left untouched", flush=True)
print(f"Saved results -> {out_json}", flush=True)
PYEOF

UPDATE_BENCH_DOCS="${UPDATE_BENCH_DOCS:-1}"
if [ "$UPDATE_BENCH_DOCS" = "1" ] && [ "$HAVE_GCC" = "1" ] && [ "$HAVE_RUSTC" = "1" ] && [ -f "$ROOT/scripts/update-bench-docs.py" ]; then
  echo ""
  echo "--- 3. Updating Benchmark Charts & Docs ---"
  python3 "$ROOT/scripts/update-bench-docs.py"
fi
