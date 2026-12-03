#!/bin/sh
# alien_s_gen_lowered.sh -- generate / check the PRE-LOWERED Alien-S artifact.
# The shipped compiler emits the runtime from pre-lowered instruction lists instead of re-running the Alien-S frontend on
# every compile. The generated region lives between the "BEGIN GENERATED" / "END GENERATED" markers at the end of
# src/xa_rt_prims.aln (never edit or merge it by hand; resolve conflicts by re-running this script, then `make assemble`).
# The generator is Alien code (xa-sys-gen-region in tests/alien_s_selftest.aln, driving the LIVE frontend), so it runs on
# either host with no lowering logic in C:
#   native: build/alien-compiler compiles compiler-source + selftest and runs the result   (default, ~5 s)
#   vm:     the cold C Stage-0 VM (bootstrap/stage0_vm.c) evaluates the same source directly (`stage0_vm file.aln '(expr)'`,
#           ~0.5 s) -- usable on a fresh host before any compiler exists
# The generator ALWAYS reads the module sources (src/xa_*.aln, concatenated exactly like `make assemble`, module list taken
# from the Makefile), never the possibly stale aggregate src/xa_compiler_all.aln, so one run is enough after a registry edit.
# Regenerate it after changing the registry, the frontend OR the IR op-id table (xa-op-id numbers appear in the data).
# Chicken and egg: the generator reads the CURRENT source but lowers with the live frontend, so it does not depend on the
# artifact being replaced; the committed artifact and the registry must agree (tests/run_alien_s_selftest.aln fails otherwise).
# A cold C-VM bootstrap just reads src/xa_compiler_all.aln (artifact included).
# Usage (repository root; afterwards run `make assemble`, which `make lowered` does for you):
#   sh tests/alien_s_gen_lowered.sh                 regenerate with $COMPILER (default build/alien-compiler)
#   sh tests/alien_s_gen_lowered.sh --vm [PATH]     regenerate with the C VM (PATH, or build it with ${CC:-cc} when omitted)
#   sh tests/alien_s_gen_lowered.sh --check [PATH]  generate on BOTH hosts, require native == vm == committed AND the aggregate
#                                                   src/xa_compiler_all.aln == module concatenation (no writes); prints [SKIP]
#                                                   and exits 0 for the VM half only if no C compiler is available
#   sh tests/alien_s_gen_lowered.sh --assembled     only check aggregate == module concatenation (no compiler needed)
set -eu
COMP="${COMPILER:-build/alien-compiler}"
F=src/xa_rt_prims.aln
W=$(mktemp -d "${TMPDIR:-/tmp}/alien-s-gen.XXXXXX")
cleanup() { rm -f "$W/gen_all.aln" "$W/agg.aln" "$W/gen" "$W/region.nat" "$W/region.vm" "$W/region.raw" "$W/new.aln" "$W/committed" "$W/stage0_vm"; rmdir "$W" 2>/dev/null || true; }
trap cleanup EXIT
case "$W" in *\"*|*\\*) echo "error: temp dir '$W' contains a quote or backslash (set TMPDIR to a plain path)" >&2; exit 1 ;; esac
mode=native; vmbin=""
case "${1:-}" in
  --vm) mode=vm; vmbin="${2:-}" ;;
  --check) mode=check; vmbin="${2:-}" ;;
  --assembled) mode=assembled ;;
  "") ;;
  *) echo "usage: $0 [--vm [stage0_vm]] [--check [stage0_vm]] [--assembled]" >&2; exit 2 ;;
esac
# concatenate the modules exactly like the Makefile's src/xa_compiler_all.aln rule
mods=$(sed -n 's/^COMPILER_MODULES := \$(addprefix src\/xa_,\(.*\))$/\1/p' Makefile)
[ -n "$mods" ] || { echo "error: COMPILER_MODULES not found in Makefile" >&2; exit 1; }
first=1; : > "$W/agg.aln"
for m in $mods; do
  if [ "$first" = 0 ]; then printf '\n' >> "$W/agg.aln"; fi
  cat -- "src/xa_$m" >> "$W/agg.aln"; first=0
