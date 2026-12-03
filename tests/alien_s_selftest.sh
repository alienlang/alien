#!/bin/sh
# alien_s_selftest.sh -- build and run the Alien-S self-test (tests/alien_s_selftest.aln).
# The self-test (dialect regressions, hand-written oracles, mutation guards) is NOT part of the shipped compiler: it is
# appended to src/xa_compiler_all.aln, compiled to a scratch binary and run there (`--call xa-sys-selftest` must print "ok").
# Usage: sh tests/alien_s_selftest.sh [work-dir]    (run from the repository root; needs build/alien-compiler or $COMPILER)
set -eu
COMP="${COMPILER:-build/alien-compiler}"
W="${1:-$(mktemp -d "${TMPDIR:-/tmp}/alien-s-selftest.XXXXXX")}"; mkdir -p "$W"
sh tests/alien_s_gen_lowered.sh --assembled >/dev/null || { echo "FAIL: src/xa_compiler_all.aln is stale (run make assemble)"; exit 1; }
cat src/xa_compiler_all.aln tests/alien_s_selftest.aln tests/alien_s_typed_selftest.aln tests/alien_s_data_selftest.aln > "$W/alien_s_selftest_all.aln"
"$COMP" --call xa-compile-to-elf-packed --aln-file-arg "$W/alien_s_selftest_all.aln" --out-elf "$W/alien_s_selftest" >/dev/null
out=$("$W/alien_s_selftest" --call xa-sys-selftest 2>&1) || { printf 'FAIL: xa-sys-selftest: %s\n' "$out"; exit 1; }
[ "$out" = '"ok"' ] || { printf 'FAIL: xa-sys-selftest: %s\n' "$out"; exit 1; }

out=$("$W/alien_s_selftest" --call xa-sys-t-typed-s-negative)
[ "$out" = 'nil' ] || { printf 'FAIL: typed Alien-S negative mismatch: %s\n' "$out"; exit 1; }

# Bounds-check elision matrix: facts must drop exactly the provable at/load-u64/put! checks (nil = all cases match)
out=$("$W/alien_s_selftest" --call xa-sys-t-typed-s-elision)
[ "$out" = 'nil' ] || { printf 'FAIL: typed Alien-S bounds-check elision mismatch: %s\n' "$out"; exit 1; }

# Verify migrated data leaves (rt_w1d_eq_bytes_raw, rt_w1d_find_byte_raw, rt_w1d_cmp_bytes) exact IR parity (every check elided) & leaf invariants
out=$("$W/alien_s_selftest" --call xa-data-s-check-parity 2>&1) || { printf 'FAIL: xa-data-s-check-parity: %s\n' "$out"; exit 1; }
case "$out" in
  '((exact "rt_w1d_eq_bytes_raw" "x86-64" '*' (exact "rt_w1d_eq_bytes_raw" "aarch64" '*' (exact "rt_w1d_find_byte_raw" "x86-64" '*' (exact "rt_w1d_find_byte_raw" "aarch64" '*' (exact "rt_w1d_cmp_bytes" "x86-64" '*' (exact "rt_w1d_cmp_bytes" "aarch64" '*' (t t t t t t))') ;;
  *) printf 'FAIL: xa-data-s-check-parity unexpected: %s\n' "$out"; exit 1 ;;
