#!/bin/sh
# POSIX sh test/examples/verify runner (dash-compatible, no python for deps|test|examples|fuzz|summary-selftest).
# Usage: sh tools/run_tests.sh [-j N|--jobs N] [deps|test|examples|verify|all|fuzz|summary-selftest]
# Only the Linux kernel and the prebuilt build/alien* binaries are required. as/ld/objdump,
# python3, node, gcc, rustc/cargo, lean and make are OPTIONAL: checks that need a missing
# tool print "[SKIP] <check>: <tool> not found" and are never counted as PASS.
# Build the binaries without make (after build/alien-compiler exists):
#   for t in alien:xa_cli alien-link:xa_xao_linker alien-eval:xa_eval_ext alien-air-eval:xa_air_eval alien-opt:xa_opt \
#            alien-test:xa_self_test alien-lean:xa_lean alien-verify:xa_verify \
#            alien-render:xa_render alien-fuzz:xa_fuzz alien-ir-verify:xa_ir_verify alien-fmt:xa_fmt; do
#     build/alien-compiler --call xa-compile-to-elf-packed \
#       --aln-file-arg tools/${t#*:}.aln --out-elf build/${t%%:*}; done
set -u
cd "$(dirname "$0")/.." || exit 1

# Resolve lean and rootless ~/.local/bin tools exactly like the toolchain wrappers do.
nl='
'
case "${HOME:-}" in
  /*)
    case "$HOME" in
      */..|*/../*|*"$nl"*) ;;
      *) PATH="$HOME/.local/bin:$HOME/.local/lean4/bin:$HOME/.elan/bin:$HOME/.cargo/bin:$PATH" ;;
    esac ;;
esac
export PATH
have() { command -v "$1" >/dev/null 2>&1; }
# sys-exec resolves bare names only in /usr/bin:/bin:/usr/local/bin, while the Alien
# toolchain wrappers also probe $HOME/.local/bin (owner-checked, not other-writable) via absolute paths.
sys_path() {
  case "$1" in ''|.|*/*|*..*) return 1 ;; esac
  for d in /usr/bin /bin /usr/local/bin; do
    [ -f "$d/$1" ] && [ -x "$d/$1" ] && { echo "$d/$1"; return 0; }
  done
  nl='
'
  case "${HOME:-}" in
    /*)
      case "$HOME" in
        */..|*/../*|*"$nl"*) ;;
        *) [ -f "$HOME/.local/bin/$1" ] && [ -x "$HOME/.local/bin/$1" ] && { echo "$HOME/.local/bin/$1"; return 0; } ;;
      esac ;;
  esac
  return 1
}

usage() {
  echo "usage: $0 [-j N|--jobs N] [deps|test|examples|verify|all|fuzz|summary-selftest]" >&2
}

detect_jobs() {
  _dj_n=""
  if have nproc; then
    _dj_n="$(nproc 2>/dev/null || true)"
  fi
  if [ -z "$_dj_n" ] && have getconf; then
    _dj_n="$(getconf _NPROCESSORS_ONLN 2>/dev/null || true)"
  fi
  case "$_dj_n" in
    ''|*[!0-9]*) _dj_n=4 ;;
    *) _dj_n="$(printf '%s' "$_dj_n" | sed 's/^0*//')" ;;
  esac
  [ -n "$_dj_n" ] || _dj_n=4
  if [ "$_dj_n" -lt 1 ]; then _dj_n=4; fi
  if [ "$_dj_n" -gt 8 ]; then _dj_n=8; fi
  printf '%s\n' "$_dj_n"
}

validate_jobs() {
  _vj_val="$1"
  case "$_vj_val" in
    ''|*[!0-9]*)
      echo "ERROR: invalid jobs value '$_vj_val' (expected positive integer >= 1)" >&2
      exit 2
      ;;
  esac
  _vj_norm="$(printf '%s' "$_vj_val" | sed 's/^0*//')"
  # length guard before any arithmetic test (avoids "Illegal number" on huge values)
  if [ "${#_vj_norm}" -gt 4 ]; then
    echo "ERROR: invalid jobs value '$_vj_val' (expected positive integer 1..9999)" >&2
    exit 2
  fi
  if [ -z "$_vj_norm" ] || [ "$_vj_norm" -lt 1 ]; then
    echo "ERROR: invalid jobs value '$_vj_val' (expected positive integer >= 1)" >&2
    exit 2
  fi
  JOBS="$_vj_norm"
}

CLI_JOBS=""
CLI_JOBS_SET=0
CMD=""
while [ "$#" -gt 0 ]; do
  case "$1" in
    -j|--jobs)
      if [ "$#" -lt 2 ]; then
        echo "ERROR: $1 requires a positive integer argument" >&2
        usage
        exit 2
      fi
      CLI_JOBS="$2"; CLI_JOBS_SET=1
      shift 2
      ;;
    --jobs=*)
      CLI_JOBS="${1#--jobs=}"; CLI_JOBS_SET=1
      if [ -z "$CLI_JOBS" ]; then
        echo "ERROR: --jobs= requires a positive integer argument" >&2
        usage
        exit 2
      fi
      shift
      ;;
    -j*)
      CLI_JOBS="${1#-j}"; CLI_JOBS_SET=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    -*)
      echo "ERROR: unknown option '$1'" >&2
      usage
      exit 2
      ;;
    *)
      if [ -n "$CMD" ]; then
        echo "ERROR: unexpected extra argument '$1'" >&2
        usage
        exit 2
      fi
      CMD="$1"
      shift
      ;;
  esac
done

[ -n "$CMD" ] || CMD="test"
if [ "$CLI_JOBS_SET" = 1 ]; then
  validate_jobs "$CLI_JOBS"
elif [ -n "${ALIEN_TEST_JOBS+x}" ]; then
  validate_jobs "$ALIEN_TEST_JOBS"
else
  JOBS="$(detect_jobs)"
fi
# the Alien tool binaries accept --jobs 1..16
cap16() { if [ "$1" -gt 16 ]; then echo 16; elif [ "$1" -lt 1 ]; then echo 1; else echo "$1"; fi; }

deps() {
  echo "--- dependency preflight (kernel-only core; everything below is OPTIONAL) ---"
  for t in as ld objdump ldd python3 node gcc; do
    p="$(sys_path "$t")" && echo "  found    $t: $p" || echo "  MISSING  $t (dependent checks will [SKIP]; checked /usr/bin, /bin, /usr/local/bin, ~/.local/bin)"
  done
  for t in rustc cargo lean make timeout qemu-aarch64; do
    if have "$t"; then echo "  found    $t: $(command -v "$t")"; else echo "  MISSING  $t (dependent checks will [SKIP])"; fi
  done
  missing_req=""
  for b in alien-compiler alien alien-link alien-eval alien-air-eval alien-opt alien-test alien-lean alien-verify alien-render alien-fuzz alien-ir-verify alien-fmt; do
    if [ -x "build/$b" ]; then :; else
      echo "  MISSING  build/$b (REQUIRED: build it first, see header of tools/run_tests.sh)"
      missing_req="$missing_req $b"
    fi
  done
  echo "--- end preflight ---"
  if [ -n "$missing_req" ]; then
    echo "FATAL: required build artifacts missing:$missing_req (not optional tools; nothing was verified)" >&2
    exit 1
  fi
}

FAILS=""
SKIPPED_STEPS=""   # "label|N|tools" records for steps that passed with skipped sub-checks
RUN_DIR="$(mktemp -d)" || exit 1
SKIPLINES="$RUN_DIR/skiplines"
: > "$SKIPLINES"
test_config=""
VERIFY_LOGS_DIR=""
WAVE_DIR=""
WAVE_PIDS=""
WAVE_ACTIVE_IDS=""
WAVE_COUNT=0
WAVE_ACTIVE=0
WAVE_MAX=1

# kill_tree PID: TERM a process and its direct children (best effort), then reap it.
kill_tree() {
  if have pkill; then pkill -TERM -P "$1" 2>/dev/null || true; fi
  kill -TERM "$1" 2>/dev/null || true
}

