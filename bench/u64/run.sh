#!/usr/bin/env bash
# Reproducible OSS Wave 3 u64 ALU benchmark runner.
# Runs forward/reverse interleaved trials (A,B,C / C,B,A) with warmup, CPU pinning (taskset),
# bit-exact checksum verification across Alien BEFORE/AFTER and GCC/Clang C++20 -O3,
# and writes 0.001 ms samples, medians, IQRs, and host/toolchain metadata to bench/u64/results.json.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
DIR="$ROOT/bench/u64"
TRIALS="${U64_BENCH_TRIALS:-7}"
BEFORE_TRIALS="${U64_BENCH_BEFORE_TRIALS:-3}"
CORE="${U64_BENCH_CORE:-0}"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/alien_u64_bench.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT

PIN=()
if command -v taskset >/dev/null 2>&1; then
  PIN=(taskset -c "$CORE")
fi

"$ROOT/build/alien" --file "$DIR/u64_bench.aln" -O2 --verify-ir --bin "$TMP/alien_bench" >/dev/null
CPP_ARCH_FLAGS=()
if [ "$(uname -m)" = "x86_64" ]; then
  CPP_ARCH_FLAGS=(-march=x86-64-v3)
fi
g++ -std=c++20 -O3 "${CPP_ARCH_FLAGS[@]}" "$DIR/u64_bench.cpp" -o "$TMP/gcc_bench"
clang++ -std=c++20 -O3 "${CPP_ARCH_FLAGS[@]}" "$DIR/u64_bench.cpp" -o "$TMP/clang_bench"

python3 - "$TMP" "$DIR/results.json" "$TRIALS" "$BEFORE_TRIALS" "$CORE" <<'PY'
import json, os, platform, re, statistics, subprocess, sys

tmp, out_json, trials, btrials, core = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), int(sys.argv[5])
pin = ["taskset", "-c", str(core)] if subprocess.run(["which", "taskset"], capture_output=True).returncode == 0 else []

def run_cmd(cmd):
    p = subprocess.run(pin + cmd, capture_output=True, text=True, check=True)
    m = re.search(r'\("([^"]+)"\s+(\d+)\s+([0-9.]+)\)', p.stdout)
    if not m:
        raise RuntimeError(f"unexpected output from {cmd}: {p.stdout!r}")
    return m.group(1), int(m.group(2)), float(m.group(3))

def summarize(vals):
    rounded = [round(v, 3) for v in vals]
    s = sorted(rounded)
    med = statistics.median(s)
    q1 = statistics.quantiles(s, n=4)[0] if len(s) >= 4 else s[0]
    q3 = statistics.quantiles(s, n=4)[2] if len(s) >= 4 else s[-1]
    return {"samples_ms": rounded, "median_ms": round(med, 3), "iqr_ms": round(q3 - q1, 3), "min_ms": s[0], "max_ms": s[-1]}

def sys_line(cmd):
    p = subprocess.run(cmd, capture_output=True, text=True)
    return p.stdout.splitlines()[0].strip() if p.returncode == 0 and p.stdout.strip() else "unknown"

cpu_model = "unknown"
if os.path.exists("/proc/cpuinfo"):
    for line in open("/proc/cpuinfo"):
        if line.startswith("model name"):
            cpu_model = line.split(":", 1)[1].strip()
            break

gov = "unknown"
gpath = f"/sys/devices/system/cpu/cpu{core}/cpufreq/scaling_governor"
if os.path.exists(gpath):
    gov = open(gpath).read().strip()

load1, load5, load15 = os.getloadavg()

cases = [
    ("sm64", "SplitMix64 (100M iters)", True),
    ("twang", "TwangMix64 (100M iters)", True),
    ("murmur", "MurmurHash64A (64 MiB)", True),
    ("xxh64", "xxHash64 (64 MiB)", True),
    ("mul128", "128-bit mul-accumulate (100M iters)", True),
    ("pair", "Two-accumulator (list lo hi) loop (20M iters)", False),
]

alien_bin = os.path.join(tmp, "alien_bench")
gcc_bin = os.path.join(tmp, "gcc_bench")
clang_bin = os.path.join(tmp, "clang_bench")

