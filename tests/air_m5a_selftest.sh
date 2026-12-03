#!/bin/sh
# air_m5a_selftest.sh -- End-to-end AIR Milestone 5a gate (AArch64 ELF64 backend + live qemu-aarch64):
#   1. Unit & CLI ELF64 checks (always run, even when qemu-aarch64 is absent):
#      - xa-be-a64-selftest
#      - build/alien --target aarch64-linux / arm64-linux / --shake CLI routing & ELF64 e_machine=183 header checks
#      - xa-compile-air-a64-to-elf (hex) == xa-compile-air-a64-to-elf-packed (raw) parity
#      - Rejection of invalid/missing --target values
#      - xa-be-a64-emit-raw-elf low-level rodata, address-data, long-layout (>1MiB bcond-far) ELF emission
#   2. Live qemu-aarch64 verification (when qemu-aarch64 / qemu-aarch64-static is found):
#      - Live execution of low-level raw ELFs (rodata, address-data, long-layout near/far, auto-widened bcond)
#      - Core language parity vs x86-64 --backend elf (fixnums, lists/quotes, strings, symbols, vectors, wide/TCO/ctrl)
#      - Aggressive 64KB Cheney GC stress (-s 65536 + --gc-size 65536) & rt_gc_grow_for 4+ live root stress
#      - 32-arg + 120K TCO + 8-reg extra-args boundary under 64KB GC churn
#      - Runtime error parity (Expected integer, Division by zero, Expected pair, Index out of bounds, len, error)
#      - >1MiB compiled Alien program forcing bcond -> bcond-far widening & adrp+add far data
#      - 34-program AArch64 parity suite live under qemu-aarch64 matching x86-64 --backend elf byte-for-byte
#        (uses origin/arm64:tests/arm64/*.aln when that git ref exists; otherwise falls back to the checked-in
#         fresh offline replacement suite in tests/air_m5a_parity/ with MANIFEST.txt and .expected verification)
# Usage: sh tests/air_m5a_selftest.sh [work-dir]
# Env:   AIR_M5A_PARITY_SOURCE=auto|offline|origin/arm64 (default: auto)
set -eu

COMP="${COMPILER:-build/alien-compiler}"
ALIEN="${ALIEN:-build/alien}"
OWN_W=0
if [ -n "${1:-}" ]; then
  W="$1"
  mkdir -p -- "$W"
else
  W=$(mktemp -d "${TMPDIR:-/tmp}/air-m5a-selftest.XXXXXX")
  OWN_W=1
fi
cleanup() { [ "$OWN_W" = 1 ] && rm -rf -- "$W" || true; }
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

sh tests/alien_s_gen_lowered.sh --assembled >/dev/null || {
  echo "FAIL: src/xa_compiler_all.aln is stale (run make assemble)"
  exit 1
}
[ -x "$COMP" ] || { echo "FAIL: missing $COMP (run make compiler)"; exit 1; }
[ -x "$ALIEN" ] || { echo "FAIL: missing $ALIEN (run make tools)"; exit 1; }

PASS_CNT=0

# Helper: assert ELF64 LE AArch64 (e_machine == 183 == 0xb7 0x00)
check_a64_elf_hdr() {
  elf="$1"
  [ -f "$elf" ] || { echo "FAIL: missing ELF $elf"; exit 1; }
  hdr_ident=$(od -An -tx1 -j0 -N6 -- "$elf" | tr -s ' ' | sed 's/^ //; s/ $//')
  if [ "$hdr_ident" != "7f 45 4c 46 02 01" ]; then
    echo "FAIL: $elf bad ELF64 LE ident: '$hdr_ident'"
    exit 1
  fi
  hdr_mach=$(od -An -tx1 -j18 -N2 -- "$elf" | tr -s ' ' | sed 's/^ //; s/ $//')
  if [ "$hdr_mach" != "b7 00" ]; then
    echo "FAIL: $elf expected e_machine=183 (b7 00), got '$hdr_mach'"
    exit 1
  fi
}

# 1. Compiler unit self-test
rc=0
out=$("$COMP" --call xa-be-a64-selftest 2>&1) || rc=$?
case "$out" in
  t|"(t "*) ;;
  *) echo "FAIL: xa-be-a64-selftest (rc=$rc): $out"; exit 1 ;;
esac
if [ "$rc" != 0 ]; then
  echo "FAIL: xa-be-a64-selftest (rc=$rc): $out"
  exit 1
fi
PASS_CNT=$((PASS_CNT + 1))

# 2. CLI --target aarch64-linux / arm64-linux / --shake + ELF64 header + summary check
printf '%s\n' '(print "hello-a64" (+ 20 22))' > "$W/cli_smoke.aln"
cli_out=$("$ALIEN" --compiler "$COMP" --target aarch64-linux --file "$W/cli_smoke.aln" --out-elf "$W/cli_smoke.a64" 2>&1)
case "$cli_out" in
  *"Built $W/cli_smoke.a64 ("*" B, target=aarch64-linux)"*) ;;
  *) echo "FAIL: unexpected CLI build summary: $cli_out"; exit 1 ;;
esac
check_a64_elf_hdr "$W/cli_smoke.a64"
PASS_CNT=$((PASS_CNT + 1))

"$ALIEN" --compiler "$COMP" --target arm64-linux --shake --file "$W/cli_smoke.aln" --out-elf "$W/cli_shake.a64" >/dev/null
check_a64_elf_hdr "$W/cli_shake.a64"
cmp -s "$W/cli_smoke.a64" "$W/cli_shake.a64" || {
  echo "FAIL: --target arm64-linux --shake differed from --target aarch64-linux"
  exit 1
}
PASS_CNT=$((PASS_CNT + 1))