cleanup() {
  if [ -n "${WAVE_PIDS:-}" ]; then
    for _cp in $WAVE_PIDS; do
      kill_tree "$_cp"
    done
    for _cp in $WAVE_PIDS; do
      wait "$_cp" 2>/dev/null || true
    done
    WAVE_PIDS=""
  fi
  [ -z "${test_config:-}" ] || rm -rf -- "$test_config"
  [ -z "${VERIFY_LOGS_DIR:-}" ] || rm -rf -- "$VERIFY_LOGS_DIR"
  [ -z "${WAVE_DIR:-}" ] || rm -rf -- "$WAVE_DIR"
  [ -z "${RUN_DIR:-}" ] || rm -rf -- "$RUN_DIR"
}

on_signal() {
  trap - EXIT HUP INT TERM
  cleanup
  exit 1
}

trap cleanup EXIT
trap on_signal HUP INT TERM

# skip_scan FILE: prints the normalised unique [SKIP] lines of a step's output. An
# `elf_vs_gas=SKIPPED(...)` summary with no [SKIP] line of its own is counted as one skip.
skip_scan() {
  grep -E '^[[:space:]]*\[SKIP\]' "$1" | sed -E 's#^[[:space:]]+##; s#/tmp/[^ /]+/##g' | sort -u
  if ! grep -qE '^[[:space:]]*\[SKIP\]' "$1"; then
    grep -oE 'elf_vs_gas=SKIPPED\([^)]*\)' "$1" | sed -E 's#^elf_vs_gas=SKIPPED\((.*)\)$#[SKIP] elf_vs_gas cross-check: \1#' | sort -u
  fi
}
# skip_tools FILE: comma list of the missing tools named by `<tool> not found`
skip_tools() { sed -E -n 's#.*[: ]([A-Za-z0-9_/.-]+) not found.*#\1#p' "$1" | sort -u | tr '\n' ',' | sed 's/,$//; s/,/, /g'; }

record_step() {
  _rs_label="$1"
  _rs_out="$2"
  _rs_rc="$3"
  _rs_dur="${4:-}"
  _rs_log="${5:-}"
  if [ -n "$_rs_log" ] && [ -f "$_rs_out" ]; then
    cp -- "$_rs_out" "$_rs_log"
    printf '%s\n' "$_rs_rc" > "$_rs_log.rc"
  fi
  _rs_sl="$(mktemp "$RUN_DIR/sl.XXXXXX")"
  if [ -f "$_rs_out" ]; then
    skip_scan "$_rs_out" > "$_rs_sl"
  else
    : > "$_rs_sl"
  fi
  _rs_nsk="$(wc -l < "$_rs_sl" | tr -d ' ')"
  _rs_dur_sfx=""
  [ -n "$_rs_dur" ] && _rs_dur_sfx=" ($_rs_dur)"
  if [ "$_rs_rc" != 0 ]; then
    echo "[FAIL] $_rs_label (rc=$_rs_rc)"
    FAILS="$FAILS
  $_rs_label"
  elif [ "$_rs_nsk" -gt 0 ]; then
    _rs_tools="$(skip_tools "$_rs_sl")"
    echo "[PASS-WITH-SKIPS] $_rs_label ($_rs_nsk skipped: ${_rs_tools:-see [SKIP] lines}; skipped checks are NOT verified)${_rs_dur_sfx}"
    SKIPPED_STEPS="$SKIPPED_STEPS
  $_rs_label: $_rs_nsk skipped (${_rs_tools:-unspecified})"
    sed "s#^#  ($_rs_label) #" "$_rs_sl" >> "$SKIPLINES"
  else
    echo "[PASS] $_rs_label${_rs_dur_sfx}"
  fi
  rm -f -- "$_rs_sl"
}

# run LABEL cmd...: FAIL on nonzero rc; PASS-WITH-SKIPS when the step reported skipped sub-checks.
run() {
  _r_label="$1"; shift
  _r_save=""
  run_save "$_r_label" "$_r_save" -- "$@"
}

run_save() {
  _r_label="$1"
  _r_save="$2"
  shift 2
  if [ "${1:-}" = "--" ]; then shift; fi
  echo ">>> $_r_label"
  _r_out="$(mktemp "$RUN_DIR/out.XXXXXX")"
  _r_rcf="$(mktemp "$RUN_DIR/rc.XXXXXX")"
  { "$@" 2>&1; echo $? > "$_r_rcf"; } | tee "$_r_out"
  _r_rc="$(cat "$_r_rcf")"
  record_step "$_r_label" "$_r_out" "$_r_rc" "" "$_r_save"
  rm -f -- "$_r_out" "$_r_rcf"
}

wave_start() {
  WAVE_MAX="$1"
  case "$WAVE_MAX" in ''|*[!0-9]*) WAVE_MAX=1 ;; esac
  [ "$WAVE_MAX" -ge 1 ] 2>/dev/null || WAVE_MAX=1
  WAVE_DIR="$(mktemp -d "$RUN_DIR/wave.XXXXXX")"
  WAVE_COUNT=0
  WAVE_ACTIVE=0
  WAVE_PIDS=""
  WAVE_ACTIVE_IDS=""
}

# wave_reap_one: block (polling, no FIFO) until one active job exits; reap it and record a
# fallback rc if its wrapper died before writing one (SIGKILL/OOM). Never deadlocks.
wave_reap_one() {
  [ -n "$WAVE_ACTIVE_IDS" ] || { WAVE_ACTIVE=0; return 1; }
  while :; do
    for _ri in $WAVE_ACTIVE_IDS; do
      _rpid="$(cat "$WAVE_DIR/$_ri.pid" 2>/dev/null)"
      _rzomb=0
      if [ -n "$_rpid" ] && [ -r "/proc/$_rpid/stat" ]; then
        case "$(sed -E 's/^.*\) ([A-Za-z]).*$/\1/' "/proc/$_rpid/stat" 2>/dev/null)" in Z) _rzomb=1 ;; esac
      fi
      if [ -z "$_rpid" ] || [ "$_rzomb" = 1 ] || ! kill -0 "$_rpid" 2>/dev/null; then
        _wrc=0
        [ -z "$_rpid" ] || { wait "$_rpid" 2>/dev/null; _wrc=$?; }
        if [ ! -s "$WAVE_DIR/$_ri.rc" ]; then
          [ "$_wrc" != 0 ] || _wrc=1
          printf '%s\n' "$_wrc" > "$WAVE_DIR/$_ri.rc"
          printf '0\n' > "$WAVE_DIR/$_ri.sec"
          printf '[FAIL] wave job wrapper died without reporting a result (rc=%s)\n' "$_wrc" >> "$WAVE_DIR/$_ri.out"
        fi
        _new=""
        for _rj in $WAVE_ACTIVE_IDS; do [ "$_rj" = "$_ri" ] || _new="$_new $_rj"; done
        WAVE_ACTIVE_IDS="$_new"
        _newp=""
        for _rp in $WAVE_PIDS; do [ "$_rp" = "$_rpid" ] || _newp="$_newp $_rp"; done
        WAVE_PIDS="$_newp"
        WAVE_ACTIVE=$((WAVE_ACTIVE - 1))
        return 0
      fi
    done
    sleep 0.05 2>/dev/null || sleep 1
  done
}

# wave_add LABEL [LOG_SAVE_PATH] -- CMD...
wave_add() {
  _wa_label="$1"; shift
  _wa_log=""
  if [ "${1:-}" != "--" ]; then
    _wa_log="$1"; shift
  fi
  if [ "${1:-}" = "--" ]; then shift; fi

  while [ "$WAVE_ACTIVE" -ge "$WAVE_MAX" ]; do
    wave_reap_one || break
  done

  WAVE_COUNT=$((WAVE_COUNT + 1))
  _idx="$WAVE_COUNT"
  printf '%s' "$_wa_label" > "$WAVE_DIR/$_idx.label"
  printf '%s' "$_wa_log" > "$WAVE_DIR/$_idx.log"
  _job_out="$WAVE_DIR/$_idx.out"
  _job_rc="$WAVE_DIR/$_idx.rc"
  _job_sec="$WAVE_DIR/$_idx.sec"
  (
    _child_pid=""; _grp=0
    # an interrupted/killed job must not leave orphaned children (daemons, actor servers): an external command
    # runs in its own session/process group (setsid) and the whole group is signalled; shell functions fall back
    # to the direct-children kill_tree
    trap 'if [ -n "$_child_pid" ]; then if [ "$_grp" = 1 ]; then kill -TERM "-$_child_pid" 2>/dev/null || true; fi; kill_tree "$_child_pid"; wait "$_child_pid" 2>/dev/null || true; fi; exit 1' HUP INT TERM
    _t0="$(date +%s 2>/dev/null)"; case "$_t0" in ''|*[!0-9]*) _t0=0 ;; esac
    # external = found as an absolute path on PATH, or a relative path (e.g. build/alien-fuzz) to an executable file
    case "$(command -v "$1" 2>/dev/null)" in
      /*) if have setsid; then _grp=1; fi ;;
      */*) if [ -f "$1" ] && [ -x "$1" ] && have setsid; then _grp=1; fi ;;
    esac
    if [ "$_grp" = 1 ]; then
      setsid "$@" > "$_job_out" 2>&1 &
    else
      ( "$@" ) > "$_job_out" 2>&1 &
    fi
    _child_pid=$!
    wait "$_child_pid"
    _rc=$?
    _t1="$(date +%s 2>/dev/null)"; case "$_t1" in ''|*[!0-9]*) _t1=0 ;; esac
    _elapsed=$((_t1 - _t0))
    case "$_elapsed" in ''|*[!0-9]*) _elapsed=0 ;; esac
    printf '%s\n' "$_elapsed" > "$_job_sec"
    printf '%s\n' "$_rc" > "$_job_rc"
  ) &
  _cpid=$!
  printf '%s' "$_cpid" > "$WAVE_DIR/$_idx.pid"
  WAVE_PIDS="$WAVE_PIDS $_cpid"
  WAVE_ACTIVE_IDS="$WAVE_ACTIVE_IDS $_idx"
  WAVE_ACTIVE=$((WAVE_ACTIVE + 1))
}

