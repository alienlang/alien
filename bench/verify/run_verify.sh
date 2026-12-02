#!/usr/bin/env bash
# Requires bash (pipefail, arrays). If started by plain sh/dash, re-exec under bash or fail clearly.
if [ -z "${BASH_VERSION:-}" ]; then
  if command -v bash >/dev/null 2>&1; then exec bash "$0" "$@"; fi
  echo "ERROR: bench/verify/run_verify.sh requires bash, which was not found" >&2
  exit 1
fi
set -euo pipefail
# Fail closed when a base tool this script's accounting depends on is missing (never report PASS without counting).
for _t in grep sed sort tr mktemp cat rm; do
  command -v "$_t" >/dev/null 2>&1 || { echo "[FAIL] bench/verify/run_verify.sh: required base tool '$_t' not found (cannot count skipped checks; nothing was verified)" >&2; exit 1; }
done

# Hang guard: run a step under timeout(1) when available (generous limit; VERIFY_STEP_TIMEOUT seconds, default 3600).
# A timeout exits 124 and therefore fails the (set -e) script instead of blocking forever.
VERIFY_STEP_TIMEOUT="${VERIFY_STEP_TIMEOUT:-3600}"
case "$VERIFY_STEP_TIMEOUT" in ''|*[!0-9]*) VERIFY_STEP_TIMEOUT=3600;; esac
with_timeout() {
  if command -v timeout >/dev/null 2>&1; then timeout "$VERIFY_STEP_TIMEOUT" "$@"; else "$@"; fi
}

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
VERIFY_DIR="$ROOT/bench/verify"
COMPILER="$ROOT/build/alien-compiler"
ALIEN_LEAN="$ROOT/build/alien-lean"
ALIEN_OPT="$ROOT/build/alien-opt"
ALIEN_IR_VERIFY="$ROOT/build/alien-ir-verify"

export PATH="$HOME/.local/bin:$HOME/.local/lean4/bin:$HOME/.elan/bin:$PATH"

# --- Honest final headline: a run with skipped sub-checks is never a plain PASS. ---
# skip_tools FILE: comma list of tools named by "<tool> not found" / "(<tool> not found)" in a skip log.
skip_tools() { sed -E -n 's#.*[: (]([A-Za-z0-9_/.-]+) not found.*#\1#p' "$1" | sort -u | tr '\n' ',' | sed 's/,$//; s/,/, /g'; }
# final_headline KIND SKIPFILE: KIND is COMPLETE (full run) or PARTIAL (stages did not run).
# Fails closed (rc 1, never a PASS line) on an unknown KIND, an unreadable skip log, or a failed count.
final_headline() {
  kind="$1"; sf="$2"
  case "$kind" in COMPLETE|PARTIAL) ;; *) echo "[FAIL] WORKLOAD 5 FORMAL VERIFIABILITY BENCHMARK: unknown summary kind '$kind' (cannot classify run)"; return 1;; esac
  [ -r "$sf" ] || { echo "[FAIL] WORKLOAD 5 FORMAL VERIFIABILITY BENCHMARK: skip log '$sf' unreadable (cannot count skipped checks)"; return 1; }
  grc=0; n="$(grep -c . "$sf" 2>/dev/null)" || grc=$?
  # grep -c exits 1 with "0" when nothing matches (valid); exit >1 or a non-numeric count is a failure to count, never "0 skipped".
  case "$n" in ''|*[!0-9]*) grc=2;; esac
  if [ "$grc" -gt 1 ]; then echo "[FAIL] WORKLOAD 5 FORMAL VERIFIABILITY BENCHMARK: could not count skipped checks in '$sf' (grep failed, rc=$grc)"; return 1; fi
  if [ "$n" -gt 0 ]; then
    tools="$(skip_tools "$sf")"
    echo "SKIPPED:"; sed 's/^/  /' "$sf"
    if [ "$kind" = PARTIAL ]; then
      echo "[PARTIAL] WORKLOAD 5 FORMAL VERIFIABILITY BENCHMARK: PARTIAL -- $n skipped (${tools:-see above}); NOT a full pass, verif_results.json left untouched"
    else
      echo "[PASS-WITH-SKIPS] WORKLOAD 5 FORMAL VERIFIABILITY BENCHMARK COMPLETE (0 sorry, 0 sorryAx) -- $n skipped check(s): ${tools:-see above}; skipped checks are NOT verified"
    fi
  elif [ "$kind" = COMPLETE ]; then
    echo "[PASS] WORKLOAD 5 FORMAL VERIFIABILITY BENCHMARK COMPLETE (0 sorry, 0 sorryAx; 0 checks skipped)"
  else
    echo "[PARTIAL] WORKLOAD 5 FORMAL VERIFIABILITY BENCHMARK: PARTIAL -- proof stages did not run; NOT a full pass, verif_results.json left untouched"
  fi
}

validate_lean_selftest_log() {
  _lf="$1"
  if [ ! -f "$_lf" ] || [ -L "$_lf" ] || [ ! -r "$_lf" ]; then
    echo "[FAIL] --lean-selftest-log '$_lf' is missing, a symlink, or unreadable" >&2
    return 1
  fi
  if ! grep -qE '^SELF-TEST ALL PASSED in [0-9]+(\.[0-9]+)? ms$' "$_lf"; then
    echo "[FAIL] --lean-selftest-log '$_lf' missing an anchored 'SELF-TEST ALL PASSED in N ms' line" >&2
    return 1
  fi
  # unanchored: also catches ANSI-prefixed markers
  if grep -qE '\[FAIL\]|SELF-TEST FAILED|\[SKIP\]|SKIPPED CHECKS' "$_lf"; then
    echo "[FAIL] --lean-selftest-log '$_lf' contains [FAIL]/[SKIP]/FAILED markers (only a complete, skip-free pass can be reused)" >&2
    return 1
  fi
  _np="$(grep -cE '^\[PASS\] ' "$_lf" || true)"
  case "$_np" in ''|*[!0-9]*) _np=0 ;; esac
  if [ "$_np" -lt 13 ]; then
    echo "[FAIL] --lean-selftest-log '$_lf' has $_np [PASS] checks (expected >= 13: truncated or partial log)" >&2
    return 1
  fi
  return 0
}

# validate_ir_verify_log FILE: fail-closed structural validation of a reused alien-ir-verify --self-test log.
# Exactly one strict IR-VERIFY PASS summary; no FAIL markers; [SKIP] lines only alongside an
# elf_vs_gas=SKIPPED(...) summary (and vice versa). The numeric thresholds are re-checked by the gate.
validate_ir_verify_log() {
  _il="$1"
  if [ ! -f "$_il" ] || [ -L "$_il" ] || [ ! -r "$_il" ]; then
    echo "[FAIL] --ir-verify-log '$_il' is missing, a symlink, or unreadable" >&2
    return 1
  fi
  if grep -qE 'IR-VERIFY FAIL|\[FAIL\]' "$_il"; then
    echo "[FAIL] --ir-verify-log '$_il' contains failure markers" >&2
    return 1
  fi
  _ns="$(grep -cE '^[[:space:]]*IR-VERIFY PASS \([0-9]+ ms\): ' "$_il" || true)"
  _na="$(grep -c 'IR-VERIFY' "$_il" || true)"
  if [ "$_ns" != 1 ] || [ "$_na" != 1 ]; then
    echo "[FAIL] --ir-verify-log '$_il' must contain exactly one IR-VERIFY PASS summary (found pass=$_ns any=$_na)" >&2
    return 1
  fi
  _hs=0; grep -qE '\[SKIP\]' "$_il" && _hs=1
  _hk=0; grep -qE 'elf_vs_gas=SKIPPED\(' "$_il" && _hk=1
  if [ "$_hs" != "$_hk" ]; then
    echo "[FAIL] --ir-verify-log '$_il' has inconsistent [SKIP] lines vs elf_vs_gas summary" >&2
    return 1
  fi
  return 0
}

DO_SUMMARY_SELFTEST=0
LEAN_SELFTEST_LOG=""
IR_VERIFY_LOG=""
while [ "$#" -gt 0 ]; do
  case "$1" in
    --summary-selftest)
      DO_SUMMARY_SELFTEST=1
      shift
      ;;
    --lean-selftest-log)
      if [ "$#" -lt 2 ] || [ -z "$2" ]; then
        echo "ERROR: --lean-selftest-log requires a non-empty file path" >&2
        exit 2
      fi
      LEAN_SELFTEST_LOG="$2"
      shift 2
      ;;
    --lean-selftest-log=*)
      LEAN_SELFTEST_LOG="${1#--lean-selftest-log=}"
      if [ -z "$LEAN_SELFTEST_LOG" ]; then
        echo "ERROR: --lean-selftest-log= requires a non-empty file path" >&2
        exit 2
      fi
      shift
      ;;
    --ir-verify-log)
      if [ "$#" -lt 2 ] || [ -z "$2" ]; then
        echo "ERROR: --ir-verify-log requires a non-empty file path" >&2
        exit 2
      fi
      IR_VERIFY_LOG="$2"
      shift 2
      ;;
    --ir-verify-log=*)
      IR_VERIFY_LOG="${1#--ir-verify-log=}"
      if [ -z "$IR_VERIFY_LOG" ]; then
        echo "ERROR: --ir-verify-log= requires a non-empty file path" >&2
        exit 2
      fi
      shift
      ;;
    *)
      echo "ERROR: unknown argument '$1'" >&2
      echo "usage: $0 [--lean-selftest-log FILE] [--ir-verify-log FILE] [--summary-selftest]" >&2
      exit 2
      ;;
  esac
done