# 3. Hex vs packed entrypoint parity
"$COMP" --call xa-compile-air-a64-to-elf-packed --aln-file-arg "$W/cli_smoke.aln" --out-elf "$W/a64_packed.elf" >/dev/null
"$COMP" --call xa-compile-air-a64-to-elf --aln-file-arg "$W/cli_smoke.aln" --out-elf-hex "$W/a64_hex.elf" >/dev/null
cmp -s "$W/a64_packed.elf" "$W/a64_hex.elf" || {
  echo "FAIL: xa-compile-air-a64-to-elf != xa-compile-air-a64-to-elf-packed"
  exit 1
}
cmp -s "$W/a64_packed.elf" "$W/cli_smoke.a64" || {
  echo "FAIL: CLI --target aarch64-linux != xa-compile-air-a64-to-elf-packed"
  exit 1
}
PASS_CNT=$((PASS_CNT + 1))

# 4. Reject unknown / missing --target cleanly
bad_rc=0
bad_out=$("$ALIEN" --compiler "$COMP" --target bogus-arch --file "$W/cli_smoke.aln" --out-elf "$W/bad.elf" 2>&1) || bad_rc=$?
if [ "$bad_rc" = 0 ]; then
  echo "FAIL: --target bogus-arch unexpectedly succeeded"
  exit 1
fi
case "$bad_out" in
  *"invalid --target"*) ;;
  *) echo "FAIL: --target bogus-arch bad error message: $bad_out"; exit 1 ;;
esac
miss_rc=0
miss_out=$("$ALIEN" --compiler "$COMP" --target 2>&1) || miss_rc=$?
if [ "$miss_rc" = 0 ]; then
  echo "FAIL: bare --target unexpectedly succeeded"
  exit 1
fi
PASS_CNT=$((PASS_CNT + 1))

# 5. Low-level xa-be-a64-emit-raw-elf tests (rodata, address-data, long-layout near/far + bcond auto-widen)
cat > "$W/raw_rodata.aln" <<'EOF'
(label "_start")
(adr 0 "word")
(movz 1 7)
(and 1 0 1)
(movz 2 0)
(cmp 1 2)
(bcond 1 "failed")
(ldr 3 0 0)
(movz 4 65535)
(movk 4 65535 16)
(movk 4 65535 32)
(movk 4 65535 48)
(cmp 3 4)
(bcond 1 "failed")
(ldr 3 0 8)
(movz 4 52719)
(movk 4 35243 16)
(movk 4 17767 32)
(movk 4 291 48)
(cmp 3 4)
(bcond 1 "failed")
(movz 0 0)
(b "exit")
(label "failed")
(movz 0 42)
(label "exit")
(movz 8 93)
(svc 0)
(bytes "abc")
(label "word")
(align8)
(u64 18446744073709551615)
(u64 81985529216486895)
EOF
"$COMP" --call xa-be-a64-emit-raw-elf --aln-file-arg "$W/raw_rodata.aln" --out-elf "$W/raw_rodata.a64" >/dev/null
check_a64_elf_hdr "$W/raw_rodata.a64"

cat > "$W/raw_addr.aln" <<'EOF'
(label "_start")
(adr 1 "table")
(adr 3 "payload")
(movz 4 3)
(add 5 3 4)
(ldr 2 1 0)
(cmp 2 5)
(bcond 1 "failed")
(ldrb 2 2 0)
(movz 5 100)
(cmp 2 5)
(bcond 1 "failed")
(ldr 2 1 8)
(adr 3 "_start")
(cmp 2 3)
(bcond 1 "failed")
(ldr 2 1 16)
(adr 3 "payload")
(movz 4 2)
(sub 5 3 4)
(cmp 2 5)
(bcond 1 "failed")
(ldr 2 1 24)
(movz 3 0)
(cmp 2 3)
(bcond 1 "failed")
(movz 0 0)
(b "exit")
(label "failed")
(movz 0 42)
(label "exit")
(movz 8 93)
(svc 0)
(align8)
(label "table")
(u64-address "payload" 3)
(u64-address "_start" 0)
(u64-address "payload" -2)
(u64-address "_start" -4194424)
(label "payload")
(bytes "abcd")
EOF
"$COMP" --call xa-be-a64-emit-raw-elf --aln-file-arg "$W/raw_addr.aln" --out-elf "$W/raw_addr.a64" >/dev/null
check_a64_elf_hdr "$W/raw_addr.a64"

cat > "$W/raw_long_near.aln" <<'EOF'
(label "_start")
(adr-far 29 "far-data")
(ldrb 0 29 0)
(movz 1 90)
(cmp 0 1)
(bcond 1 "far-failed")
(bcond 0 "far-code")
(label "near-failed")
(movz 0 42)
(b "exit")
(label "near-exit")
(movz 0 0)
(label "exit")
(movz 8 93)
(svc 0)
(align8)
(label "near-data")
(bytes "NEAR")
(align8)
(label "far-data")
(bytes "Z")
(align8)
(label "far-code")
(adr-far 30 "near-data")
(ldrb 0 30 0)
(movz 1 78)
(cmp 0 1)
(bcond 1 "near-failed")
(bcond 0 "near-exit")
(label "far-failed")
(movz 0 42)
(movz 8 93)
(svc 0)
EOF
"$COMP" --call xa-be-a64-emit-raw-elf --aln-file-arg "$W/raw_long_near.aln" --out-elf "$W/raw_long_near.a64" >/dev/null
check_a64_elf_hdr "$W/raw_long_near.a64"

# Auto-widen bcond across >1MiB gap via layout fixpoint
cat > "$W/raw_long_far.aln" <<'EOF'
(label "_start")
(adr-far 29 "far-data")
(ldrb 0 29 0)
(movz 1 90)
(cmp 0 1)
(bcond 1 "far-failed")
(bcond 0 "far-code")
(label "near-failed")
(movz 0 42)
(b "exit")
(label "near-exit")
(movz 0 0)
(label "exit")
(movz 8 93)
(svc 0)
(align8)
(label "near-data")
(bytes "NEAR")
(zeros 1100000)
(align8)
(label "far-data")
(bytes "Z")
(align8)
(label "far-code")
(adr-far 30 "near-data")
(ldrb 0 30 0)
(movz 1 78)
(cmp 0 1)
(bcond 1 "near-failed")
(bcond 0 "near-exit")
(label "far-failed")
(movz 0 42)
(movz 8 93)
(svc 0)
EOF
"$COMP" --call xa-be-a64-emit-raw-elf --aln-file-arg "$W/raw_long_far.aln" --out-elf "$W/raw_long_far.a64" >/dev/null
check_a64_elf_hdr "$W/raw_long_far.a64"
PASS_CNT=$((PASS_CNT + 4))

