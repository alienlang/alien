#!/bin/sh
# alien_s_num_selftest.sh -- Isolated verification for typed Alien-S numeric leaf migration.
# Does NOT modify src/xa_compiler_all.aln, build/, or any shared workspace files.
# All assembled sources, compilers, and test binaries live in an isolated temp dir.
#
# Usage: sh tests/alien_s_num_selftest.sh [--use-compiler] [compiler-path]
set -eu

USE_COMP=0
if [ "${1:-}" = "--use-compiler" ]; then
  USE_COMP=1
  shift
fi

SEED="${1:-${COMPILER:-build/alien-compiler}}"
[ -x "$SEED" ] || { echo "FAIL: missing seed compiler at $SEED (pass path or set COMPILER)"; exit 1; }

W=$(mktemp -d "${TMPDIR:-/tmp}/alien-s-num-selftest.XXXXXX")
cleanup() { rm -rf -- "$W"; }
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

QEMU=$(PATH="$HOME/.local/bin:$PATH" command -v qemu-aarch64 || PATH="$HOME/.local/bin:$PATH" command -v qemu-aarch64-static || true)

COMPILER_MODULES="src/xa_ir_asm.aln src/xa_rt_gc_io.aln src/xa_rt_num.aln src/xa_rt_prims.aln src/xa_rt_actors.aln src/xa_stdlib.aln src/xa_stdlib_embed.aln src/xa_air.aln src/xa_air_lower.aln src/xa_air_rt.aln src/xa_air_rt_w1_num.aln src/xa_air_rt_w1_data.aln src/xa_air_rt_w1_sys.aln src/xa_air_rt_w2_sb.aln src/xa_air_rt_w2_par.aln src/xa_air_opt.aln src/xa_air_ra.aln src/xa_be_x64.aln src/xa_be_a64.aln src/xa_comp_analysis.aln src/xa_comp_expr.aln src/xa_comp_mod.aln"

echo "=== 1. Assemble isolated compiler source and prepare Stage-2 compiler ==="
first=1
for m in $COMPILER_MODULES; do
  if [ "$first" = 0 ]; then printf '\n'; fi
  cat -- "$m"
  first=0
done > "$W/xa_compiler_all.aln"
if [ "$(tail -c 1 "$W/xa_compiler_all.aln" | wc -l)" = 0 ]; then
  printf '\n' >> "$W/xa_compiler_all.aln"
fi

if [ "$USE_COMP" = 1 ]; then
  COMP="$SEED"
  ALIEN="${ALIEN:-build/alien}"
  if [ ! -x "$ALIEN" ]; then
    "$COMP" --call xa-compile-to-elf-packed --aln-file-arg tools/xa_cli.aln --out-elf "$W/alien" >/dev/null
    ALIEN="$W/alien"
  fi
  echo "[PASS] Reusing pre-verified compiler ($COMP)"
else
  "$SEED" --call xa-compile-to-elf-packed --aln-file-arg "$W/xa_compiler_all.aln" --out-elf "$W/stage1" >/dev/null
  "$W/stage1" --call xa-compile-to-elf-packed --aln-file-arg "$W/xa_compiler_all.aln" --out-elf "$W/stage2" >/dev/null
  "$W/stage2" --call xa-compile-to-elf-packed --aln-file-arg "$W/xa_compiler_all.aln" --out-elf "$W/stage3" >/dev/null
  cmp "$W/stage2" "$W/stage3"
  COMP="$W/stage2"
  echo "[PASS] Stage-2 == Stage-3 fixed point ($(stat -c%s "$COMP") B)"
  "$COMP" --call xa-compile-to-elf-packed --aln-file-arg tools/xa_cli.aln --out-elf "$W/alien" >/dev/null
  ALIEN="$W/alien"
fi

echo "=== 2. Typed Alien-S leaf metadata, AIR verifier, and M4b runtime selftest ==="
cat "$W/xa_compiler_all.aln" tests/alien_s_num_selftest.aln > "$W/num_selftest_all.aln"
"$COMP" --call xa-compile-to-elf-packed --aln-file-arg "$W/num_selftest_all.aln" --out-elf "$W/num_selftest" >/dev/null

