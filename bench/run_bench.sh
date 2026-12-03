#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
export PATH="$HOME/.local/bin:$HOME/.cargo/bin:$PATH"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/alien_bench_run.XXXXXXXX")"
trap 'rm -rf "$TMP"' EXIT

echo "=== Alien 6-Language Head-to-Head Benchmark ==="

# --- Dependency preflight: Alien needs only the kernel + build/alien-compiler. python3, gcc,
# rustc, cargo, go, and erl/erlc are OPTIONAL comparison arms; a missing tool prints [SKIP]
# and its arm is omitted (never reported as PASS). Without python3 the Alien-only shell fallback runs.
have() { command -v "$1" >/dev/null 2>&1; }
echo "--- dependency preflight ---"
for t in python3 gcc rustc cargo go erl erlc; do
  if have "$t"; then echo "  $t: $(command -v "$t")"; else echo "  $t: MISSING"; fi
done
echo "--- end preflight ---"
if [ ! -x "$ROOT/build/alien-compiler" ]; then
  echo "ERROR: $ROOT/build/alien-compiler is missing. Run make all (or tools/run_tests.sh bootstrap steps) first." >&2
  exit 1
fi
HAVE_PY=0; HAVE_GCC=0; HAVE_RUSTC=0; HAVE_GO=0; HAVE_ERL=0
if have python3; then HAVE_PY=1; else echo "[SKIP] python arm and benchmark harness: python3 not found (running Alien-only shell fallback)"; fi
if have gcc; then HAVE_GCC=1; else echo "[SKIP] C arms (c_o0, c_o2): gcc not found"; fi
if have rustc; then HAVE_RUSTC=1; else echo "[SKIP] Rust arms (rust_o0, rust_o): rustc not found"; fi
if have go; then HAVE_GO=1; else echo "[SKIP] Go arm (go): go not found"; fi
if have erl && have erlc; then HAVE_ERL=1; else echo "[SKIP] Erlang arm (erlang): erl/erlc not found"; fi
if ! have cargo; then echo "[SKIP] cargo-based checks: cargo not found (not required by this benchmark)"; fi
echo "Host: $(nproc) vCPUs"
export HAVE_GCC HAVE_RUSTC HAVE_GO HAVE_ERL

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
  echo "[SKIP] BENCHMARK PARTIAL: python/C/Rust/Go/Erlang arms and bench/results.json were not produced (python3 harness unavailable); Alien arms above ran"
  exit 0
fi

python3 - "$ROOT" "$TMP" <<'PYEOF'
import ast, gzip, io, json, os, platform, re, statistics, subprocess, sys, time, tokenize

ROOT, TMP = sys.argv[1], sys.argv[2]
HAVE_GCC   = os.environ.get("HAVE_GCC") == "1"
HAVE_RUSTC = os.environ.get("HAVE_RUSTC") == "1"
HAVE_GO    = os.environ.get("HAVE_GO") == "1"
HAVE_ERL   = os.environ.get("HAVE_ERL") == "1"
SKIPPED = []
ALIEN_COMP = os.path.join(ROOT, "build", "alien-compiler")
SRC_ALIEN = os.path.join(ROOT, "bench", "mini_alien.aln")
SRC_PY    = os.path.join(ROOT, "bench", "mini_alien.py")
SRC_C     = os.path.join(ROOT, "bench", "mini_alien.c")
SRC_RS    = os.path.join(ROOT, "bench", "mini_alien.rs")
SRC_GO    = os.path.join(ROOT, "bench", "mini_alien.go")
SRC_ERL   = os.path.join(ROOT, "bench", "mini_alien.erl")

BIN_ALIEN     = os.path.join(TMP, "bench_alien")
BIN_ALIEN_O2  = os.path.join(TMP, "bench_alien_o2")
BIN_ALIEN_JIT = os.path.join(TMP, "bench_alien_jit")
BIN_C_O0      = os.path.join(TMP, "bench_c_o0")
BIN_C_O2      = os.path.join(TMP, "bench_c_o2")
BIN_RS_O0     = os.path.join(TMP, "bench_rs_o0")
BIN_RS_O      = os.path.join(TMP, "bench_rs_o")
BIN_GO        = os.path.join(TMP, "bench_go")
ERL_EBIN      = os.path.join(TMP, "erl_ebin")
os.makedirs(ERL_EBIN, exist_ok=True)
BIN_ERL       = os.path.join(ERL_EBIN, "mini_alien.beam")