done
if [ "$(tail -c 1 "$W/agg.aln" | wc -l)" = 0 ]; then printf '\n' >> "$W/agg.aln"; fi
if [ "$mode" = check ] || [ "$mode" = assembled ]; then
  cmp -s "$W/agg.aln" src/xa_compiler_all.aln || { echo "FAIL: src/xa_compiler_all.aln is not the concatenation of the modules (run make assemble)"; exit 1; }
  [ "$mode" = assembled ] && { echo "aggregate == module concatenation"; exit 0; }
fi
cat "$W/agg.aln" tests/alien_s_selftest.aln > "$W/gen_all.aln"

gen_native() {
  "$COMP" --call xa-compile-to-elf-packed --aln-file-arg "$W/gen_all.aln" --out-elf "$W/gen" >/dev/null
  "$W/gen" --call xa-sys-gen-lowered-to --args "(\"$W/region.nat\")" >/dev/null
}
# the VM prints the string result followed by one newline; strip exactly that newline
gen_vm() {
  if [ -z "$vmbin" ]; then
    command -v "${CC:-cc}" >/dev/null 2>&1 || return 3
    "${CC:-cc}" -O2 -std=c11 -o "$W/stage0_vm" bootstrap/stage0_vm.c -lm || return 1
    vmbin="$W/stage0_vm"
  fi
  # This function is called in an || list, so errexit does not stop failed subcommands.
  "$vmbin" "$W/gen_all.aln" '(xa-sys-gen-region)' > "$W/region.raw" || return 1
  size=$(wc -c < "$W/region.raw") || return 1
  if [ "$size" -le 1 ]; then echo "error: C VM produced no lowered artifact" >&2; return 1; fi
  head -c $((size - 1)) "$W/region.raw" > "$W/region.vm"
}
b=$(grep -n '^;; ==== BEGIN GENERATED' "$F" | cut -d: -f1); e=$(grep -n '^;; ==== END GENERATED' "$F" | cut -d: -f1)
[ -n "$b" ] && [ -n "$e" ] && [ "$b" -lt "$e" ] || { echo "markers not found in $F" >&2; exit 1; }

case $mode in
  check)
    sed -n "${b},${e}p" "$F" > "$W/committed"
    gen_native
    rc=0; gen_vm || rc=$?
    cmp -s "$W/region.nat" "$W/committed" || { echo "FAIL: native lowering != committed artifact (run sh tests/alien_s_gen_lowered.sh)"; exit 1; }
    if [ "$rc" = 3 ]; then echo "[SKIP] alien-s lowered artifact on the C VM: no C compiler found (native == committed verified)"; exit 0; fi
    [ "$rc" = 0 ] || { echo "FAIL: C VM generation failed (rc=$rc)"; exit 1; }
    cmp -s "$W/region.vm" "$W/region.nat" || { echo "FAIL: C VM output != native output"; exit 1; }
    echo "alien-s lowered artifact: native == C VM == committed ($(wc -c < "$W/committed") bytes)"; exit 0 ;;
  vm) rc=0; gen_vm || rc=$?
      [ "$rc" != 3 ] || { echo "error: --vm needs a C compiler (${CC:-cc} not found); pass a built stage0_vm path or set CC" >&2; exit 1; }
      [ "$rc" = 0 ] || { echo "error: C VM generation failed (rc=$rc)" >&2; exit 1; }
      out="$W/region.vm" ;;
  native) gen_native; out="$W/region.nat" ;;
esac
{ head -n $((b - 1)) "$F"; cat "$out"; tail -n +$((e + 1)) "$F"; } > "$W/new.aln"
if cmp -s "$W/new.aln" "$F"; then echo "lowered artifact already up to date"; else cat "$W/new.aln" > "$F"; echo "lowered artifact regenerated in $F by the $mode host (now run: make assemble)"; fi