out=$("$W/num_selftest" --call xa-num-t-verify-leaves 2>&1)
[ "$out" = '"ok"' ] || { echo "FAIL: xa-num-t-verify-leaves: $out"; exit 1; }
echo "[PASS] xa-num-t-verify-leaves (x86-64 + aarch64 AIR verify + noguard/zero-GC + all checked-at bounds checks elided + M4b selftest)"

echo "=== 3. Hot numeric path instruction-list determinism & optional baseline parity (x86-64 + AArch64) ==="
cat > "$W/seed_probe.aln" << 'EOF'
(def xa-num-t-code (result)
  (if (xa-air-err-p result) (error (cdr result)) (car (nth 0 (cdr result)))))
(def xa-num-t-pick-fns (fns names acc)
  (if (null fns)
    (reverse acc)
    (let ((fn (car fns)))
      (if (xa-air-rt-in-list-p (xa-air-fn-name fn) names)
        (xa-num-t-pick-fns (cdr fns) names (cons fn acc))
        (xa-num-t-pick-fns (cdr fns) names acc)))))
(def xa-num-t-hex-nib (n)
  (substring "0123456789abcdef" n (fx+ n 1)))
(def xa-num-t-bytes-hex-loop (bs i n acc)
  (if (fx>= i n)
    (apply string-append (reverse acc))
    (let ((b (char-code-at bs i)))
      (xa-num-t-bytes-hex-loop bs (fx+ i 1) n
        (cons (xa-num-t-hex-nib (fxand b 15))
          (cons (xa-num-t-hex-nib (fxshr b 4)) acc))))))
(def xa-num-t-hot-ir-hash (target)
  (let* ((hot-names '("rt_add2" "rt_sub2" "rt_mul2" "rt_div2" "rt_mod2" "rt_cmp"
                      "rt_b_fx_add" "rt_b_number_to_string" "rt_ryu_ent_mv"
                      "rt_ryu_format" "rt_f64_to_str_raw" "rt_f64_parse_fast_raw"
                      "rt_el_core"))
         (full-m (xa-air-rt-full-mod target))
         (vfull (xa-air-verify-mod-opts full-m t))
         (_chk (if (car vfull) t (error (cat "full AIR verify failed: " (str (cdr vfull))))))
         (lmap (xa-air-rt-full-fn-lbl-map))
         (picked (xa-num-t-pick-fns (xa-air-mod-funcs full-m) hot-names nil))
         (sub-m (xa-air-mk-mod "hot_num" (xa-air-mod-data full-m) picked (xa-air-mod-attrs full-m)))
         (res (if (equal target "x86-64")
                (xa-be-x64-compile-mod-full-opts sub-m lmap (xa-cmod-new) nil t nil t)
                (xa-be-a64-compile-mod-full-opts sub-m lmap (xa-cmod-new) nil t nil t)))
         (fn-irs (if (xa-air-err-p res) (error (cdr res)) (nth 0 (cdr res))))
         (_cnt (if (and (fx= (xa-list-len picked) (xa-list-len hot-names))
                        (fx= (xa-list-len fn-irs) (xa-list-len hot-names)))
                 t
                 (error "hot-names count mismatch")))
         (h (sha256 (format-sexp fn-irs))))
    (xa-num-t-bytes-hex-loop h 0 (len h) nil)))
EOF