if [ "$DO_SUMMARY_SELFTEST" = 1 ]; then
  t="$(mktemp -d)"; ok=1
  : > "$t/none"; printf '%s\n' "[SKIP] Live IR Verifier encoder ELF64-vs-GAS cross-check: objdump not found" > "$t/one"
  printf '%s\n' "[SKIP] proof orchestration: python3 not found" > "$t/py"
  final_headline COMPLETE "$t/none" > "$t/o1"; final_headline COMPLETE "$t/one" > "$t/o2"; final_headline PARTIAL "$t/py" > "$t/o3"
  grep -q '^\[PASS\] WORKLOAD 5 .*0 checks skipped' "$t/o1" || { echo "[FAIL] selftest: clean run must be plain PASS"; ok=0; }
  grep -q '^\[PASS-WITH-SKIPS\] .*1 skipped check(s): objdump' "$t/o2" || { echo "[FAIL] selftest: skipped elf_vs_gas must be PASS-WITH-SKIPS"; ok=0; }
  grep -q '^\[PASS\]' "$t/o2" && { echo "[FAIL] selftest: skipped run printed plain PASS"; ok=0; }
  grep -q '^SKIPPED:' "$t/o2" || { echo "[FAIL] selftest: missing SKIPPED list"; ok=0; }
  grep -q '^\[PARTIAL\] .*python3' "$t/o3" || { echo "[FAIL] selftest: python3-missing must be PARTIAL"; ok=0; }
  # regression: PARTIAL with zero skips is never a plain PASS; failure to count (unreadable log, bad kind, grep missing) fails closed
  : > "$t/zero"
  final_headline PARTIAL "$t/zero" > "$t/o4" || { echo "[FAIL] selftest: PARTIAL zero-skip must not fail"; ok=0; }
  grep -q '^\[PASS\]' "$t/o4" && { echo "[FAIL] selftest: PARTIAL with 0 skips printed plain PASS"; ok=0; }
  grep -q '^\[PARTIAL\]' "$t/o4" || { echo "[FAIL] selftest: PARTIAL with 0 skips must print PARTIAL"; ok=0; }
  if final_headline COMPLETE "$t/missing-log" > "$t/o5"; then echo "[FAIL] selftest: unreadable skip log must fail"; ok=0; fi
  grep -q '^\[PASS' "$t/o5" && { echo "[FAIL] selftest: unreadable skip log printed a PASS"; ok=0; }
  if final_headline BOGUS "$t/none" > "$t/o6"; then echo "[FAIL] selftest: unknown kind must fail"; ok=0; fi
  grep -q '^\[PASS' "$t/o6" && { echo "[FAIL] selftest: unknown kind printed a PASS"; ok=0; }
  if ( grep() { return 2; }; final_headline COMPLETE "$t/none" > "$t/o7" ); then echo "[FAIL] selftest: failing grep must not read as 0 skipped"; ok=0; fi
  grep -q '^\[PASS' "$t/o7" && { echo "[FAIL] selftest: failing grep printed a PASS"; ok=0; }
  # regression: the FULL!=1 branch (lean or python3 missing: proof stages did not run) must never exit 0
  _blk="$(sed -n '/^if \[ "\$FULL" != 1 \]; then$/,/^fi$/p' "$0")"
  if [ -z "$_blk" ] || printf '%s\n' "$_blk" | grep -q 'exit 0'; then echo "[FAIL] selftest: FULL!=1 branch must fail closed (no 'exit 0')"; ok=0; fi
  # regression: fail-closed --lean-selftest-log validation and CLI flag exit-2 checks
  _p13=""; for _i in 1 2 3 4 5 6 7 8 9 10 11 12 13; do _p13="$_p13[PASS] check-$_i -- ok
"; done
  printf '%s\n' "all checks ok" > "$t/lean_nopass"
  printf '%s' "$_p13" > "$t/lean_skip"; printf '%s\n' "  [SKIP] lean kernel: lean not found" "SELF-TEST ALL PASSED in 1.0 ms" >> "$t/lean_skip"
  printf '%s' "$_p13" > "$t/lean_ansi"; printf '\033[33m[SKIP]\033[0m x: lean not found\nSELF-TEST ALL PASSED in 1.0 ms\n' >> "$t/lean_ansi"
  printf '%s' "$_p13" > "$t/lean_fail"; printf '%s\n' "[FAIL] live-lean4 -- boom" "SELF-TEST ALL PASSED in 1.0 ms" >> "$t/lean_fail"
  printf '%s\n' "SELF-TEST ALL PASSED in 1.0 ms" > "$t/lean_trunc"
  printf '%s' "$_p13" > "$t/lean_unanch"; printf '%s\n' "note: expected SELF-TEST ALL PASSED here" >> "$t/lean_unanch"
  printf '%s' "$_p13" > "$t/lean_ok"; printf '%s\n' "SELF-TEST ALL PASSED in 12.3 ms" >> "$t/lean_ok"
  ln -s "$t/lean_ok" "$t/lean_link"
  for _bad in missing-lean-log lean_nopass lean_skip lean_ansi lean_fail lean_trunc lean_unanch lean_link; do
    if ( validate_lean_selftest_log "$t/$_bad" 2>/dev/null ); then
      echo "[FAIL] selftest: --lean-selftest-log '$_bad' must be rejected"; ok=0
    fi
  done
  if ! ( validate_lean_selftest_log "$t/lean_ok" 2>/dev/null ); then
    echo "[FAIL] selftest: valid --lean-selftest-log must pass"; ok=0
  fi
  # regression: fail-closed --ir-verify-log validation
  _irp='IR-VERIFY PASS (5 ms): targets=4x2 fns=1 insts=1 neg_rejected=40/40 sizes="OK:3412" elf_vs_gas=3384/3384 exact_match=100%'
  _irs='IR-VERIFY PASS (5 ms): targets=4x2 fns=1 insts=1 neg_rejected=40/40 sizes="OK:3412" elf_vs_gas=SKIPPED(objdump not found)'
  printf '%s\n' "$_irp" > "$t/ir_ok"
  printf '%s\n' "[SKIP] encoder ELF64-vs-objdump (and GAS) cross-check: objdump not found" "$_irs" > "$t/ir_skip_ok"
  printf '%s\n' "IR-VERIFY FAIL (10 ms): boom" "$_irp" > "$t/ir_fail"
  printf '%s\n' "$_irp" "$_irp" > "$t/ir_dup"
  printf '%s\n' "$_irs" "$_irp" > "$t/ir_dup_skip"
  printf '%s\n' "[SKIP] encoder ELF64-vs-GAS cross-check: as not found" "$_irp" > "$t/ir_skip_bad"
  printf '%s\n' "no summary" > "$t/ir_none"
  ln -s "$t/ir_ok" "$t/ir_link"
  for _bad in missing-ir-log ir_fail ir_dup ir_dup_skip ir_skip_bad ir_none ir_link; do
    if ( validate_ir_verify_log "$t/$_bad" 2>/dev/null ); then
      echo "[FAIL] selftest: --ir-verify-log '$_bad' must be rejected"; ok=0
    fi
  done
  for _good in ir_ok ir_skip_ok; do
    if ! ( validate_ir_verify_log "$t/$_good" 2>/dev/null ); then
      echo "[FAIL] selftest: valid --ir-verify-log '$_good' must pass"; ok=0
    fi
  done
  for _args in "--bogus-flag" "--lean-selftest-log" "--ir-verify-log" "--lean-selftest-log=" "--ir-verify-log="; do
    _rc=0; bash "$0" $_args >/dev/null 2>&1 || _rc=$?
    [ "$_rc" = 2 ] || { echo "[FAIL] selftest: '$_args' must exit 2 (got $_rc)"; ok=0; }
  done
  rm -rf -- "$t"
  if [ "$ok" = 1 ]; then echo "[PASS] run_verify.sh summary-selftest"; exit 0; fi
  exit 1
fi

detect_verify_jobs() {
  _vj="${VERIFY_JOBS:-}"
  if [ -n "$_vj" ]; then
    case "$_vj" in
      *[!0-9]*) _vj="" ;;
      *)
        _vj="$(printf '%s' "$_vj" | sed 's/^0*//')"
        if [ -n "$_vj" ] && [ "$_vj" -ge 1 ]; then
          [ "$_vj" -le 16 ] || _vj=16
          printf '%s\n' "$_vj"
          return 0
        fi
        _vj="" ;;
    esac
  fi
  if command -v nproc >/dev/null 2>&1; then _vj="$(nproc 2>/dev/null || true)"; fi
  if [ -z "$_vj" ] && command -v getconf >/dev/null 2>&1; then _vj="$(getconf _NPROCESSORS_ONLN 2>/dev/null || true)"; fi
  case "$_vj" in ''|*[!0-9]*) _vj=4;; *) _vj="$(printf '%s' "$_vj" | sed 's/^0*//')";; esac
  [ -n "$_vj" ] || _vj=4
  [ "$_vj" -ge 1 ] || _vj=4
  [ "$_vj" -le 8 ] || _vj=8
  printf '%s\n' "$_vj"
}