wave_finish() {
  while [ "$WAVE_ACTIVE" -gt 0 ]; do
    wave_reap_one || break
  done
  for _wpid in $WAVE_PIDS; do
    wait "$_wpid" 2>/dev/null || true
  done
  WAVE_PIDS=""
  WAVE_ACTIVE_IDS=""

  _wi=1
  while [ "$_wi" -le "$WAVE_COUNT" ]; do
    _w_label="$(cat "$WAVE_DIR/$_wi.label")"
    _w_log="$(cat "$WAVE_DIR/$_wi.log")"
    _w_out="$WAVE_DIR/$_wi.out"
    _w_rc="$(cat "$WAVE_DIR/$_wi.rc" 2>/dev/null || echo 1)"
    _w_sec="$(cat "$WAVE_DIR/$_wi.sec" 2>/dev/null || echo 0)"
    echo ">>> $_w_label"
    if [ -f "$_w_out" ]; then
      cat -- "$_w_out"
    fi
    record_step "$_w_label" "$_w_out" "$_w_rc" "${_w_sec}s" "$_w_log"
    _wi=$((_wi + 1))
  done
  rm -rf -- "$WAVE_DIR"
  WAVE_DIR=""
  WAVE_COUNT=0
  WAVE_ACTIVE=0
}

