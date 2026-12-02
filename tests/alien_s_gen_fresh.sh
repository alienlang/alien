#!/bin/sh
# alien_s_gen_fresh.sh -- regression test: after editing a registry routine in a module, ONE run of the generator must make
# the lowered artifact fresh (the generator reads the modules, not the possibly stale aggregate). Works in a scratch copy.
# Usage (repository root): sh tests/alien_s_gen_fresh.sh   (needs build/alien-compiler or $COMPILER)
set -eu
COMP=$(realpath "${COMPILER:-build/alien-compiler}")
D=$(mktemp -d "${TMPDIR:-/tmp}/alien-s-fresh.XXXXXX")
trap 'rm -rf -- "$D"' EXIT
cp -r src tests bootstrap Makefile "$D/"
cd "$D"
n=$(grep -c '(list "rt_ret_nil" nil .((result rax) (set rax 7) (ret)) "pairs")' src/xa_rt_prims.aln)
[ "$n" = 1 ] || { echo "FAIL: scratch edit anchor (rt_ret_nil) not found"; exit 1; }
sed -i 's/(list "rt_ret_nil" nil .((result rax) (set rax 7) (ret)) "pairs")/(list "rt_ret_nil" nil (quote ((result rax) (set rax 12345) (ret))) "pairs")/' src/xa_rt_prims.aln
r1=$(COMPILER="$COMP" sh tests/alien_s_gen_lowered.sh)
case "$r1" in *regenerated*) ;; *) echo "FAIL: first run did not regenerate after a registry edit: $r1"; exit 1 ;; esac
r2=$(COMPILER="$COMP" sh tests/alien_s_gen_lowered.sh)
case "$r2" in *"already up to date"*) ;; *) echo "FAIL: second run still changed the artifact: $r2"; exit 1 ;; esac
grep -q ' 0 12345)' src/xa_rt_prims.aln || { echo "FAIL: regenerated artifact does not carry the edited constant"; exit 1; }
echo "alien-s gen fresh after one run: ok"