# 5b. Validate 34-program parity source, manifest, and offline fixture integrity (always runs, even without qemu-aarch64)
# Provenance note:
#   The public github.com/yariv/alien snapshot contains only `main` (from a squashed initial
#   snapshot) with no `origin/arm64` branch, tags, or history for the historical
#   `tests/arm64/*.aln` files. When `origin/arm64` is absent, this gate falls back to the
#   checked-in 34-program fresh offline replacement suite in `tests/air_m5a_parity/` (clearly
#   labeled fresh coverage, NOT original `origin/arm64` fixtures) and validates its manifest,
#   exact 1:1 file set, and `.expected` outputs.
cat > "$W/parity_expected.list" <<'EOF'
bounded-increment
boxed-branches
boxed-byte
boxed-predicates
bitwise-values
case-values
cond-values
dynamic-strings
error-branches
fixnum-arithmetic
fixnum-divmod
fixnum-predicates
fixnum-shifts
lexical-bindings
list-constructor
list-source
numeric-compare
polymorphic-reads
quoted-data
self-tail
sequences
short-circuit-values
static-symbols
string-equality
string-scanner
tag-predicates
truth-values
typed-pairs
typed-string-reader
typed-strings
vector-updates
vectors
wide-calls
wide-tail
EOF

PARITY_SRC_MODE="${AIR_M5A_PARITY_SOURCE:-auto}"
HAS_ORIGIN_ARM64=0
if command -v git >/dev/null 2>&1 && git rev-parse --verify origin/arm64 >/dev/null 2>&1; then
  HAS_ORIGIN_ARM64=1
fi
case "$PARITY_SRC_MODE" in
  auto)
    if [ "$HAS_ORIGIN_ARM64" = 1 ]; then
      PARITY_MODE="origin/arm64"
    else
      PARITY_MODE="offline"
    fi
    ;;
  origin/arm64|offline)
    PARITY_MODE="$PARITY_SRC_MODE"
    ;;
  *)
    echo "FAIL: invalid AIR_M5A_PARITY_SOURCE='$PARITY_SRC_MODE' (expected auto, offline, or origin/arm64)"
    exit 1
    ;;
esac

PARITY_DIR="tests/air_m5a_parity"
PARITY_MANIFEST="$PARITY_DIR/MANIFEST.txt"
if [ "$PARITY_MODE" = "origin/arm64" ]; then
  if [ "$HAS_ORIGIN_ARM64" != 1 ]; then
    echo "FAIL: origin/arm64 git branch not found (requested AIR_M5A_PARITY_SOURCE=origin/arm64)"
    exit 1
  fi
  PARITY_LABEL="origin/arm64 source programs"
else
  if [ "$HAS_ORIGIN_ARM64" = 1 ]; then
    PARITY_LABEL="fresh offline parity replacements (offline mode)"
  else
    PARITY_LABEL="fresh offline parity replacements (origin/arm64 absent)"
  fi
  [ -f "$PARITY_MANIFEST" ] || {
    echo "FAIL: missing offline parity manifest $PARITY_MANIFEST"
    exit 1
  }
  grep -v '^[[:space:]]*#' "$PARITY_MANIFEST" | grep -v '^[[:space:]]*$' > "$W/parity_manifest.list" || true
  if ! cmp -s "$W/parity_expected.list" "$W/parity_manifest.list"; then
    echo "FAIL: $PARITY_MANIFEST case list does not match expected 34 parity cases"
    diff -u "$W/parity_expected.list" "$W/parity_manifest.list" || true
    exit 1
  fi
  {
    printf '%s\n' "MANIFEST.txt"
    while IFS= read -r fx_name; do
      printf '%s.aln\n' "$fx_name"
      printf '%s.expected\n' "$fx_name"
    done < "$W/parity_expected.list"
  } | LC_ALL=C sort > "$W/parity_dir_expected.list"
  LC_ALL=C ls -A -- "$PARITY_DIR" | LC_ALL=C sort > "$W/parity_dir_actual.list"
  if ! cmp -s "$W/parity_dir_expected.list" "$W/parity_dir_actual.list"; then
    echo "FAIL: $PARITY_DIR file set does not match MANIFEST.txt 1:1 (missing or orphan files)"
    diff -u "$W/parity_dir_expected.list" "$W/parity_dir_actual.list" || true
    exit 1
  fi
  while IFS= read -r fx_name; do
    fx_src="$PARITY_DIR/$fx_name.aln"
    fx_exp="$PARITY_DIR/$fx_name.expected"
    if [ ! -f "$fx_src" ] || [ ! -s "$fx_src" ]; then
      echo "FAIL: missing or empty offline parity fixture $fx_src"
      exit 1
    fi
    if [ ! -f "$fx_exp" ] || [ ! -s "$fx_exp" ]; then
      echo "FAIL: missing or empty offline parity expected file $fx_exp"
      exit 1
    fi
  done < "$W/parity_expected.list"
fi
PASS_CNT=$((PASS_CNT + 1))

# Locate qemu-aarch64 (probing $HOME/.local/bin as well)
QEMU=$(PATH="$HOME/.local/bin:$PATH" command -v qemu-aarch64 || PATH="$HOME/.local/bin:$PATH" command -v qemu-aarch64-static || true)
if [ -z "$QEMU" ]; then
  echo "  [SKIP] air-m5a live qemu-aarch64 execution ($PARITY_LABEL): qemu-aarch64 not found"
  echo "AIR-M5A SELFTEST: $PASS_CNT offline ELF/CLI checks passed ($PARITY_LABEL; qemu-aarch64 skipped)"
  exit 0
fi