ERL_ENV = {**os.environ, "ERL_AFLAGS": "+S 4:4"}

JIT_MAN = os.path.join(TMP, "alien_jit.manifest")
with open(JIT_MAN, "w") as f:
    f.write(os.path.join(ROOT, "src", "xa_compiler_all.aln") + "\n" + SRC_ALIEN + "\n")

def time_cmd(cmd, reps=3, env=None):
    times = []
    out = ""
    for _ in range(reps):
        t0 = time.perf_counter()
        r = subprocess.run(cmd, capture_output=True, text=True, check=True, env=env)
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

def query_go_version():
    if not HAVE_GO:
        return ""
    r = subprocess.run(["go", "version"], capture_output=True, text=True)
    return r.stdout.strip() if r.returncode == 0 else "go (unknown)"

def query_erl_otp_label():
    if not HAVE_ERL:
        return "BEAM OTP"
    r = subprocess.run(
        ["erl", "+S", "4:4", "-noshell", "-eval", 'io:format("~s", [erlang:system_info(otp_release)]), halt().'],
        capture_output=True,
        text=True,
    )
    rel = r.stdout.strip() if r.returncode == 0 else ""
    return f"BEAM OTP {rel}" if rel else "BEAM OTP"

def strip_comments_rust(src):
    out = []
    i = 0
    n = len(src)
    while i < n:
        c = src[i]
        if c == "/" and i + 1 < n and src[i + 1] == "/":
            i += 2
            while i < n and src[i] != "\n":
                i += 1
            continue
        if c == "/" and i + 1 < n and src[i + 1] == "*":
            depth = 1
            i += 2
            nl = 0
            while i < n and depth > 0:
                if src[i] == "/" and i + 1 < n and src[i + 1] == "*":
                    depth += 1
                    i += 2
                elif src[i] == "*" and i + 1 < n and src[i + 1] == "/":
                    depth -= 1
                    i += 2
                else:
                    if src[i] == "\n":
                        nl += 1
                    i += 1
            out.append("\n" * nl if nl else " ")
            continue
        if (c == "r" or (c == "b" and i + 1 < n and src[i + 1] == "r")) and (
            i == 0 or not (src[i - 1].isalnum() or src[i - 1] == "_")
        ):
            j = i + (2 if c == "b" else 1)
            hashes = 0
            while j < n and src[j] == "#":
                hashes += 1
                j += 1
            if j < n and src[j] == '"':
                end_seq = '"' + "#" * hashes
                k = src.find(end_seq, j + 1)
                if k != -1:
                    out.append(src[i : k + len(end_seq)])
                    i = k + len(end_seq)
                    continue
        if c == '"':
            j = i + 1
            while j < n:
                if src[j] == "\\" and j + 1 < n:
                    j += 2
                elif src[j] == '"':
                    j += 1
                    break
                else:
                    j += 1
            out.append(src[i:j])
            i = j
            continue
        if c == "'":
            m = re.match(r"'(?:\\(?:x[0-9a-fA-F]{2}|u\{[0-9a-fA-F]+\}|.)|[^'\\])'", src[i:])
            if m:
                out.append(m.group(0))
                i += m.end()
                continue
        out.append(c)
        i += 1
    return "".join(out)

def strip_comments_python(src):
    tree = ast.parse(src)
    doc_starts = set()
    for node in ast.walk(tree):
        if isinstance(node, (ast.Module, ast.FunctionDef, ast.AsyncFunctionDef, ast.ClassDef)):
            if (
                node.body
                and isinstance(node.body[0], ast.Expr)
                and isinstance(node.body[0].value, ast.Constant)
                and isinstance(node.body[0].value.value, str)
            ):
                ds = node.body[0]
                doc_starts.add((ds.lineno, ds.col_offset))
    raw_lines = src.splitlines(keepends=True)
    line_off = [0]
    for ln in raw_lines:
        line_off.append(line_off[-1] + len(ln))
    spans = []
    for tok in tokenize.generate_tokens(io.StringIO(src).readline):
        if tok.type == tokenize.COMMENT or (tok.type == tokenize.STRING and tok.start in doc_starts):
            s_off = line_off[tok.start[0] - 1] + tok.start[1]
            e_off = line_off[tok.end[0] - 1] + tok.end[1]
            spans.append((s_off, e_off))
    if not spans:
        return src
    out = []
    pos = 0
    for s_off, e_off in spans:
        out.append(src[pos:s_off])
        nl = src[s_off:e_off].count("\n")
        if nl:
            out.append("\n" * nl)
        pos = e_off
    out.append(src[pos:])
    return "".join(out)