if [ -n "${BASELINE_REF:-}" ]; then
  git show "${BASELINE_REF}:src/xa_compiler_all.aln" > "$W/seed_compiler_all.aln"
  cat "$W/seed_compiler_all.aln" "$W/seed_probe.aln" > "$W/seed_probe_all.aln"
  "$SEED" --call xa-compile-to-elf-packed --aln-file-arg "$W/seed_probe_all.aln" --out-elf "$W/seed_probe" >/dev/null
  for arch in x86-64 aarch64; do
    h_seed=$("$W/seed_probe" --call xa-num-t-hot-ir-hash --args "(\"$arch\")")
    h_new=$("$W/num_selftest" --call xa-num-t-hot-ir-hash --args "(\"$arch\")")
    [ "$h_seed" = "$h_new" ] || {
      echo "FAIL: hot numeric instruction-list mismatch on $arch: baseline=$h_seed new=$h_new"
      exit 1
    }
    echo "[PASS] hot numeric 13-routine instruction-list SHA-256 exact match vs $BASELINE_REF on $arch: $h_new"
  done
else
  for arch in x86-64 aarch64; do
    h1=$("$W/num_selftest" --call xa-num-t-hot-ir-hash --args "(\"$arch\")")
    h2=$("$W/num_selftest" --call xa-num-t-hot-ir-hash --args "(\"$arch\")")
    [ "$h1" = "$h2" ] || { echo "FAIL: hot numeric IR nondeterminism on $arch: $h1 vs $h2"; exit 1; }
    echo "[PASS] hot numeric 13-routine instruction-list SHA-256 deterministic on $arch: $h1"
  done
fi

echo "=== 4. Direct native leaf unit tests (x86-64 + qemu-aarch64) ==="
run_leaf_case() {
  kind="$1"; target="$2"; raw_expr="$3"; slen="$4"; pos="$5"; want="$6"; shift 6
  out=$("$W/num_selftest" --call xa-num-t-leaf-native --args "(\"$kind\" \"$target\" $raw_expr $slen $pos $want \"$W/leaf.elf\")" 2>&1)
  [ "$out" = '"ok"' ] || { echo "FAIL: emit $kind $target: $out"; exit 1; }
  rc=0; "$@" "$W/leaf.elf" || rc=$?
  [ "$rc" = 0 ] || { echo "FAIL: $kind $target raw=$raw_expr slen=$slen pos=$pos want=$want (rc=$rc)"; exit 1; }
}