# 6. Execute CLI smoke & raw ELFs live under qemu-aarch64
smoke_out=$("$QEMU" "$W/cli_smoke.a64")
[ "$smoke_out" = "hello-a64 42" ] || {
  echo "FAIL: cli_smoke.a64 stdout '$smoke_out' != 'hello-a64 42'"
  exit 1
}
hex_out=$("$QEMU" "$W/a64_hex.elf")
[ "$hex_out" = "hello-a64 42" ] || {
  echo "FAIL: a64_hex.elf stdout '$hex_out' != 'hello-a64 42'"
  exit 1
}
for raw_name in raw_rodata raw_addr raw_long_near raw_long_far; do
  "$QEMU" "$W/$raw_name.a64" || {
    echo "FAIL: $raw_name.a64 exited non-zero under qemu-aarch64"
    exit 1
  }
  PASS_CNT=$((PASS_CNT + 1))
done
PASS_CNT=$((PASS_CNT + 1))

# Helper: compile via x86-64 --backend elf and --target aarch64-linux, run under native / qemu-aarch64, compare stdout + rc
diff_m5a() {
  name="$1"
  src="$2"
  gc_flag="${3:-}"
  printf '%s\n' "$src" > "$W/$name.aln"
  "$ALIEN" --compiler "$COMP" --backend elf --file "$W/$name.aln" --out-elf "$W/$name.elf" >/dev/null
  "$ALIEN" --compiler "$COMP" --target aarch64-linux --file "$W/$name.aln" --out-elf "$W/$name.a64" >/dev/null
  check_a64_elf_hdr "$W/$name.a64"

  elf_rc=0
  a64_rc=0
  if [ -n "$gc_flag" ]; then
    # shellcheck disable=SC2086
    "$W/$name.elf" $gc_flag -- >"$W/$name.elf.out" 2>"$W/$name.elf.err" || elf_rc=$?
    # shellcheck disable=SC2086
    "$QEMU" "$W/$name.a64" $gc_flag -- >"$W/$name.a64.out" 2>"$W/$name.a64.err" || a64_rc=$?
  else
    "$W/$name.elf" >"$W/$name.elf.out" 2>"$W/$name.elf.err" || elf_rc=$?
    "$QEMU" "$W/$name.a64" >"$W/$name.a64.out" 2>"$W/$name.a64.err" || a64_rc=$?
  fi

  if [ "$elf_rc" != "$a64_rc" ]; then
    echo "FAIL: $name exit code mismatch (elf=$elf_rc a64=$a64_rc)"
    echo "  elf err: $(cat -- "$W/$name.elf.err")"
    echo "  a64 err: $(cat -- "$W/$name.a64.err")"
    exit 1
  fi
  if [ "$elf_rc" != 0 ] && [ "$name" != "a64_error-branches" ]; then
    echo "FAIL: $name exited $elf_rc on both backends (expected 0)"
    echo "  elf err: $(cat -- "$W/$name.elf.err")"
    echo "  a64 err: $(cat -- "$W/$name.a64.err")"
    exit 1
  fi
  if ! cmp -s "$W/$name.elf.out" "$W/$name.a64.out"; then
    echo "FAIL: $name stdout mismatch:"
    echo "  elf: $(cat -- "$W/$name.elf.out")"
    echo "  a64: $(cat -- "$W/$name.a64.out")"
    exit 1
  fi
  PASS_CNT=$((PASS_CNT + 1))
}

# Helper: compile & assert exact AArch64 error + parity exit code
diff_m5a_err() {
  name="$1"
  expected_err="$2"
  src="$3"
  oracle_backend="${4:-elf}"
  printf '%s\n' "$src" > "$W/$name.aln"
  "$ALIEN" --compiler "$COMP" --backend "$oracle_backend" --file "$W/$name.aln" --out-elf "$W/$name.elf" >/dev/null
  "$ALIEN" --compiler "$COMP" --target aarch64-linux --file "$W/$name.aln" --out-elf "$W/$name.a64" >/dev/null
  check_a64_elf_hdr "$W/$name.a64"

  elf_rc=0
  "$W/$name.elf" >"$W/$name.elf.out" 2>"$W/$name.elf.err" || elf_rc=$?
  a64_rc=0
  "$QEMU" "$W/$name.a64" >"$W/$name.a64.out" 2>"$W/$name.a64.err" || a64_rc=$?

  if [ "$elf_rc" != 1 ] || [ "$a64_rc" != 1 ]; then
    echo "FAIL: $name expected exit 1 on both (elf=$elf_rc a64=$a64_rc)"
    echo "  elf err: $(cat -- "$W/$name.elf.err")"
    echo "  a64 err: $(cat -- "$W/$name.a64.err")"
    exit 1
  fi
  printf '%s\n' "$expected_err" > "$W/$name.exp.err"
  if ! cmp -s "$W/$name.exp.err" "$W/$name.a64.err"; then
    echo "FAIL: $name a64 stderr mismatch:"
    echo "  expected: $expected_err"
    echo "  got:      $(cat -- "$W/$name.a64.err")"
    exit 1
  fi
  if ! grep -Fq -- "$expected_err" "$W/$name.elf.err"; then
    echo "FAIL: $name elf stderr did not contain '$expected_err':"
    cat -- "$W/$name.elf.err"
    exit 1
  fi
  PASS_CNT=$((PASS_CNT + 1))
}

# 7. Core parity suite under qemu-aarch64
diff_m5a "m5a_fixnums" '
(def as-box (x) x)
(print (+) (+ 10 20 30) (- 5) (- 100 30 15) (*) (* 2 3 7))
(print (fx+ 1 2) (fx- 10 3) (fx* -6 7))
(print (fx/ 7 3) (fx/ -7 3) (fx/ 7 -3) (fx/ -7 -3))
(print (fxmod 7 3) (fxmod -7 3) (fxmod 7 -3) (fxmod -7 -3))
(print (/ (as-box -7) (as-box 3)) (mod (as-box -7) (as-box 3)))
(print (fxand 255 15) (fxor 8 4) (fxxor 15 9) (fxshl 3 5) (fxshr -64 3))
(print (< 1 2) (<= 2 2) (> 3 2) (>= 3 3) (= 5 5) (fx< -5 5) (fx>= -5 -5))
(print (fx< (as-box -10) (as-box 10)) (= (as-box 42) (as-box 42)))
'