def strip_comments(src, lang):
    if lang == "alien":
        pat = re.compile(r';[^\n]*|"(?:\\.|[^"\\])*(?:"|\\?$)|\|(?:\\.|[^|\\])*(?:\||\\?$)', re.S)
        return pat.sub(lambda m: "" if m.group(0).startswith(";") else m.group(0), src)
    if lang == "python":
        return strip_comments_python(src)
    if lang == "erlang":
        pat = re.compile(
            r'\$(?:\\(?:[0-7]{1,3}|x[0-9a-fA-F]{2}|x\{[0-9a-fA-F]+\}|\^.|.)|.)'
            r'|%[^\n]*|"(?:\\.|[^"\\])*(?:"|\\?$)|\'(?:\\.|[^\'\\])*(?:\'|\\?$)',
            re.S,
        )
        return pat.sub(lambda m: "" if m.group(0).startswith("%") else m.group(0), src)
    if lang == "rust":
        return strip_comments_rust(src)
    if lang == "go":
        pat = re.compile(
            r'//[^\n]*|/\*(?:[^*]|\*(?!/))*(?:\*/|$)|`[^`]*`|"(?:\\.|[^"\\])*(?:"|\\?$)|\'(?:\\.|[^\'\\])*\'',
            re.S,
        )
    else:  # c
        pat = re.compile(
            r'//[^\n]*|/\*(?:[^*]|\*(?!/))*(?:\*/|$)|"(?:\\.|[^"\\])*(?:"|\\?$)|\'(?:\\.|[^\'\\])*\'',
            re.S,
        )
    def repl(m):
        t = m.group(0)
        if t.startswith("//"):
            return ""
        if t.startswith("/*"):
            nl = t.count("\n")
            return "\n" * nl if nl else " "
        return t
    return pat.sub(repl, src)

_LEX_PATTERNS = {
    "alien": re.compile(r'"(?:\\.|[^"\\])*"|\|(?:\\.|[^|\\])*\||#\(|\(|\)|\'|[^\s()\'";]+'),
    "erlang": re.compile(
        r'\$(?:\\(?:[0-7]{1,3}|x[0-9a-fA-F]{2}|x\{[0-9a-fA-F]+\}|\^.|.)|.)'
        r'|"(?:\\.|[^"\\])*"'
        r'|\'(?:\\.|[^\'\\])*\''
        r'|=:=|=/=|==|/=|=<|>=|->|<-|<=|=>|:=|<<|>>|\+\+|--|\|\||::|\.\.|#\{'
        r'|\d+#[0-9a-zA-Z_]+|\d+(?:\.\d+)?(?:[eE][+-]?\d+)?'
        r'|[A-Za-z_][A-Za-z0-9_@]*'
        r'|[^\s]'
    ),
    "go": re.compile(
        r'`[^`]*`'
        r'|"(?:\\.|[^"\\])*"'
        r'|\'(?:\\(?:x[0-9a-fA-F]{2}|u[0-9a-fA-F]{4}|U[0-9a-fA-F]{8}|[0-7]{3}|.)|[^\'\\])\''
        r'|&\^=|<<=|>>=|\.\.\.|:=|<-|&\^|==|!=|<=|>=|&&|\|\||<<|>>|\+\+|--|[+\-*/%&|^]='
        r'|0[xXbBoO][0-9a-fA-F_]+|\d+(?:\.\d+)?(?:[eE][+-]?\d+)?'
        r'|[A-Za-z_][A-Za-z0-9_]*'
        r'|[^\s]'
    ),
    "rust": re.compile(
        r'b?r(#*)"[\s\S]*?"\1'
        r'|b?"(?:\\.|[^"\\])*"'
        r'|b?\'(?:\\(?:x[0-9a-fA-F]{2}|u\{[0-9a-fA-F]+\}|.)|[^\'\\])\''
        r'|\'[A-Za-z_][A-Za-z0-9_]*'
        r'|<<=|>>=|\.\.=|\.\.|::|->|=>|==|!=|<=|>=|&&|\|\||<<|>>|[+\-*/%&|^]='
        r'|0[xXbBoO][0-9a-fA-F_]+|\d[0-9_]*(?:\.\d[0-9_]*)?(?:[eE][+-]?\d+)?(?:[iu](?:8|16|32|64|128|size)|f(?:32|64))?'
        r'|[A-Za-z_][A-Za-z0-9_]*'
        r'|[^\s]'
    ),
    "c": re.compile(
        r'"(?:\\.|[^"\\])*"'
        r'|\'(?:\\(?:x[0-9a-fA-F]{1,2}|[0-7]{1,3}|.)|[^\'\\])\''
        r'|<<=|>>=|->|==|!=|<=|>=|&&|\|\||<<|>>|\+\+|--|[+\-*/%&|^]='
        r'|0[xXbB][0-9a-fA-F]+[uUlL]*|\d+(?:\.\d+)?(?:[eE][+-]?\d+)?[uUlLfF]*'
        r'|[A-Za-z_][A-Za-z0-9_]*'
        r'|[^\s]'
    ),
}