# --- Dependency preflight: only the Linux kernel + build/alien* are required; lean and
# python3 are OPTIONAL and gate the Lean proof / auditor stages (explicit [SKIP], never PASS).
LEAN_BIN=""
case "${HOME:-}" in
  /*)
    case "$HOME" in
      */..|*/../*|*$'\n'*) ;;
      *)
        for _cand in "$HOME/.local/lean4/bin/lean" "$HOME/.local/bin/lean" "$HOME/.elan/bin/lean"; do
          if [ -f "$_cand" ] && [ -x "$_cand" ]; then LEAN_BIN="$_cand"; break; fi
        done ;;
    esac ;;
esac
if [ -z "$LEAN_BIN" ]; then
  _cand="$(command -v lean 2>/dev/null || true)"
  if [ -n "$_cand" ] && [ -f "$_cand" ] && [ -x "$_cand" ]; then LEAN_BIN="$_cand"; fi
fi
HAVE_PY=0
if command -v python3 >/dev/null 2>&1; then HAVE_PY=1; fi
FULL=1
PRE_SKIPS="$(mktemp)"; trap 'rm -f -- "$PRE_SKIPS"' EXIT
echo "=== Alien Workload 5: Formal Verifiability Benchmark ==="
echo "--- dependency preflight ---"
if [ -n "$LEAN_BIN" ]; then
  LEAN_VER="$("$LEAN_BIN" --version | head -n1)"
  echo "  lean: $LEAN_BIN ($LEAN_VER)"
else
  LEAN_VER=""
  echo "  lean: MISSING"
  echo "[SKIP] Lean 4 proof stages (extraction kernel checks, security suites, live bridges): lean not found"
  echo "[SKIP] Lean 4 proof stages (extraction kernel checks, security suites, live bridges): lean not found" >> "$PRE_SKIPS"
  FULL=0
fi
if [ "$HAVE_PY" = 1 ]; then
  echo "  python3: $(command -v python3)"
else
  echo "  python3: MISSING"
  echo "[SKIP] proof orchestration + verification-surface auditor (bench/verify/*.py): python3 not found"
  echo "[SKIP] proof orchestration + verification-surface auditor (bench/verify/*.py): python3 not found" >> "$PRE_SKIPS"
  FULL=0
fi
echo "--- end preflight ---"

echo ""
echo "--- Step 1: Check native compiler and verification tools ---"
for tool in "$COMPILER" "$ALIEN_LEAN" "$ALIEN_OPT" "$ALIEN_IR_VERIFY"; do
  if [ ! -x "$tool" ]; then
    echo "ERROR: $tool is missing. Run make all first." >&2
    exit 1
  fi
done

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/alien_verify_run.XXXXXXXX")"
_VTC_PID=""
trap '[ -z "${_VTC_PID:-}" ] || { kill "$_VTC_PID" 2>/dev/null || true; wait "$_VTC_PID" 2>/dev/null || true; }; rm -rf "$TMP_DIR"; rm -f -- "$PRE_SKIPS"' EXIT
VERIFY_JOBS="$(detect_verify_jobs)"

# Overlap Step 3 native pure-by-default compilation of verif_targets.aln with Step 2 self-test
# (both are independent; Step 2 output is printed first, then Step 3's exit status is checked).
_VTC_LOG="$TMP_DIR/verif_targets_compile.log"
with_timeout "$COMPILER" --call xa-compile-to-elf-packed \
  --aln-file-arg "$VERIFY_DIR/verif_targets.aln" \
  --out-elf "$TMP_DIR/verif_targets.elf" >"$_VTC_LOG" 2>&1 &
_VTC_PID=$!

echo ""
echo "--- Step 2: Run build/alien-lean --self-test ---"
if [ -n "$LEAN_SELFTEST_LOG" ]; then
  validate_lean_selftest_log "$LEAN_SELFTEST_LOG" || exit 1
  SELF_TEST_OUT="$(cat -- "$LEAN_SELFTEST_LOG")"
  echo "[OK] Reused verified alien-lean --self-test output"
else
  if [ -n "$LEAN_BIN" ]; then
    SELF_TEST_OUT="$(with_timeout "$ALIEN_LEAN" --self-test --lean "$LEAN_BIN" --jobs "$VERIFY_JOBS")"
  else
    SELF_TEST_OUT="$(with_timeout "$ALIEN_LEAN" --self-test --jobs "$VERIFY_JOBS")"
  fi
  echo "$SELF_TEST_OUT"
fi

echo ""
echo "--- Step 3: Verify verif_targets.aln compiles cleanly & Extract Lean 4 ---"
_VTC_RC=0
wait "$_VTC_PID" || _VTC_RC=$?
_VTC_PID=""
if [ "$_VTC_RC" != 0 ]; then
  cat "$_VTC_LOG" >&2
  exit "$_VTC_RC"
fi
echo "[OK] bench/verify/verif_targets.aln passed native pure-by-default compilation"

TIMINGS_JSON="$TMP_DIR/timings.json"

if [ -n "$IR_VERIFY_LOG" ]; then
  validate_ir_verify_log "$IR_VERIFY_LOG" || exit 1
fi

if [ "$FULL" != 1 ]; then
  echo ""
  echo "--- Alien-only checks (no lean/python3 needed) ---"
  "$ALIEN_OPT" --self-test
  if [ -n "$IR_VERIFY_LOG" ]; then
    IRV_OUT="$(cat -- "$IR_VERIFY_LOG")"; echo "$IRV_OUT"; echo "[OK] Reused verified alien-ir-verify --self-test output"
  else
    IRV_OUT="$("$ALIEN_IR_VERIFY" --self-test)"; echo "$IRV_OUT"
  fi
  printf '%s\n' "$IRV_OUT" | grep -oE 'elf_vs_gas=SKIPPED\([^)]*\)' | sed -E 's#^elf_vs_gas=SKIPPED\((.*)\)$#[SKIP] IR verifier elf_vs_gas cross-check: \1#' >> "$PRE_SKIPS" || true
  echo ""
  # Fail closed: whenever the Lean proof stages did not run (lean OR python3 missing) the verify gate FAILS.
  final_headline PARTIAL "$PRE_SKIPS" || exit 1
  echo "[FAIL] WORKLOAD 5 FORMAL VERIFIABILITY BENCHMARK: the Lean 4 proof stages, axiom audit and audit_verif.py were NOT run (needs lean AND python3); verif_results.json left untouched" >&2
  exit 1
fi

with_timeout python3 - "$COMPILER" "$ALIEN_LEAN" "$ALIEN_OPT" "$ALIEN_IR_VERIFY" "$LEAN_BIN" "$LEAN_VER" "$VERIFY_DIR" "$TMP_DIR" "$TIMINGS_JSON" "$SELF_TEST_OUT" "$IR_VERIFY_LOG" "$VERIFY_JOBS" "$ROOT" <<'PYEOF'
import concurrent.futures, json, os, re, subprocess, sys, threading, time
from pathlib import Path

compiler, alien_lean, alien_opt, alien_ir_verify, lean_bin, lean_ver, verify_dir_s, tmp_dir_s, timings_json, st_out, ir_verify_log_s, verify_jobs_s, root_s = sys.argv[1:14]
verify_jobs = max(1, min(16, int(verify_jobs_s)))
verify_dir = Path(verify_dir_s)
tmp_dir = Path(tmp_dir_s)
verif_targets = verify_dir / "verif_targets.aln"
extracted_lean = tmp_dir / "alien_extracted.lean"
extracted_olean = tmp_dir / "alien_extracted.olean"
opt_rules_olean = tmp_dir / "alien_opt_rules.olean"
compiler_proofs_olean = tmp_dir / "alien_compiler_proofs.olean"
alien_proofs = verify_dir / "alien_proofs.lean"
c_proofs = verify_dir / "c_model_proofs.lean"

sys.path.insert(0, str(verify_dir))
from opt_law_obligations import emit_law_obligations
import audit_verif

# Each audited rule must match the preconditions and sides recorded with the proof model.
opt_rules_src_text = (verify_dir / "alien_opt_rules.lean").read_text(encoding="utf-8")
expected_defs = re.search(
    r"(?m)^BEGIN BUILTIN LAW DEFINITIONS\n(.*?)^END BUILTIN LAW DEFINITIONS$",
    opt_rules_src_text,
    flags=re.DOTALL,
)
if expected_defs is None:
    raise SystemExit("Missing builtin law definitions in alien_opt_rules.lean")
live_defs = subprocess.run(
    [alien_opt, "--list-builtin-law-definitions"], capture_output=True, text=True, check=True,
).stdout
if live_defs != expected_defs[1]:
    raise SystemExit("Builtin optimizer law definitions differ from the Lean proof inventory")
opt_rules = tmp_dir / "alien_opt_rules.lean"
opt_rules.write_text(
    opt_rules_src_text + emit_law_obligations(live_defs),
    encoding="utf-8",
)

SECURITY_SUITES = [
    ("security_invariants", verify_dir / "alien_security_invariants.lean", 140),
    ("opt_rules",           opt_rules,                                    156),
    ("compiler_proofs",     verify_dir / "alien_compiler_proofs.lean",     52),
    ("gc_hamt_proofs",      verify_dir / "alien_gc_hamt_proofs.lean",      25),
    ("actor_sandbox_proofs", verify_dir / "alien_actor_sandbox_proofs.lean", 45),
    ("macro_proofs",        verify_dir / "alien_macro_proofs.lean",        86),
]

# 1. Mechanical extraction timing (median of 5 runs, measured before parallel kernel checks)
ext_times = []
ext_stats = ""
for _ in range(5):
    t0 = time.perf_counter()
    r = subprocess.run(
        [
            alien_lean,
            "--file", str(verif_targets),
            "--out", str(extracted_lean),
            "--module", "AlienExtracted",
            "--stats",
        ],
        capture_output=True, text=True, check=True,
    )
    ext_times.append((time.perf_counter() - t0) * 1000.0)
    ext_stats = r.stdout.strip()
ext_times.sort()
extract_ms = round(ext_times[len(ext_times) // 2], 2)
print(f"  Extraction (median of 5): {extract_ms} ms | {ext_stats}")

# Verify zero forbidden escape-hatch tokens in source files (stripping nested /- -/ & -- comments,
# Char literals like '"', French-quoted idents, raw strings r#"..."#, and regular strings).
# Regex-accelerated state machine + per-file cache avoids 3x redundant char-by-char stripping.
CHAR_LIT_RE = re.compile(r"'(?:\\x[0-9a-fA-F]{2}|\\u[0-9a-fA-F]{4}|\\.|[^'\\\n])'")
_LEAN_CODE_TRIG_RE = re.compile(r'/-|--|"|\'|«|»|!"|r#|[{}]')
_LEAN_BLK_TRIG_RE = re.compile(r'/-|-/')
_LEAN_STR_TRIG_RE = re.compile(r'[\\"]')
_LEAN_ISTR_TRIG_RE = re.compile(r'[\\"{]')

def strip_lean_comments_and_strings(txt: str) -> str:
    out: list[str] = []
    append = out.append
    i = 0
    n = len(txt)
    bdepth = 0
    in_str = False
    in_interp_str = False
    interp_stack: list[int] = []
    code_search = _LEAN_CODE_TRIG_RE.search
    blk_search = _LEAN_BLK_TRIG_RE.search
    str_search = _LEAN_STR_TRIG_RE.search
    istr_search = _LEAN_ISTR_TRIG_RE.search
    while i < n:
        if bdepth > 0:
            m = blk_search(txt, i)
            if m is None:
                nl = txt.count("\n", i)
                if nl:
                    append("\n" * nl)
                break
            pos = m.start()
            if pos > i:
                nl = txt.count("\n", i, pos)
                if nl:
                    append("\n" * nl)
            if txt[pos] == "/":
                bdepth += 1
            else:
                bdepth -= 1
            i = pos + 2
        elif in_str:
            m = str_search(txt, i)
            if m is None:
                nl = txt.count("\n", i)
                if nl:
                    append("\n" * nl)
                break
            pos = m.start()
            if pos > i:
                nl = txt.count("\n", i, pos)
                if nl:
                    append("\n" * nl)
            if txt[pos] == "\\":
                if pos + 1 < n:
                    if txt[pos + 1] == "\n":
                        append("\n")
                    i = pos + 2
                else:
                    i = pos + 1
            else:
                in_str = False
                i = pos + 1
        elif in_interp_str:
            m = istr_search(txt, i)
            if m is None:
                nl = txt.count("\n", i)
                if nl:
                    append("\n" * nl)
                break
            pos = m.start()
            if pos > i:
                nl = txt.count("\n", i, pos)
                if nl:
                    append("\n" * nl)
            ch = txt[pos]
            if ch == "\\":
                if pos + 1 < n:
                    if txt[pos + 1] == "\n":
                        append("\n")
                    i = pos + 2
                else:
                    i = pos + 1
            elif ch == '"':
                in_interp_str = False
                append(" ")
                i = pos + 1
            else:  # '{'
                in_interp_str = False
                interp_stack.append(0)
                append(" ")
                i = pos + 1
        else:
            m = code_search(txt, i)
            if m is None:
                append(txt[i:])
                break
            pos = m.start()
            if pos > i:
                append(txt[i:pos])
            tok = m.group(0)
            if tok == "/-":
                bdepth = 1
                i = pos + 2
            elif tok == "--":
                nl_pos = txt.find("\n", pos + 2)
                i = n if nl_pos == -1 else nl_pos
            elif tok == "{":
                if interp_stack:
                    interp_stack[-1] += 1
                append("{")
                i = pos + 1
            elif tok == "}":
                if interp_stack:
                    if interp_stack[-1] == 0:
                        interp_stack.pop()
                        in_interp_str = True
                        append(" ")
                    else:
                        interp_stack[-1] -= 1
                        append("}")
                else:
                    append("}")
                i = pos + 1
            elif tok == "«":
                j = txt.find("»", pos + 1)
                if j != -1 and "\n" not in txt[pos:j]:
                    append(" ")
                    append(txt[pos + 1 : j])
                    append(" ")
                    i = j + 1
                else:
                    append(" ")
                    i = pos + 1
            elif tok == "»":
                append(" ")
                i = pos + 1
            elif tok == "'":
                prev = txt[pos - 1] if pos > 0 else ""
                if not (prev.isalnum() or prev in ("_", "'") or (prev and ord(prev) >= 128)):
                    cm = CHAR_LIT_RE.match(txt, pos)
                    if cm:
                        append(" ")
                        i = cm.end()
                        continue
                append("'")
                i = pos + 1
            elif tok == '!"':
                prev = txt[pos - 1] if pos > 0 else ""
                if prev.isalnum() or prev in ("_", "'") or (prev and ord(prev) >= 128):
                    in_interp_str = True
                    append(" ")
                    i = pos + 2
                    continue
                append("!")
                i = pos + 1
            elif tok == "r#":
                prev = txt[pos - 1] if pos > 0 else ""
                if not (prev.isalnum() or prev in ("_", "'") or (prev and ord(prev) >= 128)):
                    j = pos + 1
                    while j < n and txt[j] == "#":
                        j += 1
                    if j < n and txt[j] == '"':
                        hashes = j - (pos + 1)
                        close_tok = '"' + ("#" * hashes)
                        k = txt.find(close_tok, j + 1)
                        if k != -1:
                            append("\n" * txt.count("\n", pos, k + len(close_tok)))
                            append(" ")
                            i = k + len(close_tok)
                            continue
                append("r")
                i = pos + 1
            else:  # '"'
                in_str = True
                append(" ")
                i = pos + 1
    return "".join(out)

_LEAN_TEXT_CACHE: dict[Path, tuple[int, int, str, str]] = {}
_LEAN_CACHE_LOCK = threading.Lock()

def read_and_strip_lean(path: Path) -> tuple[str, str]:
    st = path.stat()
    with _LEAN_CACHE_LOCK:
        cached = _LEAN_TEXT_CACHE.get(path)
    if cached is not None and cached[0] == st.st_size and cached[1] == st.st_mtime_ns:
        return cached[2], cached[3]
    raw = path.read_text(encoding="utf-8")
    stripped = strip_lean_comments_and_strings(raw)
    with _LEAN_CACHE_LOCK:
        _LEAN_TEXT_CACHE[path] = (st.st_size, st.st_mtime_ns, raw, stripped)
    return raw, stripped

FORBIDDEN_TOKENS_RE = re.compile(
    r"\b(?:sorry|admit|sorryAx|axiom|opaque|partial|unsafe|native_decide|implemented_by|extern|csimp)\b|#eval\b"
)
# The single mechanically extracted `opaque aUnmodelled` marker in alien_extracted.lean
# (generated by tools/xa_lean.aln) is allowed; all other `opaque` uses are forbidden.
EXTRACTED_AUNMODELLED_RE = re.compile(
    r"(?m)^[ \t]*opaque[ \t]+aUnmodelled[ \t]+\(tag[ \t]*:[ \t]*String\)[ \t]+\(v[ \t]*:[ \t]*AVal\)[ \t]*:[ \t]*AVal[ \t]*$"
)
PUBLIC_THEOREM_RE = re.compile(
    r"(?m)^[ \t]*(?:@\[[^\]]+\][ \t\r\n]*)*(?:(?:protected|scoped|noncomputable)[ \t]+)*theorem[ \t]+([^\s(:{]+)"
)
AXIOM_LINE_RE = re.compile(r"'([^']+)'\s+depends on axioms:\s*\[([^\]]*)\]")
NO_AXIOM_LINE_RE = re.compile(r"'([^']+)'\s+does not depend on any axioms")

def find_forbidden_tokens(path: Path, allow_extracted_aUnmodelled: bool = False) -> list[str]:
    _, code = read_and_strip_lean(path)
    if allow_extracted_aUnmodelled:
        code = EXTRACTED_AUNMODELLED_RE.sub("", code, count=1)
    return FORBIDDEN_TOKENS_RE.findall(code)

def count_sorry_tokens(path: Path, allow_extracted_aUnmodelled: bool = False) -> int:
    return len(find_forbidden_tokens(path, allow_extracted_aUnmodelled=allow_extracted_aUnmodelled))

def list_public_theorems(path: Path) -> list[str]:
    _, code = read_and_strip_lean(path)
    return PUBLIC_THEOREM_RE.findall(code)

ALL_LEAN_FILES = [extracted_lean, alien_proofs, c_proofs] + [spath for _, spath, _ in SECURITY_SUITES]
for lpath in ALL_LEAN_FILES:
    bad_toks = find_forbidden_tokens(lpath, allow_extracted_aUnmodelled=(lpath == extracted_lean))
    if not (not bad_toks):
        raise SystemExit(f"Found forbidden tokens {sorted(set(bad_toks))} in {lpath.name}!")

alien_sorry = count_sorry_tokens(extracted_lean, allow_extracted_aUnmodelled=True) + count_sorry_tokens(alien_proofs)
c_sorry = count_sorry_tokens(c_proofs)
if not (alien_sorry == 0):
    raise SystemExit(f"Found {alien_sorry} forbidden tokens in Alien Lean files!")
if not (c_sorry == 0):
    raise SystemExit(f"Found {c_sorry} forbidden tokens in C model Lean file!")

# Strictly verify ZERO sorry, ZERO sorryAx, and ZERO custom axioms across all checked Lean files!
ALLOWED_AXIOMS = {"propext", "Classical.choice", "Quot.sound"}

def parse_and_verify_axioms(
    output: str, expected_min: int, label: str, expected_theorems: list[str] | None = None
) -> tuple[list[str], int, set[str]]:
    ax_lines = AXIOM_LINE_RE.findall(output)
    no_ax_lines = NO_AXIOM_LINE_RE.findall(output)
    proved_names = {thm for thm, _ in ax_lines} | set(no_ax_lines)
    total_reports = len(ax_lines) + len(no_ax_lines)
    if not (total_reports >= expected_min):
        raise SystemExit(f"{label}: expected >= {expected_min} axiom reports, got {total_reports}")
    if expected_theorems is not None:
        expected_public = len(expected_theorems)
        if not (total_reports >= expected_public):
            raise SystemExit(f"{label}: #print axioms count ({total_reports}) < public theorem count ({expected_public})!")
        if not (len(proved_names) >= expected_public):
            raise SystemExit(f"{label}: unique axiom-audited theorems ({len(proved_names)}) < public theorem count ({expected_public})!")
        missing_theorems = [
            thm for thm in expected_theorems
            if not any(p == thm or p.endswith("." + thm) for p in proved_names)
        ]
        if not (not missing_theorems):
            raise SystemExit(f"{label}: public theorem(s) missing #print axioms report: {missing_theorems}")
    all_axs = set()
    sorry_ax_cnt = 0
    for thm, ax_str in ax_lines:
        axs = [a.strip() for a in ax_str.split(",") if a.strip()]
        for a in axs:
            all_axs.add(a)
            if a == "sorryAx":
                sorry_ax_cnt += 1
            if not (a in ALLOWED_AXIOMS):
                raise SystemExit(f"{label}: forbidden axiom '{a}' in theorem {thm}!")
    if not ("sorryAx" not in output):
        raise SystemExit(f"{label}: sorryAx appeared in Lean output!")
    if not ("uses 'sorry'" not in output and "uses `sorry`" not in output):
        raise SystemExit(f"{label}: sorry warning appeared in Lean output!")
    if not ("warning:" not in output.lower()):
        raise SystemExit(f"{label}: Lean emitted warnings:\n{output}")
    return sorted(all_axs), sorry_ax_cnt, proved_names

# 2. Dependency-pipelined parallel execution under bounded VERIFY_JOBS concurrency:
#    - Precompiles alien_extracted.olean, alien_opt_rules.olean, alien_compiler_proofs.olean once
#    - Launches Wave-2 dependents (alien_proofs, live_ir_o1/o2, opt_cert) the instant their specific
#      .olean completes (no barrier waiting on slower unrelated suites!)
#    - Overlaps non-Lean prep (IR dumps, opt cert emit, seccomp/macro parity probes, alien-ir-verify)
SUITE_OLEANS = {
    "opt_rules": opt_rules_olean,
    "compiler_proofs": compiler_proofs_olean,
}
env = os.environ.copy()
env["LEAN_PATH"] = str(tmp_dir) + (":" + env["LEAN_PATH"] if env.get("LEAN_PATH") else "")
ir_env = os.environ.copy()
ir_env["LEAN_PATH"] = f"{tmp_dir}:{verify_dir}" + (":" + ir_env["LEAN_PATH"] if ir_env.get("LEAN_PATH") else "")
ir_check_re = re.compile(
    r"\.(?:movImm64|shiftImm|aluImm32|regReg|regMem|sibOp|vexOp|vexImm|branchRel8|branchRel|invalidOp)\b"
)

def run_extracted_lean() -> tuple[str, float]:
    ts = time.perf_counter()
    res = subprocess.run(
        [lean_bin, "-o", str(extracted_olean), "alien_extracted.lean"],
        cwd=str(tmp_dir),
        capture_output=True, text=True, check=True, timeout=3600,
    )
    ms = round((time.perf_counter() - ts) * 1000.0, 2)
    out = (res.stdout + "\n" + res.stderr).strip()
    return out, ms

def run_lean_file(path: Path, olean_out: Path | None = None) -> tuple[str, float]:
    ts = time.perf_counter()
    if olean_out is not None:
        cmd = [lean_bin, "-R", str(path.parent), "-o", str(olean_out), str(path)]
    else:
        cmd = [lean_bin, str(path)]
    res = subprocess.run(cmd, capture_output=True, text=True, timeout=3600)
    if res.returncode:
        raise SystemExit(f"Lean failed on {path.name} (exit {res.returncode})\n{res.stdout}{res.stderr}")
    ms = round((time.perf_counter() - ts) * 1000.0, 2)
    out = (res.stdout + "\n" + res.stderr).strip()
    return out, ms

def run_alien_proofs() -> tuple[str, float, list[str], int]:
    if not extracted_olean.exists():
        raise SystemExit("Missing precompiled alien_extracted.olean!")
    t0 = time.perf_counter()
    r_ap = subprocess.run(
        [lean_bin, "alien_proofs.lean"],
        cwd=str(verify_dir),
        capture_output=True, text=True, check=True, env=env,
    )
    ms = round((time.perf_counter() - t0) * 1000.0, 2)
    out = (r_ap.stdout + "\n" + r_ap.stderr).strip()
    axs, sax, _ = parse_and_verify_axioms(
        out, 8, "alien_proofs.lean", expected_theorems=list_public_theorems(alien_proofs)
    )
    return out, ms, axs, sax

def prep_live_ir(ir_label: str, dump_fn: str) -> tuple[Path, int, float]:
    ts = time.perf_counter()
    live_ir_lean = tmp_dir / f"xa_live_ir_{ir_label}.lean"
    subprocess.run(
        [
            compiler,
            "--call", dump_fn,
            "--aln-file-arg", str(verif_targets),
            "--arg", str(live_ir_lean),
        ],
        capture_output=True, text=True, check=True,
    )
    if not (live_ir_lean.exists() and live_ir_lean.stat().st_size > 0):
        raise SystemExit(f"{dump_fn} produced empty output!")
    ir_bad_toks = find_forbidden_tokens(live_ir_lean)
    if ir_bad_toks:
        raise SystemExit(f"Found forbidden tokens {sorted(set(ir_bad_toks))} in {live_ir_lean.name}!")
    raw_ir, _ = read_and_strip_lean(live_ir_lean)
    cnt_i = len(ir_check_re.findall(raw_ir))
    if cnt_i <= 0:
        raise SystemExit(f"{live_ir_lean.name} contained 0 RawEncCheck entries!")
    return live_ir_lean, cnt_i, (time.perf_counter() - ts) * 1000.0

def check_live_ir(ir_label: str, live_ir_lean: Path, cnt_i: int, prep_ms: float) -> tuple[int, list[str], int, int, float]:
    if not compiler_proofs_olean.exists():
        raise SystemExit("Missing precompiled alien_compiler_proofs.olean!")
    ts = time.perf_counter()
    r_ir = subprocess.run(
        [lean_bin, str(live_ir_lean)],
        capture_output=True, text=True, check=True, env=ir_env,
    )
    ir_out = (r_ir.stdout + "\n" + r_ir.stderr).strip()
    ir_axs_i, ir_sax_i, ir_names_i = parse_and_verify_axioms(
        ir_out, 1, live_ir_lean.name, expected_theorems=list_public_theorems(live_ir_lean)
    )
    if "AlienLiveIR.live_ir_encoding_valid" not in ir_names_i:
        raise SystemExit(f"Live IR gate ({ir_label}) missing AlienLiveIR.live_ir_encoding_valid (got {sorted(ir_names_i)})")
    ms = round(prep_ms + (time.perf_counter() - ts) * 1000.0, 2)
    return cnt_i, ir_axs_i, ir_sax_i, len(ir_names_i), ms

def prep_opt_cert() -> tuple[Path, float]:
    opt_cert_in = tmp_dir / "xa_opt_cert_in.aln"
    opt_cert_out_lisp = tmp_dir / "xa_opt_cert_out.aln"
    opt_cert_lean = tmp_dir / "xa_opt_cert.lean"
    opt_cert_in.write_text(
        ";; Representative typed module for live proof-carrying alien-opt certification\n"
        "(def factor-demo ((a i64) (b i64) (c i64)) -> i64\n"
        "  (+ (* a b) (* a c)))\n"
        "(def cancel-demo ((x i64) (y i64)) -> i64\n"
        "  (- (+ x y) y))\n"
        "(def strength-demo ((x i64)) -> i64\n"
        "  (fx* x 8))\n"
        "(def dead-branch-demo ((c bool) (x i64) (y i64)) -> i64\n"
        "  (+ (if t x y) (if c y y)))\n"
        "(def let-demo ((x i64) (y i64)) -> i64\n"
        "  (let* ((a (+ x 0))\n"
        "         (b (fx* a 4)))\n"
        "    (- (+ b y) y)))\n"
        "(def strict-let-demo (x)\n"
        "  (let ((a (car x)))\n"
        "    (if a 1 1)))\n",
        encoding="utf-8",
    )
    t0_oc = time.perf_counter()
    subprocess.run(
        [
            alien_opt,
            "--file", str(opt_cert_in),
            "--out", str(opt_cert_out_lisp),
            "--emit-lean-proof", str(opt_cert_lean),
            "--stats",
        ],
        capture_output=True, text=True, check=True,
    )
    if not (opt_cert_lean.exists() and opt_cert_lean.stat().st_size > 0):
        raise SystemExit("alien-opt --emit-lean-proof produced empty output!")
    oc_bad_toks = find_forbidden_tokens(opt_cert_lean)
    if oc_bad_toks:
        raise SystemExit(f"Found forbidden tokens {sorted(set(oc_bad_toks))} in xa_opt_cert.lean!")
    return opt_cert_lean, (time.perf_counter() - t0_oc) * 1000.0

def check_opt_cert(opt_cert_lean: Path, prep_ms: float) -> tuple[float, list[str], int, set[str]]:
    if not opt_rules_olean.exists():
        raise SystemExit("Missing precompiled alien_opt_rules.olean!")
    t0_oc = time.perf_counter()
    r_oc = subprocess.run(
        [lean_bin, str(opt_cert_lean)],
        capture_output=True, text=True, check=True, env=ir_env,
    )
    ms = round(prep_ms + (time.perf_counter() - t0_oc) * 1000.0, 2)
    oc_out = (r_oc.stdout + "\n" + r_oc.stderr).strip()
    oc_pub_thms = list_public_theorems(opt_cert_lean)
    axs, sax, names = parse_and_verify_axioms(
        oc_out, 8, "xa_opt_cert.lean", expected_theorems=oc_pub_thms
    )
    for req_thm in (
        "AlienOptCert.opt_cert_laws_certified",
        "AlienOptCert.opt_cert_steps_certified",
        "AlienOptCert.opt_factor_demo_sound",
        "AlienOptCert.opt_cancel_demo_sound",
        "AlienOptCert.opt_strength_demo_sound",
        "AlienOptCert.opt_dead_branch_demo_sound",
        "AlienOptCert.opt_let_demo_sound",
        "AlienOptCert.opt_strict_let_demo_sound",
    ):
        if req_thm not in names:
            raise SystemExit(f"Live opt-cert gate missing {req_thm} (got {sorted(names)})")
    return ms, axs, sax, names

_LISP_CMT_RE = re.compile(r';[^\n]*|"(?:\\.|[^"\\])*(?:"|\\?$)', re.DOTALL)

def _strip_lisp_line_comments(txt: str) -> str:
    return _LISP_CMT_RE.sub(lambda m: "" if m.group(0)[0] == ";" else m.group(0), txt)

def run_seccomp_and_macro_parity() -> tuple[int, int, float]:
    # 5d. Automated Live seccomp-bpf Bytecode Parity Gate (src/xa_rt_actors.aln <-> alien_security_invariants.lean)
    rt_actors_path = verify_dir.parent.parent / "src" / "xa_rt_actors.aln"
    rt_actors_code = _strip_lisp_line_comments(rt_actors_path.read_text(encoding="utf-8"))
    rt_bpf = [
        (int(c, 0), int(jt, 0), int(jf, 0), int(k, 0))
        for c, jt, jf, k in re.findall(
            r"\(\s*xa-rt-act-emit-iso-bpf-ins\s+(0x[0-9a-fA-F]+|\d+)\s+(0x[0-9a-fA-F]+|\d+)\s+(0x[0-9a-fA-F]+|\d+)\s+(0x[0-9a-fA-F]+|\d+)\b",
            rt_actors_code,
        )
    ]

    _, sec_inv_code = read_and_strip_lean(verify_dir / "alien_security_invariants.lean")
    lean_nat_consts: dict[str, int] = {}
    for cname, cval in re.findall(
        r"(?m)^\s*abbrev\s+([A-Za-z_][A-Za-z0-9_]*)\s*:\s*Nat\s*:=\s*(0x[0-9a-fA-F]+|\d+)\b",
        sec_inv_code,
    ):
        lean_nat_consts[cname] = int(cval, 0)

    def _resolve_lean_nat(tok: str) -> int:
        if tok in lean_nat_consts:
            return lean_nat_consts[tok]
        return int(tok, 0)

    bpf_m = re.search(
        r"\bdef\s+alienSeccompBpf\s*:\s*List\s+BpfInsn\s*:=\s*\[(.*?)\]",
        sec_inv_code,
        flags=re.DOTALL,
    )
    if bpf_m is None:
        raise SystemExit("Live seccomp-bpf parity gate: missing alienSeccompBpf definition in alien_security_invariants.lean!")
    lean_bpf: list[tuple[int, int, int, int]] = []
    for raw_entry in bpf_m.group(1).split(","):
        entry = raw_entry.strip()
        if not entry:
            continue
        toks = entry.split()
        op = toks[0]
        if op == ".ldW" and len(toks) == 2:
            lean_bpf.append((32, 0, 0, _resolve_lean_nat(toks[1])))
        elif op == ".jeqK" and len(toks) == 4:
            lean_bpf.append((21, _resolve_lean_nat(toks[2]), _resolve_lean_nat(toks[3]), _resolve_lean_nat(toks[1])))
        elif op == ".jsetK" and len(toks) == 4:
            lean_bpf.append((69, _resolve_lean_nat(toks[2]), _resolve_lean_nat(toks[3]), _resolve_lean_nat(toks[1])))
        elif op == ".retK" and len(toks) == 2:
            lean_bpf.append((6, 0, 0, _resolve_lean_nat(toks[1])))
        else:
            raise SystemExit(f"Live seccomp-bpf parity gate: unrecognized BpfInsn entry in Lean: {entry!r}")

    if len(rt_bpf) != 35 or len(lean_bpf) != 35:
        raise SystemExit(
            f"Live seccomp-bpf parity gate: expected 35 instructions in both runtime and Lean, "
            f"got runtime={len(rt_bpf)}, lean={len(lean_bpf)}"
        )
    if rt_bpf != lean_bpf:
        diffs = [
            f"  [{i}] runtime={r} != lean={l}"
            for i, (r, l) in enumerate(zip(rt_bpf, lean_bpf))
            if r != l
        ]
        raise SystemExit("Live seccomp-bpf parity gate MISMATCH:\n" + "\n".join(diffs))

    # 5f. Automated Live Pure-defmacro & XAO Macro-Cache Parity Gate
    #     (src/xa_comp_mod.aln + tools/xa_xao_linker.aln <-> alien_macro_proofs.lean + live compiler probes)
    t0_mac = time.perf_counter()
    comp_mod_path = verify_dir.parent.parent / "src" / "xa_comp_mod.aln"
    comp_mod_code = _strip_lisp_line_comments(comp_mod_path.read_text(encoding="utf-8"))
    linker_path = verify_dir.parent.parent / "tools" / "xa_xao_linker.aln"
    linker_code = _strip_lisp_line_comments(linker_path.read_text(encoding="utf-8"))
    _, macro_proofs_code = read_and_strip_lean(verify_dir / "alien_macro_proofs.lean")

    # Static constant & fix-parity checks between src/xa_comp_mod.aln, tools/xa_xao_linker.aln, and alien_macro_proofs.lean
    m_lean_waves = re.search(r"\babbrev\s+MAX_MACRO_WAVES\s*:\s*Nat\s*:=\s*(\d+)\b", macro_proofs_code)
    m_lean_exps  = re.search(r"\babbrev\s+MAX_MACRO_EXPANSIONS\s*:\s*Nat\s*:=\s*(\d+)\b", macro_proofs_code)
    if m_lean_waves is None or int(m_lean_waves.group(1)) != 16:
        raise SystemExit("Live macro parity gate: MAX_MACRO_WAVES != 16 in alien_macro_proofs.lean!")
    if m_lean_exps is None or int(m_lean_exps.group(1)) != 200000:
        raise SystemExit("Live macro parity gate: MAX_MACRO_EXPANSIONS != 200000 in alien_macro_proofs.lean!")
    if "(>= pass-num 16)" not in comp_mod_code:
        raise SystemExit("Live macro parity gate: missing (>= pass-num 16) wave cap in src/xa_comp_mod.aln!")
    if "(fx>= tot 200000)" not in comp_mod_code:
        raise SystemExit("Live macro parity gate: missing (fx>= tot 200000) expansion cap in src/xa_comp_mod.aln!")
    m_parse_mg = re.search(r"\(def\s+xa-umac-parse-mg-id-loop\b.*?(?=\n\(def\s)", comp_mod_code, flags=re.DOTALL)
    if m_parse_mg is None or "100000000000000" in m_parse_mg.group(0):
        raise SystemExit("Live macro parity gate: xa-umac-parse-mg-id-loop still has 10^14 cutoff (diverges from Lean unbounded Nat)!")
    m_max_mg = re.search(r"\(def\s+xa-umac-max-mg-loop\b.*?(?=\n\(def\s)", comp_mod_code, flags=re.DOTALL)
    if m_max_mg is None or "(vecp x)" not in m_max_mg.group(0):
        raise SystemExit("Live macro parity gate: xa-umac-max-mg-loop missing (vecp x) scanning!")
    m_chk_out_l = re.search(r"\(def\s+__xam_chk_out_l\b[^\n]*", comp_mod_code)
    if m_chk_out_l is None or "(vecp x)" not in m_chk_out_l.group(0) or "__xam_push_vec" not in m_chk_out_l.group(0):
        raise SystemExit("Live macro parity gate: __xam_chk_out_l missing (vecp x) / __xam_push_vec scanning!")

    # Part 5 static parity checks (src/xa_comp_mod.aln)
    for req_def in (
        "(def xa-umac-xam-pre-digits-p ",
        "(def xa-xao-macro-prelude-srcs ",
        "(def xa-umac-def-has-spec-p ",
        "(def xa-xao-collect-mg-pub-syms ",
        "(def xa-xao-collect-mg-priv-syms ",
    ):
        if req_def not in comp_mod_code:
            raise SystemExit(f"Live macro parity gate (Part 5): missing {req_def.strip()} in src/xa_comp_mod.aln!")
    if '"$t:"' in comp_mod_code:
        raise SystemExit('Live macro parity gate (Part 5): forbidden "$t:" namespace prefix hack found in src/xa_comp_mod.aln!')
    if "raw-hmap" in comp_mod_code:
        raise SystemExit("Live macro parity gate (Part 5): forbidden unified raw-hmap found in src/xa_comp_mod.aln!")

    # Part 5 static parity checks (tools/xa_xao_linker.aln)
    for req_tok in (
        "(def xal-sha256-multi-hex ",
        r'"alien-xao-cache-v1\n"',
        '"xmac2"',
        '"xme2"',
    ):
        if req_tok not in linker_code:
            raise SystemExit(f"Live macro parity gate (Part 5): missing {req_tok} in tools/xa_xao_linker.aln!")

    # Live compiler probes via `build/alien-compiler` (run all 11 independent probes concurrently)
    def _run_macro_expand(aln_src: str, tag: str) -> subprocess.CompletedProcess[str]:
        p = tmp_dir / f"macro_parity_{tag}.aln"
        p.write_text(aln_src, encoding="utf-8")
        return subprocess.run(
            [compiler, "--call", "xa-expand-program", "--aln-file-arg", str(p)],
            capture_output=True, text=True,
        )

    def _run_probe_p5() -> subprocess.CompletedProcess[str]:
        u5_path = tmp_dir / "macro_parity_p5_unit.aln"
        p5_path = tmp_dir / "macro_parity_p5_pre.aln"
        u5_path.write_text("(def f (x) x)\n", encoding="utf-8")
        p5_path.write_text('(xao-pre-item "0" (def __xam_push_vec (x) x))\n', encoding="utf-8")
        return subprocess.run(
            [compiler, "--call", "xa-xao-expand-unit", "--aln-file-arg", str(u5_path),
             "--aln-file-arg", str(p5_path), "--arg", "0"],
            capture_output=True, text=True,
        )

    def _run_prelude_srcs(src_text: str, tag: str) -> subprocess.CompletedProcess[str]:
        pp = tmp_dir / f"macro_parity_{tag}_srcs.aln"
        pp.write_text(src_text, encoding="utf-8")
        return subprocess.run(
            [compiler, "--call", "xa-xao-macro-prelude-srcs", "--aln-file-arg", str(pp)],
            capture_output=True, text=True,
        )

    with concurrent.futures.ThreadPoolExecutor(max_workers=min(verify_jobs, 4)) as mpool:
        f_big_id = mpool.submit(
            _run_macro_expand,
            "(defmacro mk-inc (x) `(let ((a# ,x)) (+ a# 1)))\n"
            "(def big-hygiene-test (__mg_999999999999999_a __mg_1000000000000000_a)\n"
            "  (+ __mg_999999999999999_a (+ __mg_1000000000000000_a (mk-inc __mg_1000000000000000_a))))\n",
            "big_id",
        )
        f_huge_id = mpool.submit(
            _run_macro_expand,
            "(defmacro mk-inc (x) `(let ((a# ,x)) (+ a# 1)))\n"
            "(def huge-hygiene-test (__mg_1234567890123456789012345_a)\n"
            "  (+ __mg_1234567890123456789012345_a (mk-inc __mg_1234567890123456789012345_a)))\n",
            "huge_id",
        )
        f_vec_mtop = mpool.submit(
            _run_macro_expand,
            "(defmacro bad-vec-mtop () (vec (sym \"__xa_mod_top\")))\n"
            "(def f () (bad-vec-mtop))\n",
            "vec_mtop",
        )
        f_vec_vlit = mpool.submit(
            _run_macro_expand,
            "(defmacro bad-vec-vlit () (vec (sym \"__xa_vec_lit\")))\n"
            "(def f () (bad-vec-vlit))\n",
            "vec_vlit",
        )
        f_dag2 = mpool.submit(
            _run_macro_expand,
            "(defmacro m-base (e) `(list '+ ,e 1))\n"
            "(defmacro m-top (x) `(let ((v# ,(m-base x))) (* v# 2)))\n"
            "(def f (n) (m-top n))\n",
            "dag2",
        )
        f_cyc2 = mpool.submit(
            _run_macro_expand,
            "(defmacro cyc-a (x) (cyc-b x))\n"
            "(defmacro cyc-b (x) (cyc-a x))\n"
            "(def f (n) (cyc-a n))\n",
            "cyc2",
        )
        f_p5 = mpool.submit(_run_probe_p5)
        f_p6a = mpool.submit(
            _run_prelude_srcs,
            '"(def- helper () 10)\\n(defmacro mg0 (nm) (list \'defmacro nm \'(x) (list \'list \'\'+ (list \'helper) \'x)))\\n"\n'
            '"(def helper () 20)\\n"\n',
            "p6a",
        )
        f_p6b = mpool.submit(
            _run_prelude_srcs,
            '"(def- secret () 42)\\n"\n'
            '"(defmacro mg1 (nm) (list \'defmacro nm \'(x) (list \'list \'\'+ (list \'0:secret) \'x)))\\n"\n',
            "p6b",
        )
        f_p7 = mpool.submit(
            _run_prelude_srcs,
            '"(def- shared () 10)\\n(defmacro mg0 (nm) (list \'defmacro nm \'(x) (list \'list \'\'+ (list \'shared) \'x)))\\n"\n'
            '"(def- shared () 20)\\n(defmacro mg1 (nm) (list \'defmacro nm \'(x) (list \'list \'\'+ (list \'shared) \'x)))\\n"\n',
            "p7",
        )
        f_p8 = mpool.submit(
            _run_macro_expand,
            "(def $t:foo (x) (+ x 99))\n"
            "(struct foo (a i64))\n"
            "(def h ((p foo)) -> i64 (foo-a p))\n"
            "(defmacro use-h (n) (h (make-foo n)))\n"
            "(def main () (use-h 7))\n",
            "p8_val_type_sep",
        )
        r_big_id = f_big_id.result()
        r_huge_id = f_huge_id.result()
        r_vec_mtop = f_vec_mtop.result()
        r_vec_vlit = f_vec_vlit.result()
        r_dag2 = f_dag2.result()
        r_cyc2 = f_cyc2.result()
        r_p5 = f_p5.result()
        r_p6a = f_p6a.result()
        r_p6b = f_p6b.result()
        r_p7 = f_p7.result()
        r_p8 = f_p8.result()

    # Probe 1a: 10^14 cutoff boundary (__mg_999999999999999_a + __mg_1000000000000000_a -> __mg_1000000000000001_a, no capture!)
    if (
        r_big_id.returncode != 0
        or "__mg_1000000000000001_a" not in r_big_id.stdout
        or "((__mg_1000000000000000_a " in r_big_id.stdout
    ):
        raise SystemExit(
            f"Live macro parity gate: 10^15 cutoff-boundary alpha-hygiene probe FAILED (exit={r_big_id.returncode}):\n"
            f"{r_big_id.stdout}{r_big_id.stderr}"
        )

    # Probe 1b: True >64-bit BigInt alpha-hygiene (__mg_1234567890123456789012345_a -> __mg_1234567890123456789012346_a)
    if (
        r_huge_id.returncode != 0
        or "__mg_1234567890123456789012346_a" not in r_huge_id.stdout
        or "((__mg_1234567890123456789012345_a " in r_huge_id.stdout
    ):
        raise SystemExit(
            f"Live macro parity gate: >64-bit BigInt alpha-hygiene probe FAILED (exit={r_huge_id.returncode}):\n"
            f"{r_huge_id.stdout}{r_huge_id.stderr}"
        )

    # Probe 2: Runtime vector (vec (sym "__xa_mod_top")) rejected
    if r_vec_mtop.returncode == 0:
        raise SystemExit(
            f"Live macro parity gate: runtime vector __xa_mod_top forgery was NOT rejected!\n{r_vec_mtop.stdout}"
        )

    # Probe 3: Runtime vector (vec (sym "__xa_vec_lit")) rejected
    if r_vec_vlit.returncode == 0:
        raise SystemExit(
            f"Live macro parity gate: runtime vector __xa_vec_lit forgery was NOT rejected!\n{r_vec_vlit.stdout}"
        )

    # Probe 4: 2-wave DAG converges cleanly; 2-macro cycle rejected with cycle error
    if r_dag2.returncode != 0 or "__mg_2_v" not in r_dag2.stdout or "(+ n 1)" not in r_dag2.stdout:
        raise SystemExit(
            f"Live macro parity gate: 2-wave DAG probe FAILED (exit={r_dag2.returncode}):\n"
            f"{r_dag2.stdout}{r_dag2.stderr}"
        )
    if r_cyc2.returncode == 0 or "Macro dependency cycle" not in (r_cyc2.stdout + r_cyc2.stderr):
        raise SystemExit(
            f"Live macro parity gate: 2-macro cycle probe was NOT rejected cleanly (exit={r_cyc2.returncode}):\n"
            f"{r_cyc2.stdout}{r_cyc2.stderr}"
        )

    # Probe 5 (Part 5 / HIGH-1): xa-xao-expand-unit rejects walker helper `__xam_push_vec` in prelude (`allow-pre=t` confinement)
    if r_p5.returncode == 0 or "__xam_push_vec" not in (r_p5.stdout + r_p5.stderr):
        raise SystemExit(
            f"Live macro parity gate (Part 5): __xam_push_vec walker-confinement probe was NOT rejected (exit={r_p5.returncode}):\n"
            f"{r_p5.stdout}{r_p5.stderr}"
        )

    # Probe 6a (Part 5 / HIGH-2): public `def helper` in Unit 1 beats Unit 0's `def- helper` in macro-generator alias collection
    if (
        r_p6a.returncode != 0
        or '(xao-pre-alias 1 "helper" (def helper nil (__xam_p1_helper)))' not in r_p6a.stdout
        or "__xam_p0_helper" in r_p6a.stdout
    ):
        raise SystemExit(
            f"Live macro parity gate (Part 5): public-beats-private macro-gen alias probe FAILED (exit={r_p6a.returncode}):\n"
            f"{r_p6a.stdout}{r_p6a.stderr}"
        )

    # Probe 6b (Part 5 / HIGH-2): colon injection (`0:secret` in Unit 1 macro-gen) never hits Unit 0's `def- secret`
    if r_p6b.returncode != 0 or "__xam_p0_secret" in r_p6b.stdout or "xao-pre-alias" in r_p6b.stdout:
        raise SystemExit(
            f"Live macro parity gate (Part 5): colon-injection isolation probe FAILED (exit={r_p6b.returncode}):\n"
            f"{r_p6b.stdout}{r_p6b.stderr}"
        )

    # Probe 7 (Part 5 / HIGH-2): ambiguous cross-unit private `def- shared` in macro-generators fails closed
    if r_p7.returncode == 0 or "Ambiguous cross-unit private macro-generator helper" not in (r_p7.stdout + r_p7.stderr):
        raise SystemExit(
            f"Live macro parity gate (Part 5): ambiguous cross-unit private macro-gen probe was NOT rejected (exit={r_p7.returncode}):\n"
            f"{r_p7.stdout}{r_p7.stderr}"
        )

    # Probe 8 (Part 5 / HIGH-3): value `(def $t:foo ...)` and type `(struct foo ...)` live in separate maps (no `$t:` collision)
    if r_p8.returncode != 0 or "(def main nil 7)" not in r_p8.stdout or "(def $t:foo (x) (+ x 99))" not in r_p8.stdout:
        raise SystemExit(
            f"Live macro parity gate (Part 5): separate vmap/tmap $t:foo probe FAILED (exit={r_p8.returncode}):\n"
            f"{r_p8.stdout}{r_p8.stderr}"
        )

    mac_ms = round((time.perf_counter() - t0_mac) * 1000.0, 2)
    return len(lean_bpf), len(rt_bpf), mac_ms

def run_ir_cfg_verifier() -> tuple[int, str, str, float]:
    ir_verify_path = Path(alien_ir_verify)
    if not (ir_verify_path.is_file() and os.access(ir_verify_path, os.X_OK)):
        raise SystemExit(
            f"Live IR CFG verifier gate: {ir_verify_path} is missing or not executable! Run make all first."
        )
    t0_cfg = time.perf_counter()
    r_cfg = subprocess.run(
        [str(ir_verify_path), "--self-test", "--compiler", compiler],
        cwd=str(verify_dir.parent.parent),
        capture_output=True, text=True,
    )
    ms = round((time.perf_counter() - t0_cfg) * 1000.0, 2)
    return r_cfg.returncode, r_cfg.stdout, (r_cfg.stdout + "\n" + r_cfg.stderr).strip(), ms

with concurrent.futures.ThreadPoolExecutor(max_workers=verify_jobs) as pool:
    fut_ext = pool.submit(run_extracted_lean)
    fut_suites = {
        sname: pool.submit(run_lean_file, spath, SUITE_OLEANS.get(sname))
        for sname, spath, _ in SECURITY_SUITES
    }
    fut_c = pool.submit(run_lean_file, c_proofs)
    fut_laws = pool.submit(
        subprocess.run, [alien_opt, "--list-builtin-laws"],
        capture_output=True, text=True, check=True,
    )
    fut_ir_o1_prep = pool.submit(prep_live_ir, "o1", "xa-dump-ir-lean-to")
    fut_ir_o2_prep = pool.submit(prep_live_ir, "o2", "xa-dump-ir-lean-o2-to")
    fut_oc_prep = pool.submit(prep_opt_cert)
    fut_sec_mac = pool.submit(run_seccomp_and_macro_parity)
    fut_ir_cfg = None if ir_verify_log_s else pool.submit(run_ir_cfg_verifier)

    fut_ap = None
    fut_ir_o1 = None
    fut_ir_o2 = None
    fut_oc = None

    pending: set[concurrent.futures.Future] = {
        fut_ext, fut_c, fut_laws, fut_ir_o1_prep, fut_ir_o2_prep, fut_oc_prep, fut_sec_mac,
        *fut_suites.values(),
    }
    if fut_ir_cfg is not None:
        pending.add(fut_ir_cfg)

    try:
        while pending:
            done, pending = concurrent.futures.wait(pending, return_when=concurrent.futures.FIRST_COMPLETED)
            for fut in done:
                # Propagate failures eagerly (cancels remaining work on exit)
                fut.result()
            if fut_ap is None and fut_ext.done():
                fut_ap = pool.submit(run_alien_proofs)
                pending.add(fut_ap)
            if fut_ir_o1 is None and fut_suites["compiler_proofs"].done() and fut_ir_o1_prep.done():
                p1, c1, ms1 = fut_ir_o1_prep.result()
                fut_ir_o1 = pool.submit(check_live_ir, "o1", p1, c1, ms1)
                pending.add(fut_ir_o1)
            if fut_ir_o2 is None and fut_suites["compiler_proofs"].done() and fut_ir_o2_prep.done():
                p2, c2, ms2 = fut_ir_o2_prep.result()
                fut_ir_o2 = pool.submit(check_live_ir, "o2", p2, c2, ms2)
                pending.add(fut_ir_o2)
            if fut_oc is None and fut_suites["opt_rules"].done() and fut_oc_prep.done():
                oc_p, oc_ms = fut_oc_prep.result()
                fut_oc = pool.submit(check_opt_cert, oc_p, oc_ms)
                pending.add(fut_oc)
    except BaseException:
        for fut in pending:
            fut.cancel()
        raise

    ext_out, extract_lean_ms = fut_ext.result()
    suite_results = {sname: fut.result() for sname, fut in fut_suites.items()}
    cp_out, c_lean_ms = fut_c.result()
    r_laws = fut_laws.result()
    ap_out, proofs_lean_ms, alien_axioms, alien_sorry_ax = fut_ap.result()
    ir_o1_res = fut_ir_o1.result()
    ir_o2_res = fut_ir_o2.result()
    live_opt_cert_ms, oc_axs, oc_sax, oc_names = fut_oc.result()
    lean_bpf_len, rt_bpf_len, live_macro_parity_ms = fut_sec_mac.result()
    ir_cfg_res = fut_ir_cfg.result() if fut_ir_cfg is not None else None

print(f"  Lean 4 kernel check (alien_extracted.lean): {extract_lean_ms} ms | exit=0")

if not ("sorryAx" not in ext_out and "uses 'sorry'" not in ext_out and "uses `sorry`" not in ext_out):
    raise SystemExit("alien_extracted.lean: sorry/sorryAx appeared in Lean output!")
if not ("warning:" not in ext_out.lower()):
    raise SystemExit(f"alien_extracted.lean: Lean emitted warnings:\n{ext_out}")

c_axioms, c_sorry_ax, _ = parse_and_verify_axioms(cp_out, 7, "c_model_proofs.lean")

formal_suites_summary = {}
total_formal_theorems = 0
opt_proved_names = set()
for sname, spath, min_cnt in SECURITY_SUITES:
    sout, sms = suite_results[sname]
    raw_suite, _ = read_and_strip_lean(spath)
    pub_thms = list_public_theorems(spath)
    s_axs, s_sax, s_names = parse_and_verify_axioms(
        sout, min_cnt, spath.name, expected_theorems=pub_thms
    )
    if sname == "opt_rules":
        opt_proved_names = s_names
    total_formal_theorems += len(s_names)
    formal_suites_summary[sname] = {
        "file": spath.name,
        "loc": len(raw_suite.splitlines()),
        "theorems_verified": len(s_names),
        "sorry_count": 0,
        "sorry_axiom_count": s_sax,
        "axioms_observed": s_axs,
        "lean_check_ms": sms,
    }
    print(f"  Lean 4 kernel check ({spath.name}): {sms} ms | theorems={len(s_names)} | sorry=0 | sorryAx=0 | exit=0")

print(f"  Lean 4 kernel check (c_model_proofs.lean):  {c_lean_ms} ms | exit=0")

builtin_laws = r_laws.stdout.splitlines()
if len(builtin_laws) != 53 or len(builtin_laws) != len(live_defs.splitlines()) or len(set(builtin_laws)) != len(builtin_laws):
    raise SystemExit(f"Expected 53 unique builtin opt laws matching definitions, got {len(builtin_laws)}")
missing_laws = []
for law in builtin_laws:
    expected_thm = "AlienOptRules.law_" + law.replace("-", "_") + "_sound"
    if expected_thm not in opt_proved_names:
        missing_laws.append((law, expected_thm))
if missing_laws:
    raise SystemExit(f"Builtin E-graph laws missing proof reports: {missing_laws}")
print(f"  [OK] {len(builtin_laws)} builtin E-graph laws match the audited Lean proof inventory")

print(f"  Lean 4 kernel check (alien_proofs.lean):    {proofs_lean_ms} ms | exit=0")
for ln in ap_out.splitlines():
    if "depends on axioms:" in ln or "does not depend on any axioms" in ln:
        print(f"    {ln}")

live_ir_checks_by_opt = {"o1": ir_o1_res[0], "o2": ir_o2_res[0]}
live_ir_checks = live_ir_checks_by_opt["o1"] + live_ir_checks_by_opt["o2"]
ir_axs = sorted(set(ir_o1_res[1]) | set(ir_o2_res[1]))
ir_sax = ir_o1_res[2] + ir_o2_res[2]
ir_total_thms = ir_o1_res[3] + ir_o2_res[3]
live_ir_ms = round(max(ir_o1_res[4], ir_o2_res[4]), 2)
print(
    f"  [OK] Live IR Validation Gate (-O1 & -O2 -> Lean 4): {live_ir_ms} ms | "
    f"o1_checks={live_ir_checks_by_opt['o1']} o2_checks={live_ir_checks_by_opt['o2']} | "
    f"theorems={ir_total_thms} | sorry=0 | sorryAx=0 | exit=0"
)
print(
    f"  [OK] Live Proof-Carrying Opt Gate (alien-opt -> Lean 4): {live_opt_cert_ms} ms | "
    f"theorems={len(oc_names)} | sorry=0 | sorryAx=0 | exit=0"
)
print(f"  [OK] Live seccomp-bpf Bytecode Parity Gate: {lean_bpf_len}/{rt_bpf_len} instructions match runtime <-> Lean 4!")

# 5e. Automated Live CFG / Stack / Liveness / GC-Root IR Verifier + 134-Opcode Encoder Cross-Check Gate
IR_VERIFY_RE = re.compile(
    r'^IR-VERIFY PASS \(\d+ ms\): .*targets=4x2 .*neg_rejected=(\d+)/(\d+) .*sizes="OK:(\d+)".* elf_vs_gas=(?:(\d+)/(\d+) exact_match=100%|SKIPPED\((.+)\))$'
)
reused_ir_log = False
if ir_verify_log_s:
    ir_log_path = Path(ir_verify_log_s)
    if not (ir_log_path.is_file() and not ir_log_path.is_symlink() and os.access(ir_log_path, os.R_OK)):
        raise SystemExit(f"Live CFG/GC-Root IR Verifier gate: --ir-verify-log '{ir_verify_log_s}' is missing, a symlink, or unreadable!")
    cfg_stdout = ir_log_path.read_text(encoding="utf-8")
    cfg_out = cfg_stdout.strip()
    _bad_ir = [ln for ln in cfg_stdout.splitlines() if "IR-VERIFY FAIL" in ln or "[FAIL]" in ln]
    if _bad_ir:
        raise SystemExit(f"Live CFG/GC-Root IR Verifier gate: reused --ir-verify-log contains failure lines: {_bad_ir[:3]}")
    if sum(1 for ln in cfg_stdout.splitlines() if "IR-VERIFY" in ln) != 1:
        raise SystemExit("Live CFG/GC-Root IR Verifier gate: reused --ir-verify-log must contain exactly one IR-VERIFY summary line")
    _has_skip_line = any("[SKIP]" in ln for ln in cfg_stdout.splitlines())
    if _has_skip_line != ("elf_vs_gas=SKIPPED(" in cfg_stdout):
        raise SystemExit("Live CFG/GC-Root IR Verifier gate: reused --ir-verify-log has inconsistent [SKIP] lines vs elf_vs_gas summary")
    live_ir_cfg_ms = 0.0
    reused_ir_log = True
else:
    assert ir_cfg_res is not None
    cfg_rc, cfg_stdout, cfg_out, live_ir_cfg_ms = ir_cfg_res
    if cfg_rc != 0:
        raise SystemExit(
            f"Live CFG/GC-Root IR Verifier gate FAILED (exit {cfg_rc}):\n{cfg_out}"
        )

# Summary format (all four as/objdump combinations), emitted by tools/xa_ir_verify.aln:
#   both present : ... sizes="OK:N" elf_vs_gas=N/N exact_match=100%
#   no as        : ... sizes="OK:N" elf_insns=N elf_vs_gas=SKIPPED(as not found)
#   no objdump   : ... sizes="OK:N" elf_vs_gas=SKIPPED(objdump not found)   (as present or not)
# A SKIPPED cross-check is reported as an explicit [SKIP] (never PASS); the CFG/GC-root verifier
# results and the size check still gate.
cfg_matches = []
for ln in cfg_stdout.splitlines():
    stripped = ln.strip()
    if not stripped:
        continue
    m = IR_VERIFY_RE.match(stripped)
    if m:
        cfg_matches.append((stripped, m))
if not cfg_matches:
    raise SystemExit(
        f"Live CFG/GC-Root IR Verifier gate missing strict IR-VERIFY PASS summary line:\n{cfg_out}"
    )
if reused_ir_log and len(cfg_matches) != 1:
    raise SystemExit(
        f"Live CFG/GC-Root IR Verifier gate: reused log has {len(cfg_matches)} IR-VERIFY PASS summaries (expected exactly 1)"
    )
cfg_summary, m_cfg = cfg_matches[-1]
neg_pass, neg_tot, sz_cnt = int(m_cfg.group(1)), int(m_cfg.group(2)), int(m_cfg.group(3))
cfg_skip_reason = m_cfg.group(6)
cfg_skipped = cfg_skip_reason is not None
if cfg_skipped:
    eg_pass = eg_tot = 0
else:
    eg_pass, eg_tot = int(m_cfg.group(4)), int(m_cfg.group(5))
if neg_pass != neg_tot or neg_tot < 35:
    raise SystemExit(
        f"Live CFG/GC-Root IR Verifier gate neg_rejected check failed: {neg_pass}/{neg_tot} (expected full pass & >=35):\n{cfg_out}"
    )
if sz_cnt < 3200:
    raise SystemExit(
        f"Live CFG/GC-Root IR Verifier gate sizes check failed: OK:{sz_cnt} (expected >=3200):\n{cfg_out}"
    )
if not cfg_skipped and (eg_pass != eg_tot or eg_tot < 3200):
    raise SystemExit(
        f"Live CFG/GC-Root IR Verifier gate elf_vs_gas check failed: {eg_pass}/{eg_tot} (expected full match & >=3200):\n{cfg_out}"
    )
if cfg_skipped:
    print(f"  [SKIP] Live IR Verifier encoder ELF64-vs-GAS cross-check: {cfg_skip_reason}")
    with open(tmp_dir / "skips.log", "a", encoding="utf-8") as _sk:
        _sk.write(f"[SKIP] Live IR Verifier encoder ELF64-vs-GAS cross-check: {cfg_skip_reason}\n")
    print(f"  [OK] Live CFG/GC-Root IR Verifier Gate (no encoder cross-check): {live_ir_cfg_ms} ms | {cfg_summary}")
else:
    reuse_tag = " (reused verified log)" if reused_ir_log else ""
    print(
        f"  [OK] Live CFG/GC-Root IR Verifier & 134-Opcode Encoder Gate{reuse_tag}: "
        f"{live_ir_cfg_ms} ms | {cfg_summary}"
    )

print(
    f"  [OK] Live Pure-defmacro & XAO Parity Gate (src/xa_comp_mod.aln + tools/xa_xao_linker.aln <-> Lean 4): "
    f"{live_macro_parity_ms} ms | max_waves=16 max_exps=200000 | big_id=10^15+gt64bit vec_forgeries_rejected=2/2 "
    f"dag_and_cycle=PASS xao_part5_probes=5/5"
)

# Clean up .olean artifacts
for olean_f in (extracted_olean, opt_rules_olean, compiler_proofs_olean):
    if olean_f.exists():
        olean_f.unlink()

timings = {
    "lean_version": lean_ver,
    "alien_extract_ms": extract_ms,
    "alien_extract_stats": ext_stats,
    "alien_extract_lean_ms": extract_lean_ms,
    "alien_proofs_lean_ms": proofs_lean_ms,
    "alien_total_lean_ms": round(extract_lean_ms + proofs_lean_ms, 2),
    "c_model_lean_ms": c_lean_ms,
    "alien_sorry_count": alien_sorry,
    "alien_sorry_ax_count": alien_sorry_ax,
    "alien_axioms": alien_axioms,
    "c_sorry_count": c_sorry,
    "c_sorry_ax_count": c_sorry_ax,
    "c_axioms": c_axioms,
    "formal_security_suites": {
        "total_theorems_verified": total_formal_theorems,
        "opt_builtin_laws_certified": len(builtin_laws),
        "opt_builtin_laws_total": len(builtin_laws),
        "suites": formal_suites_summary,
    },
    "live_bridges": {
        "live_ir_validation": {
            "checks_verified": live_ir_checks,
            "o1_checks": live_ir_checks_by_opt["o1"],
            "o2_checks": live_ir_checks_by_opt["o2"],
            "theorems_verified": ir_total_thms,
            "sorry_axiom_count": ir_sax,
            "axioms_observed": ir_axs,
            "ms": live_ir_ms,
        },
        "live_opt_cert": {
            "theorems_verified": len(oc_names),
            "sorry_axiom_count": oc_sax,
            "axioms_observed": oc_axs,
            "ms": live_opt_cert_ms,
        },
        "live_seccomp_bpf_parity": {
            "instructions_verified": lean_bpf_len,
            "runtime_instructions": rt_bpf_len,
            "exact_match": True,
        },
        "live_ir_cfg_and_encoder": {
            "status": "PASS",
            "ms": live_ir_cfg_ms,
            "neg_rejected": f"{neg_pass}/{neg_tot}",
            "sizes": sz_cnt,
            "elf_vs_gas": (f"SKIPPED({cfg_skip_reason})" if cfg_skipped else f"{eg_pass}/{eg_tot}"),
            "summary": cfg_summary,
        },
        "live_macro_parity": {
            "status": "PASS",
            "ms": live_macro_parity_ms,
            "max_macro_waves": 16,
            "max_macro_expansions": 200000,
            "bigint_1e15_and_gt64_hygiene": True,
            "runtime_vec_forgeries_rejected": 2,
            "two_wave_dag_and_cycle_gate": True,
            "xao_part5_static_and_live_probes": 5,
        },
    },
    "self_test": {
        "passed": "SELF-TEST ALL PASSED" in st_out,
        "summary": [ln for ln in st_out.splitlines() if ln.strip()],
    },
}
Path(timings_json).write_text(json.dumps(timings, indent=2) + "\n", encoding="utf-8")

print("\n--- Step 4: Run Static Verification-Surface Auditor & Save JSON ---")
rc_audit = audit_verif.main([
    "--root", root_s,
    "--timings-json", timings_json,
    "--extracted-lean", str(extracted_lean),
    "--out", str(verify_dir / "verif_results.json"),
])
if rc_audit != 0:
    raise SystemExit(rc_audit)
PYEOF

echo ""
UPDATE_BENCH_DOCS="${UPDATE_BENCH_DOCS:-1}"
if [ "$UPDATE_BENCH_DOCS" = "1" ] && [ -f "$ROOT/scripts/update-bench-docs.py" ]; then
  echo "--- Step 5: Update Benchmark Charts & Docs ---"
  python3 "$ROOT/scripts/update-bench-docs.py"
  echo ""
fi
touch "$TMP_DIR/skips.log"
cat "$PRE_SKIPS" >> "$TMP_DIR/skips.log"; rm -f -- "$PRE_SKIPS"
final_headline COMPLETE "$TMP_DIR/skips.log" || exit 1