diff_m5a "m5a_lists_quotes" '
(def- keep-quote ((n i64) held)
  (if (fx< n 1) held (let ((d (cons 1 2))) (keep-quote (fx- n 1) held))))
(def- make-seq ((n i64) acc)
  (if (<= n 0) acc (make-seq (- n 1) (cons n acc))))
(print (car nil) (cdr nil) (car (cons 11 22)) (cdr (cons 11 22)))
(print (cadr (list 1 2 3)) (cddr (list 1 2 3 4)))
(print (length (list 1 2 3)) (length (cons 10 (cons 20 30))) (length nil))
(print (nth -1 (list 10 20)) (nth 0 (list 10 20)) (nth 1 (list 10 20)) (nth 5 (list 10 20)))
(print (reverse (list 1 2 3 4)) (append) (append (list 1 2) (list 3 4) (list 5)))
(print (keep-quote 250 (quote ("quoted" (tag . -5) #(1 2 3) |MiX|))))
(print (equal (make-seq 40 nil) (reverse (reverse (make-seq 40 nil)))))
' "--gc-size 65536"

diff_m5a "m5a_strings" '
(print "hello" "" "λ!" "A\000B")
(print (len "") (len "λ!") (string-length "A\000B"))
(print (char-code "A") (char-code "") (byte "λa" 0) (byte "λa" -1) (char-code-at "λa" -3))
(print (cat) (cat "ab" "" "cd") (string-append "λ" "-" "ω"))
(print (substring "abcdef" 1 4) (substring "abcdef" -3 -1) (substring "abcdef" 4 2))
(print (string-downcase "HeLLo-123!"))
(print (string-ref "λa" 0) (string-ref "λa" -1))
(print (equal "abc" (cat "a" "bc")) (equal "abc" "abd") (equal "" ""))
(print (str 0) (str -42) (str (list 1 "a\"b\\c" (quote Foo) t nil)))
(print (int 123) (int "  -987abc"))
'

diff_m5a "m5a_symbols" '
(def- churn-syms ((n i64) kept)
  (if (<= n 0)
    kept
    (let ((tmp (sym (cat "temp_" (str n)))))
      (churn-syms (- n 1) kept))))
(def as-box (x) x)
(let* ((s1 (quote ALpha))
       (s2 (sym "alpha"))
       (s3 (string-to-symbol "ALPHA"))
       (st1 (sym "T"))
       (st2 (sym "t"))
       (kept (churn-syms 300 (list s1 (quote |nil|) st1))))
  (print (eq s1 s2) (eq s2 s3) (symbolp s1) (symbolp t) (symbolp |nil|) (null |nil|))
  (print (eq st1 t) (eq st2 t) (symbol-to-string (as-box t)) (symbol-to-string (as-box |nil|)) (symbol-to-string s1))
  (print (equal kept (list (quote alpha) (as-box nil) t))))
' "--gc-size 65536"

diff_m5a "m5a_vectors" '
(def- keep-vec ((n i64) v)
  (if (<= n 0) v (let ((junk (vec 0 1 2 3 4))) (keep-vec (- n 1) v))))
(let* ((v0 (vec))
       (v1 (vec 10 20 30))
       (v2 (vec-set v1 -1 (keep-vec 150 "ok")))
       (v3 (put v2 0 99))
       (v4 (vec-set (vec 7) 0 (vec 8))))
  (print v0 v1 v2 v3 v4)
  (print (vec-len v0) (vec-len v1) (len v1) (len "λ") (len (list 1 2)) (len nil))
  (print (vec-ref v1 0) (vec-ref v1 -1) (at v3 0) (at v3 -1) (at "λa" -1) (at (list 5 6) 1))
  (print (vecp v1) (vecp (cons 1 2)) (equal v1 (vec 10 20 30))))
' "--gc-size 65536"

# 8. Wide 32-arg + 120K TCO + 8-reg A64 extra-args boundary under 64KB GC churn
diff_m5a "m5a_wide_32_gc" '
(def- tco-loop ((n i64) acc)
  (if (<= n 0) acc (tco-loop (- n 1) (+ acc 1))))
(def- churn ((v i64)) (car (cons (car (cons v nil)) nil)))
(def- wide11 (p0 a b c d e f g p8 p9 v p11)
  (let ((x (churn v)))
    (if (and (= (cdr p0) x) (= (cdr p8) x) (= (cdr p9) x) (= (cdr p11) x))
      (car p9)
      "bad")))
(def wide32 (a01 a02 a03 a04 a05 a06 a07 a08 a09 a10 a11 a12 a13 a14 a15 a16
             a17 a18 a19 a20 a21 a22 a23 a24 a25 a26 a27 a28 a29 a30 a31 a32)
  (let ((junk (cons a09 (vec a10 a17 a25 a32))))
    (list (+ a01 a07 a08 a09 a16 a24 a32) (car junk) (vec-len (cdr junk)))))
(def- test-case (v)
  (case v
    ((alpha beta) "sym")
    ((0 -1) "int")
    (("λ" "x") "str")
    ((nil) "nil")
    (else "other")))
(print (tco-loop 120000 0))
(let ((live (cons "wide-ok" 77)))
  (print (wide11 live 1 2 3 4 5 6 7 live live (churn 77) live)))
(print (wide32 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16
               17 18 19 20 21 22 23 24 25 26 27 28 29 30 31 32))
(print (test-case (quote ALPHA)) (test-case -1) (test-case "λ") (test-case nil) (test-case 99))
(print (let ((t nil)) (cond (t "bad") (else "local-t"))))
(print (and 1 2 3) (and 1 nil 3) (or nil nil 42) (or))
' "--gc-size 65536"

# 9. Aggressive 64KB Cheney GC stress test (depth-11 tree + 1500-item list + weak-sym sweep)
diff_m5a "m5a_gc_stress" '
(def- build-tree ((d i64))
  (if (<= d 0)
    (cons "leaf" (vec 1 2 3))
    (cons (build-tree (- d 1)) (build-tree (- d 1)))))
(def- tree-sum (tr)
  (if (stringp (car tr))
    (+ (vec-ref (cdr tr) 0) (vec-ref (cdr tr) 1) (vec-ref (cdr tr) 2))
    (+ (tree-sum (car tr)) (tree-sum (cdr tr)))))
(def- alloc-churn ((n i64) kept-list)
  (if (<= n 0)
    kept-list
    (let* ((s (cat "item_" (str n)))
           (sy (sym s))
           (v (vec n s sy (list n (+ n 1))))
           (d (cons v (cons (str n) nil))))
      (if (= (mod n 50) 0)
        (alloc-churn (- n 1) (cons (list n s sy v) kept-list))
        (alloc-churn (- n 1) kept-list)))))
(let* ((big-tree (build-tree 11))
       (kept (alloc-churn 1500 (list (quote sentinel))))
       (s1 (sym "ITEM_50"))
       (s2 (sym "ITEM_1500")))
  (print (tree-sum big-tree) (len kept) (eq s1 (nth 2 (car (reverse (cdr (reverse kept)))))) (symbol-to-string s2)))
' "--gc-size 65536"

"$QEMU" "$W/m5a_gc_stress.a64" -s 65536 >"$W/m5a_gc_short.out" 2>"$W/m5a_gc_short.err"
cmp -s "$W/m5a_gc_stress.elf.out" "$W/m5a_gc_short.out" || {
  echo "FAIL: m5a_gc_stress -s 65536 mismatch"
  exit 1
}
PASS_CNT=$((PASS_CNT + 1))

# 10. rt_gc_grow_for root-register stress (4+ live vals across vec/str/cons on 64KB heap, exercising x19..x22 N=4 rt_gc_entry)
diff_m5a "m5a_grow_gc_roots" '
(def- grow-tree ((d i64))
  (if (<= d 0)
    (cons "leaf" (vec 1 2 3 4))
    (cons (grow-tree (- d 1)) (grow-tree (- d 1)))))
(def- grow-sum (tr)
  (if (stringp (car tr))
    (+ (vec-ref (cdr tr) 0) (vec-ref (cdr tr) 1) (vec-ref (cdr tr) 2) (vec-ref (cdr tr) 3))
    (+ (grow-sum (car tr)) (grow-sum (cdr tr)))))
(def- hold-roots-across-grow (a b c d)
  (let* ((big1 (grow-tree 11))
         (v-live (vec a b c d big1))
         (s-live (str (list a b c d)))
         (p-live (cons a (cons b (cons c d))))
         (big2 (grow-tree 11)))
    (list (grow-sum big1) (grow-sum big2)
          (equal a (cons "root-a" (cons 111 222)))
          (equal b "root-b-98765")
          (equal c (vec 10 20 (cons 30 40) "end"))
          (equal d (quote (alpha "beta" 333)))
          (equal (vec-ref v-live 0) a)
          (equal (vec-ref v-live 1) b)
          (equal (vec-ref v-live 2) c)
          (equal (vec-ref v-live 3) d)
          (equal (car p-live) a)
          (equal (car (cdr p-live)) b)
          (equal (car (cdr (cdr p-live))) c)
          (equal (cdr (cdr (cdr p-live))) d)
          s-live)))
(let* ((live-a (cons (cat "root" "-a") (cons 111 222)))
       (live-b (cat "root-b-" (str 98765)))
       (live-c (vec 10 20 (cons 30 40) "end"))
       (live-d (list (quote alpha) (cat "be" "ta") 333)))
  (print (hold-roots-across-grow live-a live-b live-c live-d)))
' "--gc-size 65536"

"$QEMU" "$W/m5a_grow_gc_roots.a64" -s 65536 >"$W/m5a_grow_short.out" 2>"$W/m5a_grow_short.err"
cmp -s "$W/m5a_grow_gc_roots.elf.out" "$W/m5a_grow_short.out" || {
  echo "FAIL: m5a_grow_gc_roots -s 65536 mismatch"
  exit 1
}
PASS_CNT=$((PASS_CNT + 1))

# 11. Runtime error parity tests under qemu-aarch64
diff_m5a_err "err_int" "LispError: Expected integer" '(def id (x) x) (print (+ 1 (id "x")))'
diff_m5a_err "err_div0" "LispError: Division by zero" '(def id (x) x) (print (fx/ 7 (id 0)))'
diff_m5a_err "err_pair" "LispError: Expected pair" '(def id (x) x) (print (car (id 123)))' air
diff_m5a_err "err_oob_str" "LispError: Index out of bounds" '(def id (x) x) (print (byte "ab" (id 5)))'
diff_m5a_err "err_oob_vec" "LispError: Index out of bounds" '(def id (x) x) (print (vec-ref (vec 1 2) (id -3)))'
diff_m5a_err "err_len_type" "LispError: len expects str, vec, map, slice, or list, got integer" '(def id (x) x) (print (len (id 42)))'
diff_m5a_err "err_user" "LispError: boom 42" '(print (error "boom" 42))'

# 12. Compiled Alien >1MiB code size forcing bcond -> bcond-far widening + adrp+add far data
{
  j=0
  while [ "$j" -lt 1200 ]; do
    printf '(def- pad-fn-%d ((x i64))\n' "$j"
    printf '  (if (< x 0) 0 (+ x %d (+ x %d) (+ x %d) (+ x %d) (+ x %d) (+ x %d) (+ x %d) (+ x %d) (+ x %d) (+ x %d))))\n' \
      "$j" "$((j+1))" "$((j+2))" "$((j+3))" "$((j+4))" "$((j+5))" "$((j+6))" "$((j+7))" "$((j+8))" "$((j+9))"
    j=$((j + 1))
  done
  printf '(def- far-tail-fn ((x i64) (y i64))\n'
  printf '  (let ((q (fx/ x y)))\n'
  printf '    (if (< q 0) "far-neg" (list "far-ok" q "far-tail-data"))))\n'
  printf '(def- big-branch ((x i64))\n'
  printf '  (if (< x 0)\n'
  printf '    (far-tail-fn x 1)\n'
  printf '    (list (far-tail-fn x 2)'
  j=0
  while [ "$j" -lt 1200 ]; do
    printf ' (pad-fn-%d x)' "$j"
    j=$((j + 1))
  done
  printf ')))\n'
  printf '(print (big-branch -5) (car (big-branch 10)) (len (big-branch 10)))\n'
} > "$W/m5a_bcond_far_src.aln"
diff_m5a "m5a_bcond_far" "$(cat "$W/m5a_bcond_far_src.aln")" "--gc-size 65536"
far_sz=$(wc -c < "$W/m5a_bcond_far.a64" | tr -d ' ')
if [ "$far_sz" -le 1179648 ]; then
  echo "FAIL: m5a_bcond_far.a64 size $far_sz did not force >1MiB code segment"
  exit 1
fi
PASS_CNT=$((PASS_CNT + 1))

# 13. 34-program AArch64 parity suite live under qemu-aarch64 vs x86-64 --backend elf
# (Mode selection, manifest, and offline fixture integrity were validated in step 5b.)
ARM64_CNT=0
if [ "$PARITY_MODE" = "origin/arm64" ]; then
  sed -n '/^(def xa-std-scan-run /,/^$/{ s/xa-std-scan-run/scan-reader-run/g; p; }' src/xa_stdlib.aln > "$W/a64_scan_helper.aln"
  sed -n '/^(def xa-rev-prepend /,/^$/p' src/xa_ir_asm.aln > "$W/a64_list_helper.aln"
  sed -n '/^(def xa-case-norm-datums /,/^$/p' src/xa_comp_expr.aln > "$W/a64_case_helper.aln"
  sed -n '/^(def xa-str-cmp-rev /,/^$/p;/^(def xa-str-cmp /,/^$/p' src/xa_ir_asm.aln | sed 's/xa-str-cmp(/fixture-cmp-str (/g;s/xa-str-cmp /fixture-cmp-str /g' > "$W/a64_cmp_helper.aln"
  while IFS= read -r fx_name; do
    case "$fx_name" in
      string-scanner)
        { cat "$W/a64_scan_helper.aln"; git show "origin/arm64:tests/arm64/$fx_name.aln"; } > "$W/a64_$fx_name.src"
        ;;
      list-source)
        { cat "$W/a64_list_helper.aln"; git show "origin/arm64:tests/arm64/$fx_name.aln"; } > "$W/a64_$fx_name.src"
        ;;
      list-constructor)
        { cat "$W/a64_case_helper.aln"; git show "origin/arm64:tests/arm64/$fx_name.aln"; } > "$W/a64_$fx_name.src"
        ;;
      numeric-compare)
        { cat "$W/a64_cmp_helper.aln"; git show "origin/arm64:tests/arm64/$fx_name.aln"; } > "$W/a64_$fx_name.src"
        ;;
      polymorphic-reads)
        {
          printf '(defstruct xa-cmod xcmcode xcmcold xcmdata xcmfuns xcmfunord xcmtops xcmlams xcmid xcmsyms xcmsymord xcmstrs xcmstrord xcmbigs xcmbigord xcmquos xcmpure xcmglobs xcmglobord xcmlocals xcmexports xcmprof xcmcaps xcminline xcmutbl xcmo2)\n'
          git show "origin/arm64:tests/arm64/$fx_name.aln"
        } > "$W/a64_$fx_name.src"
        ;;
      *)
        git show "origin/arm64:tests/arm64/$fx_name.aln" > "$W/a64_$fx_name.src"
        ;;
    esac
    diff_m5a "a64_$fx_name" "$(cat -- "$W/a64_$fx_name.src")" "--gc-size 65536"
    if [ "$a64_rc" != 0 ]; then
      if [ "$fx_name" != "error-branches" ] || [ "$a64_rc" != 1 ] || [ ! -s "$W/a64_$fx_name.elf.err" ] || [ ! -s "$W/a64_$fx_name.a64.err" ] || [ "$(head -n 1 -- "$W/a64_$fx_name.elf.err")" != "$(head -n 1 -- "$W/a64_$fx_name.a64.err")" ]; then
        echo "FAIL: origin/arm64 fixture $fx_name exited $a64_rc unexpectedly or stderr mismatch"
        echo "  elf err: $(cat -- "$W/a64_$fx_name.elf.err")"
        echo "  a64 err: $(cat -- "$W/a64_$fx_name.a64.err")"
        exit 1
      fi
    fi
    ARM64_CNT=$((ARM64_CNT + 1))
  done < "$W/parity_expected.list"