def count_lex_tokens(code_text, lang):
    if lang == "python":
        skip = {
            tokenize.ENCODING, tokenize.NL, tokenize.NEWLINE,
            tokenize.INDENT, tokenize.DEDENT, tokenize.ENDMARKER,
            tokenize.COMMENT,
        }
        return sum(
            1
            for tok in tokenize.generate_tokens(io.StringIO(code_text).readline)
            if tok.type not in skip
        )
    pat = _LEX_PATTERNS[lang]
    return sum(1 for _ in pat.finditer(code_text))

def code_stats(path, lang):
    txt = open(path, encoding="utf-8").read()
    lines = txt.splitlines()
    nonblank = sum(1 for ln in lines if ln.strip())
    stripped = strip_comments(txt, lang)
    code_lines = [ln.rstrip() for ln in stripped.splitlines() if ln.strip()]
    code_text = "\n".join(code_lines) + ("\n" if code_lines else "")
    code_bytes_utf8 = code_text.encode("utf-8")
    code_bytes = len(code_bytes_utf8)
    code_lex = count_lex_tokens(code_text, lang)
    code_gzip = len(gzip.compress(code_bytes_utf8, compresslevel=9))
    return {
        "loc": len(lines),
        "nonblank": nonblank,
        "bytes": len(txt.encode("utf-8")),
        "lex_tokens": code_lex,
        "est_llm_tokens": round(len(txt) / 4.0),
        "code_loc": len(code_lines),
        "code_bytes": code_bytes,
        "code_est_llm_tokens": round(code_bytes / 4.0),
        "code_lex_tokens": code_lex,
        "code_gzip_bytes": code_gzip,
    }

GO_VERSION = query_go_version()
ERL_LABEL = query_erl_otp_label()

