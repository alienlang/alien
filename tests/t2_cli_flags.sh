#!/bin/sh
# Regression checks for CLI/tool flag handling (run from the repo root after `make tools`).
# Uses only a private temp dir; GIT_CONFIG_GLOBAL points at a scratch file.
set -u
B=${BUILD:-build}
T=$(mktemp -d "${TMPDIR:-/tmp}/t2cli.XXXXXX") || exit 1
export GIT_CONFIG_GLOBAL="$T/gitcfg" GIT_CEILING_DIRECTORIES="$T"
: > "$T/gitcfg"
fail=0
chk() { if [ "$1" = ok ]; then echo "[PASS] $2"; else echo "[FAIL] $2"; fail=1; fi; }
printf '(def main () !io (progn (print "hi") 7))\n' > "$T/io.aln"
BIN=$(cd "$B" && pwd)

# 1. nothing after -- is silently ignored
"$BIN/alien" --file "$T/io.aln" --run main -- --caps none --bogus > "$T/o" 2>&1; rc=$?
{ [ $rc -ne 0 ] && grep -q "after --" "$T/o" && ! grep -q '^hi' "$T/o"; } && chk ok "-- with trailing args is rejected" || chk no "-- with trailing args is rejected"
"$BIN/alien" --file "$T/io.aln" --run main -- > "$T/o" 2>&1; rc=$?
{ [ $rc -eq 0 ] && grep -q '^hi' "$T/o"; } && chk ok "bare -- still accepted" || chk no "bare -- still accepted"

# AIR M4 entry points accept caps and optimization flags only.
for backend in air-m4a air-m4b; do
  for flag in --trace --profile --profile-json --check-contracts; do
    set -- "$flag"
    if [ "$flag" = --trace ]; then set -- "$flag" main; fi
    "$BIN/alien" --file "$T/io.aln" --compiler "$BIN/alien-compiler" --backend "$backend" "$@" --out-elf "$T/m4" > "$T/o" 2>&1
    rc=$?
    { [ "$rc" -ne 0 ] && grep -q -- "does not support.*$flag" "$T/o" && [ ! -e "$T/m4" ]; } && chk ok "$backend rejects $flag" || chk no "$backend rejects $flag"
  done
done

# Proof declarations also pass the native verifier's executable compilation stage.
printf '(verify-theorem plus () (+ 1 2) 3)\n' > "$T/law.aln"
"$BIN/alien" --verify-native --json --file "$T/law.aln" > "$T/o" 2>&1; rc=$?
{ [ "$rc" -eq 0 ] && grep -q '"laws":1' "$T/o" && grep -q '"kernel_certs":1' "$T/o"; } && chk ok "native standalone theorem" || chk no "native standalone theorem"

# 5. unknown capability names
"$BIN/alien" --file "$T/io.aln" --run main --caps io,bogus > "$T/o" 2>&1; rc=$?
{ [ $rc -ne 0 ] && grep -q "invalid --caps value" "$T/o"; } && chk ok "--caps io,bogus rejected" || chk no "--caps io,bogus rejected"
"$BIN/alien" --file "$T/io.aln" --run main --caps dyn > "$T/o" 2>&1; rc=$?
{ [ $rc -ne 0 ] && grep -q "invalid --caps value" "$T/o"; } && chk ok "--caps dyn rejected" || chk no "--caps dyn rejected"
"$BIN/alien" --file "$T/io.aln" --run main --caps io,fs-rw > "$T/o" 2>&1; rc=$?
{ [ $rc -eq 0 ] && grep -q '^hi' "$T/o"; } && chk ok "--caps io,fs-rw runs" || chk no "--caps io,fs-rw runs"
"$BIN/alien" --file "$T/io.aln" --run main --caps IO > "$T/o" 2>&1; rc=$?
{ [ $rc -eq 0 ] && grep -q '^hi' "$T/o"; } && chk ok "--caps IO (case-insensitive) runs" || chk no "--caps IO (case-insensitive) runs"
"$BIN/alien" --file "$T/io.aln" --run main --caps all,none > "$T/o" 2>&1; rc=$?
[ $rc -ne 0 ] && chk ok "--caps all,none rejected" || chk no "--caps all,none rejected"