else
  while IFS= read -r fx_name; do
    fx_src="$PARITY_DIR/$fx_name.aln"
    fx_exp="$PARITY_DIR/$fx_name.expected"
    diff_m5a "a64_$fx_name" "$(cat -- "$fx_src")" "--gc-size 65536"
    if [ "$a64_rc" != 0 ]; then
      echo "FAIL: offline parity fixture $fx_name exited $a64_rc (expected 0)"
      echo "  a64 err: $(cat -- "$W/a64_$fx_name.a64.err")"
      exit 1
    fi
    if [ -s "$W/a64_$fx_name.elf.err" ] || [ -s "$W/a64_$fx_name.a64.err" ]; then
      echo "FAIL: offline parity fixture $fx_name wrote unexpected stderr"
      echo "  elf err: $(cat -- "$W/a64_$fx_name.elf.err")"
      echo "  a64 err: $(cat -- "$W/a64_$fx_name.a64.err")"
      exit 1
    fi
    if ! cmp -s "$fx_exp" "$W/a64_$fx_name.a64.out"; then
      echo "FAIL: offline parity fixture $fx_name stdout mismatch vs $fx_exp:"
      echo "  expected: $(cat -- "$fx_exp")"
      echo "  got:      $(cat -- "$W/a64_$fx_name.a64.out")"
      exit 1
    fi
    ARM64_CNT=$((ARM64_CNT + 1))
  done < "$W/parity_expected.list"