run_leaf_suite() {
  arch="$1"; shift
  # rt_w1n_parse_fixnum_fast: returns tagged fixnum (v * 8) or packed handoff (i*4 + neg*2 + 1) when rem > 18
  run_leaf_case fixnum "$arch" '""' 0 0 0 "$@"
  run_leaf_case fixnum "$arch" '"abc"' -1 0 0 "$@"
  run_leaf_case fixnum "$arch" '(32 9 10 13 32 32 32)' 7 0 0 "$@"
  run_leaf_case fixnum "$arch" '(9 10 13 32 45 52 50)' 7 0 -336 "$@"
  run_leaf_case fixnum "$arch" '(11 52 50)' 3 0 0 "$@"
  run_leaf_case fixnum "$arch" '(12 52 50)' 3 0 0 "$@"
  run_leaf_case fixnum "$arch" '(49 50 0 57 57)' 5 0 96 "$@"
  run_leaf_case fixnum "$arch" '(49 50 255 57 57)' 5 0 96 "$@"
  run_leaf_case fixnum "$arch" '"-"' 1 0 0 "$@"
  run_leaf_case fixnum "$arch" '"+"' 1 0 0 "$@"
  run_leaf_case fixnum "$arch" '"--5"' 3 0 0 "$@"
  run_leaf_case fixnum "$arch" '"+-5"' 3 0 0 "$@"
  run_leaf_case fixnum "$arch" '"-0"' 2 0 0 "$@"
  run_leaf_case fixnum "$arch" '"+0"' 2 0 0 "$@"
  run_leaf_case fixnum "$arch" '"0"' 1 0 0 "$@"
  run_leaf_case fixnum "$arch" '"42"' 2 0 336 "$@"
  run_leaf_case fixnum "$arch" '"-42"' 3 0 -336 "$@"
  run_leaf_case fixnum "$arch" '"+42"' 3 0 336 "$@"
  run_leaf_case fixnum "$arch" '"   -123abc"' 10 0 -984 "$@"
  run_leaf_case fixnum "$arch" '"999999999999999999"' 18 0 7999999999999999992 "$@"
  run_leaf_case fixnum "$arch" '"-999999999999999999"' 19 0 -7999999999999999992 "$@"
  run_leaf_case fixnum "$arch" '"+999999999999999999"' 19 0 7999999999999999992 "$@"
  run_leaf_case fixnum "$arch" '"000000000000000042"' 18 0 336 "$@"
  # Boundary rem = 19 -> packed (i*4 + neg*2 + 1)
  run_leaf_case fixnum "$arch" '"0000000000000000042"' 19 0 1 "$@"
  run_leaf_case fixnum "$arch" '"1000000000000000000"' 19 0 1 "$@"
  run_leaf_case fixnum "$arch" '"-1000000000000000000"' 20 0 7 "$@"
  run_leaf_case fixnum "$arch" '"+1000000000000000000"' 20 0 5 "$@"
  run_leaf_case fixnum "$arch" '"   1234567890123456789"' 22 0 13 "$@"
  run_leaf_case fixnum "$arch" '"   -1234567890123456789"' 23 0 19 "$@"
  run_leaf_case fixnum "$arch" '"   +1234567890123456789"' 23 0 17 "$@"
  run_leaf_case fixnum "$arch" '"   123                "' 22 0 13 "$@"

  # rt_w1n_scan_dec_exp: returns signed exponent i64 with 10^14 clamp
  run_leaf_case exp "$arch" '""' 0 0 0 "$@"
  run_leaf_case exp "$arch" '"e5"' 2 -1 0 "$@"
  run_leaf_case exp "$arch" '"e5"' 2 2 0 "$@"
  run_leaf_case exp "$arch" '"e5"' -1 0 0 "$@"
  run_leaf_case exp "$arch" '"x5"' 2 0 0 "$@"
  run_leaf_case exp "$arch" '"e"' 1 0 0 "$@"
  run_leaf_case exp "$arch" '"E"' 1 0 0 "$@"
  run_leaf_case exp "$arch" '"e-"' 2 0 0 "$@"
  run_leaf_case exp "$arch" '"e+"' 2 0 0 "$@"
  run_leaf_case exp "$arch" '"e--5"' 4 0 0 "$@"
  run_leaf_case exp "$arch" '"1.5e+12"' 7 3 12 "$@"
  run_leaf_case exp "$arch" '"1.5E-308"' 8 3 -308 "$@"
  run_leaf_case exp "$arch" '"1.5e12abc"' 9 3 12 "$@"
  run_leaf_case exp "$arch" '(101 45 49 50 0 57)' 6 0 -12 "$@"
  run_leaf_case exp "$arch" '(101 45 49 50 255 57)' 6 0 -12 "$@"
  run_leaf_case exp "$arch" '"e100000000000000999"' 19 0 1000000000000009 "$@"
  run_leaf_case exp "$arch" '"e-100000000000000999"' 20 0 -1000000000000009 "$@"
  run_leaf_case exp "$arch" '"e99999999999999999999"' 21 0 999999999999999 "$@"
}

run_leaf_suite x86-64
echo "[PASS] Direct native leaf suite on x86-64 (49 cases)"