results = {
    "env": {
        "cpu_model": cpu_model,
        "cpu_count": os.cpu_count(),
        "pinned_core": core,
        "scaling_governor": gov,
        "kernel": platform.release().split("-", 1)[0],
        "arch": platform.machine(),
        "loadavg_start": [round(load1, 2), round(load5, 2), round(load15, 2)],
        "gcc": sys_line(["g++", "--version"]),
        "clang": sys_line(["clang++", "--version"]),
        "cpp_flags": "-std=c++20 -O3 -march=x86-64-v3" if platform.machine() == "x86_64" else "-std=c++20 -O3",
        "alien_flags": "-O2 --verify-ir",
        "trials": trials,
        "before_trials": btrials,
        "order": "forward/reverse interleaved (A,B,C / C,B,A; A,B,C,D / D,C,B,A for xxh64) after 1 warmup; BEFORE runs separately (default 3 trials; set U64_BENCH_BEFORE_TRIALS=7 for matched-N)",
    },
    "benchmarks": {},
}

for key, label, has_before in cases:
    # Warmup
    _, chk_a, _ = run_cmd([alien_bin, "--call", "run-case", "--args", f'("{key}-after")'])
    _, chk_g, _ = run_cmd([gcc_bin, key])
    _, chk_c, _ = run_cmd([clang_bin, key])
    if not (chk_a == chk_g == chk_c):
        raise RuntimeError(f"checksum mismatch on {key}: alien={chk_a} gcc={chk_g} clang={chk_c}")

    samples = {"alien_after": [], "gcc": [], "clang": []}
    if key == "xxh64":
        _, chk_bi, _ = run_cmd([alien_bin, "--call", "run-case", "--args", '("xxh64-builtin")'])
        if chk_bi != chk_a:
            raise RuntimeError(f"builtin xxh64 mismatch: {chk_bi} != {chk_a}")
        samples["alien_builtin"] = []

    for t in range(trials):
        arms = ["alien_after", "gcc", "clang"] + (["alien_builtin"] if key == "xxh64" else [])
        if t % 2 == 1:
            arms.reverse()
        for arm in arms:
            if arm == "alien_after":
                _, c, ms = run_cmd([alien_bin, "--call", "run-case", "--args", f'("{key}-after")'])
            elif arm == "alien_builtin":
                _, c, ms = run_cmd([alien_bin, "--call", "run-case", "--args", '("xxh64-builtin")'])
            elif arm == "gcc":
                _, c, ms = run_cmd([gcc_bin, key])
            else:
                _, c, ms = run_cmd([clang_bin, key])
            assert c == chk_a, f"checksum drift on {key}/{arm}: {c} != {chk_a}"
            samples[arm].append(ms)

    entry = {"label": label, "checksum": str(chk_a)}
    for arm, vals in samples.items():
        entry[arm] = summarize(vals)

    if has_before:
        bvals = []
        for _ in range(btrials):
            _, cb, ms = run_cmd([alien_bin, "--call", "run-case", "--args", f'("{key}-before")'])
            assert cb == chk_a, f"BEFORE checksum mismatch on {key}: {cb} != {chk_a}"
            bvals.append(ms)
        entry["alien_before"] = summarize(bvals)
        entry["speedup_vs_before"] = round(entry["alien_before"]["median_ms"] / entry["alien_after"]["median_ms"], 2)

    entry["ratio_vs_gcc"] = round(entry["alien_after"]["median_ms"] / entry["gcc"]["median_ms"], 3)
    entry["ratio_vs_clang"] = round(entry["alien_after"]["median_ms"] / entry["clang"]["median_ms"], 3)
    results["benchmarks"][key] = entry
    print(f"{key}: alien={entry['alien_after']['median_ms']}ms (IQR {entry['alien_after']['iqr_ms']}) "
          f"gcc={entry['gcc']['median_ms']}ms clang={entry['clang']['median_ms']}ms "
          f"ratio_gcc={entry['ratio_vs_gcc']}x ratio_clang={entry['ratio_vs_clang']}x "
          + (f"before={entry['alien_before']['median_ms']}ms speedup={entry['speedup_vs_before']}x" if has_before else ""))

with open(out_json, "w") as f:
    json.dump(results, f, indent=2)
    f.write("\n")
print(f"Wrote {out_json}")
PY