fi
if [ "$ARM64_CNT" != 34 ]; then
  echo "FAIL: expected 34 AArch64 parity programs, ran $ARM64_CNT"
  exit 1
fi

# 14. Audit regressions (audit-regressions) live under qemu-aarch64
# 14.1 A1-1: cmp-sp UXTX stack guard catches deep recursion cleanly (exit 1, not SIGSEGV/139)
printf '%s\n' '(def f ((n i64)) (if (<= n 0) 0 (+ 1 (f (- n 1))))) (print (f 300000))' > "$W/audit_a1_1_stk.aln"
"$ALIEN" --compiler "$COMP" --target aarch64-linux --file "$W/audit_a1_1_stk.aln" --out-elf "$W/audit_a1_1_stk.a64" >/dev/null
check_a64_elf_hdr "$W/audit_a1_1_stk.a64"
a1_1_rc=0
"$QEMU" "$W/audit_a1_1_stk.a64" >"$W/audit_a1_1_stk.out" 2>"$W/audit_a1_1_stk.err" || a1_1_rc=$?
if [ "$a1_1_rc" != 1 ]; then
  echo "FAIL: audit_a1_1_stk expected exit 1, got $a1_1_rc (err=$(cat -- "$W/audit_a1_1_stk.err"))"
  exit 1