print("\n--- 1. Cold Compile Times (median of 3) & Binary Sizes ---", flush=True)
comp_specs = [
    ("alien_pure",  [ALIEN_COMP, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", SRC_ALIEN, "--out-elf", BIN_ALIEN], BIN_ALIEN, None),
    ("alien_o2",    [ALIEN_COMP, "--call", "xa-compile-to-elf-o2", "--aln-file-arg", SRC_ALIEN, "--out-elf", BIN_ALIEN_O2], BIN_ALIEN_O2, None),
    ("c_o0",        ["gcc", "-O0", "-std=c11", "-Wall", "-Wextra", "-pthread", SRC_C, "-ldl", "-o", BIN_C_O0], BIN_C_O0, None),
    ("c_o2",        ["gcc", "-O2", "-std=c11", "-Wall", "-Wextra", "-pthread", SRC_C, "-ldl", "-o", BIN_C_O2], BIN_C_O2, None),
    ("rust_o0",     ["rustc", "-C", "opt-level=0", SRC_RS, "-o", BIN_RS_O0], BIN_RS_O0, None),
    ("rust_o",      ["rustc", "-O", SRC_RS, "-o", BIN_RS_O], BIN_RS_O, None),
    ("go",          ["go", "build", "-o", BIN_GO, SRC_GO], BIN_GO, None),
    ("erlang",      ["erlc", "-o", ERL_EBIN, SRC_ERL], BIN_ERL, ERL_ENV),
]
def arm_available(name):
    if name.startswith("c_"):
        return HAVE_GCC
    if name.startswith("rust_"):
        return HAVE_RUSTC
    if name == "go":
        return HAVE_GO
    if name == "erlang":
        return HAVE_ERL
    return True

comp_specs = [c for c in comp_specs if arm_available(c[0])]
results = {"compile": {}, "code": {}, "workloads": {}}
for k, p in [
    ("alien", SRC_ALIEN),
    ("python", SRC_PY),
    ("erlang", SRC_ERL),
    ("go", SRC_GO),
    ("rust", SRC_RS),
    ("c", SRC_C),
]:
    if os.path.exists(p):
        results["code"][k] = code_stats(p, k)
if not HAVE_GCC:
    SKIPPED.append("C arms (gcc not found)")
if not HAVE_RUSTC:
    SKIPPED.append("Rust arms (rustc not found)")
if not HAVE_GO:
    SKIPPED.append("Go arm (go not found)")
if not HAVE_ERL:
    SKIPPED.append("Erlang arm (erl/erlc not found)")

# CPython has no separate compile step: 0.0 ms means "not applicable", NOT "instant"; the arm's cost is in the workload times.
# The interpreter version is derived at run time (this harness runs under the same python3 that executes the Python arm).
PY_LABEL = "CPython " + platform.python_version()
results["compile"]["python"] = {"med_ms": 0.0, "min_ms": 0.0, "bin_bytes": 0, "ldd": PY_LABEL}
for name, cmd, bpath, env in comp_specs:
    med, mn, _ = time_cmd(cmd, reps=3, env=env)
    sz = os.path.getsize(bpath)
    ld = ERL_LABEL if name == "erlang" else ldd_kind(bpath)
    entry = {"med_ms": round(med, 2), "min_ms": round(mn, 2), "bin_bytes": sz, "ldd": ld}
    if name == "go":
        entry["go_version"] = GO_VERSION
    results["compile"][name] = entry
    extra = f" | {GO_VERSION}" if name == "go" and GO_VERSION else ""
    print(f"  {name:12s}: compile med={med:7.1f} ms (min={mn:7.1f} ms) | bin={sz:9,d} B | {ld}{extra}", flush=True)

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
        ("go",      [BIN_GO] + wargs, 1 if wname == "live_codegen" else default_reps),
        ("erlang",  ["erl", "+S", "4:4", "-noshell", "-pa", ERL_EBIN, "-run", "mini_alien", "main"] + wargs, 3 if wname == "live_codegen" else default_reps),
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
    print(f"\n[PASS] ALL 4 WORKLOADS BIT-FOR-BIT IDENTICAL ACROSS Alien (-O1/-O2), C (-O0/-O2), RUST (-O0/-O), GO, ERLANG ({ERL_LABEL}), AND " + PY_LABEL.upper() + "!", flush=True)
else:
    for sk in SKIPPED:
        print(f"[SKIP] {sk}", flush=True)
    print("[SKIP] PARTIAL RUN: workloads are bit-for-bit identical across the arms that ran, but the full 6-language comparison was NOT performed (not a full PASS); committed bench/results.json left untouched", flush=True)
print(f"Saved results -> {out_json}", flush=True)
PYEOF

UPDATE_BENCH_DOCS="${UPDATE_BENCH_DOCS:-1}"
if [ "$UPDATE_BENCH_DOCS" = "1" ] && [ "$HAVE_GCC" = "1" ] && [ "$HAVE_RUSTC" = "1" ] && [ "$HAVE_GO" = "1" ] && [ "$HAVE_ERL" = "1" ] && [ -f "$ROOT/scripts/update-bench-docs.py" ]; then
  echo ""
  echo "--- 3. Updating Benchmark Charts & Docs ---"
  python3 "$ROOT/scripts/update-bench-docs.py"
fi