# Direct native rt_cstr_to_num '+' preservation regression on rem > 18 handoff (must NOT double-parse sign/ws)
run_cstr_case() {
  target="$1"; raw_expr="$2"; want="$3"; shift 3
  out=$("$W/num_selftest" --call xa-num-t-cstr-native --args "(\"$target\" $raw_expr $want \"$W/cstr.elf\")" 2>&1)
  [ "$out" = '"ok"' ] || { echo "FAIL: emit cstr $target: $out"; exit 1; }
  rc=0; "$@" "$W/cstr.elf" || rc=$?
  [ "$rc" = 0 ] || { echo "FAIL: cstr $target raw=$raw_expr want=$want (rc=$rc)"; exit 1; }
}
run_cstr_suite() {
  arch="$1"; shift
  run_cstr_case "$arch" '"+-42                 "' 0 "$@"
  run_cstr_case "$arch" '"++42                 "' 0 "$@"
  run_cstr_case "$arch" '"  +  42               "' 0 "$@"
  run_cstr_case "$arch" '"+-1234567890123456789"' 0 "$@"
  run_cstr_case "$arch" '"+ 1234567890123456789"' 0 "$@"
  run_cstr_case "$arch" '"+42"' 336 "$@"
  run_cstr_case "$arch" '"-42"' -336 "$@"
}
run_cstr_suite x86-64
echo "[PASS] Direct native rt_cstr_to_num '+' handoff suite on x86-64 (7 cases)"
if [ -n "$QEMU" ]; then
  run_leaf_suite aarch64 "$QEMU"
  echo "[PASS] Direct native leaf suite on qemu-aarch64 (49 cases)"
  run_cstr_suite aarch64 "$QEMU"
  echo "[PASS] Direct native rt_cstr_to_num '+' handoff suite on qemu-aarch64 (7 cases)"
else
  echo "[SKIP] Direct native leaf + rt_cstr_to_num suite on aarch64: qemu-aarch64 not found"
fi

echo "=== 5. End-to-end x86-64 elf vs air-m4b vs qemu-aarch64 differentials ==="
cat > "$W/num_diff.aln" << 'EOF'
(def repeat-str (s n acc)
  (if (<= n 0) acc (repeat-str s (- n 1) (string-append s acc))))

(def map-f64-str (xs acc)
  (if (null xs)
    (reverse acc)
    (map-f64-str (cdr xs) (cons (f64->str (f64 (car xs))) acc))))

(def test-int-parse () !try
  (let* ((s-nul (bytes-concat (list "12" (bytes-byte 0) "99")))
         (s-hi  (bytes-concat (list "12" (bytes-byte 255) "99")))
         (s-vt  (bytes-concat (list (bytes-byte 11) "42")))
         (s-ff  (bytes-concat (list (bytes-byte 12) "42")))
         (s-big-pad (string-append "   123" (repeat-str " " 25 "")))
         (s-big-ws  (string-append (repeat-str " " 10000 "") "-12345678901234567890"))
         (s-big-pos-ws (string-append (repeat-str " " 10000 "") "+12345678901234567890"))
         (s-big-neg (string-append "  -" (repeat-str "9" 30 "")))
         (s-big-pos (string-append "  +" (repeat-str "1" 30 "")))
         (s-big-zero (string-append "  -" (repeat-str "0" 25 "")))
         (s-big-nul (bytes-concat (list "12345678901234567890" (bytes-byte 0) "999"))))
    (list
      (string-to-number "")
      (string-to-number "   ")
      (string-to-number "-")
      (string-to-number "+")
      (string-to-number "--5")
      (string-to-number "+-5")
      (string-to-number "-0")
      (string-to-number "+0")
      (string-to-number "0")
      (string-to-number "42")
      (string-to-number "-42")
      (string-to-number "+42")
      (string-to-number "   -123abc")
      (string-to-number "999999999999999999")
      (string-to-number "-999999999999999999")
      (string-to-number "+999999999999999999")
      (string-to-number "000000000000000042")
      (string-to-number "0000000000000000042")
      (string-to-number "1152921504606846975")
      (string-to-number "1152921504606846976")
      (string-to-number "-1152921504606846976")
      (string-to-number "-1152921504606846977")
      (string-to-number "1000000000000000000000000000000")
      (string-to-number "-1000000000000000000000000000000")
      (string-to-number s-nul)
      (string-to-number s-hi)
      (string-to-number s-vt)
      (string-to-number s-ff)
      (string-to-number s-big-pad)
      (string-to-number s-big-ws)
      (string-to-number s-big-pos-ws)
      (string-to-number s-big-neg)
      (string-to-number s-big-pos)
      (string-to-number s-big-zero)
      (string-to-number s-big-nul)
      (int "  -987654321012345678")
      (int "  1234567890123456789012345")
      (xa-try (lambda () (string-to-number 42))))))