esac
emit_typed_s_call() {
  fn="$1"; args="$2"
  out=$("$W/alien_s_selftest" --call "$fn" --args "$args")
  [ "$out" = '"ok"' ] || { printf 'FAIL: typed Alien-S ELF generation (%s %s): %s\n' "$fn" "$args" "$out"; exit 1; }
}
run_typed_s_elf() {
  desc="$1"; want="$2"; shift 2
  rc=0; "$@" "$W/typed-s" || rc=$?
  [ "$rc" = "$want" ] || {
    printf 'FAIL: typed Alien-S %s: exit %s, wanted %s\n' "$desc" "$rc" "$want"
    exit 1
  }
}
check_typed_s_native() {
  target="$1"; len="$2"; idx="$3"; want="$4"; shift 4
  emit_typed_s_call xa-sys-t-typed-s-native "(\"$target\" $len $idx \"$W/typed-s\")"
  run_typed_s_elf "$target checked_byte ($len, $idx)" "$want" "$@"
}
check_typed_s_bits() {
  target="$1"; x="$2"; s="$3"; want="$4"; shift 4
  emit_typed_s_call xa-sys-t-typed-s-bits-native "(\"$target\" $x $s \"$W/typed-s\")"
  run_typed_s_elf "$target bits ($x, $s)" "$want" "$@"
}
check_typed_s_let() {
  target="$1"; x="$2"; y="$3"; want="$4"; shift 4
  emit_typed_s_call xa-sys-t-typed-s-let-native "(\"$target\" $x $y \"$W/typed-s\")"
  run_typed_s_elf "$target let ($x, $y)" "$want" "$@"
}
check_typed_s_put() {
  target="$1"; len="$2"; idx="$3"; val="$4"; want="$5"; shift 5
  emit_typed_s_call xa-sys-t-typed-s-put-native "(\"$target\" $len $idx $val \"$W/typed-s\")"
  run_typed_s_elf "$target put ($len, $idx, $val)" "$want" "$@"
}
check_typed_s_put_loop() {
  target="$1"; mask="$2"; want="$3"; shift 3
  emit_typed_s_call xa-sys-t-typed-s-put-loop-native "(\"$target\" $mask \"$W/typed-s\")"
  run_typed_s_elf "$target put-loop ($mask)" "$want" "$@"
}
check_typed_s_put_lit() {
  target="$1"; which="$2"; want="$3"; shift 3
  emit_typed_s_call xa-sys-t-typed-s-put-lit-native "(\"$target\" $which \"$W/typed-s\")"
  run_typed_s_elf "$target put-lit ($which)" "$want" "$@"
}
check_typed_s_ops() {
  target="$1"; len="$2"; idx="$3"; want="$4"; shift 4
  emit_typed_s_call xa-sys-t-typed-s-ops-native "(\"$target\" $len $idx -1 \"$W/typed-s\")"
  run_typed_s_elf "$target ops ($len, $idx)" "$want" "$@"
}
check_typed_s_target() {
  arch="$1"; shift
  # The typed leaf computes index = idx + 1, so -1 reads byte zero.
  # Compare all 64 result bits in Alien-S before mapping to an exit status.
  check_typed_s_native "$arch" 1 -1 42 "$@"
  check_typed_s_native "$arch" 1 -2 99 "$@"
  check_typed_s_native "$arch" 1 0 99 "$@"
  check_typed_s_native "$arch" 0 -1 99 "$@"
  check_typed_s_native "$arch" -1 -1 99 "$@"
  check_typed_s_native "$arch" 1 9223372036854775807 99 "$@"
  # Bitwise ops and 64-bit shifts (constant + dynamic counts, mod 64)
  check_typed_s_bits "$arch" -9223372036854775808 0 42 "$@"
  check_typed_s_bits "$arch" -9223372036854775808 33 42 "$@"
  check_typed_s_bits "$arch" -9223372036854775808 63 42 "$@"
  check_typed_s_bits "$arch" -9223372036854775808 64 42 "$@"
  check_typed_s_bits "$arch" -9223372036854775808 -1 42 "$@"
  check_typed_s_bits "$arch" -9223372036854775808 -9223372036854775808 42 "$@"
  check_typed_s_bits "$arch" -9223372036854775808 9223372036854775807 42 "$@"
  # Parallel let vs sequential let* and lexical scoping
  check_typed_s_let "$arch" 10 3 42 "$@"
  # Opt-in (slice u8 mut) + checked put! (valid writes + bounds/range traps)
  check_typed_s_put "$arch" 4 0 0 42 "$@"
  check_typed_s_put "$arch" 4 1 255 42 "$@"
  check_typed_s_put "$arch" 4 3 165 42 "$@"
  check_typed_s_put "$arch" 4 -1 1 99 "$@"
  check_typed_s_put "$arch" 4 4 1 99 "$@"
  check_typed_s_put "$arch" 0 0 1 99 "$@"
  check_typed_s_put "$arch" -1 0 1 99 "$@"
  check_typed_s_put "$arch" -9223372036854775808 0 1 99 "$@"
  check_typed_s_put "$arch" 4 9223372036854775807 1 99 "$@"
  check_typed_s_put "$arch" 4 0 -1 99 "$@"
  check_typed_s_put "$arch" 4 0 256 99 "$@"
  check_typed_s_put "$arch" 4 0 -9223372036854775808 99 "$@"
  check_typed_s_put "$arch" 4 0 9223372036854775807 99 "$@"
  check_typed_s_put_loop "$arch" 67305985 42 "$@"
  check_typed_s_put_lit "$arch" 0 99 "$@"
  check_typed_s_put_lit "$arch" 1 99 "$@"
  # Unsigned compares, ctz, short-circuit and/or/not, break, and checked little-endian load-u64 (99 = bounds trap)
  check_typed_s_ops "$arch" 16 0 42 "$@"
  check_typed_s_ops "$arch" 16 8 42 "$@"
  check_typed_s_ops "$arch" 16 5 42 "$@"
  check_typed_s_ops "$arch" 8 0 42 "$@"
  check_typed_s_ops "$arch" 16 9 99 "$@"
  check_typed_s_ops "$arch" 16 -1 99 "$@"
  check_typed_s_ops "$arch" 16 9223372036854775807 99 "$@"
  check_typed_s_ops "$arch" 16 -9223372036854775808 99 "$@"
  check_typed_s_ops "$arch" 7 0 99 "$@"
  check_typed_s_ops "$arch" 8 1 99 "$@"
  check_typed_s_ops "$arch" 0 0 99 "$@"
  check_typed_s_ops "$arch" -1 0 99 "$@"
  check_typed_s_ops "$arch" -9223372036854775808 0 99 "$@"
  # Direct 64-bit native checks for migrated data leaves (exit 0 on exact 64-bit match)
  emit_typed_s_call xa-data-s-emit-eq-native "(\"$arch\" 4 \"buf_b\" 4 1 \"$W/typed-s\")"
  run_typed_s_elf "$arch eq_bytes_raw match" 0 "$@"
  emit_typed_s_call xa-data-s-emit-eq-native "(\"$arch\" 4 \"buf_c\" 4 0 \"$W/typed-s\")"
  run_typed_s_elf "$arch eq_bytes_raw high-byte diff" 0 "$@"
  emit_typed_s_call xa-data-s-emit-eq-native "(\"$arch\" 3 \"buf_c\" 4 0 \"$W/typed-s\")"
  run_typed_s_elf "$arch eq_bytes_raw len diff" 0 "$@"
  emit_typed_s_call xa-data-s-emit-eq-native "(\"$arch\" 0 \"buf_c\" 0 1 \"$W/typed-s\")"
  run_typed_s_elf "$arch eq_bytes_raw empty" 0 "$@"
  emit_typed_s_call xa-data-s-emit-eq-native "(\"$arch\" -1 \"buf_c\" -1 1 \"$W/typed-s\")"
  run_typed_s_elf "$arch eq_bytes_raw neg-len" 0 "$@"
  emit_typed_s_call xa-data-s-emit-find-native "(\"$arch\" 4 0 255 3 \"$W/typed-s\")"
  run_typed_s_elf "$arch find_byte_raw 255" 0 "$@"
  emit_typed_s_call xa-data-s-emit-find-native "(\"$arch\" 4 -5 1 0 \"$W/typed-s\")"
  run_typed_s_elf "$arch find_byte_raw neg-start" 0 "$@"
  emit_typed_s_call xa-data-s-emit-find-native "(\"$arch\" 4 0 99 -1 \"$W/typed-s\")"
  run_typed_s_elf "$arch find_byte_raw miss(-1)" 0 "$@"
  emit_typed_s_call xa-data-s-emit-find-native "(\"$arch\" -1 0 1 -1 \"$W/typed-s\")"
  run_typed_s_elf "$arch find_byte_raw neg-len(-1)" 0 "$@"
  # 8-byte word paths of the SWAR data leaves on 24-byte fixtures (unaligned starts, overlapping tails, first/last/
  # high-byte diffs, prefixes, negative lengths); args are integers or ("label" offset) addresses (exit 0 = exact match)
  pfx="$*"
  for c in \
    'rt_w1d_eq_bytes_raw ("buf_la" 0) 24 ("buf_lb" 0) 24 1' 'rt_w1d_eq_bytes_raw ("buf_la" 0) 24 ("buf_lc" 0) 24 0' \
    'rt_w1d_eq_bytes_raw ("buf_la" 0) 13 ("buf_lc" 0) 13 1' 'rt_w1d_eq_bytes_raw ("buf_la" 0) 14 ("buf_lc" 0) 14 0' \
    'rt_w1d_eq_bytes_raw ("buf_la" 1) 8 ("buf_lb" 1) 8 1' 'rt_w1d_eq_bytes_raw ("buf_la" 3) 9 ("buf_lb" 3) 9 1' \
    'rt_w1d_eq_bytes_raw ("buf_la" 1) 16 ("buf_lc" 1) 16 0' 'rt_w1d_eq_bytes_raw ("buf_la" 0) 7 ("buf_lb" 0) 7 1' \
    'rt_w1d_eq_bytes_raw ("buf_la" 0) 24 ("buf_ld" 0) 24 0' 'rt_w1d_eq_bytes_raw ("buf_la" 0) 23 ("buf_ld" 0) 23 1' \
    'rt_w1d_eq_bytes_raw ("buf_la" 0) 24 ("buf_le" 0) 24 0' 'rt_w1d_eq_bytes_raw ("buf_la" 1) 23 ("buf_le" 1) 23 1' \
    'rt_w1d_eq_bytes_raw ("buf_la" 0) 16 ("buf_lg" 0) 16 0' 'rt_w1d_eq_bytes_raw ("buf_la" 0) 24 ("buf_lb" 0) 23 0' \
    'rt_w1d_eq_bytes_raw ("buf_la" 0) -1 ("buf_lb" 0) -1 1' 'rt_w1d_eq_bytes_raw ("buf_la" 0) 8 ("buf_lf" 0) 8 0' \
    'rt_w1d_cmp_bytes ("buf_la" 0) 24 ("buf_lb" 0) 24 0' 'rt_w1d_cmp_bytes ("buf_la" 0) 24 ("buf_lb" 0) 20 1' \
    'rt_w1d_cmp_bytes ("buf_la" 0) 20 ("buf_lb" 0) 24 -1' 'rt_w1d_cmp_bytes ("buf_la" 0) 24 ("buf_lc" 0) 24 -1' \
    'rt_w1d_cmp_bytes ("buf_lc" 0) 24 ("buf_la" 0) 24 1' 'rt_w1d_cmp_bytes ("buf_la" 0) 24 ("buf_ld" 0) 24 1' \
    'rt_w1d_cmp_bytes ("buf_ld" 0) 24 ("buf_la" 0) 24 -1' 'rt_w1d_cmp_bytes ("buf_la" 0) 24 ("buf_le" 0) 24 1' \
    'rt_w1d_cmp_bytes ("buf_la" 0) 24 ("buf_lf" 0) 24 1' 'rt_w1d_cmp_bytes ("buf_lf" 0) 24 ("buf_la" 0) 24 -1' \
    'rt_w1d_cmp_bytes ("buf_la" 0) 24 ("buf_lg" 0) 24 1' 'rt_w1d_cmp_bytes ("buf_lg" 0) 24 ("buf_la" 0) 24 -1' \
    'rt_w1d_cmp_bytes ("buf_la" 0) 5 ("buf_lc" 0) 5 0' 'rt_w1d_cmp_bytes ("buf_la" 0) 5 ("buf_le" 0) 5 1' \
    'rt_w1d_cmp_bytes ("buf_la" 0) 13 ("buf_lc" 0) 20 -1' 'rt_w1d_cmp_bytes ("buf_la" 1) 23 ("buf_lc" 1) 23 -1' \
    'rt_w1d_cmp_bytes ("buf_la" 0) 0 ("buf_lb" 0) 0 0' 'rt_w1d_cmp_bytes ("buf_la" 0) 9 ("buf_lc" 0) 9 0' \
    'rt_w1d_cmp_bytes ("buf_la" 0) 14 ("buf_lc" 0) 14 -1' 'rt_w1d_cmp_bytes ("buf_la" 0) -5 ("buf_lb" 0) 3 -1' \
    'rt_w1d_find_byte_raw ("buf_la" 0) 24 0 200 20' 'rt_w1d_find_byte_raw ("buf_la" 0) 24 0 255 3' \
    'rt_w1d_find_byte_raw ("buf_la" 0) 24 0 128 2' 'rt_w1d_find_byte_raw ("buf_la" 0) 24 3 255 3' \
    'rt_w1d_find_byte_raw ("buf_la" 0) 24 4 255 -1' 'rt_w1d_find_byte_raw ("buf_la" 0) 24 0 0 4' \
    'rt_w1d_find_byte_raw ("buf_la" 0) 24 0 1 0' 'rt_w1d_find_byte_raw ("buf_la" 0) 24 0 203 23' \
    'rt_w1d_find_byte_raw ("buf_la" 0) 24 21 200 -1' 'rt_w1d_find_byte_raw ("buf_la" 0) 24 17 202 22' \
    'rt_w1d_find_byte_raw ("buf_la" 0) 20 0 203 -1' 'rt_w1d_find_byte_raw ("buf_la" 0) 24 0 256 -1' \
    'rt_w1d_find_byte_raw ("buf_la" 0) 24 0 -1 -1' 'rt_w1d_find_byte_raw ("buf_la" 0) 24 30 1 -1' \
    'rt_w1d_find_byte_raw ("buf_la" 0) 24 -5 1 0' 'rt_w1d_find_byte_raw ("buf_la" 0) 24 0 129 -1' \
    'rt_w1d_find_byte_raw ("buf_la" 0) 24 0 3 6' 'rt_w1d_find_byte_raw ("buf_la" 3) 21 0 13 13' \
    'rt_w1d_find_byte_raw ("buf_lb" 0) -1 0 1 -1'; do
    name=${c%% *}; rest=${c#* }
    emit_typed_s_call xa-data-s-emit-call4-native "(\"$arch\" \"$name\" $rest \"$W/typed-s\")"
    run_typed_s_elf "$arch $c" 0 $pfx
  done
}
check_typed_s_target x86-64
QEMU=$(PATH="$HOME/.local/bin:$PATH" command -v qemu-aarch64 || PATH="$HOME/.local/bin:$PATH" command -v qemu-aarch64-static || true)
if [ -n "$QEMU" ]; then
  check_typed_s_target aarch64 "$QEMU"
else
  emit_typed_s_call xa-sys-t-typed-s-native "(\"aarch64\" 1 -1 \"$W/typed-s\")"
  emit_typed_s_call xa-sys-t-typed-s-bits-native "(\"aarch64\" -9223372036854775808 63 \"$W/typed-s\")"
  emit_typed_s_call xa-sys-t-typed-s-let-native "(\"aarch64\" 10 3 \"$W/typed-s\")"
  emit_typed_s_call xa-sys-t-typed-s-put-native "(\"aarch64\" 4 1 255 \"$W/typed-s\")"
  emit_typed_s_call xa-sys-t-typed-s-put-loop-native "(\"aarch64\" 67305985 \"$W/typed-s\")"
  emit_typed_s_call xa-sys-t-typed-s-put-lit-native "(\"aarch64\" 0 \"$W/typed-s\")"
  emit_typed_s_call xa-sys-t-typed-s-ops-native "(\"aarch64\" 16 0 -1 \"$W/typed-s\")"
  emit_typed_s_call xa-data-s-emit-eq-native "(\"aarch64\" 4 \"buf_b\" 4 1 \"$W/typed-s\")"
  emit_typed_s_call xa-data-s-emit-find-native "(\"aarch64\" 4 0 99 -1 \"$W/typed-s\")"
  emit_typed_s_call xa-data-s-emit-call4-native "(\"aarch64\" \"rt_w1d_cmp_bytes\" (\"buf_la\" 0) 24 (\"buf_lc\" 0) 24 -1 \"$W/typed-s\")"
  echo '[SKIP] typed Alien-S aarch64 execution: qemu-aarch64 not found'
fi
echo "alien-s selftest ok"