fi
if ! grep -Fq -- "LispError: Stack overflow" "$W/audit_a1_1_stk.err"; then
  echo "FAIL: audit_a1_1_stk missing 'LispError: Stack overflow': $(cat -- "$W/audit_a1_1_stk.err")"
  exit 1
fi
PASS_CNT=$((PASS_CNT + 1))

# 14.2 A1-3: nested vector quote GC slot alias parity
diff_m5a "audit_a1_3_nested_vec" '
(print '\''#(10 #(20 30)))
(print '\''#(1 #(2 #(3 4)) 5))
' "--gc-size 65536"

# 14.3 A1-5 + A1-6: --gc-size 1TiB clamp to 1GiB (no OOM) and odd size 65537 alignment
"$QEMU" "$W/m5a_gc_stress.a64" -s 1099511627776 >"$W/audit_a1_5_1tb.out" 2>"$W/audit_a1_5_1tb.err"
cmp -s "$W/m5a_gc_stress.elf.out" "$W/audit_a1_5_1tb.out" || {
  echo "FAIL: audit_a1_5 -s 1099511627776 (1TiB clamp) mismatch"
  exit 1
}
PASS_CNT=$((PASS_CNT + 1))

"$QEMU" "$W/m5a_gc_stress.a64" -s 65537 >"$W/audit_a1_6_odd.out" 2>"$W/audit_a1_6_odd.err"
cmp -s "$W/m5a_gc_stress.elf.out" "$W/audit_a1_6_odd.out" || {
  echo "FAIL: audit_a1_6 -s 65537 (odd align-up) mismatch"
  exit 1
}
PASS_CNT=$((PASS_CNT + 1))

# 14.4 A1-4: cnt-8b + addv-8b live l.popcnt sequence on 0x1, 0x3, 0xf, 0xff, 0x5555555555555555
cat > "$W/audit_a1_4_cnt8b.aln" <<'EOF'
(label "_start")
(movz 16 1)
(fmov-dx 31 16)
(cnt-8b 31 31)
(addv-8b 31 31)
(fmov-xd 0 31)
(movz 1 1)
(cmp 0 1)
(bcond 1 "failed")
(movz 16 3)
(fmov-dx 31 16)
(cnt-8b 31 31)
(addv-8b 31 31)
(fmov-xd 0 31)
(movz 1 2)
(cmp 0 1)
(bcond 1 "failed")
(movz 16 15)
(fmov-dx 31 16)
(cnt-8b 31 31)
(addv-8b 31 31)
(fmov-xd 0 31)
(movz 1 4)
(cmp 0 1)
(bcond 1 "failed")
(movz 16 255)
(fmov-dx 31 16)
(cnt-8b 31 31)
(addv-8b 31 31)
(fmov-xd 0 31)
(movz 1 8)
(cmp 0 1)
(bcond 1 "failed")
(movz 16 21845)
(movk 16 21845 16)
(movk 16 21845 32)
(movk 16 21845 48)
(fmov-dx 31 16)
(cnt-8b 31 31)
(addv-8b 31 31)
(fmov-xd 0 31)
(movz 1 32)
(cmp 0 1)
(bcond 1 "failed")
(movz 0 0)
(b "exit")
(label "failed")
(movz 0 42)
(label "exit")
(movz 8 93)
(svc 0)
EOF
"$COMP" --call xa-be-a64-emit-raw-elf --aln-file-arg "$W/audit_a1_4_cnt8b.aln" --out-elf "$W/audit_a1_4_cnt8b.a64" >/dev/null
check_a64_elf_hdr "$W/audit_a1_4_cnt8b.a64"
"$QEMU" "$W/audit_a1_4_cnt8b.a64" || {
  echo "FAIL: audit_a1_4_cnt8b.a64 exited non-zero under qemu-aarch64"
  exit 1
}
PASS_CNT=$((PASS_CNT + 1))

# 14.5 A2-9: unused >= 9th param clears [x28+200] extra-argc before GC churn
diff_m5a "audit_a2_9_extra_argc" '
(def f (a0 a1 a2 a3 a4 a5 a6 a7 unused)
  (let ((x (cons a0 a7)))
    (let ((y (cons (cons 1 2) (cons 3 4))))
      (list x y))))
(def- churn-unused9 ((n i64) acc)
  (if (<= n 0)
    acc
    (let ((r (f (cons n 1) 2 3 4 5 6 7 (cons 8 n) 123456789)))
      (churn-unused9 (- n 1) (cons (car (car r)) (car (car (cdr r))))))))
(print (f (cons 10 20) 1 2 3 4 5 6 (cons 30 40) 987654321))
(print (len (churn-unused9 250 nil)))
' "--gc-size 65536"

# 14.6 A1-2: f64p quote literal compiles cleanly and matches x86-64
diff_m5a "audit_a1_2_f64_quote" '(def f () '\''(1.5)) (print (pairp (f)))'

echo "AIR-M5A SELFTEST: $PASS_CNT checks passed ($ARM64_CNT $PARITY_LABEL live-verified on qemu-aarch64)"