(def test-f64-parse ()
  (let* ((ex-nul (bytes-concat (list "1.000000000000000000000000000000000000000001e-2" (bytes-byte 0) "9")))
         (ex-hi  (bytes-concat (list "1.000000000000000000000000000000000000000001E+3" (bytes-byte 255) "9")))
         (xs (list
               "0" "-0" "+0" "0.0" "-0.0"
               "0.1" "0.2" "0.3" "1.0" "-1.0"
               "5e-324" "-5e-324"
               "2.22507385850720088902458687608585988765e-308"
               "2.22507385850720113605740979670913197593e-308"
               "2.22507385850720138309023271733240406422e-308"
               "1.7976931348623157e308"
               "-1.7976931348623157e308"
               "1.7976931348623159e308"
               "9007199254740992.5"
               "9007199254740993.5"
               "9007199254740993.50000000000000000000000000000001"
               "0.5000000000000000000000000000000000000000000000000000000001"
               "1.000000000000000000000000000000000000000001e-308"
               "1.000000000000000000000000000000000000000001E+308"
               "1.000000000000000000000000000000000000000001e+2xyz"
               "1.000000000000000000000000000000000000000001e"
               "1.000000000000000000000000000000000000000001e-"
               "1.000000000000000000000000000000000000000001E+"
               "1.000000000000000000000000000000000000000001e--5"
               "1.000000000000000000000000000000000000000001e100000000000000999"
               "-1.000000000000000000000000000000000000000001e-100000000000000999"
               "1.000000000000000000000000000000000000000001e-324"
               "2.47032822920623272088284396434110686182529901307162e-324"
               "2.47032822920623272088284396434110686182529901307163e-324"
               "1e99999999999999999999"
               "-1e99999999999999999999"
               "1e-99999999999999999999"
               "-1e-99999999999999999999"
               "1.25e" "1.25e-" "1.25E+" "1.25e+2xyz"
               ex-nul ex-hi
               "nan" "inf" "-inf" "+inf")))
    (map-f64-str xs nil)))

(def test-cstr-cli (a b c d)
  (list a b c d (+ a b) (+ c d) (+ 123456789012345678901234567890 1)))

(def run-all () !try
  (list (test-int-parse) (test-f64-parse)))
EOF

"$ALIEN" --compiler "$COMP" --lib-dir lib --backend elf --file "$W/num_diff.aln" --out-elf "$W/num_diff.elf" >/dev/null
"$ALIEN" --compiler "$COMP" --lib-dir lib --backend air-m4b --file "$W/num_diff.aln" --out-elf "$W/num_diff.x64" >/dev/null
"$ALIEN" --compiler "$COMP" --lib-dir lib --target aarch64-linux --file "$W/num_diff.aln" --out-elf "$W/num_diff.a64" >/dev/null