# dup_defs_check: a later same-named top-level definition silently shadows the earlier one; refuse that
#   (a) per file in tools/*.aln (each tool is a standalone program), and
#   (b) across ALL of src/xa_*.aln combined (the modules are concatenated into one program; the generated
#       src/xa_compiler_all.aln is excluded since it is their concatenation).
# Forms checked: def, defun, defmacro, defvar, defconst, defstruct, defn and def-* at column 0.
# Whitelist (name -> reason): none needed today; add "name" to DUP_DEFS_ALLOW with a comment if a repeat is ever legitimate.
DUP_DEFS_ALLOW=""
dup_names() { # stdin: file names on argv; prints definition names, one per line
  for _dn_f in "$@"; do
    grep -oE '^\((def|defun|defmacro|defvar|defconst|defstruct|defn|def-[a-z0-9-]*)[[:space:]]+[^][ ()]+' "$_dn_f" | awk '{print $2}'
  done
}
dup_filter_allow() {
  while IFS= read -r _dn_l; do
    case " $DUP_DEFS_ALLOW " in *" $_dn_l "*) ;; *) printf '%s\n' "$_dn_l" ;; esac
  done
}
dup_defs_check() {
  d=0
  for f in tools/*.aln; do
    dups="$(dup_names "$f" | sort | uniq -d | dup_filter_allow)"
    if [ -n "$dups" ]; then echo "duplicate top-level definition in $f:"; echo "$dups"; d=1; fi
  done
  _dd_src=""
  for f in src/xa_*.aln; do
    case "$f" in src/xa_compiler_all.aln) ;; *) _dd_src="$_dd_src $f" ;; esac
  done
  # shellcheck disable=SC2086
  dups="$(dup_names $_dd_src | sort | uniq -d | dup_filter_allow)"
  if [ -n "$dups" ]; then echo "duplicate top-level definition across src/xa_*.aln:"; echo "$dups"; d=1; fi
  return $d
}

# assemble_atomicity_check: verify build/alien --assemble error-preservation & hardlink-safe atomic
# replacement (kernel-only), plus Makefile stale-rebuild/failure/SIGTERM atomicity if make+timeout exist.
assemble_atomicity_check() {
  (
    set -eu
    d="$(mktemp -d)"
    writer=""
    trap 'rm -rf -- "$d"' EXIT
    trap '[ -z "$writer" ] || { kill -TERM "$writer" 2>/dev/null || true; wait "$writer" 2>/dev/null || true; }; rm -rf -- "$d"; trap - EXIT; exit 1' HUP INT TERM
    # never inherit a parent make jobserver (avoids "jobserver unavailable" warnings)
    unset MAKEFLAGS MFLAGS MAKELEVEL 2>/dev/null || true
    compiler_modules="src/xa_ir_asm.aln src/xa_rt_gc_io.aln src/xa_rt_num.aln src/xa_rt_prims.aln src/xa_rt_actors.aln src/xa_stdlib.aln src/xa_stdlib_embed.aln src/xa_air.aln src/xa_air_lower.aln src/xa_air_rt.aln src/xa_air_rt_w1_num.aln src/xa_air_rt_w1_data.aln src/xa_air_rt_w1_sys.aln src/xa_air_rt_w2_sb.aln src/xa_air_rt_w2_par.aln src/xa_air_opt.aln src/xa_air_ra.aln src/xa_be_x64.aln src/xa_be_a64.aln src/xa_comp_analysis.aln src/xa_comp_expr.aln src/xa_comp_mod.aln"
    last_mod="src/xa_comp_mod.aln"
    mkdir "$d/src"
    for m in $compiler_modules; do
      echo ";; $m" > "$d/$m"
    done

    # Kernel-only: build/alien --assemble baseline, failure preservation, hardlink-safe atomic replacement
    build/alien --assemble "$d/src" >/dev/null
    out="$d/src/xa_compiler_all.aln"
    cp "$out" "$d/expected"

    last="$d/$last_mod"
    mv "$last" "$d/last-module"
    mkdir "$last"
    if build/alien --assemble "$d/src" > "$d/failure" 2>&1; then
      echo "build/alien --assemble unexpectedly succeeded on directory module" >&2
      exit 1
    fi
    cmp "$out" "$d/expected"
    rmdir "$last"
    mv "$d/last-module" "$last"

    echo previous > "$out"
    ln "$out" "$d/old"
    build/alien --assemble "$d/src" >/dev/null
    test "$(cat "$d/old")" = previous
    cmp "$out" "$d/expected"

    # Optional Makefile assemble checks (stale rebuild, error preservation, SIGTERM interruption)
    make_cmd="${MAKE:-make}"
    set -- $make_cmd
    if [ "$#" -eq 0 ]; then set -- make; fi
    make_bin="$1"
    have_make=0; have_to=0
    have "$make_bin" && have_make=1 || true
    have timeout && have_to=1 || true
    if [ "$have_make" = 1 ] && [ "$have_to" = 1 ]; then
      cp Makefile "$d/"
      "$@" --no-print-directory -s -C "$d" assemble
      cmp "$out" "$d/expected"

      echo stale > "$out"
      "$@" --no-print-directory -s -C "$d" assemble
      cmp "$out" "$d/expected"

      mv "$last" "$d/last-module"
      mkdir "$last"
      if "$@" --no-print-directory -s -C "$d" assemble > "$d/failure" 2>&1; then
        echo "make assemble unexpectedly succeeded on directory module" >&2
        exit 1
      fi
      cmp "$out" "$d/expected"
      rmdir "$last"

      mkfifo "$last"
      timeout 10s "$@" --no-print-directory -s -C "$d" assemble > "$d/interruption" 2>&1 &
      writer=$!
      while :; do
        set -- "$d/src"/.xa_compiler_all.*
        [ ! -s "$1" ] || break
        if ! kill -0 "$writer" 2>/dev/null; then
          cat "$d/interruption"
          exit 1
        fi
        sleep 0.05 2>/dev/null || sleep 1
      done
      kill -TERM "$writer"
      if wait "$writer" 2>/dev/null; then exit 1; fi
      writer=""
      rm -f -- "$last"
      cmp "$out" "$d/expected"
      mv "$d/last-module" "$last"
    else
      if [ "$have_make" = 0 ]; then
        echo "[SKIP] assemble-atomicity (make assemble checks): $make_bin not found"
      fi
      if [ "$have_to" = 0 ]; then
        echo "[SKIP] assemble-atomicity (make assemble checks): timeout not found"
      fi
    fi
  )
}

# cli_flags_check / tcp_wire_check: script-level regressions (CLI flag handling; TCP int-tag range + remote mailbox cap)
cli_flags_check() { sh tests/t2_cli_flags.sh; }
tcp_wire_check_be() {
  _tw_be="$1"
  if [ "$_tw_be" != aarch64 ] && ! have python3; then echo "[SKIP] tcp-wire-and-mailbox-cap ($_tw_be): python3 not found"; return 0; fi
  _tw=$(mktemp -d "${TMPDIR:-/tmp}/acttcp.XXXXXX") || return 1
  BACKEND="$_tw_be" sh tests/act_tcp_check.sh "$_tw"; _twrc=$?
  rm -rf -- "$_tw"; return "$_twrc"
}
tcp_wire_check() { tcp_wire_check_be elf; }
tcp_wire_check_m4b() { tcp_wire_check_be air-m4b; }
tcp_wire_check_a64() { tcp_wire_check_be aarch64; }

tcp_auth_check_be() {
  _ta_be="$1"
  if [ "$_ta_be" != aarch64 ] && ! have python3; then echo "[SKIP] tcp-handshake-negative-auth ($_ta_be): python3 not found"; return 0; fi
  _ta=$(mktemp -d "${TMPDIR:-/tmp}/actauth.XXXXXX") || return 1
  BACKEND="$_ta_be" sh tests/act_auth_check.sh "$_ta"; _tarc=$?
  rm -rf -- "$_ta"; return "$_tarc"
}
tcp_auth_check() { tcp_auth_check_be elf; }
tcp_auth_check_m4b() { tcp_auth_check_be air-m4b; }
tcp_auth_check_a64() { tcp_auth_check_be aarch64; }

actor_oom_check_be() {
  _ao_be="$1"
  _ao=$(mktemp -d "${TMPDIR:-/tmp}/actoom.XXXXXX") || return 1
  BACKEND="$_ao_be" sh tests/act2_oom_check.sh "$_ao"; _aorc=$?
  rm -rf -- "$_ao"; return "$_aorc"
}
actor_oom_check() { actor_oom_check_be elf; }
actor_oom_check_m4b() { actor_oom_check_be air-m4b; }
actor_oom_check_a64() { actor_oom_check_be aarch64; }

# alien_s_check: the Alien-S systems dialect (src/xa_ir_asm.aln xa-sys-*) lowers the ported runtime routines to the
# byte-identical instruction lists of the old hand-written xa-asm (1:1 ports) or to a documented rewrite of them (SHA-256
# core), and rejects bad programs. tests/alien_s_selftest.aln is appended to the compiler source and run in a scratch binary.
# alien_s_lowered_check: the pre-lowered Alien-S artifact (generated region of src/xa_rt_prims.aln) must be byte-identical
# when regenerated by the native compiler AND by the cold C Stage-0 VM ([SKIP] without a C compiler for the VM half).
alien_s_lowered_check() {
  sh tests/alien_s_gen_lowered.sh --check
}

# alien_s_gen_fresh_check: one generator run after a registry edit (scratch copy) must leave the artifact fresh.
alien_s_gen_fresh_check() {
  sh tests/alien_s_gen_fresh.sh
}

alien_s_check() {
  _as=$(mktemp -d "${TMPDIR:-/tmp}/alien-s.XXXXXX") || return 1
  sh tests/alien_s_selftest.sh "$_as"; _asrc=$?
  rm -rf -- "$_as"; return "$_asrc"
}

alien_s_num_check() {
  sh tests/alien_s_num_selftest.sh --use-compiler build/alien-compiler
}

air_selftest_check() {
  (
    set -eu
    _air=$(mktemp -d "${TMPDIR:-/tmp}/air-st.XXXXXX")
    trap 'rm -rf -- "$_air"' EXIT
    trap 'exit 1' HUP INT TERM
    sh tests/air_selftest.sh "$_air"
  )
}

air_m1_selftest_check() {
  (
    set -eu
    _am1=$(mktemp -d "${TMPDIR:-/tmp}/air-m1.XXXXXX")
    trap 'rm -rf -- "$_am1"' EXIT
    trap 'exit 1' HUP INT TERM
    sh tests/air_m1_selftest.sh "$_am1"
  )
}

air_m2_selftest_check() {
  (
    set -eu
    _am2=$(mktemp -d "${TMPDIR:-/tmp}/air-m2.XXXXXX")
    trap 'rm -rf -- "$_am2"' EXIT
    trap 'exit 1' HUP INT TERM
    sh tests/air_m2_selftest.sh "$_am2"
  )
}

air_m3_selftest_check() {
  (
    set -eu
    _am3=$(mktemp -d "${TMPDIR:-/tmp}/air-m3.XXXXXX")
    trap 'rm -rf -- "$_am3"' EXIT
    trap 'exit 1' HUP INT TERM
    sh tests/air_m3_selftest.sh "$_am3"
  )
}

air_m4a_selftest_check() {
  (
    set -eu
    _am4a=$(mktemp -d "${TMPDIR:-/tmp}/air-m4a.XXXXXX")
    trap 'rm -rf -- "$_am4a"' EXIT
    trap 'exit 1' HUP INT TERM
    sh tests/air_m4a_selftest.sh "$_am4a"
  )
}

air_m4b_selftest_check() {
  (
    set -eu
    _am4b=$(mktemp -d "${TMPDIR:-/tmp}/air-m4b.XXXXXX")
    trap 'rm -rf -- "$_am4b"' EXIT
    trap 'exit 1' HUP INT TERM
    PATH="$HOME/.local/bin:$PATH" sh tests/air_m4b_selftest.sh "$_am4b"
  )
}

air_m5a_selftest_check() {
  (
    set -eu
    _am5a=$(mktemp -d "${TMPDIR:-/tmp}/air-m5a.XXXXXX")
    trap 'rm -rf -- "$_am5a"' EXIT
    trap 'exit 1' HUP INT TERM
    PATH="$HOME/.local/bin:$PATH" sh tests/air_m5a_selftest.sh "$_am5a"
  )
}

air_m5b_selftest_check() {
  (
    set -eu
    # The self-hosted AArch64 compiler + R4/R5 JIT section (~5-7 min under qemu) is on by default so `make check`
    # exercises it; FULL_A64_COMPILER=0 opts out and the script then prints a [SKIP] line (never a silent pass).
    FULL_A64_COMPILER="${FULL_A64_COMPILER:-1}"
    export FULL_A64_COMPILER
    _am5b=$(mktemp -d "${TMPDIR:-/tmp}/air-m5b.XXXXXX")
    trap 'rm -rf -- "$_am5b"' EXIT
    trap 'exit 1' HUP INT TERM
    PATH="$HOME/.local/bin:$PATH" sh tests/air_m5b_selftest.sh "$_am5b"
  )
}

# node_auth_check: a wrong cookie and a one-bit-flipped MAC must be rejected by the TCP handshake (bash + hmac-sha256 builtin).
node_auth_check_be() {
  _na_be="$1"
  _na=$(mktemp -d "${TMPDIR:-/tmp}/nodeauth.XXXXXX") || return 1
  BACKEND="$_na_be" sh tests/node_auth_check.sh "$_na"; _narc=$?
  rm -rf -- "$_na"; return "$_narc"
}
node_auth_check() { node_auth_check_be elf; }
node_auth_check_m4b() { node_auth_check_be air-m4b; }
node_auth_check_a64() { node_auth_check_be aarch64; }

tls_layout_check() {
  _tl=$(mktemp -d "${TMPDIR:-/tmp}/tlschk.XXXXXX") || return 1
  sh tests/rt3_tls_check.sh "$_tl"; _tlrc=$?
  rm -rf -- "$_tl"; return "$_tlrc"
}

# stage0_map_check: every name in xat-stage0-vm-names must be a real primitive of bootstrap/stage0_vm.c (a missing one
# only fails minutes into the cold `make bootstrap`), and xat-stage0-native-only-names must not be provided by the VM.
stage0_map_check() {
  awk '
    NR == FNR {
      line = $0
      while (match(line, /reg_builtin\(vm, *"[^"]+"/)) {
        seg = substr(line, RSTART, RLENGTH)
        sub(/^reg_builtin\(vm, *"/, "", seg)
        sub(/"$/, "", seg)
        have[seg] = 1
        line = substr(line, RSTART + RLENGTH)
      }
      next
    }
    /\(def xat-stage0-vm-names/ { sec = 1 }
    /\(def xat-stage0-native-only-names/ { sec = 2 }
    /\(def xat-stage0-builtins-map/ { sec = 0 }
    sec == 1 || sec == 2 {
      line = $0
      in_str = 0
      esc = 0
      n = length(line)
      cut = n + 1
      for (i = 1; i <= n; i++) {
        c = substr(line, i, 1)
        if (in_str) {
          if (esc) {
            esc = 0
          } else if (c == "\\") {
            esc = 1
          } else if (c == "\"") {
            in_str = 0
          }
        } else {
          if (c == "\"") {
            in_str = 1
          } else if (c == ";") {
            cut = i
            break
          }
        }
      }
      if (cut <= n) line = substr(line, 1, cut - 1)
      while (match(line, /"[^"]+"/)) {
        nm = substr(line, RSTART + 1, RLENGTH - 2)
        if (sec == 1) {
          if (!(nm in seen_vmn)) { seen_vmn[nm] = 1; vmn[++nv] = nm }
        } else {
          if (!(nm in seen_nat)) { seen_nat[nm] = 1; nat[++nn] = nm }
        }
        line = substr(line, RSTART + RLENGTH)
      }
    }
    END {
      rc = 0
      miss = ""
      for (i = 1; i <= nv; i++) {
        if (!(vmn[i] in have)) miss = miss (miss ? " " : "") vmn[i]
      }
      both = ""
      for (i = 1; i <= nn; i++) {
        if (nat[i] in have) both = both (both ? " " : "") nat[i]
      }
      if (miss != "") { print "names in xat-stage0-vm-names missing from stage0_vm.c: " miss; rc = 1 }
      if (both != "") { print "names in xat-stage0-native-only-names that stage0_vm.c provides (move them): " both; rc = 1 }
      if (nv == 0 || nn == 0) { print "could not parse the stage0 name lists"; rc = 1 }
      exit rc
    }
  ' bootstrap/stage0_vm.c tools/xa_self_test.aln
}

stage0_vm_selftest() {
  cc_cmd="${CC:-cc}"
  set -- $cc_cmd
  if [ "$#" -eq 0 ]; then set -- cc; fi
  cc_bin="$1"
  if ! have "$cc_bin"; then echo "[SKIP] stage0_vm --self-test: $cc_bin not found"; return 0; fi
  (
    s0d="$(mktemp -d)" || exit 1
    trap 'rm -rf -- "$s0d"' EXIT
    trap 'rm -rf -- "$s0d"; trap - EXIT; exit 1' HUP INT TERM
    "$@" -O2 -std=c11 -Wall -Wextra -o "$s0d/stage0_vm" bootstrap/stage0_vm.c -lm && "$s0d/stage0_vm" --self-test
  )
}

cookie() { head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \n'; }

verify_summary_selftest() {
  if ! have bash; then echo "[SKIP] run_verify.sh --summary-selftest: bash not found"; return 0; fi
  bash bench/verify/run_verify.sh --summary-selftest
}

run_verify_cmd() {
  if ! have bash; then
    echo "[FAIL] bench/verify/run_verify.sh: bash not found" >&2
    return 1
  fi
  bash bench/verify/run_verify.sh "$@"
}

ex_remote_jit() {
  build/alien --file examples/remote_jit_tcp.aln --out-elf build/ex_remote_jit &&
  ALIEN_NODE_COOKIE="$(cookie)" build/ex_remote_jit --call demo --args '("build/alien-compiler")'
}

ex_remote_jit_m4b() {
  build/alien --backend air-m4b --file examples/remote_jit_tcp.aln --out-elf build/ex_remote_jit_m4b || return 1
  _rj_out="$(ALIEN_NODE_COOKIE="$(cookie)" build/ex_remote_jit_m4b --call demo --args '("build/alien-compiler")')" || return 1
  printf '%s\n' "$_rj_out"
  case "$_rj_out" in
    "(remote-jit-ok #<pid:1.1> (shipped-ast 2000000000000000000000000000000 4))") ;;
    *) echo "FAIL: remote_jit_tcp air-m4b unexpected output: $_rj_out"; return 1 ;;
  esac
  # Full air-m4b server-side x86-64 AIR JIT check (ready once W6 x86-64 AIR JIT merges):
  if grep -q '(def xa-compile-air-x64-to-jit ' src/xa_comp_mod.aln 2>/dev/null; then
    (
      _rj_d="$(mktemp -d "${TMPDIR:-/tmp}/rjitm4b.XXXXXX")" || exit 1
      trap 'rm -rf -- "$_rj_d"' EXIT
      trap 'rm -rf -- "$_rj_d"; trap - EXIT; exit 1' HUP INT TERM
      build/alien --backend air-m4b --file src/xa_compiler_all.aln --out-elf "$_rj_d/air_comp_m4b" >/dev/null || exit 1
      _rj_out2="$(ALIEN_NODE_COOKIE="$(cookie)" build/ex_remote_jit_m4b --call demo --args "(\"$_rj_d/air_comp_m4b\")")" || exit 1
      case "$_rj_out2" in
        "(remote-jit-ok #<pid:1.1> (shipped-ast 2000000000000000000000000000000 4))") ;;
        *) echo "FAIL: remote_jit_tcp air-m4b server JIT unexpected output: $_rj_out2"; exit 1 ;;
      esac
    ) || return 1
  else
    echo "[SKIP] example: remote_jit_tcp.aln (air-m4b server JIT): xa-compile-air-x64-to-jit not found"
  fi
}

ex_tcp_actors() {
  build/alien --file examples/tcp_actors.aln --out-elf build/ex_tcp_actors &&
  ALIEN_NODE_COOKIE="$(cookie)" build/ex_tcp_actors --call demo
}

do_test_body() {
  _dtb_lean_log="${1:-}"
  _dtb_irv_log="${2:-}"
  [ -n "${ALIEN_DEPS_DONE:-}" ] || deps
  test_config="$(mktemp -d)"

  # Wave 1: fast checks (gate-accounting selftests, static checks, assemble atomicity, tool self-tests, fmt check)
  if [ "$JOBS" -gt 1 ]; then
    wave_start "$JOBS"
    wave_add "run_tests.sh summary-selftest" -- sh tools/run_tests.sh summary-selftest
    wave_add "run_verify.sh --summary-selftest" -- verify_summary_selftest
    wave_add "no-duplicate-toplevel-defs" -- dup_defs_check
    wave_add "cli-flag-handling" -- cli_flags_check
    wave_add "tcp-wire-and-mailbox-cap" -- tcp_wire_check
    wave_add "tcp-wire-and-mailbox-cap (air-m4b)" -- tcp_wire_check_m4b
    wave_add "tcp-wire-and-mailbox-cap (aarch64)" -- tcp_wire_check_a64
    wave_add "tcp-handshake-negative-auth" -- tcp_auth_check
    wave_add "tcp-handshake-negative-auth (air-m4b)" -- tcp_auth_check_m4b
    wave_add "tcp-handshake-negative-auth (aarch64)" -- tcp_auth_check_a64
    wave_add "actor-oom-isolation" -- actor_oom_check
    wave_add "actor-oom-isolation (air-m4b)" -- actor_oom_check_m4b
    wave_add "actor-oom-isolation (aarch64)" -- actor_oom_check_a64
    wave_add "tls-layout-sandbox" -- tls_layout_check
    wave_add "alien-s-selftest" -- alien_s_check
    wave_add "alien-s-num-selftest" -- alien_s_num_check
    wave_add "air-selftest" -- air_selftest_check
    wave_add "air-m1-selftest" -- air_m1_selftest_check
    wave_add "air-m2-selftest" -- air_m2_selftest_check
    wave_add "air-m3-selftest" -- air_m3_selftest_check
    wave_add "air-m4a-selftest" -- air_m4a_selftest_check
    wave_add "air-m4b-selftest" -- air_m4b_selftest_check
    wave_add "air-m5a-selftest" -- air_m5a_selftest_check
    wave_add "air-m5b-selftest" -- air_m5b_selftest_check
    wave_add "alien-air-eval --self-test" -- build/alien-air-eval --self-test
    wave_add "alien-s-lowered-native-vs-vm" -- alien_s_lowered_check
    wave_add "alien-s-gen-fresh-after-one-run" -- alien_s_gen_fresh_check
    wave_add "node-auth-negative" -- node_auth_check
    wave_add "node-auth-negative (air-m4b)" -- node_auth_check_m4b
    wave_add "node-auth-negative (aarch64)" -- node_auth_check_a64
    wave_add "assemble-atomicity" -- assemble_atomicity_check
    wave_add "stage0-map-vs-vm" -- stage0_map_check
    wave_add "stage0_vm --self-test" -- stage0_vm_selftest
    wave_add "alien-opt --self-test" -- build/alien-opt --self-test
    wave_add "alien-render --self-test" -- build/alien-render --self-test
    wave_add "alien --reader-self-test" -- build/alien --reader-self-test
    wave_add "alien-ir-verify --self-test" "$_dtb_irv_log" -- build/alien-ir-verify --self-test
    wave_add "alien-verify --self-test" -- build/alien-verify --self-test
    wave_add "alien-fmt --self-test" -- build/alien-fmt --self-test
    wave_add "alien-fmt --check" -- build/alien-fmt --check src/xa_ir_asm.aln src/xa_rt_gc_io.aln src/xa_rt_num.aln src/xa_rt_prims.aln src/xa_rt_actors.aln src/xa_stdlib.aln src/xa_stdlib_embed.aln src/xa_air.aln src/xa_air_lower.aln src/xa_air_rt.aln src/xa_air_rt_w1_num.aln src/xa_air_rt_w1_data.aln src/xa_air_rt_w1_sys.aln src/xa_air_rt_w2_sb.aln src/xa_air_rt_w2_par.aln src/xa_air_opt.aln src/xa_air_ra.aln src/xa_be_x64.aln src/xa_be_a64.aln src/xa_comp_analysis.aln src/xa_comp_expr.aln src/xa_comp_mod.aln tools/xa_*.aln lib/macros.aln examples/*.aln bench/mini_alien.aln bench/workload_eval.aln bench/verify/verif_targets.aln
    wave_finish
  else
    run "run_tests.sh summary-selftest" sh tools/run_tests.sh summary-selftest
    run "run_verify.sh --summary-selftest" verify_summary_selftest
    run "no-duplicate-toplevel-defs" dup_defs_check
    run "cli-flag-handling" cli_flags_check
    run "tcp-wire-and-mailbox-cap" tcp_wire_check
    run "tcp-wire-and-mailbox-cap (air-m4b)" tcp_wire_check_m4b
    run "tcp-wire-and-mailbox-cap (aarch64)" tcp_wire_check_a64
    run "tcp-handshake-negative-auth" tcp_auth_check
    run "tcp-handshake-negative-auth (air-m4b)" tcp_auth_check_m4b
    run "tcp-handshake-negative-auth (aarch64)" tcp_auth_check_a64
    run "actor-oom-isolation" actor_oom_check
    run "actor-oom-isolation (air-m4b)" actor_oom_check_m4b
    run "actor-oom-isolation (aarch64)" actor_oom_check_a64
    run "tls-layout-sandbox" tls_layout_check
    run "alien-s-selftest" alien_s_check
    run "alien-s-num-selftest" alien_s_num_check
    run "air-selftest" air_selftest_check
    run "air-m1-selftest" air_m1_selftest_check
    run "air-m2-selftest" air_m2_selftest_check
    run "air-m3-selftest" air_m3_selftest_check
    run "air-m4a-selftest" air_m4a_selftest_check
    run "air-m4b-selftest" air_m4b_selftest_check
    run "air-m5a-selftest" air_m5a_selftest_check
    run "air-m5b-selftest" air_m5b_selftest_check
    run "alien-air-eval --self-test" build/alien-air-eval --self-test
    run "alien-s-lowered-native-vs-vm" alien_s_lowered_check
    run "alien-s-gen-fresh-after-one-run" alien_s_gen_fresh_check
    run "node-auth-negative" node_auth_check
    run "node-auth-negative (air-m4b)" node_auth_check_m4b
    run "node-auth-negative (aarch64)" node_auth_check_a64
    run "assemble-atomicity" assemble_atomicity_check
    run "stage0-map-vs-vm" stage0_map_check
    run "stage0_vm --self-test" stage0_vm_selftest
    run "alien-opt --self-test" build/alien-opt --self-test
    run "alien-render --self-test" build/alien-render --self-test
    run "alien --reader-self-test" build/alien --reader-self-test
    run_save "alien-ir-verify --self-test" "$_dtb_irv_log" -- build/alien-ir-verify --self-test
    run "alien-verify --self-test" build/alien-verify --self-test
    run "alien-fmt --self-test" build/alien-fmt --self-test
    run "alien-fmt --check" build/alien-fmt --check src/xa_ir_asm.aln src/xa_rt_gc_io.aln src/xa_rt_num.aln src/xa_rt_prims.aln src/xa_rt_actors.aln src/xa_stdlib.aln src/xa_stdlib_embed.aln src/xa_air.aln src/xa_air_lower.aln src/xa_air_rt.aln src/xa_air_rt_w1_num.aln src/xa_air_rt_w1_data.aln src/xa_air_rt_w1_sys.aln src/xa_air_rt_w2_sb.aln src/xa_air_rt_w2_par.aln src/xa_air_opt.aln src/xa_air_ra.aln src/xa_be_x64.aln src/xa_be_a64.aln src/xa_comp_analysis.aln src/xa_comp_expr.aln src/xa_comp_mod.aln tools/xa_*.aln lib/macros.aln examples/*.aln bench/mini_alien.aln bench/workload_eval.aln bench/verify/verif_targets.aln
  fi

  # Wave 2: heavy parallel suites with smart CPU partitioning
  # lean-absent skips are reported (and counted) per check by alien-lean itself via the generic [SKIP] scan
  if [ "$JOBS" -ge 4 ]; then
    sub_jobs="$(cap16 $((JOBS / 2)))"
    wave_start 2
    wave_add "alien-test" -- env XDG_CONFIG_HOME="$test_config" ALIEN_XAO_KEY_FILE= ALIEN_NODE_COOKIE="$(cookie)" build/alien-test --jobs "$sub_jobs" --dir src --compiler build/alien-compiler --eval build/alien-eval --linker build/alien-link --cli build/alien
    wave_add "alien-lean --self-test" "$_dtb_lean_log" -- build/alien-lean --self-test --jobs "$sub_jobs"
    wave_add "alien-fuzz --self-test --ir-verify" -- build/alien-fuzz --self-test --ir-verify --jobs "$sub_jobs"
    wave_finish
  elif [ "$JOBS" -ge 2 ]; then
    wave_start 1
    wave_add "alien-test" -- env XDG_CONFIG_HOME="$test_config" ALIEN_XAO_KEY_FILE= ALIEN_NODE_COOKIE="$(cookie)" build/alien-test --jobs "$JOBS" --dir src --compiler build/alien-compiler --eval build/alien-eval --linker build/alien-link --cli build/alien
    wave_add "alien-lean --self-test" "$_dtb_lean_log" -- build/alien-lean --self-test --jobs "$JOBS"
    wave_add "alien-fuzz --self-test --ir-verify" -- build/alien-fuzz --self-test --ir-verify --jobs "$JOBS"
    wave_finish
  else
    run "alien-test" env XDG_CONFIG_HOME="$test_config" ALIEN_XAO_KEY_FILE= ALIEN_NODE_COOKIE="$(cookie)" build/alien-test --jobs 1 --dir src --compiler build/alien-compiler --eval build/alien-eval --linker build/alien-link --cli build/alien
    run_save "alien-lean --self-test" "$_dtb_lean_log" -- build/alien-lean --self-test --jobs 1
    run "alien-fuzz --self-test --ir-verify" build/alien-fuzz --self-test --ir-verify --jobs 1
  fi

  rm -rf -- "$test_config"
  test_config=""
}

do_test() {
  do_test_body
  summary
}

do_examples_body() {
  [ -n "${ALIEN_DEPS_DONE:-}" ] || deps
  run "example: hello_pure.aln" build/alien --file examples/hello_pure.aln --run demo
  run "example: macros_demo.aln" build/alien --lib-dir lib --file examples/macros_demo.aln --run demo
  run "example: multicore_actors.aln" build/alien --file examples/multicore_actors.aln --run demo
  run "example: remote_jit_tcp.aln" ex_remote_jit
  run "example: remote_jit_tcp.aln (air-m4b)" ex_remote_jit_m4b
  run "example: tcp_actors.aln" ex_tcp_actors
}

do_examples() {
  do_examples_body
  summary
}

do_verify() {
  [ -n "${ALIEN_DEPS_DONE:-}" ] || deps
  run "bench/verify/run_verify.sh" run_verify_cmd
  summary
}

do_all() {
  [ -n "${ALIEN_DEPS_DONE:-}" ] || deps
  ALIEN_DEPS_DONE=1
  VERIFY_LOGS_DIR="$(mktemp -d)"
  LEAN_LOG="$VERIFY_LOGS_DIR/alien_lean_selftest.log"
  IRV_LOG="$VERIFY_LOGS_DIR/alien_ir_verify_selftest.log"
  do_test_body "$LEAN_LOG" "$IRV_LOG"
  do_examples_body
  set --
  # reuse the alien-lean log only for a complete, skip-free, fully passing run
  if [ -f "$LEAN_LOG" ] && [ -f "$LEAN_LOG.rc" ] && [ "$(cat "$LEAN_LOG.rc")" = "0" ] &&
     grep -qE '^SELF-TEST ALL PASSED in [0-9]+(\.[0-9]+)? ms$' "$LEAN_LOG" &&
     ! grep -qE '\[SKIP\]|\[FAIL\]|SELF-TEST FAILED' "$LEAN_LOG"; then
    set -- "$@" --lean-selftest-log "$LEAN_LOG"
  fi
  if [ -f "$IRV_LOG" ] && [ -f "$IRV_LOG.rc" ] && [ "$(cat "$IRV_LOG.rc")" = "0" ] &&
     ! grep -qE 'IR-VERIFY FAIL|\[FAIL\]' "$IRV_LOG"; then
    set -- "$@" --ir-verify-log "$IRV_LOG"
  fi
  run "bench/verify/run_verify.sh" run_verify_cmd "$@"
  rm -rf -- "$VERIFY_LOGS_DIR"
  VERIFY_LOGS_DIR=""
  summary
}

# summary: honest final headline; exit 0 only when nothing failed (skips of optional tools do not fail).
summary() {
  echo "=== run_tests.sh summary ==="
  nsteps="$(printf '%s' "$SKIPPED_STEPS" | grep -c . || true)"
  nskips="$(wc -l < "$SKIPLINES" | tr -d ' ')"
  if [ -n "$SKIPPED_STEPS" ]; then
    echo "SKIPPED: $nskips skipped check(s) in $nsteps step(s) (optional tools missing; NOT verified):"
    printf '%s\n' "$SKIPPED_STEPS" | sed '/^$/d'
    cat "$SKIPLINES"
  fi
  if [ -n "$FAILS" ]; then
    echo "FAILED steps:$FAILS"; return 1
  fi
  if [ -n "$SKIPPED_STEPS" ]; then
    echo "PASSED-WITH-SKIPS: all executed steps passed, but $nskips check(s) were skipped (see SKIPPED list above); this is NOT a full pass"
  else
    echo "all steps passed (0 checks skipped)"
  fi
  return 0
}

# summary-selftest: regression test of the run()/summary()/wave accounting with fake steps.
do_summary_selftest() {
  t="$(mktemp -d)"; fail=0
  expect() { # expect DESC PATTERN FILE
    grep -qE -- "$2" "$3" || { echo "[FAIL] summary-selftest: $1 (missing /$2/)"; fail=1; }
  }
  expect_not() { grep -qE -- "$2" "$3" && { echo "[FAIL] summary-selftest: $1 (unexpected /$2/)"; fail=1; }; return 0; }
  # case 1: serial clean step -> plain PASS, honest "all steps passed"
  FAILS=""; SKIPPED_STEPS=""; : > "$SKIPLINES"
  { run "fake-clean" sh -c 'echo ok'; summary; } > "$t/1" 2>&1; rc1=$?
  expect "clean PASS" '^\[PASS\] fake-clean$' "$t/1"; expect "clean headline" '^all steps passed \(0 checks skipped\)$' "$t/1"; [ "$rc1" = 0 ] || { echo "[FAIL] summary-selftest: clean rc"; fail=1; }
  # case 2: serial step with skipped sub-checks (incl. ir-verify elf_vs_gas=SKIPPED) -> PASS-WITH-SKIPS, never PASS / "all steps passed"
  FAILS=""; SKIPPED_STEPS=""; : > "$SKIPLINES"
  { run "fake-ir" sh -c 'echo "IR-VERIFY PASS (1 ms): elf_vs_gas=SKIPPED(objdump not found)"'
    run "fake-skip" sh -c 'echo "  [SKIP] a check: node not found"; echo "  [SKIP] b check: as not found"'
    summary; } > "$t/2" 2>&1; rc2=$?
  expect "ir skip not PASS" '^\[PASS-WITH-SKIPS\] fake-ir \(1 skipped: objdump' "$t/2"; expect_not "ir plain PASS" '^\[PASS\] fake-ir' "$t/2"
  expect "count and tools" '^\[PASS-WITH-SKIPS\] fake-skip \(2 skipped: as, node' "$t/2"
  expect "SKIPPED list" '^SKIPPED: 3 skipped check\(s\) in 2 step\(s\)' "$t/2"
  expect "final headline" '^PASSED-WITH-SKIPS: ' "$t/2"; expect_not "no plain all-passed" '^all steps passed' "$t/2"
  [ "$rc2" = 0 ] || { echo "[FAIL] summary-selftest: skip rc must stay 0"; fail=1; }
  # case 3: serial failure still fails
  FAILS=""; SKIPPED_STEPS=""; : > "$SKIPLINES"
  { run "fake-bad" sh -c 'exit 3'; summary; } > "$t/3" 2>&1; rc3=$?
  expect "fail line" '^\[FAIL\] fake-bad \(rc=3\)$' "$t/3"; [ "$rc3" = 1 ] || { echo "[FAIL] summary-selftest: fail rc"; fail=1; }
  # case 3b: dup_defs_check fails on a repeated top-level def/defun/defmacro (tools/ per file, src/ across modules) and passes clean trees
  mkdir -p "$t/dd/tools" "$t/dd/src"
  printf '(def a (x) 1)\n(defun b () 1)\n' > "$t/dd/tools/t.aln"; printf '(def q () 1)\n' > "$t/dd/src/xa_a.aln"; printf '(def r () 2)\n' > "$t/dd/src/xa_b.aln"
  ( cd "$t/dd" && dup_defs_check ) > "$t/3b1" 2>&1 || { echo "[FAIL] summary-selftest: dup_defs_check rejected a clean tree"; fail=1; }
  printf '(defmacro a (y) 2)\n' >> "$t/dd/tools/t.aln"
  ( cd "$t/dd" && dup_defs_check ) > "$t/3b2" 2>&1 && { echo "[FAIL] summary-selftest: dup_defs_check missed a def/defmacro repeat in tools/"; fail=1; }
  printf '(defun q () 2)\n' >> "$t/dd/src/xa_b.aln"; printf '(def a (x) 1)\n' > "$t/dd/tools/t.aln"
  ( cd "$t/dd" && dup_defs_check ) > "$t/3b3" 2>&1 && { echo "[FAIL] summary-selftest: dup_defs_check missed a cross-module repeat in src/"; fail=1; }
  # case 4: parallel wave (max 2 concurrent, 4 jobs -> exercises throttling) with sleep skew ->
  # deterministic submission order + skip accounting + LOG_SAVE_PATH capture
  FAILS=""; SKIPPED_STEPS=""; : > "$SKIPLINES"
  { wave_start 2
    wave_add "fake-p1" -- sh -c 'sleep 0.25 2>/dev/null || true; echo ok1'
    wave_add "fake-p2" -- sh -c 'sleep 0.1 2>/dev/null || true; echo "IR-VERIFY PASS (1 ms): elf_vs_gas=SKIPPED(objdump not found)"'
    wave_add "fake-p3" -- sh -c 'echo "  [SKIP] a check: node not found"; echo "  [SKIP] b check: as not found"'
    wave_add "fake-p4" "$t/p4.log" -- sh -c 'echo saved-line; exit 0'
    wave_finish
    summary; } > "$t/4" 2>&1; rc4=$?
  expect "wave clean PASS" '^\[PASS\] fake-p1 \([0-9]+s\)$' "$t/4"
  expect "wave ir skip" '^\[PASS-WITH-SKIPS\] fake-p2 \(1 skipped: objdump' "$t/4"
  expect "wave two skips" '^\[PASS-WITH-SKIPS\] fake-p3 \(2 skipped: as, node' "$t/4"
  expect "wave throttled 4th job" '^\[PASS\] fake-p4 \([0-9]+s\)$' "$t/4"
  expect "wave SKIPPED list" '^SKIPPED: 3 skipped check\(s\) in 2 step\(s\)' "$t/4"
  expect "wave final headline" '^PASSED-WITH-SKIPS: ' "$t/4"
  expect_not "wave no plain all-passed" '^all steps passed' "$t/4"
  [ "$rc4" = 0 ] || { echo "[FAIL] summary-selftest: wave skip rc must stay 0"; fail=1; }
  awk '/^>>> fake-p1$/{a=NR} /^>>> fake-p2$/{b=NR} /^>>> fake-p3$/{c=NR} /^>>> fake-p4$/{d=NR} END{exit !(a>0 && b>a && c>b && d>c)}' "$t/4" || { echo "[FAIL] summary-selftest: wave case 4 ordering broken"; fail=1; }
  { [ -f "$t/p4.log" ] && grep -qx 'saved-line' "$t/p4.log" && [ "$(cat "$t/p4.log.rc" 2>/dev/null)" = 0 ]; } || { echo "[FAIL] summary-selftest: wave LOG_SAVE_PATH not captured"; fail=1; }
  # case 5: parallel wave (JOBS=3) with 1 failing step -> deterministic order + rc=1
  FAILS=""; SKIPPED_STEPS=""; : > "$SKIPLINES"
  { wave_start 3
    wave_add "fake-ok1" -- sh -c 'sleep 0.2 2>/dev/null || true; echo ok1'
    wave_add "fake-bad2" -- sh -c 'sleep 0.05 2>/dev/null || true; echo boom; exit 3'
    wave_add "fake-ok3" -- sh -c 'echo ok3'
    wave_finish
    summary; } > "$t/5" 2>&1; rc5=$?
  expect "wave5 ok1" '^\[PASS\] fake-ok1 \([0-9]+s\)$' "$t/5"
  expect "wave5 bad2" '^\[FAIL\] fake-bad2 \(rc=3\)$' "$t/5"
  expect "wave5 ok3" '^\[PASS\] fake-ok3 \([0-9]+s\)$' "$t/5"
  expect "wave5 failed headline" '^FAILED steps:' "$t/5"
  [ "$rc5" = 1 ] || { echo "[FAIL] summary-selftest: wave fail rc must be 1"; fail=1; }
  awk '/^>>> fake-ok1$/{a=NR} /^>>> fake-bad2$/{b=NR} /^>>> fake-ok3$/{c=NR} END{exit !(a>0 && b>a && c>b)}' "$t/5" || { echo "[FAIL] summary-selftest: wave case 5 ordering broken"; fail=1; }
  # case 6: a SIGKILLed job (and wave_start 0) must not hang the pool and must count as FAIL
  FAILS=""; SKIPPED_STEPS=""; : > "$SKIPLINES"
  { wave_start 0
    wave_add "fake-killed" -- sh -c 'kill -9 $$'
    wave_add "fake-ok6" -- sh -c 'echo ok6'
    wave_finish
    summary; } > "$t/6" 2>&1; rc6=$?
  expect "wave6 killed FAIL" '^\[FAIL\] fake-killed \(rc=[1-9][0-9]*\)$' "$t/6"
  expect "wave6 ok PASS" '^\[PASS\] fake-ok6 \([0-9]+s\)$' "$t/6"
  [ "$rc6" = 1 ] || { echo "[FAIL] summary-selftest: SIGKILLed job rc must be 1"; fail=1; }
  # case 6b: interrupting a wave (what cleanup does on INT/TERM) must kill the job's whole process group, not just its direct children
  { wave_start 1
    wave_add "fake-orphan" -- sh -c 'sh -c "sleep 60" & echo $! > "$1"; wait' _ "$t/6b.pid"
    _w=0; while [ ! -s "$t/6b.pid" ] && [ "$_w" -lt 100 ]; do sleep 0.1; _w=$((_w + 1)); done
    _gp="$(cat "$t/6b.pid" 2>/dev/null)"
    for _cp in $WAVE_PIDS; do kill_tree "$_cp"; done
    for _cp in $WAVE_PIDS; do wait "$_cp" 2>/dev/null || true; done
    WAVE_PIDS=""; _w=0
    while [ -n "$_gp" ] && kill -0 "$_gp" 2>/dev/null && [ "$_w" -lt 50 ]; do sleep 0.1; _w=$((_w + 1)); done
    if [ -z "$_gp" ] || kill -0 "$_gp" 2>/dev/null; then echo "[FAIL] summary-selftest: interrupted wave job left an orphaned grandchild"; fail=1; fi
    FAILS=""; SKIPPED_STEPS=""; : > "$SKIPLINES"; } > "$t/6b" 2>&1
  if grep -q '^\[FAIL\]' "$t/6b"; then cat "$t/6b"; fail=1; fi
  rm -f -- "$t/6b.pid" "$t/6b"
  # case 7: invalid -j / --jobs values are rejected with rc=2 and no shell arithmetic noise
  for _bad in "-j|" "--jobs|" "-j|0" "-j|abc" "-j|100000000000000000000" "--jobs=|"; do
    _flag="${_bad%%|*}"; _val="${_bad#*|}"
    if [ "$_flag" = "--jobs=" ]; then
      sh tools/run_tests.sh "--jobs=" deps > "$t/7" 2>&1; _rc7=$?
    else
      sh tools/run_tests.sh "$_flag" "$_val" deps > "$t/7" 2>&1; _rc7=$?
    fi
    [ "$_rc7" = 2 ] || { echo "[FAIL] summary-selftest: '$_flag $_val' must exit 2 (got $_rc7)"; fail=1; }
    expect_not "no arithmetic noise for '$_flag $_val'" 'Illegal number|integer expression' "$t/7"
  done
  ALIEN_TEST_JOBS= sh tools/run_tests.sh deps > "$t/7" 2>&1; _rc7=$?
  [ "$_rc7" = 2 ] || { echo "[FAIL] summary-selftest: empty ALIEN_TEST_JOBS must exit 2 (got $_rc7)"; fail=1; }
  [ "$(cap16 34)" = 16 ] && [ "$(cap16 3)" = 3 ] || { echo "[FAIL] summary-selftest: cap16 broken"; fail=1; }
  rm -f -- "$t/dd/tools/t.aln" "$t/dd/src/xa_a.aln" "$t/dd/src/xa_b.aln" "$t/3b1" "$t/3b2" "$t/3b3"; rmdir "$t/dd/tools" "$t/dd/src" "$t/dd"; rm -f -- "$t/1" "$t/2" "$t/3" "$t/4" "$t/5" "$t/6" "$t/7" "$t/p4.log" "$t/p4.log.rc"; rmdir "$t"
  if [ "$fail" = 0 ]; then echo "[PASS] run_tests.sh summary-selftest (serial+parallel clean/skip/fail/throttle/SIGKILL/CLI accounting)"; return 0; fi
  return 1
}

case "$CMD" in
  deps) deps ;;
  summary-selftest) do_summary_selftest ;;
  test) do_test ;;
  examples) do_examples ;;
  verify) do_verify ;;
  all) do_all ;;
  fuzz) deps; run "alien-fuzz --self-test --lean-oracle --ir-verify" build/alien-fuzz --self-test --lean-oracle --ir-verify --jobs "$(cap16 "$JOBS")"
        summary ;;
  *) usage; exit 2 ;;
esac