# 6. message names the flag typed; alien-fmt help / bad option
"$BIN/alien" --fmt --out "$T/x" --file "$T/io.aln" > "$T/o" 2>&1
grep -q "with --out\$" "$T/o" && chk ok "--fmt --out message names --out" || chk no "--fmt --out message names --out"
"$BIN/alien-fmt" --help > "$T/o" 2>&1; rc=$?
{ [ $rc -eq 0 ] && grep -q "^Usage: alien-fmt" "$T/o"; } && chk ok "alien-fmt --help exits 0" || chk no "alien-fmt --help exits 0"
"$BIN/alien-fmt" --bogus > "$T/o" 2>&1; rc=$?
{ [ $rc -eq 2 ] && ! grep -q LispError "$T/o"; } && chk ok "alien-fmt unknown option exits 2" || chk no "alien-fmt unknown option exits 2"
"$BIN/alien-ir-verify" > /dev/null 2>&1; rc=$?
[ $rc -ne 0 ] && chk ok "alien-ir-verify without arguments exits non-zero" || chk no "alien-ir-verify without arguments exits non-zero"

# 7. in-place format refuses hard-linked and read-only files
printf '(def f (x)\n  (let ((a x))\n    (let ((b a))\n      (+ a b))))\n' > "$T/h1.aln"; ln "$T/h1.aln" "$T/h2.aln"
"$BIN/alien-fmt" -i "$T/h1.aln" > "$T/o" 2>&1; rc=$?
{ [ $rc -ne 0 ] && grep -q "hard links" "$T/o" && grep -q '(let ((a x))' "$T/h2.aln"; } && chk ok "fmt -i refuses hard-linked file" || chk no "fmt -i refuses hard-linked file"
printf '(def f (x)\n  (let ((a x))\n    (let ((b a))\n      (+ a b))))\n' > "$T/ro.aln"; chmod 444 "$T/ro.aln"
"$BIN/alien-fmt" -i "$T/ro.aln" > "$T/o" 2>&1; rc=$?
{ [ $rc -ne 0 ] && grep -q "read-only" "$T/o" && grep -q '(let ((a x))' "$T/ro.aln"; } && chk ok "fmt -i refuses read-only file" || chk no "fmt -i refuses read-only file"

# 4. --setup-git-diff outside a git work tree writes nothing
mkdir "$T/nogit"
( cd "$T/nogit" && "$BIN/alien" --setup-git-diff py > "$T/o" 2>&1; echo $? > "$T/rc" )
{ [ "$(cat "$T/rc")" = 1 ] && grep -q "not inside a git work tree" "$T/o" && [ ! -e "$T/nogit/.gitattributes" ]; } && chk ok "--setup-git-diff outside git writes nothing" || chk no "--setup-git-diff outside git writes nothing"

# 2. alien-fuzz ignores CWD-relative build/ binaries
mkdir -p "$T/evil/build"
printf '#!/bin/sh\ntouch "%s/PWNED"\nexit 0\n' "$T" > "$T/evil/build/alien-compiler"
chmod +x "$T/evil/build/alien-compiler"; cp "$T/evil/build/alien-compiler" "$T/evil/build/alien-eval"; cp "$T/evil/build/alien-compiler" "$T/evil/build/alien-opt"
( cd "$T/evil" && "$BIN/alien-fuzz" --help > /dev/null 2>&1; "$BIN/alien-ir-verify" --file "$T/io.aln" > /dev/null 2>&1 )
[ ! -e "$T/PWNED" ] && chk ok "alien-fuzz / alien-ir-verify do not exec CWD build/ binaries" || chk no "alien-fuzz / alien-ir-verify do not exec CWD build/ binaries"