for extra_flags in "" "--gc-size 65536"; do
  # shellcheck disable=SC2086
  "$W/num_diff.elf" $extra_flags --call run-all > "$W/out.elf"
  # shellcheck disable=SC2086
  "$W/num_diff.x64" $extra_flags --call run-all > "$W/out.x64"
  # Guard against false-pass (e.g., unevaluated list/map): assert actual parsed f64 values appear
  grep -Fq '"5.0e-324"' "$W/out.x64" || { echo "FAIL: test-f64-parse did not evaluate floats"; exit 1; }
  grep -Fq '"2.225073858507201e-308"' "$W/out.x64" || { echo "FAIL: exact subnormal tie missing"; exit 1; }
  grep -Fq '"1000.0"' "$W/out.x64" || { echo "FAIL: exact exponent E+3 missing"; exit 1; }
  cmp "$W/out.elf" "$W/out.x64" || { echo "FAIL: run-all x64 mismatch ($extra_flags)"; diff -u "$W/out.elf" "$W/out.x64"; exit 1; }
  if [ -n "$QEMU" ]; then
    # shellcheck disable=SC2086
    "$QEMU" "$W/num_diff.a64" $extra_flags --call run-all > "$W/out.a64"
    cmp "$W/out.elf" "$W/out.a64" || { echo "FAIL: run-all a64 mismatch ($extra_flags)"; diff -u "$W/out.elf" "$W/out.a64"; exit 1; }
  else
    echo "[SKIP] End-to-end aarch64 run-all ($extra_flags): qemu-aarch64 not found"
  fi

  # Test rt_cstr_to_num via --int-arg on fixnums, 18-digit, 19-digit, and 30-digit BigInts (including explicit '+')
  # shellcheck disable=SC2086
  "$W/num_diff.elf" $extra_flags --call test-cstr-cli --int-arg -999999999999999999 --int-arg +999999999999999999 --int-arg -1152921504606846977 --int-arg +1000000000000000000000000000000 > "$W/cli.elf"
  # shellcheck disable=SC2086
  "$W/num_diff.x64" $extra_flags --call test-cstr-cli --int-arg -999999999999999999 --int-arg +999999999999999999 --int-arg -1152921504606846977 --int-arg +1000000000000000000000000000000 > "$W/cli.x64"
  cmp "$W/cli.elf" "$W/cli.x64" || { echo "FAIL: cli x64 mismatch ($extra_flags)"; diff -u "$W/cli.elf" "$W/cli.x64"; exit 1; }
  if [ -n "$QEMU" ]; then
    # shellcheck disable=SC2086
    "$QEMU" "$W/num_diff.a64" $extra_flags --call test-cstr-cli --int-arg -999999999999999999 --int-arg +999999999999999999 --int-arg -1152921504606846977 --int-arg +1000000000000000000000000000000 > "$W/cli.a64"
    cmp "$W/cli.elf" "$W/cli.a64" || { echo "FAIL: cli a64 mismatch ($extra_flags)"; diff -u "$W/cli.elf" "$W/cli.a64"; exit 1; }
  else
    echo "[SKIP] End-to-end aarch64 test-cstr-cli ($extra_flags): qemu-aarch64 not found"
  fi
done
if [ -n "$QEMU" ]; then
  echo "[PASS] End-to-end elf == air-m4b(x64) == aarch64(qemu) differentials (default heap + GC64K)"
else
  echo "[PASS] End-to-end elf == air-m4b(x64) differentials (default heap + GC64K; aarch64 skipped)"
fi

echo "=== 6. f64_bench round-trip + parse differential ==="
"$ALIEN" --compiler "$COMP" --lib-dir lib --backend elf --file bench/f64_bench.aln --out-elf "$W/f64b.elf" >/dev/null
"$ALIEN" --compiler "$COMP" --lib-dir lib --backend air-m4b --file bench/f64_bench.aln --out-elf "$W/f64b.x64" >/dev/null
"$ALIEN" --compiler "$COMP" --lib-dir lib --target aarch64-linux --file bench/f64_bench.aln --out-elf "$W/f64b.a64" >/dev/null
"$W/f64b.elf" --call rt > "$W/f64rt.elf"
"$W/f64b.x64" --call rt > "$W/f64rt.x64"
cmp "$W/f64rt.elf" "$W/f64rt.x64"
[ "$(cat "$W/f64rt.x64")" = "0" ] || { echo "FAIL: f64_bench rt non-zero"; exit 1; }
if [ -n "$QEMU" ]; then
  "$QEMU" "$W/f64b.a64" --call rt > "$W/f64rt.a64"
  cmp "$W/f64rt.elf" "$W/f64rt.a64"
  echo "[PASS] bench/f64_bench.aln --call rt (200k round-trips, 0 failures, x64 + qemu-aarch64)"
else
  echo "[SKIP] bench/f64_bench.aln --call rt on aarch64: qemu-aarch64 not found"
  echo "[PASS] bench/f64_bench.aln --call rt (200k round-trips, 0 failures, x64 only)"
fi

echo "alien-s numeric selftest ok"