# 8. air-m4a / air-m4b reject flags they cannot honour (no silent ignore)
printf '(def main () 5)\n' > "$T/m5.aln"
for be in air-m4a air-m4b; do
  for fl in "--check-contracts" "--trace main" "--profile"; do
    "$BIN/alien" --file "$T/m5.aln" $fl --backend $be --run main > "$T/o" 2>&1; rc=$?
    { [ $rc -ne 0 ] && grep -q "does not support" "$T/o"; } && chk ok "--backend $be rejects $fl" || chk no "--backend $be rejects $fl"
  done
done

# 9. duplicate top-level definitions across manifest files are rejected in every build mode
printf '(defun h (x) (fx+ x 1))\n(defun fa (x) (h x))\n' > "$T/da.aln"
printf '(defun h (x) (fx* x 2))\n(defun main () (fa 5))\n' > "$T/db.aln"
printf '%s\n%s\n' "$T/da.aln" "$T/db.aln" > "$T/dm.txt"
"$BIN/alien" --aln-manifest "$T/dm.txt" --run main > "$T/o" 2>&1; rc=$?
{ [ $rc -ne 0 ] && grep -q "Duplicate definition of h" "$T/o"; } && chk ok "manifest duplicate def rejected (whole-program)" || chk no "manifest duplicate def rejected (whole-program)"
mkdir -p "$T/xc"; chmod 700 "$T/xc"
"$BIN/alien" --aln-manifest "$T/dm.txt" --xao-cache "$T/xc" --run main > "$T/o" 2>&1; rc=$?
{ [ $rc -ne 0 ] && grep -q "Duplicate definition of h" "$T/o"; } && chk ok "manifest duplicate def rejected (--xao-cache)" || chk no "manifest duplicate def rejected (--xao-cache)"
"$BIN/alien-link" --manifest "$T/dm.txt" --out-elf "$T/dl.elf" --compiler "$BIN/alien-compiler" --cache-dir "$T/xc" > "$T/o" 2>&1; rc=$?
{ [ $rc -ne 0 ] && grep -q "Duplicate definition of h" "$T/o"; } && chk ok "alien-link duplicate def rejected" || chk no "alien-link duplicate def rejected"

printf '(defun-local h (x) (fx+ x 1))\n(defun fa (x) (h x))\n' > "$T/pa.aln"
printf '(defun-local h (x) (fx* x 2))\n(defun main () (fa 5))\n' > "$T/pb.aln"
printf '%s\n%s\n' "$T/pa.aln" "$T/pb.aln" > "$T/pm.txt"
"$BIN/alien" --aln-manifest "$T/pm.txt" --run main > "$T/o" 2>&1; rc=$?
{ [ $rc -ne 0 ] && grep -q "Duplicate definition of h" "$T/o"; } && chk ok "private def- collision rejected (whole-program)" || chk no "private def- collision rejected (whole-program)"
"$BIN/alien" --aln-manifest "$T/pm.txt" --xao-cache "$T/xc" --run main > "$T/o" 2>&1; rc=$?
{ [ $rc -eq 0 ] && grep -q '^6' "$T/o"; } && chk ok "private def- per-file scope kept with --xao-cache" || chk no "private def- per-file scope kept with --xao-cache"

# 10. a world-writable $HOME/.local/bin tool is never executed (--backend gas probes as/ld there)
mkdir -p "$T/fh/.local/bin"; chmod 777 "$T/fh/.local/bin"
for tl in as ld; do printf '#!/bin/sh\ntouch "%s/PWNED-%s"\nexit 1\n' "$T" "$tl" > "$T/fh/.local/bin/$tl"; chmod 777 "$T/fh/.local/bin/$tl"; done
HOME="$T/fh" "$BIN/alien" --backend gas --file "$T/m5.aln" --run main > "$T/o" 2>&1
{ [ ! -e "$T/PWNED-as" ] && [ ! -e "$T/PWNED-ld" ]; } && chk ok "world-writable \$HOME/.local/bin as/ld not executed" || chk no "world-writable \$HOME/.local/bin as/ld not executed"

chmod -R u+w "$T" 2>/dev/null; rm -rf "$T"
exit $fail
